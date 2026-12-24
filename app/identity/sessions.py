"""Refresh-token sessions with rotation and reuse detection.

A refresh token is `<session_id>.<counter>.<mac>`, where the MAC covers the
session's private nonce. Because the next token can be recomputed, a client
that lost the response (or a background sync racing the foreground app) can
replay the previous token within the grace window and receive the same
successor instead of being logged out. Any older token means the token was
copied, and the whole session is revoked.
"""

from __future__ import annotations

import hashlib
import hmac
import secrets
from dataclasses import dataclass
from datetime import timedelta
from uuid import UUID

import structlog
from sqlalchemy import select, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.config import get_settings
from app.core.security import create_access_token
from app.core.timezones import utcnow
from app.db.models.auth_session import AuthSession
from app.db.models.user import User

log = structlog.get_logger(__name__)


class SessionInvalid(Exception):
    """The refresh token cannot be exchanged; the user must sign in again."""


@dataclass(frozen=True)
class TokenPair:
    access_token: str
    refresh_token: str
    expires_in: int
    user: User


def _token(session: AuthSession, counter: int) -> str:
    msg = f"refresh:{session.id}:{counter}:{session.nonce}".encode()
    mac = hmac.new(get_settings().app_secret_key.encode(), msg, hashlib.sha256).hexdigest()
    return f"{session.id}.{counter}.{mac}"


def _pair(session: AuthSession, user: User) -> TokenPair:
    ttl = get_settings().access_token_ttl_seconds
    access = create_access_token(
        sub=str(user.id),
        session_id=str(session.id),
        role=user.role,
        district=user.district,
        expires_in=ttl,
    )
    return TokenPair(access, _token(session, session.counter), ttl, user)


async def open_session(db: AsyncSession, user: User, device_label: str | None = None) -> TokenPair:
    session = AuthSession(
        user_id=user.id,
        nonce=secrets.token_hex(24),
        counter=0,
        expires_at=utcnow() + timedelta(days=get_settings().refresh_token_ttl_days),
        device_label=device_label,
    )
    db.add(session)
    await db.flush()
    pair = _pair(session, user)
    await db.commit()
    return pair


async def _load(db: AsyncSession, refresh_token: str) -> tuple[AuthSession, int]:
    """Authenticate a token's MAC and lock its session row."""
    try:
        raw_id, raw_counter, _ = refresh_token.split(".")
        session_id, counter = UUID(raw_id), int(raw_counter)
    except ValueError as exc:
        raise SessionInvalid("Malformed refresh token.") from exc
    session = (
        await db.execute(select(AuthSession).where(AuthSession.id == session_id).with_for_update())
    ).scalar_one_or_none()
    if session is None or not hmac.compare_digest(_token(session, counter), refresh_token):
        raise SessionInvalid("Unknown refresh token.")
    return session, counter


async def refresh_session(db: AsyncSession, refresh_token: str) -> TokenPair:
    settings = get_settings()
    now = utcnow()
    session, counter = await _load(db, refresh_token)
    if session.revoked_at is not None or session.expires_at <= now:
        raise SessionInvalid("Session has ended.")

    in_grace = (
        counter == session.counter - 1
        and session.rotated_at is not None
        and now - session.rotated_at <= timedelta(seconds=settings.refresh_grace_seconds)
    )
    if counter != session.counter and not in_grace:
        session.revoked_at = now
        session.revoke_reason = "token_reuse"
        await db.commit()
        log.warning("auth.refresh_reuse_detected", session_id=str(session.id))
        raise SessionInvalid("Session has ended.")

    user = await db.get(User, session.user_id)
    if user is None or not user.is_active:
        session.revoked_at = now
        session.revoke_reason = "account_disabled"
        await db.commit()
        raise SessionInvalid("Account is not active.")

    if not in_grace:
        session.counter += 1
        session.rotated_at = now
        session.expires_at = now + timedelta(days=settings.refresh_token_ttl_days)
    await db.flush()
    pair = _pair(session, user)
    await db.commit()
    return pair


async def end(db: AsyncSession, session_id: UUID) -> None:
    await db.execute(
        update(AuthSession)
        .where(AuthSession.id == session_id, AuthSession.revoked_at.is_(None))
        .values(revoked_at=utcnow(), revoke_reason="logout")
    )
    await db.commit()


async def close_session(
    db: AsyncSession, refresh_token: str, *, all_devices: bool = False
) -> UUID | None:
    """Revoke on logout. Unknown tokens are ignored so logout always succeeds."""
    try:
        session, _ = await _load(db, refresh_token)
    except SessionInvalid:
        return None
    stmt = update(AuthSession).where(AuthSession.revoked_at.is_(None))
    stmt = stmt.where(
        AuthSession.user_id == session.user_id if all_devices else AuthSession.id == session.id
    )
    await db.execute(stmt.values(revoked_at=utcnow(), revoke_reason="logout"))
    await db.commit()
    return session.user_id
