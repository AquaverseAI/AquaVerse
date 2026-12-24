"""Exactly-once handling for writes replayed by the mobile outbox."""

from __future__ import annotations

from typing import TYPE_CHECKING
from uuid import UUID

from fastapi import HTTPException, status
from sqlalchemy import select
from sqlalchemy.dialects.postgresql import insert

from app.db.models.client_operation import ClientOperation

if TYPE_CHECKING:
    from sqlalchemy.ext.asyncio import AsyncSession


async def claim_client_id(
    session: AsyncSession, user_id: UUID, client_id: str | None, entity_type: str, entity_id: UUID
) -> UUID | None:
    """Reserve `client_id` for `entity_id` in the caller's transaction.

    Returns None when the caller should create the entity, or the id of the
    entity an earlier delivery already created. A concurrent duplicate blocks
    on the primary key until the first transaction finishes.
    """
    if client_id is None:
        return None
    claimed = await session.execute(
        insert(ClientOperation)
        .values(user_id=user_id, client_id=client_id, entity_type=entity_type, entity_id=entity_id)
        .on_conflict_do_nothing()
        .returning(ClientOperation.entity_id)
    )
    if claimed.scalar_one_or_none() is not None:
        return None
    existing = (
        await session.execute(
            select(ClientOperation).where(
                ClientOperation.user_id == user_id, ClientOperation.client_id == client_id
            )
        )
    ).scalar_one()
    if existing.entity_type != entity_type:
        raise HTTPException(
            status.HTTP_409_CONFLICT, detail="client id was already used for another record type"
        )
    return existing.entity_id
