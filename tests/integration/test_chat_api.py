"""POST /v1/chat: who may ask, and what they get without an LLM."""

from __future__ import annotations

from typing import TYPE_CHECKING

import pytest

from tests.integration.mobile_helpers import add_log, auth, make_officer, make_pond, sign_in

if TYPE_CHECKING:
    from httpx import AsyncClient

pytestmark = [pytest.mark.integration, pytest.mark.asyncio(loop_scope="session")]


async def test_without_an_llm_the_records_answer(mobile_client: AsyncClient) -> None:
    farmer = await sign_in(mobile_client)
    pond = await make_pond(mobile_client, farmer)
    await add_log(mobile_client, farmer, pond, dissolved_oxygen_mgl=3.1)
    body = {
        "pond_id": pond,
        "message": "Is the oxygen ok?",
        "language": "en",
        "history": [{"role": "user", "content": "Hello"}],
    }
    res = await mobile_client.post("/chat", json=body, headers=auth(farmer))
    assert res.status_code == 200, res.text
    assert "Oxygen: 3.1 mg/L" in res.json()["answer"]
    assert (res.json()["composed_by"], res.json()["llm"]) == ("records", "off")

    general = await mobile_client.post(
        "/chat", json={"message": "Hello", "language": "en"}, headers=auth(farmer)
    )
    assert general.status_code == 200, general.text


async def test_only_people_who_may_see_the_pond_can_chat_about_it(
    mobile_client: AsyncClient,
) -> None:
    owner, stranger = await sign_in(mobile_client), await sign_in(mobile_client)
    pond = await make_pond(mobile_client, owner)
    body = {"pond_id": pond, "message": "status"}
    assert (await mobile_client.post("/chat", json=body)).status_code in (401, 403)
    res = await mobile_client.post("/chat", json=body, headers=auth(stranger))
    assert res.status_code == 403


async def test_the_llm_status_is_for_staff(mobile_client: AsyncClient) -> None:
    farmer, officer = await sign_in(mobile_client), await make_officer(mobile_client)
    assert (await mobile_client.get("/chat/status", headers=auth(farmer))).status_code == 403
    res = await mobile_client.get("/chat/status", headers=auth(officer))
    assert res.json()["enabled"] is False
    assert res.json()["reachable"] is None
