"""Ingest — routers for /v1/logs and /v1/ingest/sensor."""

from __future__ import annotations

from datetime import datetime, timedelta
from uuid import UUID, uuid4

from fastapi import APIRouter, BackgroundTasks, Query, Response, status
from sqlalchemy import and_, or_, select

from app.alerts import notify, rules, suppression, texts
from app.config import get_settings
from app.core.client_ops import claim_client_id
from app.core.crops import crop_id_at
from app.core.pagination import CursorPage, clamp_limit, decode_keyset_cursor, encode_keyset_cursor
from app.core.pond_access import authorize_pond, user_uuid, visible_ponds
from app.core.timezones import utcnow
from app.db.models.alert import Alert
from app.db.models.log import Log
from app.db.models.notification import Notification
from app.db.models.pond import Pond
from app.deps import CurrentUser, DbSession
from app.ingest.devices import Sensor
from app.ingest.schemas import (
    LogIn,
    LogOut,
    SensorIngestIn,
    SensorIngestOut,
)

router = APIRouter(tags=["Ingest"])

_SEVERITY_RANK = {"low": 0, "medium": 1, "high": 2, "critical": 3}


async def raise_alerts_for_log(
    session: DbSession, log_entry: Log, pond: Pond
) -> list[Notification]:
    """Evaluate threshold rules against `log_entry` and persist any breach.

    Called from both `POST /v1/logs` and `POST /v1/ingest/sensor/{pond_id}`
    in the same transaction as the log row, so a reading can never be stored
    without its alerts (see `app/alerts/rules.py`). Returns the notifications
    to push once the caller has committed.

    A breach that no longer describes the pond (an old or already superseded
    reading) is stored as suppressed, with the reason, and notifies nobody.
    """
    candidates = rules.evaluate_thresholds(log_entry, pond.species)
    if not candidates:
        return []

    notifications: list[Notification] = []
    now = utcnow()
    dedup_cutoff = now - timedelta(hours=get_settings().alert_dedup_window_hours)
    # Two readings arriving together must not both open the same alert.
    await session.execute(select(Pond.id).where(Pond.id == pond.id).with_for_update())

    for candidate in candidates:
        blind = await suppression.check_blind_state(
            session, pond.id, now, parameter=candidate.parameter
        )
        reason = blind.suppression_reason
        if reason is None and blind.last_log_at and blind.last_log_at > log_entry.recorded_at:
            reason = "A newer reading had already arrived when this one was received."

        # A suppressed alert must not stand in the way of a live one.
        alert = (
            await session.execute(
                select(Alert)
                .where(
                    Alert.pond_id == pond.id,
                    Alert.alert_type == candidate.alert_type,
                    Alert.acked.is_(False),
                    Alert.suppressed.is_(reason is not None),
                    Alert.created_at >= dedup_cutoff,
                )
                .order_by(Alert.created_at.desc())
                .limit(1)
            )
        ).scalar_one_or_none()
        if alert is None:
            alert = Alert(
                pond_id=pond.id,
                alert_type=candidate.alert_type,
                suppressed=reason is not None,
                suppression_reason=reason,
            )
            session.add(alert)
        elif _SEVERITY_RANK[candidate.severity] <= _SEVERITY_RANK[alert.severity]:
            continue
        # New, or the same problem got worse: the open alert takes the new facts.
        for field in (
            "severity",
            "title",
            "message",
            "parameter",
            "measured_value",
            "threshold_value",
        ):
            setattr(alert, field, getattr(candidate, field))
        await session.flush()  # assign alert.id
        if not alert.suppressed:
            notifications += await notify.for_pond(
                session,
                pond,
                kind="alert",
                severity=alert.severity,
                text=texts.for_alert(pond.name, alert),
                entity_id=alert.id,
            )
    return notifications


# ---------------------------------------------------------------------------
# Logs
# ---------------------------------------------------------------------------
@router.post(
    "/logs",
    response_model=LogOut,
    status_code=status.HTTP_201_CREATED,
    summary="Submit a water quality log entry",
    description=(
        "Submit a water quality measurement for a pond. "
        "Accepts a `client_log_id` for idempotency — replays return `200` with the original record."
    ),
)
async def create_log(
    body: LogIn,
    session: DbSession,
    user: CurrentUser,
    response: Response,
    background: BackgroundTasks,
) -> LogOut:
    """Persists the log and any alerts it triggers in one transaction."""
    pond = await authorize_pond(session, user, body.pond_id)
    user_id = user_uuid(user)
    log_id = uuid4()

    existing_id = await claim_client_id(session, user_id, body.client_log_id, "log", log_id)
    if existing_id is not None:
        original = (await session.execute(select(Log).where(Log.id == existing_id))).scalar_one()
        response.status_code = status.HTTP_200_OK
        return LogOut.model_validate(original, from_attributes=True)

    log_entry = Log(
        id=log_id,
        crop_id=await crop_id_at(session, body.pond_id, body.recorded_at),
        recorded_by=user_id,
        source="manual",
        **body.model_dump(),
    )
    session.add(log_entry)
    await session.flush()
    notifications = await raise_alerts_for_log(session, log_entry, pond)
    await session.commit()
    await session.refresh(log_entry)
    notify.push_later(background, notifications)
    return LogOut.model_validate(log_entry, from_attributes=True)


