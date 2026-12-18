"""Build B1: farmers see only their own ponds, staff only their own district.

The evaluator (evals/access.py) checks the same rules over HTTP with real sign-ins.
These tests keep the rules in the ordinary test suite.
"""

from __future__ import annotations

import os
from datetime import UTC, datetime, timedelta
from typing import TYPE_CHECKING
from uuid import uuid4

import pytest

if TYPE_CHECKING:
    from httpx import AsyncClient
    from sqlalchemy.ext.asyncio import AsyncSession

os.environ.setdefault("DATABASE_URL", "postgresql+asyncpg://x:x@localhost/x")
os.environ.setdefault("APP_SECRET_KEY", "test_secret_key_minimum_32_chars_here")
os.environ.setdefault("INTERNAL_API_TOKEN", "test_internal_token_minimum_32_chars")

from app.core.security import create_access_token
from app.db.models.log import Log
from app.db.models.pond import Pond


async def _pond_with_logs(db_session: AsyncSession, district: str, count: int = 3) -> Pond:
    pond = Pond(id=uuid4(), owner_user_id=uuid4(), name=f"B1 {district}", district=district)
    db_session.add(pond)
    await db_session.flush()
    now = datetime.now(UTC)
    for hour in range(count):
        db_session.add(
            Log(
                pond_id=pond.id,
                recorded_by=pond.owner_user_id,
                recorded_at=now - timedelta(hours=hour + 1),
                source="manual",
                dissolved_oxygen_mgl=6.0,
            )
        )
    await db_session.commit()
    return pond


def _headers(role: str, district: str, pond_ids: list[str] | None = None) -> dict[str, str]:
    token = create_access_token(
        sub=str(uuid4()), role=role, pond_ids=pond_ids or [], district=district
    )
    return {"Authorization": f"Bearer {token}"}


async def _all_logs(db_client: AsyncClient, headers: dict[str, str]) -> list[dict[str, object]]:
    rows: list[dict[str, object]] = []
    cursor = ""
    while True:
        page = await db_client.get(f"/v1/logs?limit=200{cursor}", headers=headers)
        assert page.status_code == 200, page.text
        rows += page.json()["items"]
        if not page.json()["next_cursor"]:
            return rows
        cursor = f"&cursor={page.json()['next_cursor']}"


@pytest.mark.integration
@pytest.mark.asyncio(loop_scope="session")
async def test_farmer_unfiltered_logs_are_only_their_own(
    db_session: AsyncSession, db_client: AsyncClient
) -> None:
    mine = await _pond_with_logs(db_session, "Nagapattinam")
    await _pond_with_logs(db_session, "Nagapattinam")
    rows = await _all_logs(db_client, _headers("farmer", "Nagapattinam", [str(mine.id)]))
    assert {row["pond_id"] for row in rows} == {str(mine.id)}


@pytest.mark.integration
@pytest.mark.asyncio(loop_scope="session")
async def test_staff_unfiltered_logs_stay_in_their_district(
    db_session: AsyncSession, db_client: AsyncClient
) -> None:
    home = await _pond_with_logs(db_session, "Nagapattinam")
    away = await _pond_with_logs(db_session, "Thanjavur")
    ponds = {row["pond_id"] for row in await _all_logs(db_client, _headers("staff", "Thanjavur"))}
    assert str(away.id) in ponds
    assert str(home.id) not in ponds


@pytest.mark.integration
@pytest.mark.asyncio(loop_scope="session")
@pytest.mark.parametrize(
    ("method", "path"),
    [
        ("GET", "/v1/ponds/{pond}"),
        ("GET", "/v1/ponds/{pond}/risk"),
        ("GET", "/v1/ponds/{pond}/timeseries"),
        ("GET", "/v1/logs?pond_id={pond}"),
        ("GET", "/v1/twin/{pond}/state"),
        ("POST", "/v1/ponds/{pond}/device-key"),
    ],
)
async def test_staff_are_refused_ponds_in_another_district(
    db_session: AsyncSession, db_client: AsyncClient, method: str, path: str
) -> None:
    away = await _pond_with_logs(db_session, "Thanjavur", count=1)
    url = path.format(pond=away.id)
    refused = await db_client.request(method, url, headers=_headers("staff", "Nagapattinam"))
    assert refused.status_code == 403, refused.text
    allowed = await db_client.request(method, url, headers=_headers("staff", "Thanjavur"))
    assert 200 <= allowed.status_code < 300, allowed.text


@pytest.mark.integration
@pytest.mark.asyncio(loop_scope="session")
async def test_staff_cannot_write_a_log_for_another_district(
    db_session: AsyncSession, db_client: AsyncClient
) -> None:
    away = await _pond_with_logs(db_session, "Thanjavur", count=0)
    reading = {
        "pond_id": str(away.id),
        "recorded_at": datetime.now(UTC).isoformat(),
        "dissolved_oxygen_mgl": 6.0,
    }
    response = await db_client.post(
        "/v1/logs", json=reading, headers=_headers("staff", "Nagapattinam")
    )
    assert response.status_code == 403, response.text


@pytest.mark.integration
@pytest.mark.asyncio(loop_scope="session")
async def test_farmers_cannot_issue_device_keys(
    db_session: AsyncSession, db_client: AsyncClient
) -> None:
    pond = await _pond_with_logs(db_session, "Nagapattinam", count=0)
    response = await db_client.post(
        f"/v1/ponds/{pond.id}/device-key",
        headers=_headers("farmer", "Nagapattinam", [str(pond.id)]),
    )
    assert response.status_code == 403, response.text


@pytest.mark.integration
@pytest.mark.asyncio(loop_scope="session")
async def test_image_routes_need_sign_in_then_say_unavailable(
    db_session: AsyncSession, db_client: AsyncClient
) -> None:
    pond = await _pond_with_logs(db_session, "Nagapattinam", count=0)
    signed_in = _headers("farmer", "Nagapattinam", [str(pond.id)])
    reason = {
        "calibrated_risk_score": 0.4,
        "gate_vision": 0.2,
        "gate_temporal": 0.8,
        "concept_activations": {},
        "stress_hours": 2,
    }
    for path, body in (
        ("/v1/advisories/multimodal_reason", reason),
        (f"/v1/ponds/{pond.id}/multimodal_risk", None),
    ):
        assert (await db_client.post(path, json=body)).status_code == 401
        response = await db_client.post(path, json=body, headers=signed_in)
        assert response.status_code == 503, response.text
        assert "not available" in response.json()["detail"]
