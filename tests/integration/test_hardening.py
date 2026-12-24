"""Sign-in throttling, uploads, report jobs, readiness and metrics."""

from __future__ import annotations

from datetime import timedelta
from uuid import UUID, uuid4

import bcrypt
import httpx
import pytest
from fastapi import HTTPException
from sqlalchemy import select, update

from app.config import get_settings
from app.core.timezones import utcnow
from app.db.models.media import Media
from app.db.models.pond import Pond
from app.db.models.report_job import ReportJob
from app.db.models.user import User
from tests.accounts import create_access_token
from tests.integration.mobile_helpers import auth, make_pond, sign_in

pytestmark = [pytest.mark.integration, pytest.mark.asyncio(loop_scope="session")]

JPEG = b"\xff\xd8\xff\xe0" + b"0" * 996


# --- password sign-in ------------------------------------------------------
async def _password_user(session) -> str:
    name = f"staff-{uuid4()}"
    hashed = bcrypt.hashpw(b"right", bcrypt.gensalt(4)).decode()
    session.add(
        User(
            name="Test", username=name, password_hash=hashed, role="staff", district="Nagapattinam"
        )
    )
    await session.commit()
    return name


async def _login(client, name, password):
    return await client.post("/auth/token", json={"username": name, "password": password})


async def test_password_guessing_is_stopped(mobile_client, db_session):
    name, other = await _password_user(db_session), await _password_user(db_session)
    limit = get_settings().login_max_failures_per_source
    for _ in range(limit):
        assert (await _login(mobile_client, name, "wrong")).status_code == 401
    blocked = await _login(mobile_client, name, "right")
    assert blocked.status_code == 429
    assert int(blocked.headers["retry-after"]) > 0
    # Somebody else at the same address can still sign in.
    assert (await _login(mobile_client, other, "right")).status_code == 200


async def test_successful_sign_ins_never_lock_the_account(mobile_client, db_session):
    name = await _password_user(db_session)
    for _ in range(get_settings().login_max_failures_per_source + 2):
        assert (await _login(mobile_client, name, "right")).status_code == 200


@pytest.mark.parametrize("password", ["x" * 73, "அ" * 30])
async def test_overlong_passwords_are_refused(mobile_client, password):
    assert (await _login(mobile_client, "x", password)).status_code == 422


# --- uploads ---------------------------------------------------------------
@pytest.fixture
def storage(minio_container, monkeypatch):
    from app.core import s3

    s = get_settings()
    monkeypatch.setattr(s, "s3_endpoint_url", minio_container["endpoint_url"])
    monkeypatch.setattr(s, "s3_access_key_id", minio_container["access_key_id"])
    monkeypatch.setattr(s, "s3_secret_access_key", minio_container["secret_access_key"])
    monkeypatch.setattr(s, "s3_bucket_name", minio_container["bucket_name"])
    return s3


async def _ask(client, farmer, pond, content=JPEG, **fields):
    body = {
        "pond_id": pond,
        "filename": "../../x.jpg",
        "mime_type": "image/jpeg",
        "size_bytes": len(content),
        **fields,
    }
    return await client.post("/media/upload-url", json=body, headers=auth(farmer))


async def _put(url, content):
    async with httpx.AsyncClient() as raw:
        await raw.put(url, content=content, headers={"Content-Type": "image/jpeg"})


async def test_a_retried_upload_is_one_photo(mobile_client, storage):
    farmer = await sign_in(mobile_client)
    pond = await make_pond(mobile_client, farmer)
    photo = str(uuid4())
    first = await _ask(mobile_client, farmer, pond, id=photo)
    again = await _ask(mobile_client, farmer, pond, id=photo)
    assert (first.status_code, again.status_code) == (201, 200)
    assert first.json()["media_id"] == again.json()["media_id"] == photo
    assert ".." not in first.json()["upload_url"]
    await _put(again.json()["upload_url"], JPEG)
    commit = f"/media/{photo}/commit"
    for _ in range(2):
        res = await mobile_client.post(commit, json={"pond_id": pond}, headers=auth(farmer))
        assert res.json()["status"] == "committed"
    done = (await _ask(mobile_client, farmer, pond, id=photo)).json()
    assert (done["status"], done["upload_url"]) == ("committed", None)

    other = await sign_in(mobile_client)
    theirs = await make_pond(mobile_client, other)
    assert (await _ask(mobile_client, other, theirs, id=photo)).status_code == 409


