"""What the mobile app relies on: sessions, ownership, replays and sync."""

from __future__ import annotations

import asyncio
from datetime import timedelta
from typing import TYPE_CHECKING
from uuid import UUID, uuid4

import pytest
from sqlalchemy import update

from app.config import get_settings
from app.core.security import create_access_token as _sign
from app.core.timezones import utcnow
from app.db.models.log import Log
from app.db.models.user import User
from tests.integration.mobile_helpers import (
    add_log,
    auth,
    make_officer,
    make_pond,
    new_phone,
    request_code,
    sign_in,
)

if TYPE_CHECKING:
    from httpx import AsyncClient
    from sqlalchemy.ext.asyncio import AsyncSession

pytestmark = [pytest.mark.integration, pytest.mark.asyncio(loop_scope="session")]


# --- sessions --------------------------------------------------------------
async def test_first_sign_in_creates_a_farmer_with_an_incomplete_profile(mobile_client):
    session = await sign_in(mobile_client, district=None)
    assert (session["role"], session["is_new_user"], session["profile_complete"]) == (
        "farmer",
        True,
        False,
    )


async def test_client_cannot_ask_for_a_role(mobile_client):
    phone = new_phone()
    code = await request_code(mobile_client, phone)
    res = await mobile_client.post(
        "/auth/otp/verify",
        json={
            "request_id": code["request_id"],
            "phone": phone,
            "otp": code["dev_otp"],
            "role": "staff",
        },
    )
    assert res.json()["role"] == "farmer"
    me = await mobile_client.patch("/auth/me", json={"role": "admin"}, headers=auth(res.json()))
    assert me.status_code == 422


async def test_only_admins_create_officers(mobile_client):
    farmer, officer = await sign_in(mobile_client), await make_officer(mobile_client)
    body = {"phone": new_phone(), "name": "X", "district": "Nagapattinam"}
    for session in (farmer, officer):
        res = await mobile_client.post("/auth/officers", json=body, headers=auth(session))
        assert res.status_code == 403


async def test_wrong_code_is_rejected(mobile_client):
    phone = new_phone()
    code = await request_code(mobile_client, phone)
    wrong = "000000" if code["dev_otp"] != "000000" else "111111"
    res = await mobile_client.post(
        "/auth/otp/verify", json={"request_id": code["request_id"], "phone": phone, "otp": wrong}
    )
    assert res.status_code in (400, 401)
    assert "access_token" not in res.json()


async def _refresh(client: AsyncClient, token: str):
    return await client.post("/auth/token/refresh", json={"refresh_token": token})


async def test_refresh_rotates_and_a_lost_response_can_be_retried(mobile_client):
    first = (await sign_in(mobile_client))["refresh_token"]
    second = (await _refresh(mobile_client, first)).json()["refresh_token"]
    assert second != first
    # The app never received `second` and retries inside the grace period.
    assert (await _refresh(mobile_client, first)).json()["refresh_token"] == second


async def test_reusing_an_old_refresh_token_ends_the_session(mobile_client):
    first = (await sign_in(mobile_client))["refresh_token"]
    second = (await _refresh(mobile_client, first)).json()["refresh_token"]
    third = (await _refresh(mobile_client, second)).json()["refresh_token"]
    assert (await _refresh(mobile_client, first)).status_code == 401
    assert (await _refresh(mobile_client, third)).status_code == 401


async def test_refresh_outside_the_grace_period_is_reuse(mobile_client, monkeypatch):
    first = (await sign_in(mobile_client))["refresh_token"]
    await _refresh(mobile_client, first)
    monkeypatch.setattr(get_settings(), "refresh_grace_seconds", -1)
    assert (await _refresh(mobile_client, first)).status_code == 401


async def test_logout_revokes_the_refresh_token(mobile_client):
    token = (await sign_in(mobile_client))["refresh_token"]
    res = await mobile_client.post("/auth/logout", json={"refresh_token": token})
    assert res.status_code == 204
    assert (await _refresh(mobile_client, token)).status_code == 401


async def test_logout_ends_the_access_token_too(mobile_client):
    session = await sign_in(mobile_client)
    assert (await mobile_client.get("/ponds", headers=auth(session))).status_code == 200
    await mobile_client.post("/auth/logout", json={"refresh_token": session["refresh_token"]})
    assert (await mobile_client.get("/ponds", headers=auth(session))).status_code == 401


