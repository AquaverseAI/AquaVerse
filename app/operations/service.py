"""Pond summaries: the single source for the status every client screen shows."""

from __future__ import annotations

from collections import defaultdict
from collections.abc import Sequence
from datetime import datetime, timedelta
from typing import TYPE_CHECKING, Any, Literal
from uuid import UUID

from sqlalchemy import func, select

from app.alerts.rules import evaluate_thresholds
from app.core.timezones import utcnow
from app.db.models.alert import Alert
from app.db.models.log import MEASUREMENTS, Log
from app.db.models.operations import FeedingRecord, MortalityRecord
from app.db.models.pond import Pond
from app.db.models.user import User
from app.ml_inference.numeric.m2_risk_engine import STALE_LOG_THRESHOLD_HOURS
from app.ml_inference.router import assess_ponds
from app.ml_inference.schemas import PondOut, RiskOut
from app.operations.schemas import CropOut, PondSummary, Reading, RiskSummary

if TYPE_CHECKING:
    from sqlalchemy.ext.asyncio import AsyncSession

    from app.deps import TokenPayload

Status = Literal["good", "watch", "critical", "unknown"]

_LATEST_WINDOW = timedelta(days=7)
_FRESH_FOR = timedelta(hours=STALE_LOG_THRESHOLD_HOURS)

# Worst first, for ordering and for rolling ponds up to a farm.
STATUS_ORDER: dict[Status, int] = {"critical": 0, "watch": 1, "unknown": 2, "good": 3}


def latest_readings(logs: Sequence[Log]) -> dict[str, Reading]:
    """Most recent non-null value per parameter. `logs` must be newest first."""
    latest: dict[str, Reading] = {}
    for entry in logs:
        for field in MEASUREMENTS:
            value = getattr(entry, field)
            if value is not None and field not in latest:
                latest[field] = Reading(
                    value=value, recorded_at=entry.recorded_at, source=entry.source
                )
    return latest


def summarize_risk(risk: RiskOut) -> RiskSummary:
    if risk.suppressed:
        return RiskSummary(
            unavailable_reason=risk.suppression_reason,
            missing_inputs=risk.missing_inputs,
            model_version=risk.model_version,
        )
    rising = [c for c in risk.shap_contributions if c.direction == "increases_risk"]
    rising.sort(key=lambda c: abs(c.shap_value), reverse=True)
    return RiskSummary(
        score=risk.risk_score,
        level=risk.risk_level,
        missing_inputs=risk.missing_inputs,
        top_factors=[c.feature for c in rising[:3]],
        model_version=risk.model_version,
    )


def current_severities(latest: dict[str, Reading], species: str | None, now: datetime) -> list[str]:
    """What is wrong in the water by its current readings. An alert that somebody
    marked as seen leaves the list, but the pond is not good until the water is."""
    current = {k: r.value for k, r in latest.items() if now - r.recorded_at <= _FRESH_FOR}
    return [c.severity for c in evaluate_thresholds(Log(**current), species)]


def derive_status(is_stale: bool, risk: RiskSummary, alert_severities: Sequence[str]) -> Status:
    """A known problem outranks missing data; missing data is never 'good'."""
    if "critical" in alert_severities or risk.level == "critical":
        return "critical"
    if "high" in alert_severities or risk.level in ("high", "medium"):
        return "watch"
    if is_stale or risk.score is None:
        return "unknown"
    return "watch" if alert_severities else "good"


async def summarize_visible(
    session: AsyncSession, user: TokenPayload, pond_ids: Sequence[UUID] | None = None
) -> list[PondSummary]:
    """Worst first. The number of queries does not grow with the number of
    ponds, but every pond is scored in this process: precompute risk before
    scaling past a few hundred ponds."""
    from app.core.pond_access import visible_ponds

    stmt = (
        select(Pond, User)
        .outerjoin(User, User.id == Pond.owner_user_id)
        .where(visible_ponds(user))
        .order_by(Pond.name)
    )
    if pond_ids is not None:
        stmt = stmt.where(Pond.id.in_(pond_ids))
    rows = (await session.execute(stmt)).all()
    ids = [pond.id for pond, _ in rows]
    now = utcnow()
    week_ago = now - timedelta(days=7)

    states = await assess_ponds(session, [pond for pond, _ in rows], now)
    severities: defaultdict[UUID, list[str]] = defaultdict(list)
    open_alerts = await session.execute(
        select(Alert.pond_id, Alert.severity).where(
            Alert.pond_id.in_(ids), Alert.acked.is_(False), Alert.suppressed.is_(False)
        )
    )
    for pond_id, severity in open_alerts:
        severities[pond_id].append(severity)

    # A pond without rows is absent, which is what "nothing recorded" should be.
    async def week_total(
        model: type[FeedingRecord] | type[MortalityRecord],
        column: Any,  # noqa: ANN401
    ) -> dict[UUID, Any]:
        totals = await session.execute(
            select(model.pond_id, func.sum(column))
            .where(model.pond_id.in_(ids), model.recorded_at.between(week_ago, now))
            .group_by(model.pond_id)
        )
        return {row[0]: row[1] for row in totals}

    feed = await week_total(FeedingRecord, FeedingRecord.quantity_kg)
    deaths = await week_total(MortalityRecord, MortalityRecord.count)

    include_phone = user.role in ("staff", "admin")
    summaries = []
    for pond, owner in rows:
        state = states[pond.id]
        risk = summarize_risk(state.risk.risk_out)
        latest = latest_readings(
            [e for e in reversed(state.logs) if e.recorded_at >= now - _LATEST_WINDOW]
        )
        summaries.append(
            PondSummary(
                pond=PondOut.model_validate(pond, from_attributes=True),
                owner_name=(owner.name or None) if owner else None,
                owner_phone=owner.phone if owner and include_phone else None,
                crop=CropOut.model_validate(state.crop) if state.crop else None,
                status=derive_status(
                    state.risk.is_stale,
                    risk,
                    [*severities[pond.id], *current_severities(latest, pond.species, now)],
                ),
                latest=latest,
                last_reading_at=state.risk.last_log_at,
                is_stale=state.risk.is_stale,
                stale_reason=state.risk.stale_reason,
                has_simulated_data=any(r.source == "simulated" for r in latest.values()),
                risk=risk,
                open_alerts=len(severities[pond.id]),
                feed_kg_7d=round(feed[pond.id], 2) if pond.id in feed else None,
                deaths_7d=deaths.get(pond.id),
            )
        )
    summaries.sort(key=lambda s: (STATUS_ORDER[s.status], -(s.risk.score or 0)))
    return summaries
