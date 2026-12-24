"""Shared FastAPI dependency providers."""

from __future__ import annotations

from typing import TYPE_CHECKING, Annotated
from uuid import UUID

from fastapi import Depends, Header, HTTPException, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.config import Settings, get_settings
from app.core.timezones import utcnow

if TYPE_CHECKING:
    from collections.abc import AsyncGenerator

    from redis.asyncio import Redis


# ---------------------------------------------------------------------------
# Database session
# ---------------------------------------------------------------------------
async def get_db() -> AsyncGenerator[AsyncSession, None]:
    """Yield an async DB session and close it when the request finishes."""
    from app.db.session import get_async_session

    async with get_async_session() as session:
        try:
            yield session
            await session.commit()
        except Exception:
            await session.rollback()
            raise


DbSession = Annotated[AsyncSession, Depends(get_db)]
AppSettings = Annotated[Settings, Depends(get_settings)]


# ---------------------------------------------------------------------------
# Redis client
# ---------------------------------------------------------------------------
_redis_client: Redis | None = None


async def get_redis() -> Redis:
    """Return a shared Redis async client."""
    global _redis_client
    if _redis_client is None:
        import redis.asyncio as aioredis

        settings = get_settings()
        _redis_client = aioredis.from_url(settings.redis_url, decode_responses=False)
    return _redis_client


RedisClient = Annotated["Redis", Depends(get_redis)]


# ---------------------------------------------------------------------------
# Signed-in account
# ---------------------------------------------------------------------------
class TokenPayload:
    """The caller, with role and district as the database holds them now."""

    def __init__(self, sub: str, role: str, district: str | None = None) -> None:
        self.sub = sub
        self.role = role
        self.district = district


def _unauthorized(detail: str) -> HTTPException:
    return HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail=detail,
        headers={"WWW-Authenticate": "Bearer"},
    )


async def _verified_ids(authorization: str = Header(default="")) -> tuple[UUID, UUID]:
    """Session and user id of a correctly signed, unexpired access token."""
    from jose import JWTError

    from app.core.security import verify_token

    if not authorization.startswith("Bearer "):
        raise _unauthorized("Missing or malformed Bearer token")
    try:
        claims = verify_token(authorization.removeprefix("Bearer ").strip())
        return UUID(str(claims.get("sid"))), UUID(str(claims.get("sub")))
    except (JWTError, ValueError) as exc:
        raise _unauthorized("Invalid or expired token.") from exc


VerifiedIds = Annotated[tuple[UUID, UUID], Depends(_verified_ids)]


async def get_current_user(ids: VerifiedIds, db: DbSession) -> TokenPayload:
    """The token only identifies the session. Whether that session is still
    open, and what the account may do, is read here on every request, so
    logout, reassignment and disablement take effect at once."""
    from app.db.models.auth_session import AuthSession
    from app.db.models.user import User

    session_id, user_id = ids
    row = (
        await db.execute(
            select(User.role, User.district)
            .join(AuthSession, AuthSession.user_id == User.id)
            .where(
                AuthSession.id == session_id,
                AuthSession.revoked_at.is_(None),
                AuthSession.expires_at > utcnow(),
                User.id == user_id,
                User.is_active.is_(True),
            )
        )
    ).one_or_none()
    if row is None:
        raise _unauthorized("This session has ended. Sign in again.")
    return TokenPayload(sub=str(user_id), role=row.role, district=row.district)


CurrentUser = Annotated[TokenPayload, Depends(get_current_user)]


async def get_current_farmer(user: CurrentUser) -> TokenPayload:
    """Require farmer role."""
    if user.role not in ("farmer", "staff", "admin"):
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Farmer role required")
    return user


async def get_current_staff(user: CurrentUser) -> TokenPayload:
    """Require staff or admin role."""
    if user.role not in ("staff", "admin"):
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Staff role required")
    return user


CurrentFarmer = Annotated[TokenPayload, Depends(get_current_farmer)]
CurrentStaff = Annotated[TokenPayload, Depends(get_current_staff)]


# ---------------------------------------------------------------------------
# Internal API guard (POST /v1/reason)
# ---------------------------------------------------------------------------
async def require_internal_token(
    x_internal_token: str = Header(default="", alias="X-Internal-Token"),
) -> None:
    """Gate keeper for internal-only endpoints."""
    settings = get_settings()
    if x_internal_token != settings.internal_api_token:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="This endpoint is restricted to internal callers.",
        )


InternalOnly = Annotated[None, Depends(require_internal_token)]


# ---------------------------------------------------------------------------
# District claim check
# ---------------------------------------------------------------------------
async def require_district_claim(
    district: str,
    user: CurrentStaff,
) -> None:
    """
    Verify a staff user has a claim for the requested district.

    Not currently wired into any route as a dependency — every call site
    added under P0.1 calls `rbac.require_district` directly instead. Kept
    for now in case a future route wants it as a path/query dependency;
    delegates to the (fixed) rbac.require_district so there is exactly one
    implementation of the district-scoping rule.
    """
    from app.core import rbac

    rbac.require_district(user.district, district, user.role)
