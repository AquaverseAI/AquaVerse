"""Build B1 review fixes that need Redis: stored replies are per caller, codes are single use."""

from __future__ import annotations

import asyncio
import os
from typing import TYPE_CHECKING, Any

import pytest

if TYPE_CHECKING:
    from collections.abc import AsyncGenerator

os.environ.setdefault("DATABASE_URL", "postgresql+asyncpg://x:x@localhost/x")
os.environ.setdefault("APP_SECRET_KEY", "test_secret_key_minimum_32_chars_here")
os.environ.setdefault("INTERNAL_API_TOKEN", "test_internal_token_minimum_32_chars")


@pytest.fixture
async def redis(redis_container: Any) -> AsyncGenerator[Any, None]:
    from redis.asyncio import Redis

    host = redis_container.get_container_host_ip()
    client = Redis(host=host, port=int(redis_container.get_exposed_port(6379)))
    await client.flushdb()
    yield client
    await client.aclose()


@pytest.mark.integration
@pytest.mark.asyncio
async def test_stored_reply_belongs_to_one_caller_and_endpoint(redis: Any) -> None:
    from app.core.idempotency import check_idempotency, store_idempotency

    await store_idempotency(redis, "logs:farmer-a", "same-id", {"id": "a-record"})
    assert await check_idempotency(redis, "logs:farmer-b", "same-id") is None
    assert await check_idempotency(redis, "alert-ack:x:farmer-a", "same-id") is None
    replay = await check_idempotency(redis, "logs:farmer-a", "same-id")
    assert replay is not None
    assert replay["id"] == "a-record"


@pytest.mark.integration
@pytest.mark.asyncio
async def test_a_login_code_works_once_even_in_parallel(redis: Any) -> None:
    from app.identity.otp import OtpExpiredOrNotFound, OtpInvalid, create_otp, verify_otp

    phone = "+919800000001"
    request_id, code = await create_otp(phone, redis)
    results = await asyncio.gather(
        *(verify_otp(request_id, phone, code, redis) for _ in range(8)), return_exceptions=True
    )
    assert results.count(True) == 1
    assert all(
        isinstance(result, OtpExpiredOrNotFound | OtpInvalid)
        for result in results
        if result is not True
    )
