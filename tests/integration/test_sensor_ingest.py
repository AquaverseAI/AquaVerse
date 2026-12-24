"""Integration tests — POST /v1/ingest/sensor/{pond_id} (IoT device webhook).

Exercises the exact payload shape a field sensor unit sends (raw `ph`,
`air_temperature`, `humidity`, `water_temperature`, `turbidity` keys — no
farmer/staff JWT, no pond_id in the body) with the device's own key, and confirms the resulting row is
immediately visible through both GET /v1/logs and
GET /v1/ponds/{pond_id}/timeseries.
"""

from __future__ import annotations

from typing import TYPE_CHECKING
from uuid import uuid4

import pytest
from sqlalchemy import select

from app.db.models.log import Log
from app.db.models.pond import Pond
from tests.accounts import create_access_token

if TYPE_CHECKING:
    from httpx import AsyncClient
    from sqlalchemy.ext.asyncio import AsyncSession

# The exact payload a real device sends — see the bug report this fixes.
DEVICE_PAYLOAD = {
    "ph": 14.00,
    "air_temperature": 0.00,
    "humidity": 0.00,
    "water_temperature": 0.00,
    "turbidity": 7.8,
}


async def _seed_pond(db_session: AsyncSession) -> Pond:
    pond = Pond(
        id=uuid4(),
        owner_user_id=uuid4(),
        name="Sensor Ingest Test Pond",
        district="Nagapattinam",
    )
    db_session.add(pond)
    await db_session.commit()
    return pond


def _admin() -> dict[str, str]:
    return {"Authorization": f"Bearer {create_access_token(sub=str(uuid4()), role='admin')}"}


async def _device(db_client: AsyncClient, pond: Pond) -> tuple[str, dict[str, str]]:
    res = await db_client.post(
        f"/v1/ponds/{pond.id}/sensor-devices", json={"name": "Unit 1"}, headers=_admin()
    )
    assert res.status_code == 201, res.text
    return res.json()["id"], {"X-Device-Key": res.json()["key"]}


@pytest.mark.integration
@pytest.mark.asyncio(loop_scope="session")
async def test_sensor_ingest_accepts_exact_device_payload_and_persists(
    db_session: AsyncSession, db_client: AsyncClient
) -> None:
    pond = await _seed_pond(db_session)
    _, key = await _device(db_client, pond)

    resp = await db_client.post(f"/v1/ingest/sensor/{pond.id}", json=DEVICE_PAYLOAD, headers=key)

    assert resp.status_code == 201, resp.text
    body = resp.json()
    assert body["pond_id"] == str(pond.id)
    assert body["ph"] == 14.0
    assert body["air_temperature_c"] == 0.0
    assert body["humidity_pct"] == 0.0
    assert body["water_temperature_c"] == 0.0
    assert body["turbidity_ntu"] == 7.8
    assert body["source"] == "sensor"

    # Real DB row, not just an echoed response.
    row = (await db_session.execute(select(Log).where(Log.id == body["id"]))).scalar_one()
    assert row.pond_id == pond.id
    assert row.ph == 14.0
    assert row.air_temperature_c == 0.0
    assert row.humidity_pct == 0.0
    assert row.temperature_c == 0.0
    assert row.turbidity_ntu == 7.8
    assert row.source == "sensor"


@pytest.mark.integration
@pytest.mark.asyncio(loop_scope="session")
async def test_sensor_needs_its_own_key_for_its_own_pond(
    db_session: AsyncSession, db_client: AsyncClient
) -> None:
    pond, other = await _seed_pond(db_session), await _seed_pond(db_session)
    device_id, key = await _device(db_client, pond)
    path = f"/v1/ingest/sensor/{pond.id}"

    for headers in ({}, {"X-Device-Key": "x"}, {"X-Device-Key": f"{device_id}.wrong"}):
        res = await db_client.post(path, json=DEVICE_PAYLOAD, headers=headers)
        assert res.status_code == 401, headers
    for elsewhere in (other.id, uuid4()):
        res = await db_client.post(
            f"/v1/ingest/sensor/{elsewhere}", json=DEVICE_PAYLOAD, headers=key
        )
        assert res.status_code == 403

    rotated = await db_client.post(f"/v1/sensor-devices/{device_id}/rotate", headers=_admin())
    new_key = {"X-Device-Key": rotated.json()["key"]}
    assert (await db_client.post(path, json=DEVICE_PAYLOAD, headers=key)).status_code == 401
    assert (await db_client.post(path, json=DEVICE_PAYLOAD, headers=new_key)).status_code == 201

    await db_client.delete(f"/v1/sensor-devices/{device_id}", headers=_admin())
    assert (await db_client.post(path, json=DEVICE_PAYLOAD, headers=new_key)).status_code == 401
    listed = await db_client.get(f"/v1/ponds/{pond.id}/sensor-devices", headers=_admin())
    assert listed.json()[0]["revoked_at"] is not None
    assert "key" not in listed.json()[0]


