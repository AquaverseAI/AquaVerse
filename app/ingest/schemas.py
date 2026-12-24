"""Ingest — Pydantic v2 schemas for logs and media endpoints."""

from __future__ import annotations

from datetime import datetime, timedelta
from typing import Annotated, Literal, Self
from uuid import UUID

from pydantic import (
    AfterValidator,
    AwareDatetime,
    BaseModel,
    ConfigDict,
    Field,
    model_validator,
)

from app.core.timezones import utcnow
from app.db.models.log import MEASUREMENTS

_CLOCK_SKEW = timedelta(minutes=10)


def _already_happened(at: datetime) -> datetime:
    """Tolerate a clock that is a little fast; a later time would make the
    entry look like the newest one until then."""
    now = utcnow()
    if at > now + _CLOCK_SKEW:
        raise ValueError("This time is in the future. Check the clock on the device.")
    return min(at, now)


RecordedAt = Annotated[AwareDatetime, AfterValidator(_already_happened)]


# ---------------------------------------------------------------------------
# Log (water quality measurement)
# ---------------------------------------------------------------------------
class LogIn(BaseModel):
    # An unrecognised reading must be an error, never silently dropped.
    model_config = ConfigDict(extra="forbid")

    pond_id: UUID
    recorded_at: RecordedAt = Field(..., description="ISO 8601 with timezone offset")
    client_log_id: str | None = Field(
        default=None,
        description=(
            "Client-generated idempotency key. Replays with the same key return "
            "the original record with HTTP 200 instead of creating a duplicate."
        ),
        max_length=200,
    )
    temperature_c: float | None = Field(default=None, ge=0, le=50)
    dissolved_oxygen_mgl: float | None = Field(default=None, ge=0, le=30)
    ph: float | None = Field(default=None, ge=0, le=14)
    salinity_ppt: float | None = Field(default=None, ge=0, le=60)
    ammonia_nh3_mgl: float | None = Field(default=None, ge=0)
    turbidity_ntu: float | None = Field(default=None, ge=0)
    nitrite_mgl: float | None = Field(default=None, ge=0)
    nitrate_mgl: float | None = Field(default=None, ge=0)
    alkalinity_mgl: float | None = Field(default=None, ge=0)
    hardness_mgl: float | None = Field(default=None, ge=0)
    notes: str | None = Field(default=None, max_length=1000)

    @model_validator(mode="after")
    def says_something(self) -> Self:
        """A note alone is an observation; it never counts as a fresh reading."""
        measured = any(getattr(self, name) is not None for name in MEASUREMENTS)
        if not measured and not (self.notes and self.notes.strip()):
            raise ValueError("Enter at least one measurement or a note.")
        return self


class LogOut(BaseModel):
    id: UUID
    pond_id: UUID
    recorded_at: datetime
    temperature_c: float | None = None
    dissolved_oxygen_mgl: float | None = None
    ph: float | None = None
    salinity_ppt: float | None = None
    ammonia_nh3_mgl: float | None = None
    turbidity_ntu: float | None = None
    nitrite_mgl: float | None = None
    nitrate_mgl: float | None = None
    alkalinity_mgl: float | None = None
    hardness_mgl: float | None = None
    air_temperature_c: float | None = None
    humidity_pct: float | None = None
    source: str
    notes: str | None = None
    client_log_id: str | None = None
    created_at: datetime


# ---------------------------------------------------------------------------
# Sensor ingest (IoT device webhook — raw pond sensor unit push)
# ---------------------------------------------------------------------------
class SensorIngestIn(BaseModel):
    """Raw payload shape as pushed by the pond sensor unit's firmware.

    Field names intentionally mirror the device's own JSON keys (not the
    `_c` / `_mgl` / `_ntu`-suffixed DB column names used elsewhere in this
    module) — this schema accepts exactly what the hardware already sends,
    no firmware changes required.

    A unit with more probes adds their keys. A unit without one must leave the
    key out: 0 is a measurement, and 0 mg/L of oxygen raises a critical alert.
    """

    ph: float = Field(..., ge=0, le=14)
    air_temperature: float = Field(..., ge=-10, le=60, description="Ambient air temperature, °C")
    humidity: float = Field(..., ge=0, le=100, description="Relative humidity, %")
    water_temperature: float = Field(..., ge=0, le=45, description="Water temperature, °C")
    turbidity: float = Field(..., ge=0, description="Turbidity, NTU")
    dissolved_oxygen: float | None = Field(
        default=None, ge=0, le=30, description="Dissolved oxygen, mg/L. Omit without a probe."
    )
    salinity: float | None = Field(
        default=None, ge=0, le=60, description="Salinity, ppt. Omit without a probe."
    )
    ammonia: float | None = Field(
        default=None, ge=0, description="Ammonia as NH3, mg/L. Omit without a probe."
    )
    recorded_at: RecordedAt | None = Field(
        default=None, description="When it was measured. Defaults to the time of receipt."
    )
    event_id: str | None = Field(
        default=None,
        min_length=1,
        max_length=200,
        description="Unique per reading of this device. Sending it again changes nothing.",
    )


class SensorIngestOut(BaseModel):
    id: UUID
    pond_id: UUID
    recorded_at: datetime
    ph: float | None = None
    air_temperature_c: float | None = None
    humidity_pct: float | None = None
    water_temperature_c: float | None = None
    turbidity_ntu: float | None = None
    dissolved_oxygen_mgl: float | None = None
    salinity_ppt: float | None = None
    ammonia_nh3_mgl: float | None = None
    source: str


# ---------------------------------------------------------------------------
# Media
# ---------------------------------------------------------------------------
class MediaUploadUrlIn(BaseModel):
    pond_id: UUID
    id: UUID | None = Field(
        default=None, description="Client-made id of the photo. Retries with it never duplicate."
    )
    filename: str = Field(..., max_length=500)
    mime_type: Literal["image/jpeg", "image/png", "image/webp"]
    size_bytes: int = Field(..., ge=1)
    client_log_id: str | None = Field(default=None, max_length=200)
    taken_at: RecordedAt | None = Field(
        default=None, description="When it was taken. Defaults to the time of upload."
    )


class MediaUploadUrlOut(BaseModel):
    media_id: UUID
    status: Literal["pending", "committed"]
    upload_url: str | None = Field(
        default=None, description="Presigned S3/R2 PUT URL; null when already committed"
    )
    expires_at: datetime | None = None


class MediaCommitIn(BaseModel):
    pond_id: UUID
    client_log_id: str | None = Field(default=None, max_length=200)


class MediaOut(BaseModel):
    media_id: UUID
    pond_id: UUID
    filename: str
    mime_type: str
    size_bytes: int | None = None
    status: str  # pending | committed | failed
    created_at: datetime


class Reading(BaseModel):
    value: float
    recorded_at: datetime
    source: str = Field(..., description="manual | sensor | import | simulated")


class PhotoOut(BaseModel):
    media_id: UUID
    pond_id: UUID
    taken_at: datetime
    url: str = Field(description="Presigned link to the photo. Ask again after `url_expires_at`.")
    url_expires_at: datetime
    readings: dict[str, Reading] = Field(
        description="Newest value of each measurement in the 4 hours before the photo. Empty when "
        "nothing was measured then. These come from the pond's sensors, not from the photo."
    )
