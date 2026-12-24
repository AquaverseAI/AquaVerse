"""Notification history plus push delivery."""

from __future__ import annotations

from collections.abc import Iterable
from datetime import timedelta
from typing import TYPE_CHECKING, Any
from uuid import UUID

import httpx
import structlog
from sqlalchemy import case, delete, exists, or_, select, update

from app.alerts import fcm
from app.core.timezones import utcnow
from app.db.models.alert import Alert
from app.db.models.notification import DeviceToken, Notification
from app.db.models.pond import Pond
from app.db.models.user import User

if TYPE_CHECKING:
    from fastapi import BackgroundTasks
    from sqlalchemy.ext.asyncio import AsyncSession

    from app.alerts.texts import Text

log = structlog.get_logger(__name__)


async def for_users(
    session: AsyncSession,
    user_ids: Iterable[UUID],
    *,
    kind: str,
    text: Text,
    severity: str | None = None,
    pond_id: UUID | None = None,
    entity_id: UUID | None = None,
) -> list[Notification]:
    """Record a notification per existing user in the caller's transaction."""
    ids = list(dict.fromkeys(user_ids))
    languages = await session.execute(
        select(User.id, User.preferred_language).where(User.id.in_(ids))
    )
    texts = {user_id: text(language) for user_id, language in languages.all()}
    rows = [
        Notification(
            user_id=user_id,
            kind=kind,
            severity=severity,
            title=title[:500],
            body=body,
            pond_id=pond_id,
            entity_id=entity_id,
        )
        for user_id, (title, body) in texts.items()
    ]
    session.add_all(rows)
    await session.flush()
    return rows


async def for_pond(
    session: AsyncSession,
    pond: Pond,
    *,
    kind: str,
    text: Text,
    severity: str | None = None,
    entity_id: UUID | None = None,
) -> list[Notification]:
    """Notify the pond's owner, and district officers when it is serious."""
    # `owner_user_id` has no foreign key, so confirm the account exists.
    stmt = select(User.id).where(User.is_active.is_(True))
    recipient = User.id == pond.owner_user_id
    if severity in ("critical", "high"):
        recipient = recipient | ((User.role == "staff") & (User.district == pond.district))
    user_ids = (await session.execute(stmt.where(recipient))).scalars().all()
    return await for_users(
        session,
        user_ids,
        kind=kind,
        text=text,
        severity=severity,
        pond_id=pond.id,
        entity_id=entity_id,
    )


# Retries stop when the message would no longer be news.
_PUSH_WINDOW = timedelta(hours=12)
_MAX_ATTEMPTS = 8
# How long one sender keeps a row to itself. If it dies, the row is due again.
_LEASE = timedelta(minutes=2)
_BATCH = 100


def push_later(background: BackgroundTasks, notifications: list[Notification]) -> None:
    """Send after the response, for speed. Call only once the rows are committed.

    Nothing depends on this running to the end: `deliver_due` in the worker
    picks up whatever is left.
    """
    if notifications:
        background.add_task(deliver, [n.id for n in notifications])


async def deliver_due(_: dict[str, Any]) -> None:
    """Worker cron: everything not yet accepted by FCM and due for an attempt."""
    while await deliver() == _BATCH:
        pass


async def _claim(session: AsyncSession, only: list[UUID] | None) -> list[UUID]:
    """Take the most urgent rows, counting the attempt before it is made."""
    now = utcnow()
    due = (
        select(Notification.id)
        .where(
            Notification.pushed_at.is_(None),
            Notification.read_at.is_(None),
            Notification.push_attempts < _MAX_ATTEMPTS,
            Notification.created_at > now - _PUSH_WINDOW,
            or_(Notification.push_after.is_(None), Notification.push_after <= now),
            exists().where(DeviceToken.user_id == Notification.user_id),
        )
        .order_by(
            case({"critical": 0, "high": 1}, value=Notification.severity, else_=2),
            Notification.created_at,
        )
        .limit(_BATCH)
        .with_for_update(skip_locked=True)
    )
    if only is not None:
        due = due.where(Notification.id.in_(only))
    ids = list((await session.execute(due)).scalars())
    await session.execute(
        update(Notification)
        .where(Notification.id.in_(ids))
        .values(push_attempts=Notification.push_attempts + 1, push_after=now + _LEASE)
    )
    await session.commit()
    return ids


async def deliver(only: list[UUID] | None = None) -> int:
    """Send what is due and return how many rows were taken."""
    from app.db.session import get_async_session

    account = fcm.service_account()
    if account is None:
        log.info("push.not_configured")
        return 0
    async with get_async_session() as session, httpx.AsyncClient(timeout=10) as client:
        ids = await _claim(session, only)
        rows = await session.execute(
            select(Notification, DeviceToken.token)
            .join(DeviceToken, DeviceToken.user_id == Notification.user_id)
            .where(Notification.id.in_(ids))
        )
        for note, token in rows.all():
            result = await fcm.send(
                client,
                account,
                token,
                title=note.title,
                body=note.body,
                channel="critical_alerts" if note.severity == "critical" else "farm_updates",
                data={
                    "notification_id": str(note.id),
                    "kind": note.kind,
                    "pond_id": str(note.pond_id or ""),
                    "entity_id": str(note.entity_id or ""),
                },
            )
            if result is fcm.PushResult.SENT:
                note.pushed_at = utcnow()
                if note.kind == "alert":
                    await session.execute(
                        update(Alert).where(Alert.id == note.entity_id).values(fcm_sent=True)
                    )
            elif result is fcm.PushResult.UNREGISTERED:
                await session.execute(delete(DeviceToken).where(DeviceToken.token == token))
            elif note.pushed_at is None:
                note.push_after = utcnow() + timedelta(minutes=2**note.push_attempts)
            # Per message, so a crash does not send the whole batch again.
            await session.commit()
        return len(ids)