@pytest.mark.integration
@pytest.mark.asyncio(loop_scope="session")
async def test_only_admins_manage_sensors(db_session: AsyncSession, db_client: AsyncClient) -> None:
    pond = await _seed_pond(db_session)
    token = create_access_token(sub=str(uuid4()), role="staff", district=pond.district)
    res = await db_client.post(
        f"/v1/ponds/{pond.id}/sensor-devices",
        json={"name": "x"},
        headers={"Authorization": f"Bearer {token}"},
    )
    assert res.status_code == 403


@pytest.mark.integration
@pytest.mark.asyncio(loop_scope="session")
async def test_a_repeated_sensor_event_is_stored_once(
    db_session: AsyncSession, db_client: AsyncClient
) -> None:
    pond = await _seed_pond(db_session)
    _, key = await _device(db_client, pond)
    body = {**DEVICE_PAYLOAD, "event_id": "boot-7:42"}
    first = await db_client.post(f"/v1/ingest/sensor/{pond.id}", json=body, headers=key)
    again = await db_client.post(f"/v1/ingest/sensor/{pond.id}", json=body, headers=key)
    assert (first.status_code, again.status_code) == (201, 200)
    assert first.json()["id"] == again.json()["id"]


@pytest.mark.integration
@pytest.mark.asyncio(loop_scope="session")
async def test_sensor_ingest_rejects_out_of_range_ph(
    db_session: AsyncSession, db_client: AsyncClient
) -> None:
    pond = await _seed_pond(db_session)
    _, key = await _device(db_client, pond)
    bad_payload = {**DEVICE_PAYLOAD, "ph": 15.0}
    resp = await db_client.post(f"/v1/ingest/sensor/{pond.id}", json=bad_payload, headers=key)
    assert resp.status_code == 422


@pytest.mark.integration
@pytest.mark.asyncio(loop_scope="session")
async def test_sensor_ingest_reading_visible_via_logs_and_timeseries(
    db_session: AsyncSession, db_client: AsyncClient
) -> None:
    pond = await _seed_pond(db_session)
    _, key = await _device(db_client, pond)

    ingest_resp = await db_client.post(
        f"/v1/ingest/sensor/{pond.id}", json=DEVICE_PAYLOAD, headers=key
    )
    assert ingest_resp.status_code == 201
    reading_id = ingest_resp.json()["id"]

    token = create_access_token(sub=str(uuid4()), role="admin")
    headers = {"Authorization": f"Bearer {token}"}

    logs_resp = await db_client.get(f"/v1/logs?pond_id={pond.id}", headers=headers)
    assert logs_resp.status_code == 200
    log_ids = [item["id"] for item in logs_resp.json()["items"]]
    assert reading_id in log_ids

    ts_resp = await db_client.get(f"/v1/ponds/{pond.id}/timeseries?parameter=ph", headers=headers)
    assert ts_resp.status_code == 200
    points = ts_resp.json()["points"]
    assert any(
        p["air_temperature_c"] == 0.0 and p["humidity_pct"] == 0.0 and p["turbidity_ntu"] == 7.8
        for p in points
    )


@pytest.mark.integration
@pytest.mark.asyncio(loop_scope="session")
async def test_sensors_alone_give_a_status_a_risk_and_a_low_oxygen_alert(
    db_session: AsyncSession, db_client: AsyncClient
) -> None:
    """Farmers enter no values, so this is the only way to a low-oxygen alert."""
    pond = await _seed_pond(db_session)
    _, key = await _device(db_client, pond)
    full = {
        "ph": 7.8,
        "air_temperature": 29,
        "humidity": 80,
        "water_temperature": 28.5,
        "turbidity": 12,
        "dissolved_oxygen": 6.1,
        "salinity": 15,
        "ammonia": 0.02,
    }

    async def push(**changes: float) -> dict:
        url = f"/v1/ingest/sensor/{pond.id}"
        res = await db_client.post(url, json={**full, **changes}, headers=key)
        assert res.status_code == 201, res.text
        return res.json()

    async def summary() -> dict:
        res = await db_client.get(f"/v1/ponds/{pond.id}/summary", headers=_admin())
        assert res.status_code == 200, res.text
        return res.json()

    stored = await push()
    assert (stored["dissolved_oxygen_mgl"], stored["salinity_ppt"]) == (6.1, 15)
    assert stored["ammonia_nh3_mgl"] == 0.02
    healthy = await summary()
    assert healthy["latest"]["dissolved_oxygen_mgl"]["source"] == "sensor"
    assert healthy["risk"]["score"] is not None, healthy["risk"]
    assert healthy["open_alerts"] == 0

    await push(dissolved_oxygen=1.2)
    low = await summary()
    assert (low["status"], low["open_alerts"]) == ("critical", 1)
