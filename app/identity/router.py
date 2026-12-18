"""Identity — auth routers: OTP, token, and /me."""

from __future__ import annotations

from typing import TYPE_CHECKING

import structlog
from fastapi import APIRouter, HTTPException, status
from sqlalchemy import select

if TYPE_CHECKING:
    pass

from app.config import get_settings
from app.core.security import create_access_token
from app.db.models.pond import Pond
from app.db.models.user import User
from app.deps import CurrentUser, RedisClient
from app.identity.otp import (
    OtpExpiredOrNotFound,
    OtpInvalid,
    RateLimitExceeded,
    create_otp,
    discard_otp,
    verify_otp,
)
from app.identity.schemas import (
    OtpRequestIn,
    OtpRequestOut,
    OtpVerifyIn,
    OtpVerifyOut,
    TokenIn,
    TokenOut,
    UserMeOut,
)

log = structlog.get_logger(__name__)

router = APIRouter(prefix="/auth", tags=["Auth"])

_LOGIN_ATTEMPT_LIMIT = 10  # Sign-in attempts per username per window; success resets


# ---------------------------------------------------------------------------
# POST /v1/auth/otp/request
# ---------------------------------------------------------------------------
@router.post(
    "/otp/request",
    response_model=OtpRequestOut,
    status_code=status.HTTP_200_OK,
    summary="Request an OTP for farmer / staff login",
    description=(
        "Sends a 6-digit OTP to the farmer's registered phone number. "
        "In development mode the OTP is returned in the response as `dev_otp`. "
        "Rate-limited to 5 requests/minute per phone number."
    ),
)
async def otp_request(body: OtpRequestIn, redis: RedisClient) -> OtpRequestOut:
    settings = get_settings()

    # Check user exists
    from app.db.session import get_async_session

    async with get_async_session() as db:
        result = await db.execute(select(User).where(User.phone == body.phone))
        user = result.scalar_one_or_none()

    # Known, unknown and deactivated numbers all get the same reply and the same rate
    # limit, so the reply cannot be used to find out who is registered. A code is only
    # stored for an active account; the others get a request ID that can never verify.
    can_sign_in = user is not None and user.is_active

    try:
        request_id, raw_otp = await create_otp(body.phone, redis)
    except RateLimitExceeded as exc:
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail=str(exc),
        ) from exc

    if not can_sign_in:
        await discard_otp(request_id, redis)
    show_code = settings.is_development and settings.dev_otp_enabled and can_sign_in
    return OtpRequestOut(
        message="If this number is registered, a code is on its way.",
        expires_in_seconds=settings.otp_expiry_seconds,
        request_id=request_id,
        dev_otp=raw_otp if show_code else None,
    )


# ---------------------------------------------------------------------------
# POST /v1/auth/otp/verify
# ---------------------------------------------------------------------------
@router.post(
    "/otp/verify",
    response_model=OtpVerifyOut,
    status_code=status.HTTP_200_OK,
    summary="Verify OTP and receive a JWT",
)
async def otp_verify(body: OtpVerifyIn, redis: RedisClient) -> OtpVerifyOut:

    try:
        await verify_otp(body.request_id, body.phone, body.otp, redis)
    except (OtpExpiredOrNotFound, OtpInvalid) as exc:
        # One reply for every failure, so it says nothing about the account.
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired code.",
        ) from exc

    # Load user after successful verification
    from app.db.session import get_async_session

    async with get_async_session() as db:
        result = await db.execute(select(User).where(User.phone == body.phone))
        user = result.scalar_one_or_none()

    if user is None or not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired code.",
        )

    # `require_pond_scope` (core/rbac.py) checks farmer-role requests against
    # this claim on every pond-scoped route (logs, media, /v1/ask, twin,
    # risk/forecast, alerts) — staff/admin bypass it via their own role
    # check, but a farmer with an empty claim can never pass it for a pond
    # they actually own, so it must be populated here, not left to default.
    async with get_async_session() as db:
        owned = await db.execute(select(Pond.id).where(Pond.owner_user_id == user.id))
        pond_ids = [str(pid) for pid in owned.scalars().all()]

    token = create_access_token(
        sub=str(user.id),
        role=user.role,
        pond_ids=pond_ids,
        district=user.district,
        expires_in=3600,
    )

    log.info("auth.otp_verified", user_id=str(user.id), role=user.role)

    return OtpVerifyOut(
        access_token=token,
        token_type="bearer",
        expires_in=3600,
        role=user.role,
        name=user.name,
        is_new_user=False,
    )


# ---------------------------------------------------------------------------
# POST /v1/auth/token  (staff / admin password login)
# ---------------------------------------------------------------------------
@router.post(
    "/token",
    response_model=TokenOut,
    status_code=status.HTTP_200_OK,
    summary="Staff/admin login via username + password",
    description=(
        "Password-based login for staff and admin accounts. "
        "Farmers should use the OTP flow instead."
    ),
    include_in_schema=True,
)
async def token(body: TokenIn, redis: RedisClient) -> TokenOut:
    if body.grant_type != "password" or not body.username or not body.password:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="grant_type must be 'password' and username + password are required.",
        )

    from app.db.session import get_async_session

    async with get_async_session() as db:
        result = await db.execute(select(User).where(User.username == body.username))
        user = result.scalar_one_or_none()

    # Every attempt is counted in one atomic step before the password is checked,
    # so parallel guesses cannot all slip in under the limit. A success clears it.
    settings = get_settings()
    attempts_key = f"login_attempts:{body.username.casefold()}"
    async with redis.pipeline(transaction=True) as pipe:
        pipe.incr(attempts_key)
        pipe.expire(attempts_key, settings.login_attempt_window_seconds, nx=True)
        pipe.ttl(attempts_key)
        attempts, _, remaining = await pipe.execute()
    if int(attempts) > _LOGIN_ATTEMPT_LIMIT:
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail="Too many failed sign-ins. Try again later.",
            headers={"Retry-After": str(max(int(remaining), 1))},
        )

    async def failed() -> HTTPException:
        return HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid credentials."
        )

    if user is None or not user.is_active:
        raise await failed()

    if user.role not in ("staff", "admin"):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="This login method is for staff and admin only.",
        )

    # Verify password with bcrypt
    import bcrypt

    if not user.password_hash or not bcrypt.checkpw(
        body.password.encode("utf-8"), user.password_hash.encode("utf-8")
    ):
        raise await failed()
    await redis.delete(attempts_key)

    token_str = create_access_token(
        sub=str(user.id),
        role=user.role,
        district=user.district,
        expires_in=3600,
    )

    log.info("auth.password_login", user_id=str(user.id), role=user.role)

    return TokenOut(
        access_token=token_str,
        token_type="bearer",
        expires_in=3600,
        role=user.role,
        name=user.name,
        district=user.district,
    )


# ---------------------------------------------------------------------------
# GET /v1/auth/me  (who am I?)
# ---------------------------------------------------------------------------
@router.get(
    "/me",
    response_model=UserMeOut,
    status_code=status.HTTP_200_OK,
    summary="Return the current user's identity from the JWT",
)
async def me(current_user: CurrentUser) -> UserMeOut:
    return UserMeOut(
        sub=current_user.sub,
        role=current_user.role,
        district=current_user.district,
        pond_ids=[str(pid) for pid in current_user.pond_ids],
    )
