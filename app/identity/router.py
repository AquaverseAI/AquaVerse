"""Identity — OTP and password sign-in, session refresh, logout and profile."""

from __future__ import annotations

from uuid import UUID

import structlog
from fastapi import APIRouter, HTTPException, Request, status
from sqlalchemy import delete, select
from sqlalchemy.dialects.postgresql import insert

from app.config import get_settings
from app.db.models.auth_session import AuthSession
from app.db.models.notification import DeviceToken
from app.db.models.pond import Pond
from app.db.models.user import User
from app.deps import CurrentUser, DbSession, RedisClient, VerifiedIds
from app.identity import sessions
from app.identity.password import LoginThrottle, password_matches
from app.identity.schemas import (
    LogoutIn,
    OfficerCreateIn,
    OfficerOut,
    OtpRequestIn,
    OtpRequestOut,
    OtpVerifyIn,
    OtpVerifyOut,
    RefreshIn,
    TokenIn,
    TokenOut,
    UserMeOut,
    UserMeUpdate,
)
from app.identity.verification import (
    OtpError,
    OtpGateway,
    OtpUnavailable,
    RateLimited,
)

log = structlog.get_logger(__name__)

router = APIRouter(prefix="/auth", tags=["Auth"])

# Password-only accounts; signing in as one by SMS would bypass the password.
_OTP_ROLES = ("farmer", "staff")


def _http_error(exc: OtpError) -> HTTPException:
    if isinstance(exc, RateLimited):
        return HTTPException(
            status.HTTP_429_TOO_MANY_REQUESTS,
            detail=str(exc),
            headers={"Retry-After": str(exc.retry_after)},
        )
    if isinstance(exc, OtpUnavailable):
        return HTTPException(status.HTTP_503_SERVICE_UNAVAILABLE, detail=str(exc))
    return HTTPException(status.HTTP_401_UNAUTHORIZED, detail=str(exc))


def _profile_complete(user: User) -> bool:
    return bool(user.name and user.district)


@router.post(
    "/otp/request",
    response_model=OtpRequestOut,
    summary="Send a sign-in code by SMS",
    description=(
        "Responds identically whether or not the number has an account. In development "
        "and demo with the mock provider the code is returned as `dev_otp`."
    ),
)
async def otp_request(
    body: OtpRequestIn, request: Request, redis: RedisClient, db: DbSession
) -> OtpRequestOut:
    settings = get_settings()
    user = (await db.execute(select(User).where(User.phone == body.phone))).scalar_one_or_none()
    allowed = user is None or (user.is_active and user.role in _OTP_ROLES)
    try:
        started = await OtpGateway(redis).start(
            body.phone, request.client.host if request.client else "unknown", deliver=allowed
        )
    except OtpError as exc:
        raise _http_error(exc) from exc
    return OtpRequestOut(
        message="If this number can receive SMS, a code is on its way.",
        expires_in_seconds=settings.otp_expiry_seconds,
        resend_after_seconds=settings.otp_resend_cooldown_seconds,
        request_id=started.request_id,
        dev_otp=started.test_code,
    )


@router.post(
    "/otp/verify",
    response_model=OtpVerifyOut,
    summary="Exchange an approved code for a session",
    description=(
        "Creates a farmer account on first sign-in. Officer accounts must already have been "
        "provisioned by an administrator; the client cannot request a role."
    ),
)
async def otp_verify(body: OtpVerifyIn, redis: RedisClient, db: DbSession) -> OtpVerifyOut:
    try:
        await OtpGateway(redis).verify(body.request_id, body.phone, body.otp)
    except OtpError as exc:
        raise _http_error(exc) from exc

    created = await db.execute(
        insert(User)
        .values(
            phone=body.phone,
            role="farmer",
            name="",
            is_active=True,
            preferred_language=body.preferred_language or "ta",
        )
        .on_conflict_do_nothing(index_elements=[User.phone])
        .returning(User.id)
    )
    is_new = created.scalar_one_or_none() is not None
    user = (await db.execute(select(User).where(User.phone == body.phone))).scalar_one()
    if not user.is_active or user.role not in _OTP_ROLES:
        raise HTTPException(status.HTTP_403_FORBIDDEN, detail="This account cannot sign in here.")

    pair = await sessions.open_session(db, user, body.device_label)
    log.info("auth.otp_sign_in", user_id=str(user.id), role=user.role, is_new_user=is_new)
    return OtpVerifyOut(
        access_token=pair.access_token,
        refresh_token=pair.refresh_token,
        expires_in=pair.expires_in,
        role=user.role,
        name=user.name,
        district=user.district,
        is_new_user=is_new,
        profile_complete=_profile_complete(user),
    )


def _token_out(pair: sessions.TokenPair) -> TokenOut:
    return TokenOut(
        access_token=pair.access_token,
        refresh_token=pair.refresh_token,
        expires_in=pair.expires_in,
        role=pair.user.role,
        name=pair.user.name,
        district=pair.user.district,
    )


