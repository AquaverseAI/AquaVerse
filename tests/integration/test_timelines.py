"""Readings, alerts and crops over time: late, future, partial and worsening."""

from __future__ import annotations

from datetime import timedelta
from uuid import UUID, uuid4

import pytest
from sqlalchemy import select, update

from app.core.timezones import KOLKATA_TZ, utcnow
from app.db.models.alert import Alert
from app.db.models.crop import Crop
from app.db.models.log import Log
from app.db.models.notification import Notification
from app.db.models.operations import FeedingRecord
from app.db.models.pond import Pond
from tests.integration.mobile_helpers import add_log, auth, make_officer, make_pond, sign_in

pytestmark = [pytest.mark.integration, pytest.mark.asyncio(loop_scope="session")]


async def _pond(client, district=None):
    # A district of its own: officers made by other tests would be notified too.
    farmer = await sign_in(client, district=district or f"District {uuid4()}")
    return farmer, await make_pond(client, farmer)


async def _alerts(session, pond, *, suppressed=False):
    rows = await session.execute(
        select(Alert)
        .where(Alert.pond_id == UUID(pond), Alert.suppressed.is_(suppressed))
        .execution_options(populate_existing=True)
    )
    return list(rows.scalars())


async def _summary(client, farmer, pond):
    return (await client.get(f"/ponds/{pond}/summary", headers=auth(farmer))).json()


async def test_seeing_an_alert_does_not_make_the_pond_good(mobile_client, db_session):
    farmer, pond = await _pond(mobile_client)
    await add_log(mobile_client, farmer, pond, dissolved_oxygen_mgl=3.2)
    [alert] = await _alerts(db_session, pond)
    seen = await mobile_client.post(f"/alerts/{alert.id}/ack", json={}, headers=auth(farmer))
    assert seen.status_code == 200, seen.text
    summary = await _summary(mobile_client, farmer, pond)
    assert summary["open_alerts"] == 0
    assert summary["status"] == "watch"

    await add_log(mobile_client, farmer, pond, dissolved_oxygen_mgl=6.5)
    assert (await _summary(mobile_client, farmer, pond))["status"] == "good"


# --- what counts as a reading ----------------------------------------------
@pytest.mark.parametrize("extra", [{}, {"notes": "   "}])
async def test_an_empty_reading_is_refused(mobile_client, extra):
    farmer, pond = await _pond(mobile_client)
    body = {"pond_id": pond, "recorded_at": utcnow().isoformat(), **extra}
    assert (await mobile_client.post("/logs", json=body, headers=auth(farmer))).status_code == 422


async def test_a_reading_from_the_future_is_refused(mobile_client):
    farmer, pond = await _pond(mobile_client)
    body = {
        "pond_id": pond,
        "recorded_at": (utcnow() + timedelta(hours=1)).isoformat(),
        "dissolved_oxygen_mgl": 6,
    }
    assert (await mobile_client.post("/logs", json=body, headers=auth(farmer))).status_code == 422


async def test_a_slightly_fast_clock_is_forgiven_but_not_stored(mobile_client, db_session):
    farmer, pond = await _pond(mobile_client)
    await add_log(mobile_client, farmer, pond, utcnow() + timedelta(minutes=5), ph=8)
    stored = await db_session.scalar(select(Log.recorded_at).where(Log.pond_id == UUID(pond)))
    assert stored <= utcnow()


async def test_other_readings_do_not_make_old_oxygen_fresh(mobile_client):
    farmer, pond = await _pond(mobile_client)
    long_ago = utcnow() - timedelta(hours=10)
    await add_log(mobile_client, farmer, pond, long_ago, dissolved_oxygen_mgl=6.5)
    await add_log(mobile_client, farmer, pond, ph=8, temperature_c=28)
    await add_log(mobile_client, farmer, pond, notes="Water looks green")
    body = await _summary(mobile_client, farmer, pond)
    assert body["is_stale"] is True
    assert body["status"] != "good"
    assert body["risk"]["score"] is None

    await add_log(mobile_client, farmer, pond, dissolved_oxygen_mgl=6.5)
    assert (await _summary(mobile_client, farmer, pond))["is_stale"] is False


