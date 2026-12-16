"""Advisory — routers for /v1/reason (internal) and /v1/ask and /v1/advisories."""

from __future__ import annotations

from dataclasses import asdict
from datetime import datetime
from typing import TYPE_CHECKING
from uuid import UUID

from fastapi import APIRouter, Query, status
from pydantic import BaseModel
from sqlalchemy import and_, or_, select

from app.advisory.number_validator import validate_llm_output
from app.advisory.schemas import (
    AdvisoryOut,
    AskIn,
    AskOut,
    BroadcastIn,
    ReasonIn,
    ReasonOut,
)
from app.alerts import fanout
from app.core import rbac
from app.core.errors import NumberMismatchError
from app.core.idempotency import check_idempotency, store_idempotency
from app.core.pagination import CursorPage, clamp_limit, decode_keyset_cursor, encode_keyset_cursor
from app.core.timezones import utcnow
from app.db.models.advisory import Advisory
from app.deps import CurrentStaff, CurrentUser, DbSession, InternalOnly, RedisClient
from app.ml_inference.numeric.m3_engine import get_m3_engine_bundle

if TYPE_CHECKING:
    pass


router = APIRouter(tags=["Advisory"])

# Language → health phrasing template (never confident diagnosis)
_HEALTH_PHRASING = (
    "Observations are consistent with {condition}. "
    "Please confirm by {confirmation_method} before taking action."
)


# ---------------------------------------------------------------------------
# POST /v1/reason  — internal only
# ---------------------------------------------------------------------------
@router.post(
    "/reason",
    response_model=ReasonOut,
    status_code=status.HTTP_200_OK,
    summary="[INTERNAL] Generate a reasoned advisory from the LLM layer",
    description=(
        "Internal-only endpoint (requires X-Internal-Token header). "
        "The LLM output is validated by number_validator.py before being returned. "
        "Any numeral in the LLM response that was not present in the tool_call_payload "
        "causes rejection and regeneration (server-side, in the request path)."
    ),
)
async def reason(
    body: ReasonIn,
    _: InternalOnly,
) -> ReasonOut:
    """
    Phase 1: stub that demonstrates the validator is wired.
    Phase 4: replace stub LLM call with real vLLM multi-LoRA request.
    """
    now = utcnow()
    rejected_this_request = 0

    # Phase 1 stub: construct a safe explanation using ONLY values from tool_call_payload
    payload = body.tool_call_payload
    stub_explanation = (
        f"The pond risk score is {payload.risk_score:.2f} ({payload.risk_level} risk). "
        f"Chemistry component: {payload.components.get('chemistry', 0.0):.2f}. "
        f"This is consistent with early EMS/AHPND indicators — "
        f"confirm by water sample lab analysis before treatment."
    )

    # Validate: even the stub must pass the guardrail
    # (Phase 4: validate actual vLLM output here)
    try:
        validate_llm_output(
            stub_explanation,
            body.tool_call_payload.model_dump(),
        )
    except NumberMismatchError:
        rejected_this_request += 1
        raise

    return ReasonOut(
        pond_id=body.pond_id,
        adapter=body.adapter,
        explanation=stub_explanation,
        rejected_attempts_this_request=rejected_this_request,
        model_version="qwen3-8b-stub-v0.1",
        generated_at=now,
    )


# ---------------------------------------------------------------------------
# POST /v1/ask  — farmer-facing
# ---------------------------------------------------------------------------
@router.post(
    "/ask",
    response_model=AskOut,
    status_code=status.HTTP_200_OK,
    summary="Ask a question about your pond (farmer-facing)",
    description=(
        "Farmer-facing conversational Q&A. Routes through the full two-layer pipeline: "
        "quantitative scores are fetched first, then the reasoning layer generates an explanation "
        "using only those numbers. Rate-limited to 30 requests/minute."
    ),
)
async def ask(body: AskIn, user: CurrentUser) -> AskOut:
    """
    Calls the real M3 quantitative engine in-process (P0.3) — no network
    hop, no external service required. Narration is built from the engine's
    output only, then run through the same number_validator guardrail as
    POST /v1/reason before being returned.
    """
    if user.role not in ("staff", "admin"):
        rbac.require_pond_scope(user.pond_ids, body.pond_id)
    now = utcnow()
    rejected_this_request = 0

    # Construct static 28-field payload for the specific pond_id
    # to test integration before full DB aggregation is implemented
    # (real per-pond feature snapshot is P1.2/P1.3's job, not this one).
    bundle = get_m3_engine_bundle()
    snapshot = bundle.PondSnapshot(
        pond_id=str(body.pond_id),
        species_key="vannamei",
        doc=52,
        biomass_est_kg=12.3,
        alive_count=180,
        do_mg_l=2.74,
        tan_mg_l=0.15,
        ph=7.9,
        alkalinity_mg_l=140.0,
        water_temp_c=29.5,
        salinity_ppt=15.0,
        wind_mean_24h=3.2,
        solar_rad_24h=450.0,
        rain_48h_mm=0.0,
        night_do_min_3d_trend=-0.1,
        do_amplitude=2.1,
        stress_hours_lt3_24h=6.0,
        stress_hours_lt3_7d=14.0,
        tan_slope_3d=0.02,
        alkalinity_trend_7d=-1.5,
        feed_kg_7d_cum=8.4,
        fcr_running=1.3,
        management_quality=0.75,
        aerator_on=True,
        data_health_score=1.0,
        nh3_un_ionised=0.01,
        cum_feed_kg=8.4,
        feed_cost_per_kg_rs=90.0,
        market_price_per_kg_rs=350.0,
    )

    # Pure Python + LightGBM inference, ~5ms — fine to call inline here,
    # no thread pool needed.
    payload = bundle.engine.decide(snapshot)
    narration = bundle.payload_to_instruction(payload)

    try:
        validate_llm_output(narration, asdict(payload))
    except NumberMismatchError:
        rejected_this_request += 1
        raise

    return AskOut(
        pond_id=body.pond_id,
        question=body.question,
        answer=narration,
        language=body.language,
        tts_url=None,
        generated_at=now,
        rejected_attempts_this_request=rejected_this_request,
    )


