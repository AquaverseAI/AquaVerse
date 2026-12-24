"""Digital Twin — Pydantic v2 schemas.

RULE: every value says where it came from. A value nobody measured recently is
null and "unavailable"; only a demo environment fills it in, as "simulated".
"""

from __future__ import annotations

from datetime import datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, Field

Provenance = Literal["recorded", "simulated", "unavailable"]


class StateVector(BaseModel):
    """Current state of the digital twin for a pond."""

    pond_id: UUID
    as_of: datetime
    temperature_c: float | None = None
    dissolved_oxygen_mgl: float | None = None
    ph: float | None = None
    salinity_ppt: float | None = None
    ammonia_nh3_mgl: float | None = None
    turbidity_ntu: float | None = None
    biomass_kg_estimated: float | None = None
    fcr_estimated: float | None = None  # feed conversion ratio
    sources: dict[str, Provenance] = Field(
        ...,
        description=(
            "Per value above: `recorded` (a person or sensor measured it), `simulated` (model "
            "output or demo data, never an observation) or `unavailable` (null)."
        ),
    )
    recorded_at: dict[str, datetime] = Field(
        default_factory=dict, description="When each recorded value was measured"
    )
    # Suppression — always visible
    suppressed: bool = Field(
        ...,
        description=("True if the state vector is in blind state. Always surfaced — never hidden."),
    )
    suppression_reason: str | None = None


class WhatIfScenario(BaseModel):
    """What-if simulation inputs."""

    delta_temperature_c: float | None = Field(default=None, ge=-10, le=10)
    delta_dissolved_oxygen_mgl: float | None = Field(default=None, ge=-10, le=10)
    delta_salinity_ppt: float | None = Field(default=None, ge=-20, le=20)
    delta_feed_rate_pct: float | None = Field(default=None, ge=-100, le=200)
    horizon_hours: int = Field(default=24, ge=1, le=168)


class WhatIfOut(BaseModel):
    """Simulated state after applying the scenario."""

    pond_id: UUID
    scenario: WhatIfScenario
    simulated_state: StateVector
    risk_delta: float = Field(
        ...,
        description="Change in risk score relative to current baseline (positive = more risk)",
    )
    generated_at: datetime