# --- alerts ----------------------------------------------------------------
async def test_an_open_alert_that_gets_worse_is_raised_again(mobile_client, db_session):
    farmer, pond = await _pond(mobile_client)
    start = utcnow() - timedelta(minutes=30)
    for minutes, oxygen in enumerate((3.5, 3.4, 1.2, 1.1)):  # high, high, critical, critical
        await add_log(
            mobile_client,
            farmer,
            pond,
            start + timedelta(minutes=minutes),
            dissolved_oxygen_mgl=oxygen,
        )
    alert = (await _alerts(db_session, pond))[0]
    assert len(await _alerts(db_session, pond)) == 1
    assert (alert.severity, alert.measured_value) == ("critical", 1.2)
    severities = await db_session.scalars(
        select(Notification.severity)
        .where(Notification.entity_id == alert.id)
        .order_by(Notification.created_at)
    )
    assert list(severities) == ["high", "critical"]


async def test_a_late_reading_is_kept_but_alarms_nobody(mobile_client, db_session):
    farmer, pond = await _pond(mobile_client)
    now = utcnow()
    await add_log(mobile_client, farmer, pond, dissolved_oxygen_mgl=6.5)
    await add_log(mobile_client, farmer, pond, now - timedelta(hours=1), dissolved_oxygen_mgl=1.0)
    assert await _alerts(db_session, pond) == []
    late = await _alerts(db_session, pond, suppressed=True)
    assert "newer reading" in late[0].suppression_reason
    assert not await db_session.scalar(
        select(Notification.id).where(Notification.pond_id == UUID(pond))
    )

    # The suppressed one does not swallow the real one.
    await add_log(mobile_client, farmer, pond, dissolved_oxygen_mgl=1.0)
    assert len(await _alerts(db_session, pond)) == 1


async def test_an_old_reading_delivered_first_does_not_alarm(mobile_client, db_session):
    farmer, pond = await _pond(mobile_client)
    await add_log(
        mobile_client, farmer, pond, utcnow() - timedelta(hours=9), dissolved_oxygen_mgl=1.0
    )
    assert await _alerts(db_session, pond) == []
    assert len(await _alerts(db_session, pond, suppressed=True)) == 1


# --- crops -----------------------------------------------------------------
async def test_late_records_belong_to_the_crop_of_their_day(mobile_client, db_session):
    farmer, pond = await _pond(mobile_client)
    now = utcnow()
    today = now.astimezone(KOLKATA_TZ).date()
    first, second = (
        Crop(
            pond_id=UUID(pond),
            species="Litopenaeus vannamei",
            stocking_date=today - timedelta(days=start),
            status=state,
            actual_harvest_date=end,
        )
        for start, state, end in (
            (100, "harvested", today - timedelta(days=20)),
            (10, "active", None),
        )
    )
    db_session.add_all([first, second])
    await db_session.commit()

    cases = {110: None, 50: first.id, 20: first.id, 15: None, 10: second.id, 0: second.id}
    for days in cases:
        at = now - timedelta(days=days)
        key = str(uuid4())
        for _ in range(2):  # the retry answers with the same record
            res = await mobile_client.post(
                "/feeding",
                json={
                    "pond_id": pond,
                    "recorded_at": at.isoformat(),
                    "quantity_kg": 1,
                    "client_id": key,
                },
                headers=auth(farmer),
            )
            assert res.status_code in (200, 201), res.text
        await add_log(mobile_client, farmer, pond, at, ph=8)
    for model in (Log, FeedingRecord):
        stored = await db_session.scalars(
            select(model.crop_id).where(model.pond_id == UUID(pond)).order_by(model.recorded_at)
        )
        assert list(stored) == list(cases.values())


# --- sync ------------------------------------------------------------------
async def test_one_pond_can_be_fetched_from_the_beginning(mobile_client, db_session):
    farmer, pond = await _pond(mobile_client)
    # Farmers may still have several from before they were limited to one.
    first = await db_session.get(Pond, UUID(pond))
    second = Pond(
        id=uuid4(), name="Old", owner_user_id=first.owner_user_id, district=first.district
    )
    db_session.add(second)
    await db_session.commit()
    await add_log(mobile_client, farmer, pond, ph=8)
    await add_log(mobile_client, farmer, str(second.id), ph=8)
    page = (await mobile_client.get("/sync", params={"pond_id": pond}, headers=auth(farmer))).json()
    assert {row["pond_id"] for row in page["logs"]} == {pond}
    assert page["ponds"] is None
    assert page["notifications"] == []

    stranger = await sign_in(mobile_client)
    res = await mobile_client.get("/sync", params={"pond_id": pond}, headers=auth(stranger))
    assert res.status_code in (403, 404)