async def test_signing_out_one_device_leaves_the_other(mobile_client):
    phone = new_phone()
    first = await sign_in(mobile_client, phone)
    second = await sign_in(mobile_client, phone)
    await mobile_client.post("/auth/logout", json={"refresh_token": first["refresh_token"]})
    assert (await mobile_client.get("/ponds", headers=auth(second))).status_code == 200


async def test_reassigned_officer_loses_the_old_district_at_once(mobile_client, db_session):
    farmer, officer = await sign_in(mobile_client), await make_officer(mobile_client)
    pond = await make_pond(mobile_client, farmer)
    path = f"/ponds/{pond}/summary"
    assert (await mobile_client.get(path, headers=auth(officer))).status_code == 200
    me = (await mobile_client.get("/auth/me", headers=auth(officer))).json()
    account = User.id == UUID(me["sub"])
    # Same token throughout: only the account changes.
    await db_session.execute(update(User).where(account).values(district="Thanjavur"))
    await db_session.commit()
    assert (await mobile_client.get(path, headers=auth(officer))).status_code == 403
    await db_session.execute(update(User).where(account).values(role="farmer"))
    await db_session.commit()
    assert (await mobile_client.get("/risk/worklist", headers=auth(officer))).status_code == 403


async def test_disabled_account_is_locked_out_mid_session(mobile_client, db_session):
    session = await sign_in(mobile_client)
    me = (await mobile_client.get("/auth/me", headers=auth(session))).json()
    await db_session.execute(update(User).where(User.id == UUID(me["sub"])).values(is_active=False))
    await db_session.commit()
    assert (await mobile_client.get("/ponds", headers=auth(session))).status_code == 401


async def test_a_signed_token_without_a_session_is_worth_nothing(mobile_client):
    token = _sign(sub=str(uuid4()), session_id=str(uuid4()), role="admin")
    res = await mobile_client.get("/ponds", headers={"Authorization": f"Bearer {token}"})
    assert res.status_code == 401


@pytest.mark.parametrize("token", ["", "x", "a.b.c", f"{uuid4()}.0.deadbeef"])
async def test_forged_refresh_tokens_are_rejected(mobile_client, token):
    assert (await _refresh(mobile_client, token)).status_code in (401, 422)


# --- ownership -------------------------------------------------------------
async def test_farmer_cannot_touch_another_farm(mobile_client):
    owner, stranger = await sign_in(mobile_client), await sign_in(mobile_client)
    pond = await make_pond(mobile_client, owner)
    now = utcnow().isoformat()
    calls = [
        ("GET", f"/ponds/{pond}", None),
        ("GET", f"/ponds/{pond}/summary", None),
        ("GET", f"/ponds/{pond}/risk", None),
        ("GET", f"/ponds/{pond}/timeseries", None),
        ("GET", f"/ponds/{pond}/feeding", None),
        ("GET", f"/ponds/{pond}/mortality", None),
        ("GET", f"/ponds/{pond}/crops", None),
        ("GET", f"/twin/{pond}/state", None),
        ("PATCH", f"/ponds/{pond}", {"name": "Mine now"}),
        ("POST", f"/ponds/{pond}/crops", {"species": "x", "stocking_date": "2026-12-01"}),
        ("POST", "/logs", {"pond_id": pond, "recorded_at": now, "ph": 8}),
        ("POST", "/feeding", {"pond_id": pond, "recorded_at": now, "quantity_kg": 1}),
        ("POST", "/mortality", {"pond_id": pond, "recorded_at": now, "count": 1}),
    ]
    for method, path, body in calls:
        res = await mobile_client.request(method, path, json=body, headers=auth(stranger))
        assert res.status_code == 403, (method, path, res.status_code, res.text)
    export = await mobile_client.get(
        "/reports/export", params={"pond_id": pond, "format": "pdf"}, headers=auth(stranger)
    )
    assert export.status_code == 403
    mine = (await mobile_client.get("/ponds/summary", headers=auth(stranger))).json()
    assert mine == []


