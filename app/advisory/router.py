"""Advisory — routers for /v1/reason (internal) and /v1/ask and /v1/advisories."""

from __future__ import annotations

from datetime import datetime, timedelta
from typing import TYPE_CHECKING
from uuid import UUID

from fastapi import APIRouter, BackgroundTasks, HTTPException, Query, status
from sqlalchemy import and_, or_, select

from app.advisory import assistant, chat
from app.advisory.number_validator import validate_llm_output
from app.advisory.schemas import (
    AdvisoryOut,
    AskIn,
    AskOut,
    BroadcastIn,
    ChatIn,
    ChatOut,
    ChatStatusOut,
    FactOut,
    ReasonIn,
    ReasonOut,
)
from app.alerts import notify, texts
from app.config import get_settings
from app.core import rbac
from app.core.errors import NumberMismatchError
from app.core.idempotency import check_idempotency, store_idempotency
from app.core.pagination import CursorPage, clamp_limit, decode_keyset_cursor, encode_keyset_cursor
from app.core.pond_access import authorize_pond
from app.core.timezones import utcnow
from app.db.models.advisory import Advisory
from app.db.models.log import Log
from app.db.models.user import User
from app.deps import CurrentStaff, CurrentUser, DbSession, InternalOnly, RedisClient
from app.ml_inference.llm import vllm_client as llm_client
from app.operations.service import summarize_visible

if TYPE_CHECKING:
    from app.operations.schemas import PondSummary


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
        "Answers from this pond's own records. Each number is returned in `facts` with its source "
        "and time; anything not measured is listed in `missing`. Never recommends medicines or "
        "doses. Rate-limited per user."
    ),
)
async def ask(body: AskIn, user: CurrentUser, session: DbSession, redis: RedisClient) -> AskOut:
    await _limit_questions(redis, user.sub)
    if body.pond_id is None:
        answer = assistant.general_answer(body.question, body.language)
    else:
        summary, logs = await _pond_records(session, user, body.pond_id)
        answer = assistant.compose(summary, logs, body.question, body.language)
    return AskOut(
        pond_id=body.pond_id,
        question=body.question,
        answer=answer.text,
        language=body.language,
        topic=answer.topic,
        facts=[FactOut.model_validate(f, from_attributes=True) for f in answer.facts],
        missing=answer.missing,
        contact_officer=answer.contact_officer,
        composed_by="records",
        generated_at=utcnow(),
        rejected_attempts_this_request=0,
    )


# ---------------------------------------------------------------------------
# /v1/chat: Aqua AI
# ---------------------------------------------------------------------------
@router.post(
    "/chat",
    response_model=ChatOut,
    summary="Talk to Aqua AI about a pond",
    description=(
        "The LLM answers from the pond's own records. A reply with a number, unit or medicine "
        "that the records do not support is thrown away, and the answer is then built from the "
        "records alone; `llm` says which happened. Warnings about the pond are added by the "
        "server, whatever the LLM wrote. Questions about medicines never reach the LLM. Can take "
        "up to a minute. Shares the rate limit of /v1/ask."
    ),
)
async def chat_with_aqua(
    body: ChatIn, user: CurrentUser, session: DbSession, redis: RedisClient
) -> ChatOut:
    await _limit_questions(redis, user.sub)
    records = None
    if body.pond_id is not None:
        records = await _pond_records(session, user, body.pond_id)
    await session.commit()  # hold no database connection while the LLM writes
    reply = await chat.reply(body.message, body.history, body.language, records)
    return ChatOut(
        pond_id=body.pond_id,
        answer=reply.answer.text,
        language=body.language,
        topic=reply.answer.topic,
        facts=[FactOut.model_validate(f, from_attributes=True) for f in reply.answer.facts],
        missing=reply.answer.missing,
        contact_officer=reply.answer.contact_officer,
        composed_by="llm" if reply.llm == "used" else "records",
        llm=reply.llm,
        generated_at=utcnow(),
    )


@router.get(
    "/chat/status",
    response_model=ChatStatusOut,
    summary="Whether Aqua AI's LLM is switched on and reachable (staff)",
)
async def chat_status(_: CurrentStaff) -> ChatStatusOut:
    settings = get_settings()
    models = await llm_client.list_models() if settings.assistant_llm_enabled else None
    return ChatStatusOut(
        enabled=settings.assistant_llm_enabled,
        reachable=models is not None if settings.assistant_llm_enabled else None,
        model=settings.vllm_model,
        model_found=settings.vllm_model in models if models is not None else None,
    )


async def _pond_records(
    session: DbSession, user: CurrentUser, pond_id: UUID
) -> tuple[PondSummary, list[Log]]:
    await authorize_pond(session, user, pond_id)
    summary = (await summarize_visible(session, user, [pond_id]))[0]
    history = await session.execute(
        select(Log).where(Log.pond_id == pond_id, Log.recorded_at >= utcnow() - timedelta(days=30))
    )
    return summary, list(history.scalars())


async def _limit_questions(redis: RedisClient, sub: str) -> None:
    key = f"ask_rate:{sub}"
    count = await redis.incr(key)
    if count == 1:
        await redis.expire(key, 60)
    if count > get_settings().rate_limit_ask_per_minute:
        raise HTTPException(
            status.HTTP_429_TOO_MANY_REQUESTS,
            detail="Too many questions. Wait a minute and try again.",
            headers={"Retry-After": "60"},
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
    body: BroadcastIn,
    user: CurrentStaff,
    session: DbSession,
    redis: RedisClient,
    background: BackgroundTasks,
) -> AdvisoryOut:
    if body.client_log_id:
        cached = await check_idempotency(redis, f"{user.sub}:{body.client_log_id}")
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

    farmers = select(User.id).where(User.role == "farmer", User.is_active.is_(True))
    if body.target_district is not None:
        farmers = farmers.where(User.district == body.target_district)
    notes = await notify.for_users(
        session,
        (await session.execute(farmers)).scalars().all(),
        kind="advisory",
        severity=body.severity,
        text=texts.as_written(body.title, body.body),
        entity_id=advisory.id,
    )
    await session.commit()
    notify.push_later(background, notes)

    out = _advisory_out(advisory)
    if body.client_log_id:
        await store_idempotency(
            redis, f"{user.sub}:{body.client_log_id}", out.model_dump(mode="json")
        )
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
from pydantic import BaseModel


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
async def multimodal_reason(body: MultimodalReasonIn, _: InternalOnly) -> MultimodalReasonOut:
    from app.ml_inference.llm.qlora_inference import generate_advisory

    # 1. Generate text
    text = await generate_advisory(body.model_dump())

    # 2. Enforce Number Validation (Rule R1)
    # validate_llm_output ensures the LLM did not hallucinate new numbers
    validate_llm_output(text, body.model_dump())

    return MultimodalReasonOut(advisory_text=text)
