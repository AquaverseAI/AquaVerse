"""Contracts used by the mobile app for daily operations and field work."""

from __future__ import annotations

from datetime import date, datetime
from typing import Literal
from uuid import UUID

from pydantic import AwareDatetime, BaseModel, ConfigDict, Field

from app.advisory.schemas import AdvisoryOut
from app.alerts.schemas import AlertOut
from app.ingest.schemas import LogOut, Reading, RecordedAt
from app.ml_inference.schemas import PondOut


class _In(BaseModel):
    model_config = ConfigDict(extra="forbid")


class _Out(BaseModel):
    model_config = ConfigDict(from_attributes=True)


ClientId = Field(default=None, max_length=200, description="Outbox idempotency key")


# --- ponds and crops -------------------------------------------------------
class PondCreateIn(_In):
    id: UUID | None = Field(
        default=None, description="Client-generated, so offline records can refer to the pond"
    )
    name: str = Field(..., min_length=1, max_length=200)
    species: str | None = Field(default=None, max_length=100)
    area_hectares: float | None = Field(default=None, gt=0, le=1000)
    depth_meters: float | None = Field(default=None, gt=0, le=20)
    village: str | None = Field(default=None, max_length=200)
    taluk: str | None = Field(default=None, max_length=100)
    notes: str | None = Field(default=None, max_length=2000)


class PondUpdateIn(_In):
    name: str | None = Field(default=None, min_length=1, max_length=200)
    species: str | None = Field(default=None, max_length=100)
    area_hectares: float | None = Field(default=None, gt=0, le=1000)
    depth_meters: float | None = Field(default=None, gt=0, le=20)
    village: str | None = Field(default=None, max_length=200)
    taluk: str | None = Field(default=None, max_length=100)
    notes: str | None = Field(default=None, max_length=2000)


class CropCreateIn(_In):
    id: UUID | None = None
    species: str = Field(..., min_length=1, max_length=100)
    stocking_date: date
    post_larvae_count: int | None = Field(default=None, gt=0)
    target_harvest_date: date | None = None
    feed_brand: str | None = Field(default=None, max_length=200)


class CropUpdateIn(_In):
    status: Literal["harvested", "failed"] | None = None
    actual_harvest_date: date | None = None
    target_harvest_date: date | None = None
    feed_brand: str | None = Field(default=None, max_length=200)


class CropOut(_Out):
    id: UUID
    pond_id: UUID
    species: str
    stocking_date: date
    post_larvae_count: int | None = None
    target_harvest_date: date | None = None
    actual_harvest_date: date | None = None
    status: str
    feed_brand: str | None = None
    updated_at: datetime


# --- feeding and mortality -------------------------------------------------
class FeedingIn(_In):
    pond_id: UUID
    recorded_at: RecordedAt
    quantity_kg: float = Field(..., ge=0, le=20000)
    feed_type: str | None = Field(default=None, max_length=200)
    tray_status: Literal["empty", "partial", "full"] | None = None
    notes: str | None = Field(default=None, max_length=1000)
    client_id: str | None = ClientId


class FeedingOut(_Out):
    id: UUID
    pond_id: UUID
    recorded_at: datetime
    quantity_kg: float
    feed_type: str | None = None
    tray_status: str | None = None
    notes: str | None = None
    source: str
    client_id: str | None = None


class MortalityIn(_In):
    pond_id: UUID
    recorded_at: RecordedAt
    count: int = Field(..., ge=0, le=10_000_000)
    signs: str | None = Field(default=None, max_length=1000)
    notes: str | None = Field(default=None, max_length=1000)
    client_id: str | None = ClientId


class MortalityOut(_Out):
    id: UUID
    pond_id: UUID
    recorded_at: datetime
    count: int
    signs: str | None = None
    notes: str | None = None
    source: str
    client_id: str | None = None


# --- visits and interventions ----------------------------------------------
class VisitIn(_In):
    id: UUID | None = None
    pond_id: UUID
    scheduled_for: AwareDatetime
    purpose: str | None = Field(default=None, max_length=2000)
    client_id: str | None = ClientId


