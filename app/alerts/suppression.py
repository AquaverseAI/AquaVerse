"""
Blind-state suppression logic.

RULE: Suppression is ALWAYS visible on the response payload — never silent.
`AlertOut.suppressed`/`suppression_reason` must be populated from this
module's output, not defaulted to `False`/`None`.

A pond is "blind" for a parameter when its newest measurement of that
parameter is older than `Settings.alert_stale_threshold_hours`, or there is
none. A newer row that did not measure it (a note, or a sensor without an
oxygen probe) does not help. In that state we cannot tell a recovered pond from
one nobody is measuring, so an alert raised on old data is marked suppressed,
and still returned to the client with the reason attached.
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime
from typing import TYPE_CHECKING
from uuid import UUID

from sqlalchemy import select

from app.config import get_settings
from app.db.models.log import OXYGEN, Log

if TYPE_CHECKING:
    from sqlalchemy.ext.asyncio import AsyncSession


_NAMES = {OXYGEN: "oxygen", "ammonia_nh3_mgl": "ammonia", "ph": "pH"}


@dataclass(frozen=True)
class BlindStateResult:
    suppressed: bool
    suppression_reason: str | None
    last_log_at: datetime | None


async def check_blind_state(
    session: AsyncSession,
    pond_id: UUID,
    now: datetime,
    stale_threshold_hours: int | None = None,
    parameter: str = OXYGEN,
) -> BlindStateResult:
    """Return whether nobody currently knows this pond's `parameter`."""
    threshold_hours = (
        stale_threshold_hours
        if stale_threshold_hours is not None
        else get_settings().alert_stale_threshold_hours
    )

    name = _NAMES.get(parameter, parameter)
    stmt = (
        select(Log.recorded_at)
        .where(
            Log.pond_id == pond_id,
            getattr(Log, parameter).is_not(None),
            Log.recorded_at <= now,
        )
        .order_by(Log.recorded_at.desc())
    )
    result = await session.execute(stmt.limit(1))
    last_log_at = result.scalar_one_or_none()

    if last_log_at is None:
        return BlindStateResult(
            suppressed=True,
            suppression_reason=f"No {name} reading has been recorded for this pond yet.",
            last_log_at=None,
        )

    age_hours = (now - last_log_at).total_seconds() / 3600.0
    if age_hours > threshold_hours:
        return BlindStateResult(
            suppressed=True,
            suppression_reason=(
                f"The last {name} reading is {age_hours:.1f}h old "
                f"(limit {threshold_hours}h), so the current state is unknown."
            ),
            last_log_at=last_log_at,
        )

    return BlindStateResult(suppressed=False, suppression_reason=None, last_log_at=last_log_at)