async def test_a_farmer_has_one_pond(mobile_client):
    farmer = await sign_in(mobile_client)
    ids = [str(uuid4()) for _ in range(4)]
    results = await asyncio.gather(
        *(
            mobile_client.post("/ponds", json={"id": i, "name": "Pond"}, headers=auth(farmer))
            for i in ids
        )
    )
    assert sorted(r.status_code for r in results) == [201, 409, 409, 409]
    kept = next(r.json()["id"] for r in results if r.status_code == 201)
    replay = await mobile_client.post(
        "/ponds", json={"id": kept, "name": "Pond"}, headers=auth(farmer)
    )
    assert replay.status_code == 200
    mine = (await mobile_client.get("/ponds/summary", headers=auth(farmer))).json()
    assert [p["pond"]["id"] for p in mine] == [kept]


async def test_officer_sees_only_their_district(mobile_client):
    here = await make_pond(mobile_client, await sign_in(mobile_client))
    there = await make_pond(mobile_client, await sign_in(mobile_client, district="Thanjavur"))
    officer = await make_officer(mobile_client)
    ok = await mobile_client.get(f"/ponds/{here}/summary", headers=auth(officer))
    assert ok.status_code == 200
    denied = await mobile_client.get(f"/ponds/{there}/summary", headers=auth(officer))
    assert denied.status_code == 403
    visit = {"pond_id": there, "scheduled_for": utcnow().isoformat()}
    assert (
        await mobile_client.post("/visits", json=visit, headers=auth(officer))
    ).status_code == 403
    listed = (await mobile_client.get("/sync", headers=auth(officer))).json()["ponds"]
    assert there not in [p["pond"]["id"] for p in listed]


async def test_farmer_cannot_use_officer_tools(mobile_client):
    farmer = await sign_in(mobile_client)
    pond = await make_pond(mobile_client, farmer)
    for path in ("/officer/overview", "/officer/farms", "/risk/worklist"):
        assert (await mobile_client.get(path, headers=auth(farmer))).status_code == 403
    visit = {"pond_id": pond, "scheduled_for": utcnow().isoformat()}
    assert (
        await mobile_client.post("/visits", json=visit, headers=auth(farmer))
    ).status_code == 403


# --- replays ---------------------------------------------------------------
@pytest.mark.parametrize(
    ("path", "key", "extra"),
    [
        ("/logs", "client_log_id", {"ph": 8}),
        ("/feeding", "client_id", {"quantity_kg": 3}),
        ("/mortality", "client_id", {"count": 2}),
    ],
)
async def test_replayed_record_is_stored_once(mobile_client, path, key, extra):
    farmer = await sign_in(mobile_client)
    pond = await make_pond(mobile_client, farmer)
    body = {"pond_id": pond, "recorded_at": utcnow().isoformat(), key: str(uuid4()), **extra}
    results = await asyncio.gather(
        *(mobile_client.post(path, json=body, headers=auth(farmer)) for _ in range(4))
    )
    assert sorted(r.status_code for r in results) == [200, 200, 200, 201]
    assert len({r.json()["id"] for r in results}) == 1


async def test_client_id_cannot_be_reused_for_another_kind_of_record(mobile_client):
    farmer = await sign_in(mobile_client)
    pond = await make_pond(mobile_client, farmer)
    shared = {"pond_id": pond, "recorded_at": utcnow().isoformat(), "client_id": str(uuid4())}
    first = await mobile_client.post(
        "/feeding", json={**shared, "quantity_kg": 1}, headers=auth(farmer)
    )
    second = await mobile_client.post(
        "/mortality", json={**shared, "count": 1}, headers=auth(farmer)
    )
    assert (first.status_code, second.status_code) == (201, 409)


async def test_unknown_reading_field_is_an_error(mobile_client):
    farmer = await sign_in(mobile_client)
    pond = await make_pond(mobile_client, farmer)
    body = {"pond_id": pond, "recorded_at": utcnow().isoformat(), "dissolved_oxygen": 5}
    assert (await mobile_client.post("/logs", json=body, headers=auth(farmer))).status_code == 422


