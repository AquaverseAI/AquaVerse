"""Phone verification providers.

`TwilioVerifyProvider` lets Twilio generate, deliver and check the code, so
this backend never sees it before the user types it in. `MockProvider` keeps
the existing Redis OTP for development and demo; Settings refuses to boot
staging or production with it.

Abuse limits (cooldown, hourly caps, attempt cap) live in
`OtpGateway`, above both providers.
"""

from __future__ import annotations

import hashlib
import uuid
from dataclasses import dataclass
from typing import TYPE_CHECKING, Protocol

import httpx
import structlog

from app.config import Settings, get_settings
from app.core.security import generate_otp, hash_otp, verify_otp_hash

if TYPE_CHECKING:
    from redis.asyncio import Redis

log = structlog.get_logger(__name__)

_TWILIO_BASE = "https://verify.twilio.com/v2/Services"


class OtpError(Exception):
    """Base for verification failures that are safe to show to the user."""


class OtpInvalid(OtpError):
    """Wrong code."""


class OtpExpired(OtpError):
    """Unknown, expired or already used request."""


class OtpUnavailable(OtpError):
    """The provider could not be reached or is misconfigured."""


class RateLimited(OtpError):
    def __init__(self, message: str, retry_after: int) -> None:
        super().__init__(message)
        self.retry_after = retry_after


class VerificationProvider(Protocol):
    async def send(self, phone: str, request_id: str) -> str | None:
        """Send a code. Returns it only when the provider is the mock."""
        ...

    async def check(self, phone: str, request_id: str, code: str) -> bool: ...


class MockProvider:
    def __init__(self, redis: Redis, settings: Settings) -> None:
        self._redis = redis
        self._settings = settings

    async def send(self, phone: str, request_id: str) -> str | None:
        code = generate_otp(self._settings.otp_length)
        await self._redis.setex(
            f"otp_code:{request_id}", self._settings.otp_expiry_seconds, hash_otp(code, phone)
        )
        return code if self._settings.exposes_test_otp else None

    async def check(self, phone: str, request_id: str, code: str) -> bool:
        stored = await self._redis.get(f"otp_code:{request_id}")
        if stored is None:
            raise OtpExpired("This code has expired. Request a new one.")
        stored_hash = stored.decode() if isinstance(stored, bytes) else stored
        return verify_otp_hash(code, phone, stored_hash)


class TwilioVerifyProvider:
    def __init__(
        self, settings: Settings, transport: httpx.AsyncBaseTransport | None = None
    ) -> None:
        if not settings.twilio_configured:
            raise OtpUnavailable("SMS verification is not configured.")
        self._service = f"{_TWILIO_BASE}/{settings.twilio_verify_service_sid}"
        self._auth = (
            (settings.twilio_api_key_sid, settings.twilio_api_key_secret)
            if settings.twilio_api_key_sid and settings.twilio_api_key_secret
            else (settings.twilio_account_sid, settings.twilio_auth_token)
        )
        self._transport = transport

    async def _post(self, path: str, data: dict[str, str]) -> httpx.Response:
        try:
            async with httpx.AsyncClient(
                auth=self._auth, timeout=10, transport=self._transport
            ) as client:
                return await client.post(f"{self._service}/{path}", data=data)
        except httpx.HTTPError as exc:
            log.error("twilio.unreachable", error=type(exc).__name__)
            raise OtpUnavailable("Could not reach the SMS service. Try again shortly.") from exc

    async def send(self, phone: str, request_id: str) -> str | None:
        res = await self._post("Verifications", {"To": phone, "Channel": "sms"})
        if res.status_code == 429:
            raise RateLimited("Too many codes requested. Try again later.", retry_after=600)
        if res.status_code >= 400:
            log.error("twilio.send_failed", status=res.status_code, code=_twilio_code(res))
            raise OtpUnavailable("The verification SMS could not be sent.")
        return None

    async def check(self, phone: str, request_id: str, code: str) -> bool:
        res = await self._post("VerificationCheck", {"To": phone, "Code": code})
        if res.status_code == 404:
            # Twilio deletes a verification once it is approved, expired or used up.
            raise OtpExpired("This code has expired. Request a new one.")
        if res.status_code == 429:
            raise RateLimited("Too many attempts. Request a new code.", retry_after=600)
        if res.status_code >= 400:
            log.error("twilio.check_failed", status=res.status_code, code=_twilio_code(res))
            raise OtpUnavailable("Verification is temporarily unavailable.")
        return bool(res.json().get("status") == "approved")