async def test_query_count_does_not_grow_with_ponds(mobile_client, db_engine):
    from sqlalchemy import event

    from app.db import session as db

    district = f"District {uuid4()}"
    officer = await make_officer(mobile_client, district)
    statements = []
    engine = db._engine.sync_engine
    listener = lambda *args: statements.append(args[2])  # noqa: E731
    event.listen(engine, "before_cursor_execute", listener)
    try:
        counts, seen = [], 0
        for more in (1, 5):
            for _ in range(more):
                farmer, pond = await _pond(mobile_client, district)
                await add_log(mobile_client, farmer, pond, dissolved_oxygen_mgl=6)
            seen += more
            statements.clear()
            page = (await mobile_client.get("/sync", headers=auth(officer))).json()
            assert len(page["ponds"]) == seen
            counts.append(len(statements))
    finally:
        event.remove(engine, "before_cursor_execute", listener)
    assert counts[0] == counts[1]


# --- push delivery ----------------------------------------------------------
@pytest.fixture
def pushes(monkeypatch):
    """Records what would go to FCM; set `result` to choose its answer."""
    from app.alerts import fcm

    class Pushes(list):
        result = fcm.PushResult.SENT

    sent = Pushes()

    async def send(client, account, token, **message):
        sent.append((token, message))
        return sent.result

    monkeypatch.setattr(fcm, "service_account", lambda: {"client_email": "x"})
    monkeypatch.setattr(fcm, "send", send)
    return sent


async def _with_device(client):
    farmer, pond = await _pond(client)
    token = f"token-{uuid4()}"
    res = await client.post(
        "/devices", json={"token": token, "platform": "android"}, headers=auth(farmer)
    )
    assert res.status_code < 300, res.text
    return farmer, pond, token


async def _note(session, pond):
    return await session.scalar(
        select(Notification)
        .where(Notification.pond_id == UUID(pond))
        .execution_options(populate_existing=True)
    )


async def test_a_push_lost_with_its_process_is_sent_by_the_worker(
    mobile_client, db_session, pushes, monkeypatch
):
    from app.alerts import notify

    # The API process dies between the commit and the background task.
    monkeypatch.setattr(notify, "push_later", lambda *_: None)
    monkeypatch.setattr("app.ingest.router.notify.push_later", lambda *_: None)
    farmer, pond, token = await _with_device(mobile_client)
    await add_log(mobile_client, farmer, pond, dissolved_oxygen_mgl=1.0)
    assert pushes == []
    assert (await _note(db_session, pond)).pushed_at is None

    await notify.deliver_due({})
    await notify.deliver_due({})
    mine = [m for t, m in pushes if t == token]
    assert len(mine) == 1
    assert (await _note(db_session, pond)).pushed_at is not None


async def test_a_failed_push_is_retried_later(mobile_client, db_session, pushes):
    from app.alerts import fcm, notify

    pushes.result = fcm.PushResult.FAILED
    farmer, pond, token = await _with_device(mobile_client)
    await add_log(mobile_client, farmer, pond, dissolved_oxygen_mgl=1.0)
    note = await _note(db_session, pond)
    assert note.pushed_at is None
    assert note.push_attempts == 1
    assert note.push_after > utcnow()

    pushes.clear()
    await notify.deliver_due({})
    assert not [t for t, _ in pushes if t == token]  # not before its time

    pushes.result = fcm.PushResult.SENT
    await db_session.execute(
        update(Notification)
        .where(Notification.id == note.id)
        .values(push_after=utcnow() - timedelta(seconds=1))
    )
    await db_session.commit()
    await notify.deliver_due({})
    assert [t for t, _ in pushes if t == token] == [token]


async def test_urgent_pushes_go_first(mobile_client, db_session, pushes, monkeypatch):
    from app.alerts import notify

    farmer, _, token = await _with_device(mobile_client)
    user_id = UUID((await mobile_client.get("/auth/me", headers=auth(farmer))).json()["sub"])
    severities = ["low"] * 7 + ["high", "critical"]
    db_session.add_all(
        Notification(user_id=user_id, kind="alert", severity=s, title=s, body=s, entity_id=uuid4())
        for s in severities
    )
    await db_session.commit()
    monkeypatch.setattr(notify, "_BATCH", 2)
    await notify.deliver()
    assert sorted(m["title"] for t, m in pushes if t == token) == ["critical", "high"]