# --- field work ------------------------------------------------------------
async def test_visit_lifecycle_and_conflict(mobile_client):
    farmer, officer = await sign_in(mobile_client), await make_officer(mobile_client)
    pond = await make_pond(mobile_client, farmer)
    visit = (
        await mobile_client.post(
            "/visits",
            json={"pond_id": pond, "scheduled_for": utcnow().isoformat(), "purpose": "Check"},
            headers=auth(officer),
        )
    ).json()
    url = f"/visits/{visit['id']}"

    empty = await mobile_client.patch(url, json={"status": "completed"}, headers=auth(officer))
    assert empty.status_code == 422

    edit = {
        "status": "completed",
        "observations": "Water is green",
        "base_updated_at": visit["updated_at"],
    }
    done = await mobile_client.patch(url, json=edit, headers=auth(officer))
    assert done.status_code == 200
    assert done.json()["completed_at"]
    replay = await mobile_client.patch(url, json=edit, headers=auth(officer))
    assert replay.status_code == 200
    stale = {"observations": "Other notes", "base_updated_at": visit["updated_at"]}
    assert (await mobile_client.patch(url, json=stale, headers=auth(officer))).status_code == 409


async def test_notifications_use_the_language_of_the_account(mobile_client):
    farmer, officer = await sign_in(mobile_client), await make_officer(mobile_client)
    pond = await make_pond(mobile_client, farmer)
    for language in ("ta", "en"):
        await mobile_client.patch(
            "/auth/me", json={"preferred_language": language}, headers=auth(farmer)
        )
        await mobile_client.post(
            "/interventions",
            json={"pond_id": pond, "kind": "aeration", "instructions": "Run aerators"},
            headers=auth(officer),
        )
    inbox = (await mobile_client.get("/notifications", headers=auth(farmer))).json()
    titles = {n["title"].split(": ", 1)[1] for n in inbox}
    assert titles == {"உங்கள் அதிகாரி தந்த பணி", "task from your officer"}


async def test_farmer_is_notified_of_an_intervention_and_resolves_it(mobile_client):
    farmer, officer = await sign_in(mobile_client), await make_officer(mobile_client)
    pond = await make_pond(mobile_client, farmer)
    job = await mobile_client.post(
        "/interventions",
        json={"pond_id": pond, "kind": "aeration", "instructions": "Run aerators tonight"},
        headers=auth(officer),
    )
    assert job.status_code == 201
    inbox = (await mobile_client.get("/notifications", headers=auth(farmer))).json()
    assert [n["kind"] for n in inbox] == ["intervention"]

    url = f"/interventions/{job.json()['id']}/resolve"
    assert (
        await mobile_client.post(url, json={"status": "done"}, headers=auth(farmer))
    ).status_code == 200
    assert (
        await mobile_client.post(url, json={"status": "declined"}, headers=auth(farmer))
    ).status_code == 409


# --- sync ------------------------------------------------------------------
async def test_sync_delivers_everything_once_paged(
    mobile_client: AsyncClient, db_session: AsyncSession
):
    farmer = await sign_in(mobile_client)
    pond = await make_pond(mobile_client, farmer)
    now = utcnow()
    # One flush, one shared updated_at: more rows than a page holds.
    rows = [
        Log(
            pond_id=UUID(pond),
            recorded_by=uuid4(),
            recorded_at=now - timedelta(minutes=i),
            ph=8,
            source="import",
        )
        for i in range(1203)
    ]
    db_session.add_all(rows)
    await db_session.commit()
    await add_log(mobile_client, farmer, pond, dissolved_oxygen_mgl=2.0)

    seen: set[str] = set()
    params: dict[str, str] = {}
    for _ in range(6):
        page = (await mobile_client.get("/sync", params=params, headers=auth(farmer))).json()
        seen |= {row["id"] for row in page["logs"]}
        params = {"since": page["next_since"]}
        if not page["has_more"]:
            break
    else:
        pytest.fail("sync never finished")
    assert len(seen) == 1204
    assert page["ponds"][0]["status"] in ("watch", "critical")

    after = (await mobile_client.get("/sync", params=params, headers=auth(farmer))).json()
    assert len(after["logs"]) <= 1204
    assert not after["has_more"]


async def test_summary_says_unknown_when_nothing_was_measured(mobile_client):
    farmer = await sign_in(mobile_client)
    pond = await make_pond(mobile_client, farmer)
    body = (await mobile_client.get(f"/ponds/{pond}/summary", headers=auth(farmer))).json()
    assert body["status"] == "unknown"
    assert body["risk"]["score"] is None
    assert body["feed_kg_7d"] is None
    assert body["deaths_7d"] is None