@pytest.mark.parametrize("content", [b"<html>" + b"0" * 994, JPEG + b"more", b""])
async def test_only_the_announced_photo_is_accepted(mobile_client, storage, content):
    farmer = await sign_in(mobile_client)
    pond = await make_pond(mobile_client, farmer)
    target = (await _ask(mobile_client, farmer, pond)).json()
    await _put(target["upload_url"], content)
    res = await mobile_client.post(
        f"/media/{target['media_id']}/commit", json={"pond_id": pond}, headers=auth(farmer)
    )
    assert res.status_code == 422, res.text
    assert storage.inspect_object(f"ponds/{pond}/{target['media_id']}") is None


async def test_one_reading_can_have_several_photos(mobile_client, storage):
    farmer = await sign_in(mobile_client)
    pond = await make_pond(mobile_client, farmer)
    for _ in range(2):
        res = await _ask(mobile_client, farmer, pond, id=str(uuid4()), client_log_id="reading-1")
        assert res.status_code == 201, res.text


async def test_upload_limits(mobile_client, storage, monkeypatch):
    farmer = await sign_in(mobile_client)
    pond = await make_pond(mobile_client, farmer)
    too_big = get_settings().media_max_bytes + 1
    assert (await _ask(mobile_client, farmer, pond, size_bytes=too_big)).status_code == 413
    svg = await _ask(mobile_client, farmer, pond, mime_type="image/svg+xml")
    assert svg.status_code == 422
    monkeypatch.setattr(get_settings(), "media_uploads_per_day", 1)
    assert (await _ask(mobile_client, farmer, pond)).status_code == 201
    assert (await _ask(mobile_client, farmer, pond)).status_code == 429


async def test_unreachable_storage_is_not_a_missing_photo(mobile_client, storage, monkeypatch):
    farmer = await sign_in(mobile_client)
    pond = await make_pond(mobile_client, farmer)
    target = (await _ask(mobile_client, farmer, pond)).json()

    def down(_):
        raise storage.StorageUnavailable

    monkeypatch.setattr(storage, "inspect_object", down)
    res = await mobile_client.post(
        f"/media/{target['media_id']}/commit", json={"pond_id": pond}, headers=auth(farmer)
    )
    assert res.status_code == 503


async def test_abandoned_uploads_are_removed(mobile_client, storage, db_session):
    from app.ingest.media import discard_abandoned_uploads

    farmer = await sign_in(mobile_client)
    pond = await make_pond(mobile_client, farmer)
    old, new = [(await _ask(mobile_client, farmer, pond)).json() for _ in range(2)]
    await _put(old["upload_url"], JPEG)
    await db_session.execute(
        update(Media)
        .where(Media.id == UUID(old["media_id"]))
        .values(updated_at=utcnow() - timedelta(days=3))
    )
    await db_session.commit()
    await discard_abandoned_uploads({})
    left = await db_session.scalars(select(Media.id).where(Media.pond_id == UUID(pond)))
    assert [str(i) for i in left] == [new["media_id"]]
    assert storage.inspect_object(f"ponds/{pond}/{old['media_id']}") is None


# --- reports ---------------------------------------------------------------
class _Queue:
    def __init__(self, error=None):
        self.jobs, self.error = [], error

    async def enqueue_job(self, name, job_id, **options):
        if self.error:
            raise self.error
        self.jobs.append(job_id)


async def _report(client, session, monkeypatch, queue):
    """A district report asked for by an officer. Returns (headers, user id, job)."""

    async def pool():
        return queue

    monkeypatch.setattr("app.reporting.router._get_arq_pool", pool)
    district, user_id = f"Reports-{uuid4()}", uuid4()
    session.add(Pond(owner_user_id=uuid4(), name="P", district=district, species="Tilapia"))
    await session.commit()
    token = create_access_token(sub=str(user_id), role="staff", district=district)
    headers = {"Authorization": f"Bearer {token}"}
    res = await client.get("/reports/export", headers=headers)
    assert res.status_code == 200, res.text
    return headers, user_id, UUID(res.json()["job_id"])


