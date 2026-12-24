"""Shared steps for tests that act as the mobile app."""

from __future__ import annotations

import itertools
from typing import TYPE_CHECKING, Any
from uuid import uuid4

from app.core.timezones import utcnow
from tests.accounts import create_access_token

if TYPE_CHECKING:
    from datetime import datetime

    from httpx import AsyncClient

_phones = itertools.count(6_100_000_001)
DISTRICT = "Nagapattinam"


def new_phone() -> str:
    return f"+91{next(_phones)}"


def auth(session: dict[str, Any]) -> dict[str, str]:
    return {"Authorization": f"Bearer {session['access_token']}"}


async def request_code(client: AsyncClient, phone: str) -> dict[str, Any]:
    res = await client.post("/auth/otp/request", json={"phone": phone})
    assert res.status_code == 200, res.text
    return res.json()


async def sign_in(
    client: AsyncClient, phone: str | None = None, district: str | None = DISTRICT
) -> dict[str, Any]:
    phone = phone or new_phone()
    code = await request_code(client, phone)
    res = await client.post(
        "/auth/otp/verify",
        json={"request_id": code["request_id"], "phone": phone, "otp": code["dev_otp"]},
    )
    assert res.status_code == 200, res.text
    session = res.json()
    if session["role"] == "farmer" and district:
        res = await client.patch(
            "/auth/me", json={"name": "Test farmer", "district": district}, headers=auth(session)
        )
        assert res.status_code == 200, res.text
    return session


async def make_officer(client: AsyncClient, district: str = DISTRICT) -> dict[str, Any]:
    admin = {"access_token": create_access_token(sub=str(uuid4()), role="admin")}
    phone = new_phone()
    res = await client.post(
        "/auth/officers",
        json={"phone": phone, "name": "Test officer", "district": district},
        headers=auth(admin),
    )
    assert res.status_code == 201, res.text
    return await sign_in(client, phone)


async def make_pond(client: AsyncClient, session: dict[str, Any], **fields: Any) -> str:
    body = {"name": "Test pond", "species": "Litopenaeus vannamei", **fields}
    res = await client.post("/ponds", json=body, headers=auth(session))
    assert res.status_code == 201, res.text
    return res.json()["id"]


async def add_log(
    client: AsyncClient,
    session: dict[str, Any],
    pond_id: str,
    at: datetime | None = None,
    **readings: Any,
) -> dict[str, Any]:
    body = {"pond_id": pond_id, "recorded_at": (at or utcnow()).isoformat(), **readings}
    res = await client.post("/logs", json=body, headers=auth(session))
    assert res.status_code == 201, res.text
    return res.json()
