"""Pond-level access: farmers reach only their own ponds, staff only their own district."""

from __future__ import annotations

from typing import TYPE_CHECKING

from fastapi import HTTPException, status
from sqlalchemy import select

from app.core import rbac
from app.db.models.pond import Pond

if TYPE_CHECKING:
    from uuid import UUID

    from sqlalchemy.ext.asyncio import AsyncSession

    from app.deps import TokenPayload


async def ensure_pond_access(session: AsyncSession, user: TokenPayload, pond_id: UUID) -> None:
    """Raise 403 unless the caller may see this pond.

    Admin is unrestricted. A missing pond is left to the handler, which answers 404.
    """
    if user.role == "admin":
        return
    if user.role != "staff":
        rbac.require_pond_scope(user.pond_ids, pond_id)
        return
    district = (
        await session.execute(select(Pond.district).where(Pond.id == pond_id))
    ).scalar_one_or_none()
    if district is None and not await _pond_exists(session, pond_id):
        return
    if user.district is None or district != user.district:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="This pond is outside your district.",
        )


async def _pond_exists(session: AsyncSession, pond_id: UUID) -> bool:
    found = await session.execute(select(Pond.id).where(Pond.id == pond_id))
    return found.scalar_one_or_none() is not None
