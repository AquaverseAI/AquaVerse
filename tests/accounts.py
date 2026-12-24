"""Access tokens for tests, each backed by a real account and open session.

The API checks both on every request, so a token alone is worth nothing. This
keeps the call synchronous: `sign` notes the account, and the test clients
write it to the database before they send the next request.
"""

from __future__ import annotations

from datetime import timedelta
from typing import TYPE_CHECKING, Any
from uuid import UUID, uuid4

from sqlalchemy.dialects.postgresql import insert

from app.core.security import create_access_token as _sign
from app.core.timezones import utcnow
from app.db.models.auth_session import AuthSession
from app.db.models.user import User

if TYPE_CHECKING:
    from httpx import Request

_pending: list[tuple[UUID, UUID, str, str | None]] = []


def create_access_token(sub: str, role: str, district: str | None = None) -> str:
    session_id = uuid4()
    _pending.append((session_id, UUID(sub), role, district))
    return _sign(sub=sub, session_id=str(session_id), role=role, district=district)


async def save_accounts(_: Request) -> None:
    """httpx request hook."""
    from app.db.session import get_async_session

    if not _pending:
        return
    async with get_async_session() as db:
        for session_id, user_id, role, district in _pending:
            scope: dict[str, Any] = {"role": role, "district": district}
            await db.execute(
                insert(User)
                .values(id=user_id, name="", is_active=True, **scope)
                .on_conflict_do_update(index_elements=[User.id], set_=scope)
            )
            await db.execute(
                insert(AuthSession).values(
                    id=session_id,
                    user_id=user_id,
                    nonce="test",
                    counter=0,
                    expires_at=utcnow() + timedelta(hours=1),
                )
            )
        await db.commit()
    _pending.clear()