@router.get(
    "/logs",
    response_model=CursorPage[LogOut],
    summary="List water quality logs",
    description=(
        "Keyset-paginated on `(recorded_at, id)` DESC. Pass the previous page's "
        "`next_cursor` back as `cursor` to fetch the next page; a `null` "
        "`next_cursor` means there is no further page."
    ),
)
async def list_logs(
    session: DbSession,
    user: CurrentUser,
    pond_id: UUID | None = Query(default=None),
    cursor: str | None = Query(default=None),
    limit: int | None = Query(default=None),
) -> CursorPage[LogOut]:
    """Real keyset pagination — sorted by recorded_at DESC, id DESC."""
    effective_limit = clamp_limit(limit)

    stmt = select(Log)
    if pond_id is not None:
        await authorize_pond(session, user, pond_id)
        stmt = stmt.where(Log.pond_id == pond_id)
    else:
        stmt = stmt.where(Log.pond_id.in_(select(Pond.id).where(visible_ponds(user))))

    decoded = decode_keyset_cursor(cursor)
    if decoded is not None:
        last_recorded_at_raw, last_id_raw = decoded
        try:
            last_recorded_at = datetime.fromisoformat(last_recorded_at_raw)
            last_id = UUID(last_id_raw)
        except ValueError:
            # Malformed/tampered cursor — fail open to the first page rather
            # than 500, matching decode_cursor's existing tolerant behaviour.
            last_recorded_at = None
            last_id = None

        if last_recorded_at is not None and last_id is not None:
            stmt = stmt.where(
                or_(
                    Log.recorded_at < last_recorded_at,
                    and_(Log.recorded_at == last_recorded_at, Log.id < last_id),
                )
            )

    # Sort by recorded_at DESC, id DESC — id breaks ties for rows sharing a
    # recorded_at timestamp, which is what makes the keyset WHERE above exact.
    stmt = stmt.order_by(Log.recorded_at.desc(), Log.id.desc())

    # Fetch one extra row to detect whether a next page exists, without a
    # separate COUNT query.
    stmt = stmt.limit(effective_limit + 1)

    result = await session.execute(stmt)
    logs = list(result.scalars().all())

    has_next = len(logs) > effective_limit
    logs = logs[:effective_limit]

    next_cursor: str | None = None
    if has_next and logs:
        last_row = logs[-1]
        next_cursor = encode_keyset_cursor(last_row.recorded_at.isoformat(), last_row.id)

    items = [LogOut.model_validate(log, from_attributes=True) for log in logs]
    return CursorPage[LogOut](items=items, next_cursor=next_cursor)


# ---------------------------------------------------------------------------
# Sensor ingest (IoT device webhook)
# ---------------------------------------------------------------------------
@router.post(
    "/ingest/sensor/{pond_id}",
    response_model=SensorIngestOut,
    status_code=status.HTTP_201_CREATED,
    summary="Push a reading from a pond's IoT sensor unit",
    description=(
        "Webhook for pond-side sensor hardware — accepts the device's raw JSON shape "
        "(`ph`, `air_temperature`, `humidity`, `water_temperature`, `turbidity`, and "
        "`dissolved_oxygen`, `salinity`, `ammonia` where the unit has the probe) directly, "
        'no farmer/staff login required. Persisted as a `Log` row with `source="sensor"` and '
        "immediately visible via GET /v1/logs and GET /v1/ponds/{pond_id}/timeseries. "
        "Requires the device's own `X-Device-Key` (see POST /v1/ponds/{pond_id}/sensor-devices), "
        "which only works for the pond it was registered to. A repeated `event_id` returns the "
        "original record with `200`."
    ),
)
async def ingest_sensor_reading(
    pond_id: UUID,
    body: SensorIngestIn,
    device: Sensor,
    session: DbSession,
    response: Response,
    background: BackgroundTasks,
) -> SensorIngestOut:
    device.last_seen_at = utcnow()
    log_id = uuid4()
    existing_id = await claim_client_id(session, device.id, body.event_id, "sensor_log", log_id)
    if existing_id is not None:
        original = (await session.execute(select(Log).where(Log.id == existing_id))).scalar_one()
        response.status_code = status.HTTP_200_OK
        return _sensor_out(original)

    pond = (await session.execute(select(Pond).where(Pond.id == pond_id))).scalar_one()
    recorded_at = body.recorded_at or device.last_seen_at
    log_entry = Log(
        id=log_id,
        pond_id=pond_id,
        crop_id=await crop_id_at(session, pond_id, recorded_at),
        recorded_at=recorded_at,
        recorded_by=device.id,
        temperature_c=body.water_temperature,
        ph=body.ph,
        turbidity_ntu=body.turbidity,
        air_temperature_c=body.air_temperature,
        humidity_pct=body.humidity,
        dissolved_oxygen_mgl=body.dissolved_oxygen,
        salinity_ppt=body.salinity,
        ammonia_nh3_mgl=body.ammonia,
        source="sensor",
    )
    session.add(log_entry)
    await session.flush()
    notifications = await raise_alerts_for_log(session, log_entry, pond)
    await session.commit()
    await session.refresh(log_entry)
    notify.push_later(background, notifications)
    return _sensor_out(log_entry)


def _sensor_out(log_entry: Log) -> SensorIngestOut:
    return SensorIngestOut(
        id=log_entry.id,
        pond_id=log_entry.pond_id,
        recorded_at=log_entry.recorded_at,
        ph=log_entry.ph,
        air_temperature_c=log_entry.air_temperature_c,
        humidity_pct=log_entry.humidity_pct,
        water_temperature_c=log_entry.temperature_c,
        turbidity_ntu=log_entry.turbidity_ntu,
        dissolved_oxygen_mgl=log_entry.dissolved_oxygen_mgl,
        salinity_ppt=log_entry.salinity_ppt,
        ammonia_nh3_mgl=log_entry.ammonia_nh3_mgl,
        source=log_entry.source,
    )
