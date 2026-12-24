"""Twilio Verify and the OTP gateway, with Twilio's HTTP API faked at the transport."""

from __future__ import annotations

from urllib.parse import parse_qs

import httpx
import pytest
from pydantic import ValidationError

from app.config import Settings
from app.identity.verification import (
    MockProvider,
    OtpExpired,
    OtpGateway,
    OtpInvalid,
    OtpUnavailable,
    RateLimited,
    TwilioVerifyProvider,
)

PHONE = "+919000000001"
BASE = {
    "database_url": "postgresql+asyncpg://x:x@localhost/x",
    "app_secret_key": "k" * 40,
    "internal_api_token": "t" * 40,
}
TWILIO = {
    "sms_provider": "twilio",
    "twilio_api_key_sid": "SKxxx",
    "twilio_api_key_secret": "shh",
    "twilio_verify_service_sid": "VAxxx",
}


class FakeRedis:
    """The handful of commands the gateway uses; expiry is recorded, not run."""

    def __init__(self) -> None:
        self.data: dict[str, bytes] = {}

    async def set(self, key, value, nx=False, ex=None):
        if nx and key in self.data:
            return None
        self.data[key] = str(value).encode()
        return True

    async def setex(self, key, ttl, value):
        self.data[key] = str(value).encode()

    async def get(self, key):
        return self.data.get(key)

    async def incr(self, key):
        n = int(self.data.get(key, b"0")) + 1
        self.data[key] = str(n).encode()
        return n

    async def expire(self, key, ttl):
        return True

    async def ttl(self, key):
        return 17

    async def delete(self, *keys):
        return sum(self.data.pop(k, None) is not None for k in keys)


def settings(**overrides) -> Settings:
    return Settings(_env_file=None, **{**BASE, **overrides})


def twilio(handler) -> TwilioVerifyProvider:
    return TwilioVerifyProvider(settings(**TWILIO), transport=httpx.MockTransport(handler))


async def test_twilio_send_and_approve():
    seen = []

    def handler(req: httpx.Request) -> httpx.Response:
        seen.append((req.url.path, parse_qs(req.content.decode()), req.headers["authorization"]))
        body = {"status": "approved" if req.url.path.endswith("Check") else "pending"}
        return httpx.Response(200, json=body)

    gateway = OtpGateway(FakeRedis(), settings(**TWILIO), twilio(handler))
    started = await gateway.start(PHONE, "1.1.1.1")
    assert started.test_code is None
    await gateway.verify(started.request_id, PHONE, "123456")

    assert seen[0][:2] == ("/v2/Services/VAxxx/Verifications", {"To": [PHONE], "Channel": ["sms"]})
    assert seen[1][:2] == (
        "/v2/Services/VAxxx/VerificationCheck",
        {"To": [PHONE], "Code": ["123456"]},
    )
    assert seen[0][2].startswith("Basic ")


@pytest.mark.parametrize(
    ("response", "error"),
    [
        (httpx.Response(200, json={"status": "pending"}), OtpInvalid),
        (httpx.Response(200, json={"status": "canceled"}), OtpInvalid),
        (httpx.Response(404, json={"code": 20404}), OtpExpired),
        (httpx.Response(429, json={"code": 60202}), RateLimited),
        (httpx.Response(401, json={"code": 20003}), OtpUnavailable),
    ],
)
async def test_only_approved_status_passes(response, error):
    def handler(req):
        return response if req.url.path.endswith("Check") else httpx.Response(201, json={})

    gateway = OtpGateway(FakeRedis(), settings(**TWILIO), twilio(handler))
    started = await gateway.start(PHONE, "1.1.1.1")
    with pytest.raises(error):
        await gateway.verify(started.request_id, PHONE, "123456")


async def test_twilio_outage_is_reported_not_approved():
    def handler(req):
        raise httpx.ConnectError("down")

    with pytest.raises(OtpUnavailable):
        await twilio(handler).check(PHONE, "r", "123456")


async def _mock_gateway(**overrides):
    s = settings(**overrides)
    redis = FakeRedis()
    return OtpGateway(redis, s, MockProvider(redis, s)), redis


async def test_code_is_single_use_and_bound_to_the_phone():
    gateway, _ = await _mock_gateway()
    started = await gateway.start(PHONE, "ip")
    with pytest.raises(OtpExpired):
        await gateway.verify(started.request_id, "+919000000002", started.test_code)
    await gateway.verify(started.request_id, PHONE, started.test_code)
    with pytest.raises(OtpExpired):
        await gateway.verify(started.request_id, PHONE, started.test_code)


async def test_wrong_codes_are_capped_even_if_the_right_one_follows():
    gateway, _ = await _mock_gateway(otp_max_verify_attempts=3)
    started = await gateway.start(PHONE, "ip")
    wrong = "000000" if started.test_code != "000000" else "111111"
    for _ in range(3):
        with pytest.raises(OtpInvalid):
            await gateway.verify(started.request_id, PHONE, wrong)
    with pytest.raises(RateLimited):
        await gateway.verify(started.request_id, PHONE, started.test_code)


async def test_resend_cooldown_and_hourly_cap():
    gateway, redis = await _mock_gateway(otp_max_sends_per_hour=2)
    await gateway.start(PHONE, "ip")
    with pytest.raises(RateLimited) as exc:
        await gateway.start(PHONE, "ip")
    assert exc.value.retry_after == 17
    for expected_error in (False, True):
        for key in [k for k in redis.data if k.startswith("otp_cooldown")]:
            del redis.data[key]
        if expected_error:
            with pytest.raises(RateLimited):
                await gateway.start(PHONE, "ip")
        else:
            await gateway.start(PHONE, "ip")


async def test_undelivered_request_looks_the_same_but_never_verifies():
    gateway, _ = await _mock_gateway()
    started = await gateway.start(PHONE, "ip", deliver=False)
    assert started.request_id.startswith("req_")
    with pytest.raises(OtpExpired):
        await gateway.verify(started.request_id, PHONE, "123456")


DEPLOYED = {**TWILIO, "metrics_token": "m" * 32, "s3_secret_access_key": "s"}


@pytest.mark.parametrize("env", ["staging", "production"])
def test_deployed_environments_refuse_development_shortcuts(env):
    assert settings(app_env=env, **DEPLOYED).exposes_test_otp is False
    for shortcut, problem in (
        ({"sms_provider": "mock"}, "SMS_PROVIDER must be 'twilio'"),
        ({"metrics_token": ""}, "METRICS_TOKEN"),
        ({"s3_secret_access_key": ""}, "S3_SECRET_ACCESS_KEY"),
        ({"assistant_llm_enabled": True}, "ASSISTANT_LLM_ENABLED"),
    ):
        with pytest.raises(ValidationError, match=problem):
            settings(app_env=env, **{**DEPLOYED, **shortcut})
