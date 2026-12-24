"""Which crop a record belongs to."""

from __future__ import annotations

from typing import TYPE_CHECKING
from uuid import UUID

from sqlalchemy import select

from app.core.timezones import KOLKATA_TZ
from app.db.models.crop import Crop

if TYPE_CHECKING:
    from datetime import datetime

    from sqlalchemy.ext.asyncio import AsyncSession


async def active_crop_id(session: AsyncSession, pond_id: UUID) -> UUID | None:
    stmt = select(Crop.id).where(Crop.pond_id == pond_id, Crop.status == "active").limit(1)
    return (await session.execute(stmt)).scalar_one_or_none()


async def crop_id_at(session: AsyncSession, pond_id: UUID, at: datetime) -> UUID | None:
    """The crop in the pond when something happened, not when it was uploaded.

    Crops carry dates, not times, so a day on which one crop was harvested and
    the next one stocked belongs to the new crop.
    """
    day = at.astimezone(KOLKATA_TZ).date()
    crops = await session.execute(
        select(Crop)
        .where(Crop.pond_id == pond_id, Crop.stocking_date <= day)
        .order_by(Crop.stocking_date.desc(), Crop.created_at.desc())
    )
    for crop in crops.scalars():
        if crop.status == "active":
            return crop.id
        # Crops closed before an end date was always stored.
        ended = crop.actual_harvest_date or crop.updated_at.astimezone(KOLKATA_TZ).date()
        if day <= ended:
            return crop.id
    return None
