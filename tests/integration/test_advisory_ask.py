"""POST /v1/ask answers from the pond's own records, with nothing else running."""

from __future__ import annotations

from datetime import timedelta
from typing import TYPE_CHECKING

import pytest

from app.core.timezones import utcnow
from tests.integration.mobile_helpers import add_log, auth, make_pond, sign_in

if TYPE_CHECKING:
    from httpx import AsyncClient

pytestmark = [pytest.mark.integration, pytest.mark.asyncio(loop_scope="session")]


async def _ask(client: AsyncClient, token: dict, **body) -> dict:
    res = await client.post("/ask", json={"language": "en", **body}, headers=auth(token))
    assert res.status_code == 200, res.text
    return res.json()


async def test_every_number_is_a_recorded_fact(mobile_client: AsyncClient) -> None:
    farmer = await sign_in(mobile_client)
    pond = await make_pond(mobile_client, farmer)
    await add_log(mobile_client, farmer, pond, dissolved_oxygen_mgl=3.1)

    body = await _ask(mobile_client, farmer, pond_id=pond, question="Is the oxygen ok?")

    assert "Oxygen: 3.1 mg/L" in body["answer"]
    assert "below the 4 mg/L stress limit" in body["answer"]
    oxygen = next(f for f in body["facts"] if f["key"] == "dissolved_oxygen_mgl")
    assert oxygen["source"] == "manual"
    assert oxygen["recorded_at"]
    assert body["composed_by"] == "records"


async def test_pond_without_readings_gets_no_verdict(mobile_client: AsyncClient) -> None:
    farmer = await sign_in(mobile_client)
    pond = await make_pond(mobile_client, farmer)
    body = await _ask(mobile_client, farmer, pond_id=pond, question="How is my pond?")
    assert "no recent readings" in body["answer"]
    assert "dissolved_oxygen_mgl" in body["missing"]


async def test_old_readings_are_called_old(mobile_client: AsyncClient) -> None:
    farmer = await sign_in(mobile_client)
    pond = await make_pond(mobile_client, farmer)
    await add_log(
        mobile_client, farmer, pond, at=utcnow() - timedelta(hours=9), dissolved_oxygen_mgl=7
    )
    body = await _ask(mobile_client, farmer, pond_id=pond, question="oxygen")
    assert "9 hours old" in body["answer"]
    assert "above the" not in body["answer"]


async def test_farmer_cannot_ask_about_another_farm(mobile_client: AsyncClient) -> None:
    owner, stranger = await sign_in(mobile_client), await sign_in(mobile_client)
    pond = await make_pond(mobile_client, owner)
    res = await mobile_client.post(
        "/ask", json={"pond_id": pond, "question": "status"}, headers=auth(stranger)
    )
    assert res.status_code == 403
