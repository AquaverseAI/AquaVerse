"""The one place that decides who may see or act on a pond.

Ownership and district are read from the database, not from token claims: a
`pond_ids` claim goes stale as soon as a farmer adds a pond.
"""

from __future__ import annotations

from typing import TYPE_CHECKING
from uuid import UUID

from fastapi import HTTPException, status
from sqlalchemy import false, true

from app.db.models.pond import Pond

if TYPE_CHECKING:
    from sqlalchemy import ColumnElement
    from sqlalchemy.ext.asyncio import AsyncSession

    from app.deps import TokenPayload

_DENIED = "You do not have access to this pond."


def user_uuid(user: TokenPayload) -> UUID:
    try:
        return UUID(user.sub)
    except ValueError as exc:
        raise HTTPException(
            status.HTTP_400_BAD_REQUEST, detail="Token 'sub' claim is not a valid UUID."
        ) from exc


def visible_ponds(user: TokenPayload) -> ColumnElement[bool]:
    """WHERE clause over `Pond` limiting a query to what `user` may see."""
    if user.role == "admin":
        return true()
    if user.role == "staff":
        return Pond.district == user.district if user.district else false()
    return Pond.owner_user_id == user_uuid(user)


async def authorize_pond(session: AsyncSession, user: TokenPayload, pond_id: UUID) -> Pond:
    """Return the pond, or raise.

    Farmers get 403 for a pond that does not exist too, so ids cannot be probed.
    """
    pond = await session.get(Pond, pond_id)
    if user.role not in ("staff", "admin"):
        if pond is None or pond.owner_user_id != user_uuid(user):
            raise HTTPException(status.HTTP_403_FORBIDDEN, detail=_DENIED)
    elif pond is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="Pond not found")
    elif user.role == "staff" and (user.district is None or pond.district != user.district):
        raise HTTPException(status.HTTP_403_FORBIDDEN, detail=_DENIED)
    return pond