# ---------------------------------------------------------------------------
# GET /v1/advisories
# ---------------------------------------------------------------------------
@router.get(
    "/advisories",
    response_model=CursorPage[AdvisoryOut],
    summary="List published advisories",
    description=(
        "Advisories that have not expired. target_district=None ('all-district') advisories are "
        "always included alongside any district filter — a state-wide advisory is still relevant "
        "to a farmer viewing their own district."
    ),
)
async def list_advisories(
    user: CurrentUser,
    session: DbSession,
    district: str | None = Query(default=None),
    cursor: str | None = Query(default=None),
    limit: int | None = Query(default=None),
) -> CursorPage[AdvisoryOut]:
    if district is not None and user.role in ("staff", "admin"):
        rbac.require_district(user.district, district, user.role)

    now = utcnow()
    stmt = select(Advisory).where(or_(Advisory.expires_at.is_(None), Advisory.expires_at > now))
    if district is not None:
        stmt = stmt.where(
            or_(Advisory.target_district == district, Advisory.target_district.is_(None))
        )

    effective_limit = clamp_limit(limit)
    decoded = decode_keyset_cursor(cursor)
    if decoded is not None:
        last_created_at_raw, last_id_raw = decoded
        try:
            last_created_at: datetime | None = datetime.fromisoformat(last_created_at_raw)
            last_id: UUID | None = UUID(last_id_raw)
        except ValueError:
            last_created_at = None
            last_id = None
        if last_created_at is not None and last_id is not None:
            stmt = stmt.where(
                or_(
                    Advisory.created_at < last_created_at,
                    and_(Advisory.created_at == last_created_at, Advisory.id < last_id),
                )
            )

    stmt = stmt.order_by(Advisory.created_at.desc(), Advisory.id.desc()).limit(effective_limit + 1)
    rows = list((await session.execute(stmt)).scalars().all())

    has_next = len(rows) > effective_limit
    rows = rows[:effective_limit]

    next_cursor: str | None = None
    if has_next and rows:
        last_row = rows[-1]
        next_cursor = encode_keyset_cursor(last_row.created_at.isoformat(), last_row.id)

    items = [_advisory_out(a) for a in rows]
    return CursorPage[AdvisoryOut](items=items, next_cursor=next_cursor)


# ---------------------------------------------------------------------------
# POST /v1/advisories/broadcast
# ---------------------------------------------------------------------------
@router.post(
    "/advisories/broadcast",
    response_model=AdvisoryOut,
    status_code=status.HTTP_201_CREATED,
    summary="Broadcast an advisory to farmers (staff only)",
)
async def broadcast_advisory(
    body: BroadcastIn, user: CurrentStaff, session: DbSession, redis: RedisClient
) -> AdvisoryOut:
    if body.client_log_id:
        cached = await check_idempotency(redis, body.client_log_id)
        if cached:
            return AdvisoryOut.model_validate(cached)

    if body.target_district is not None:
        rbac.require_district(user.district, body.target_district, user.role)

    try:
        issued_by: UUID | None = UUID(user.sub)
    except ValueError:
        issued_by = None

    advisory = Advisory(
        title=body.title,
        body=body.body,
        language=body.language,
        target_district=body.target_district,
        target_species=body.target_species,
        severity=body.severity,
        expires_at=body.expires_at,
        issued_by=issued_by,
    )
    session.add(advisory)
    await session.flush()  # assign advisory.id/created_at before dispatch

    result = fanout.dispatch(advisory.id)
    advisory.fcm_sent = result.fcm_sent
    advisory.sms_sent = result.sms_sent
    await session.commit()

    out = _advisory_out(advisory)
    if body.client_log_id:
        await store_idempotency(redis, body.client_log_id, out.model_dump(mode="json"))
    return out


def _advisory_out(advisory: Advisory) -> AdvisoryOut:
    return AdvisoryOut(
        id=advisory.id,
        title=advisory.title,
        body=advisory.body,
        language=advisory.language,
        target_district=advisory.target_district,
        target_species=advisory.target_species,
        severity=advisory.severity,
        issued_at=advisory.created_at,
        expires_at=advisory.expires_at,
    )


# ---------------------------------------------------------------------------
# POST /v1/advisories/multimodal_reason
# ---------------------------------------------------------------------------
class MultimodalReasonIn(BaseModel):
    calibrated_risk_score: float
    gate_vision: float
    gate_temporal: float
    concept_activations: dict[str, float]
    stress_hours: float
    stocking_density: float | None = None


class MultimodalReasonOut(BaseModel):
    advisory_text: str


@router.post(
    "/advisories/multimodal_reason",
    response_model=MultimodalReasonOut,
    summary="Generate farmer-facing reasoning from GMU output",
)
async def multimodal_reason(body: MultimodalReasonIn) -> MultimodalReasonOut:
    from app.ml_inference.llm.qlora_inference import generate_advisory

    # 1. Generate text
    text = await generate_advisory(body.model_dump())

    # 2. Enforce Number Validation (Rule R1)
    # validate_llm_output ensures the LLM did not hallucinate new numbers
    validate_llm_output(text, body.model_dump())

    return MultimodalReasonOut(advisory_text=text)