def _twilio_code(res: httpx.Response) -> int | None:
    try:
        code = res.json().get("code")
    except ValueError:
        return None
    return code if isinstance(code, int) else None


@dataclass(frozen=True)
class OtpStarted:
    request_id: str
    test_code: str | None


class OtpGateway:
    """Rate limits and binds request_id to a phone number, then delegates."""

    def __init__(
        self,
        redis: Redis,
        settings: Settings | None = None,
        provider: VerificationProvider | None = None,
    ) -> None:
        self._redis = redis
        self._settings = settings or get_settings()
        self._provider = provider or (
            TwilioVerifyProvider(self._settings)
            if self._settings.sms_provider == "twilio"
            else MockProvider(redis, self._settings)
        )

    async def start(self, phone: str, client_ip: str, *, deliver: bool = True) -> OtpStarted:
        """`deliver=False` walks the same path without sending, so a blocked
        account is indistinguishable from any other number."""
        await self._enforce_send_limits(phone, client_ip)
        request_id = f"req_{uuid.uuid4().hex}"
        code = await self._provider.send(phone, request_id) if deliver else None
        await self._redis.setex(f"otp_req:{request_id}", self._settings.otp_expiry_seconds, phone)
        log.info("otp.sent", phone_suffix=phone[-4:], provider=self._settings.sms_provider)
        return OtpStarted(request_id, code)

    async def verify(self, request_id: str, phone: str, code: str) -> None:
        """Return on approval, raise OtpError otherwise."""
        bound = await self._redis.get(f"otp_req:{request_id}")
        bound_phone = bound.decode() if isinstance(bound, bytes) else bound
        if bound_phone != phone:
            raise OtpExpired("This code has expired. Request a new one.")

        attempts_key = f"otp_attempts:{request_id}"
        attempts = await self._redis.incr(attempts_key)
        await self._redis.expire(attempts_key, self._settings.otp_expiry_seconds)
        if attempts > self._settings.otp_max_verify_attempts:
            await self._redis.delete(f"otp_req:{request_id}", f"otp_code:{request_id}")
            raise RateLimited("Too many wrong attempts. Request a new code.", retry_after=0)

        if not await self._provider.check(phone, request_id, code):
            raise OtpInvalid("That code is not correct.")
        # Single use: only one of two racing verifications sees the key deleted.
        if not await self._redis.delete(f"otp_req:{request_id}"):
            raise OtpExpired("This code has already been used.")
        await self._redis.delete(f"otp_code:{request_id}", f"otp_cooldown:{_digest(phone)}")
        log.info("otp.approved", phone_suffix=phone[-4:])

    async def _enforce_send_limits(self, phone: str, client_ip: str) -> None:
        s = self._settings
        cooldown_key = f"otp_cooldown:{_digest(phone)}"
        if not await self._redis.set(cooldown_key, "1", nx=True, ex=s.otp_resend_cooldown_seconds):
            wait = max(int(await self._redis.ttl(cooldown_key)), 1)
            raise RateLimited(f"Wait {wait} seconds before requesting another code.", wait)
        for key, cap in (
            (f"otp_hour:{_digest(phone)}", s.otp_max_sends_per_hour),
            (f"otp_ip:{_digest(client_ip)}", s.otp_max_sends_per_ip_per_hour),
        ):
            count = await self._redis.incr(key)
            if count == 1:
                await self._redis.expire(key, 3600)
            if count > cap:
                wait = max(int(await self._redis.ttl(key)), 1)
                raise RateLimited("Too many codes requested. Try again later.", wait)


def _digest(value: str) -> str:
    """Keep phone numbers and IPs out of Redis key names."""
    return hashlib.sha256(value.encode()).hexdigest()[:32]
