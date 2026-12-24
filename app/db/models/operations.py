"""Daily farm operations and extension-officer field work."""

from __future__ import annotations

import uuid
from datetime import date, datetime

from sqlalchemy import CheckConstraint, Date, DateTime, Float, ForeignKey, Integer, String, Text
from sqlalchemy.dialects.postgresql import JSONB, UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base import Base, TimestampMixin, UUIDPrimaryKeyMixin


def _pond_fk() -> Mapped[uuid.UUID]:
    return mapped_column(
        UUID(as_uuid=True), ForeignKey("ponds.id", ondelete="CASCADE"), nullable=False, index=True
    )


def _crop_fk() -> Mapped[uuid.UUID | None]:
    return mapped_column(UUID(as_uuid=True), ForeignKey("crops.id", ondelete="SET NULL"))


class FeedingRecord(Base, UUIDPrimaryKeyMixin, TimestampMixin):
    __tablename__ = "feeding_records"
    __table_args__ = (CheckConstraint("quantity_kg >= 0", name="ck_feeding_quantity"),)

    pond_id: Mapped[uuid.UUID] = _pond_fk()
    crop_id: Mapped[uuid.UUID | None] = _crop_fk()
    recorded_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False, index=True
    )
    recorded_by: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), nullable=False)
    quantity_kg: Mapped[float] = mapped_column(Float, nullable=False)
    feed_type: Mapped[str | None] = mapped_column(String(200))
    tray_status: Mapped[str | None] = mapped_column(String(20))  # empty | partial | full
    notes: Mapped[str | None] = mapped_column(Text)
    source: Mapped[str] = mapped_column(String(20), nullable=False, default="manual")
    client_id: Mapped[str | None] = mapped_column(String(200))


class MortalityRecord(Base, UUIDPrimaryKeyMixin, TimestampMixin):
    __tablename__ = "mortality_records"
    __table_args__ = (CheckConstraint("count >= 0", name="ck_mortality_count"),)

    pond_id: Mapped[uuid.UUID] = _pond_fk()
    crop_id: Mapped[uuid.UUID | None] = _crop_fk()
    recorded_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False, index=True
    )
    recorded_by: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), nullable=False)
    count: Mapped[int] = mapped_column(Integer, nullable=False)
    signs: Mapped[str | None] = mapped_column(Text)  # what the farmer saw; never a diagnosis
    notes: Mapped[str | None] = mapped_column(Text)
    source: Mapped[str] = mapped_column(String(20), nullable=False, default="manual")
    client_id: Mapped[str | None] = mapped_column(String(200))


class FieldVisit(Base, UUIDPrimaryKeyMixin, TimestampMixin):
    __tablename__ = "field_visits"

    pond_id: Mapped[uuid.UUID] = _pond_fk()
    officer_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id"), nullable=False, index=True
    )
    status: Mapped[str] = mapped_column(
        String(20), nullable=False, default="planned", index=True
    )  # planned | completed | cancelled
    scheduled_for: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    completed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    purpose: Mapped[str | None] = mapped_column(Text)
    observations: Mapped[str | None] = mapped_column(Text)
    recommendations: Mapped[str | None] = mapped_column(Text)
    measurements: Mapped[dict[str, float] | None] = mapped_column(JSONB)
    follow_up_on: Mapped[date | None] = mapped_column(Date)
    client_id: Mapped[str | None] = mapped_column(String(200))


class Intervention(Base, UUIDPrimaryKeyMixin, TimestampMixin):
    __tablename__ = "interventions"

    pond_id: Mapped[uuid.UUID] = _pond_fk()
    visit_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True), ForeignKey("field_visits.id", ondelete="SET NULL"), index=True
    )
    officer_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id"), nullable=False, index=True
    )
    kind: Mapped[str] = mapped_column(
        String(30), nullable=False
    )  # aeration | feeding | water_exchange | sampling | other
    instructions: Mapped[str] = mapped_column(Text, nullable=False)
    due_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    status: Mapped[str] = mapped_column(
        String(20), nullable=False, default="open", index=True
    )  # open | done | declined
    outcome_note: Mapped[str | None] = mapped_column(Text)
    resolved_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    resolved_by: Mapped[uuid.UUID | None] = mapped_column(UUID(as_uuid=True))
    client_id: Mapped[str | None] = mapped_column(String(200))