@router.post(
    "/token",
    response_model=TokenOut,
    summary="Staff/admin login via username + password",
    description="Farmers use the OTP flow. `grant_type=refresh_token` is also accepted.",
)
async def token(body: TokenIn, request: Request, db: DbSession, redis: RedisClient) -> TokenOut:
    if body.grant_type == "refresh_token" and body.refresh_token:
        return await refresh(RefreshIn(refresh_token=body.refresh_token), db)
    if body.grant_type != "password" or not body.username or not body.password:
        raise HTTPException(
            status.HTTP_400_BAD_REQUEST,
            detail="grant_type must be 'password' and username + password are required.",
        )

    user = (
        await db.execute(select(User).where(User.username == body.username))
    ).scalar_one_or_none()
    throttle = LoginThrottle(
        redis, body.username, request.client.host if request.client else "unknown"
    )
    await throttle.admit()
    matches = await password_matches(body.password, user.password_hash if user else None)
    if user is None or not user.is_active or not matches:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, detail="Invalid credentials.")
    if user.role not in ("staff", "admin"):
        raise HTTPException(
            status.HTTP_403_FORBIDDEN, detail="This login method is for staff and admin only."
        )
    await throttle.succeeded()
    log.info("auth.password_login", user_id=str(user.id), role=user.role)
    return _token_out(await sessions.open_session(db, user))


@router.post(
    "/token/refresh",
    response_model=TokenOut,
    summary="Rotate a refresh token",
    description=(
        "The previous token keeps working for a short grace period and yields the same "
        "successor. Presenting an older one revokes the session."
    ),
)
async def refresh(body: RefreshIn, db: DbSession) -> TokenOut:
    try:
        return _token_out(await sessions.refresh_session(db, body.refresh_token))
    except sessions.SessionInvalid as exc:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, detail=str(exc)) from exc


@router.post("/logout", status_code=status.HTTP_204_NO_CONTENT, summary="End this session")
async def logout(body: LogoutIn, db: DbSession) -> None:
    user_id = await sessions.close_session(db, body.refresh_token, all_devices=body.all_devices)
    if user_id is None:
        return
    stale = delete(DeviceToken).where(DeviceToken.user_id == user_id)
    if not body.all_devices:
        if body.push_token is None:
            return
        stale = stale.where(DeviceToken.token == body.push_token)
    await db.execute(stale)
    await db.commit()


@router.delete(
    "/session",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="End the session of this access token",
)
async def end_session(ids: VerifiedIds, db: DbSession) -> None:
    """Sign-out for the dashboard, which never keeps a refresh token."""
    session_id, _ = ids
    await sessions.end(db, session_id)


async def _me(db: DbSession, current: CurrentUser) -> tuple[User, list[UUID]]:
    try:
        user = await db.get(User, UUID(current.sub))
    except ValueError:
        user = None
    if user is None or not user.is_active:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, detail="Account is not active.")
    owned = await db.execute(select(Pond.id).where(Pond.owner_user_id == user.id))
    return user, list(owned.scalars().all())


def _me_out(user: User, pond_ids: list[UUID]) -> UserMeOut:
    return UserMeOut(
        sub=str(user.id),
        role=user.role,
        name=user.name or None,
        phone=user.phone,
        district=user.district,
        village=user.village,
        preferred_language=user.preferred_language,
        profile_complete=_profile_complete(user),
        pond_ids=[str(p) for p in pond_ids],
    )


@router.get("/me", response_model=UserMeOut, summary="Current account, read from the database")
async def me(current_user: CurrentUser, db: DbSession) -> UserMeOut:
    return _me_out(*await _me(db, current_user))


@router.patch("/me", response_model=UserMeOut, summary="Update your profile")
async def update_me(body: UserMeUpdate, current_user: CurrentUser, db: DbSession) -> UserMeOut:
    user, pond_ids = await _me(db, current_user)
    changes = body.model_dump(exclude_none=True)
    if "district" in changes and user.role != "farmer" and changes["district"] != user.district:
        # An officer's district is an access scope, not a profile field.
        raise HTTPException(
            status.HTTP_403_FORBIDDEN, detail="Your district is set by an administrator."
        )
    for field, value in changes.items():
        setattr(user, field, value)
    await db.commit()
    return _me_out(user, pond_ids)


@router.post(
    "/officers",
    response_model=OfficerOut,
    status_code=status.HTTP_201_CREATED,
    summary="Provision an extension officer (admin only)",
)
async def create_officer(
    body: OfficerCreateIn, current_user: CurrentUser, db: DbSession
) -> OfficerOut:
    if current_user.role != "admin":
        raise HTTPException(status.HTTP_403_FORBIDDEN, detail="Administrator role required")
    user = (await db.execute(select(User).where(User.phone == body.phone))).scalar_one_or_none()
    if user is None:
        user = User(phone=body.phone, role="staff", name=body.name, district=body.district)
        db.add(user)
    elif user.role == "admin":
        raise HTTPException(status.HTTP_409_CONFLICT, detail="That number belongs to an admin.")
    else:
        user.role, user.name, user.district = "staff", body.name, body.district
        # Open sessions were for the previous role: end them.
        await db.execute(delete(AuthSession).where(AuthSession.user_id == user.id))
    await db.commit()
    log.info("auth.officer_provisioned", user_id=str(user.id), by=current_user.sub)
    return OfficerOut(
        id=user.id, phone=body.phone, name=user.name, district=body.district, role=user.role
    )