class VisitUpdateIn(_In):
    status: Literal["planned", "completed", "cancelled"] | None = None
    scheduled_for: AwareDatetime | None = None
    completed_at: RecordedAt | None = None
    purpose: str | None = Field(default=None, max_length=2000)
    observations: str | None = Field(default=None, max_length=5000)
    recommendations: str | None = Field(default=None, max_length=5000)
    measurements: dict[str, float] | None = None
    follow_up_on: date | None = None
    base_updated_at: AwareDatetime | None = Field(
        default=None, description="Version the edit was made against; a newer server copy gives 409"
    )


class VisitOut(_Out):
    id: UUID
    pond_id: UUID
    officer_id: UUID
    status: str
    scheduled_for: datetime
    completed_at: datetime | None = None
    purpose: str | None = None
    observations: str | None = None
    recommendations: str | None = None
    measurements: dict[str, float] | None = None
    follow_up_on: date | None = None
    updated_at: datetime


class InterventionIn(_In):
    id: UUID | None = None
    pond_id: UUID
    visit_id: UUID | None = None
    kind: Literal["aeration", "feeding", "water_exchange", "sampling", "other"]
    instructions: str = Field(..., min_length=1, max_length=2000)
    due_at: AwareDatetime | None = None
    client_id: str | None = ClientId


class InterventionResolveIn(_In):
    status: Literal["done", "declined"]
    outcome_note: str | None = Field(default=None, max_length=2000)


class InterventionOut(_Out):
    id: UUID
    pond_id: UUID
    visit_id: UUID | None = None
    officer_id: UUID
    kind: str
    instructions: str
    due_at: datetime | None = None
    status: str
    outcome_note: str | None = None
    resolved_at: datetime | None = None
    updated_at: datetime


# --- notifications ---------------------------------------------------------
class DeviceIn(_In):
    token: str = Field(..., min_length=10, max_length=512)
    platform: Literal["android", "ios"]


class NotificationOut(_Out):
    id: UUID
    kind: str
    severity: str | None = None
    title: str
    body: str
    pond_id: UUID | None = None
    entity_id: UUID | None = None
    read_at: datetime | None = None
    pushed_at: datetime | None = Field(
        None, description="Set once push delivery was accepted; until then the app shows it itself"
    )
    created_at: datetime


# --- summaries and sync ----------------------------------------------------
class RiskSummary(BaseModel):
    score: float | None = Field(None, description="Null whenever the score is not trustworthy")
    level: str | None = None
    unavailable_reason: str | None = None
    missing_inputs: list[str] = []
    top_factors: list[str] = []
    model_version: str | None = None


class PondSummary(BaseModel):
    pond: PondOut
    owner_name: str | None = None
    owner_phone: str | None = Field(None, description="Only for officers of the pond's district")
    crop: CropOut | None = None
    status: Literal["good", "watch", "critical", "unknown"]
    latest: dict[str, Reading]
    last_reading_at: datetime | None = None
    is_stale: bool
    stale_reason: str | None = None
    has_simulated_data: bool
    risk: RiskSummary
    open_alerts: int
    feed_kg_7d: float | None = Field(None, description="Null when no feeding was recorded")
    deaths_7d: int | None = Field(None, description="Null when no mortality check was recorded")


class SyncOut(BaseModel):
    ponds: list[PondSummary] | None = Field(
        None, description="Every visible pond, on the last page only; null on the others"
    )
    logs: list[LogOut]
    feeding: list[FeedingOut]
    mortality: list[MortalityOut]
    alerts: list[AlertOut]
    visits: list[VisitOut]
    interventions: list[InterventionOut]
    notifications: list[NotificationOut]
    advisories: list[AdvisoryOut]
    next_since: datetime
    has_more: bool


class OfficerOverview(BaseModel):
    district: str | None
    farmers: int
    ponds: int
    status_counts: dict[str, int]
    open_critical_alerts: int
    visits_today: int
    overdue_visits: int
    open_interventions: int


class FarmOut(BaseModel):
    farmer_id: UUID
    farmer_name: str | None
    phone: str | None
    village: str | None
    ponds: int
    worst_status: Literal["good", "watch", "critical", "unknown"]
    open_alerts: int
    last_reading_at: datetime | None