async def _job(session, job_id, **values):
    if values:
        await session.execute(update(ReportJob).where(ReportJob.id == job_id).values(**values))
        await session.commit()
    return await session.get(ReportJob, job_id, populate_existing=True)


async def test_a_report_survives_redis_and_a_dead_worker(mobile_client, db_session, monkeypatch):
    from app.reporting.jobs import requeue_stuck_reports

    down = _Queue(ConnectionError())
    *_, job_id = await _report(mobile_client, db_session, monkeypatch, down)
    queue = _Queue()
    await requeue_stuck_reports({"redis": queue})
    assert str(job_id) not in queue.jobs  # give the normal path its time

    long_ago = utcnow() - timedelta(hours=1)
    await _job(db_session, job_id, updated_at=long_ago)
    await requeue_stuck_reports({"redis": queue})
    assert queue.jobs.count(str(job_id)) == 1

    await _job(db_session, job_id, status="running", updated_at=long_ago)
    await requeue_stuck_reports({"redis": queue})
    assert (await _job(db_session, job_id)).status == "queued"

    await _job(db_session, job_id, status="running", updated_at=long_ago, attempts=3)
    await requeue_stuck_reports({"redis": queue})
    assert (await _job(db_session, job_id)).status == "failed"


async def test_a_reassigned_officer_gets_no_report(mobile_client, db_session, monkeypatch):
    from app.reporting.jobs import generate_report_job

    headers, user_id, job_id = await _report(mobile_client, db_session, monkeypatch, _Queue())
    assert (
        await mobile_client.get(f"/reports/export/{job_id}", headers=headers)
    ).status_code == 200
    await db_session.execute(
        update(User).where(User.id == user_id).values(district="Somewhere else")
    )
    await db_session.commit()
    assert (
        await mobile_client.get(f"/reports/export/{job_id}", headers=headers)
    ).status_code == 403
    with pytest.raises(HTTPException):  # recorded on the job, then logged by the worker
        await generate_report_job({}, str(job_id))
    job = await _job(db_session, job_id)
    assert (job.status, job.s3_key) == ("failed", None)


# --- operations ------------------------------------------------------------
async def test_readiness_follows_the_dependencies(mobile_client, monkeypatch):
    assert (await mobile_client.get("/ready")).json() == {"database": "ok", "redis": "ok"}

    async def down():
        raise ConnectionError("secret-host:5432")

    monkeypatch.setattr("app.main._database_answers", down)
    res = await mobile_client.get("/ready")
    assert res.status_code == 503
    assert res.json() == {"database": "unavailable", "redis": "ok"}
    assert (await mobile_client.get("/health")).status_code == 200


async def test_metrics_need_a_token_and_name_routes_not_ids(mobile_client, monkeypatch):
    farmer = await sign_in(mobile_client)
    pond = await make_pond(mobile_client, farmer)
    await mobile_client.get(f"/ponds/{pond}/summary", headers=auth(farmer))
    await mobile_client.get(f"/nowhere/{pond}")
    monkeypatch.setattr(get_settings(), "metrics_token", "t" * 32)
    root = "http://test/metrics"
    assert (await mobile_client.get(root)).status_code == 403
    body = (await mobile_client.get(root, headers={"Authorization": f"Bearer {'t' * 32}"})).text
    assert "/ponds/{pond_id}/summary" in body
    assert 'path="unmatched"' in body
    assert pond not in body


async def test_multimodal_risk_says_when_it_is_not_installed(mobile_client):
    farmer = await sign_in(mobile_client)
    pond = await make_pond(mobile_client, farmer)
    res = await mobile_client.post(f"/ponds/{pond}/multimodal_risk", headers=auth(farmer))
    assert res.status_code == 503
    assert "not available" in res.json()["detail"]
