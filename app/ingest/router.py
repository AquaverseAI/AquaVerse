"""Ingest — routers for /v1/logs, /v1/media, and /v1/ingest/sensor."""

from __future__ import annotations

import hashlib
import hmac
from datetime import datetime, timedelta
from uuid import UUID, uuid4

from fastapi import APIRouter, Depends, Header, HTTPException, Query, Response, status
from sqlalchemy import and_, or_, select

from app.alerts import fanout, rules, suppression
from app.config import get_settings
from app.core import s3
from app.core.access import ensure_pond_access
from app.core.idempotency import check_idempotency, store_idempotency
from app.core.pagination import CursorPage, clamp_limit, decode_keyset_cursor, encode_keyset_cursor
from app.core.timezones import utcnow
from app.db.models.alert import Alert
from app.db.models.crop import Crop
from app.db.models.log import Log
from app.db.models.media import Media
from app.db.models.pond import Pond
from app.deps import CurrentStaff, CurrentUser, DbSession, RedisClient
from app.ingest.schemas import (
    DeviceKeyOut,
    LogIn,
    LogOut,
    MediaCommitIn,
    MediaOut,
    MediaUploadUrlIn,
    MediaUploadUrlOut,
    SensorIngestIn,
    SensorIngestOut,
)

router = APIRouter(tags=["Ingest"])

# Sentinel `recorded_by` for logs written by an unattended sensor device —
# there's no human user account to attribute these to. `Log.recorded_by` is
# a plain UUID column with no FK constraint (see app/db/models/log.py), so
# this is safe to use without a matching `users` row.
_SENSOR_DEVICE_USER_ID = UUID("00000000-0000-0000-0000-0000000000fe")


async def _raise_alerts_for_log(session: DbSession, log_entry: Log, pond: Pond) -> None:
    """Evaluate threshold rules against `log_entry` and persist any breach.

    Called from both `POST /v1/logs` and `POST /v1/ingest/sensor/{pond_id}`
    right after the log row is committed — every write is evaluated
    inline, not on a separate poll/cron (see `app/alerts/rules.py`).
    Suppression (blind-state) and dedup (an unacked alert of the same type
    already open) are both checked before a new `Alert` row is written.
    """
    candidates = rules.evaluate_thresholds(log_entry, pond.species)
    if not candidates:
        return

    now = utcnow()
    blind_state = await suppression.check_blind_state(session, pond.id, now)
    settings = get_settings()
    dedup_cutoff = now - timedelta(hours=settings.alert_dedup_window_hours)

    for candidate in candidates:
        dedup_stmt = (
            select(Alert.id)
            .where(
                Alert.pond_id == pond.id,
                Alert.alert_type == candidate.alert_type,
                Alert.acked.is_(False),
                Alert.created_at >= dedup_cutoff,
            )
            .limit(1)
        )
        already_open = (await session.execute(dedup_stmt)).scalar_one_or_none()
        if already_open is not None:
            continue

        alert = Alert(
            pond_id=pond.id,
            alert_type=candidate.alert_type,
            severity=candidate.severity,
            title=candidate.title,
            message=candidate.message,
            parameter=candidate.parameter,
            measured_value=candidate.measured_value,
            threshold_value=candidate.threshold_value,
            suppressed=blind_state.suppressed,
            suppression_reason=blind_state.suppression_reason,
        )
        session.add(alert)
        await session.flush()  # assign alert.id before dispatch/log

        result = fanout.dispatch(alert.id, suppressed=alert.suppressed)
        alert.fcm_sent = result.fcm_sent
        alert.sms_sent = result.sms_sent

    await session.commit()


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
    body: LogIn, session: DbSession, user: CurrentUser, response: Response, redis: RedisClient
) -> LogOut:
    """Persists the log, then evaluates it against threshold alert rules
    (`app/alerts/rules.py`) inline — see `_raise_alerts_for_log`."""
    await ensure_pond_access(session, user, body.pond_id)

    # Check idempotency
    if body.client_log_id:
        cached = await check_idempotency(redis, f"logs:{user.sub}", body.client_log_id)
        if cached:
            replay = LogOut.model_validate(cached)
            if replay.pond_id != body.pond_id:
                raise HTTPException(
                    status_code=status.HTTP_409_CONFLICT,
                    detail="This client_log_id was already used for another pond.",
                )
            response.status_code = status.HTTP_200_OK
            return replay

    pond = (await session.execute(select(Pond).where(Pond.id == body.pond_id))).scalar_one_or_none()
    if pond is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Pond not found")

    # Find active crop for this pond
    crop_stmt = (
        select(Crop.id).where(Crop.pond_id == body.pond_id, Crop.status == "active").limit(1)
    )
    active_crop_id = (await session.execute(crop_stmt)).scalar_one_or_none()

    log_entry = Log(
        pond_id=body.pond_id,
        crop_id=active_crop_id,
        recorded_at=body.recorded_at,
        recorded_by=UUID(user.sub),
        temperature_c=body.temperature_c,
        dissolved_oxygen_mgl=body.dissolved_oxygen_mgl,
        ph=body.ph,
        salinity_ppt=body.salinity_ppt,
        ammonia_nh3_mgl=body.ammonia_nh3_mgl,
        turbidity_ntu=body.turbidity_ntu,
        nitrite_mgl=body.nitrite_mgl,
        nitrate_mgl=body.nitrate_mgl,
        alkalinity_mgl=body.alkalinity_mgl,
        hardness_mgl=body.hardness_mgl,
        notes=body.notes,
        source="manual",  # TODO: Phase 2 IoT should set to 'sensor' based on token?
        client_log_id=body.client_log_id,
    )
    session.add(log_entry)
    await session.commit()
    await session.refresh(log_entry)

    await _raise_alerts_for_log(session, log_entry, pond)

    out = LogOut.model_validate(log_entry, from_attributes=True)
    if body.client_log_id:
        await store_idempotency(
            redis, f"logs:{user.sub}", body.client_log_id, out.model_dump(mode="json")
        )

    return out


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
    if pond_id is not None:
        await ensure_pond_access(session, user, pond_id)

    effective_limit = clamp_limit(limit)

    stmt = select(Log)
    if pond_id:
        stmt = stmt.where(Log.pond_id == pond_id)
    elif user.role == "staff":
        # Without a pond filter, staff see their own district and nothing else.
        stmt = stmt.where(Log.pond_id.in_(select(Pond.id).where(Pond.district == user.district)))
    elif user.role != "admin":
        stmt = stmt.where(Log.pond_id.in_(user.pond_ids))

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
# Media
# ---------------------------------------------------------------------------
@router.post(
    "/media/upload-url",
    response_model=MediaUploadUrlOut,
    status_code=status.HTTP_201_CREATED,
    summary="Request a presigned upload URL",
    description=(
        "Returns a presigned S3/R2 PUT URL. The client uploads directly to object storage, "
        "then calls POST /v1/media/{media_id}/commit to finalise."
    ),
)
async def media_upload_url(
    body: MediaUploadUrlIn, user: CurrentUser, session: DbSession
) -> MediaUploadUrlOut:
    """Persists a real `pending` Media row and returns a real presigned S3
    PUT URL (`app/core/s3.py` — pure local signing, no network call, so
    this works even against an unreachable/misconfigured object store;
    the round-trip is verified for real at commit time instead).
    """
    await ensure_pond_access(session, user, body.pond_id)

    media_id = uuid4()
    s3_key = f"ponds/{body.pond_id}/{media_id}/{body.filename}"
    upload_url = s3.generate_presigned_put_url(s3_key, body.mime_type)

    try:
        uploaded_by = UUID(user.sub)
    except ValueError as exc:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST, detail="Token 'sub' claim is not a valid UUID."
        ) from exc

    media = Media(
        id=media_id,
        pond_id=body.pond_id,
        uploaded_by=uploaded_by,
        filename=body.filename,
        mime_type=body.mime_type,
        size_bytes=body.size_bytes,
        s3_key=s3_key,
        status="pending",
        client_log_id=body.client_log_id,
    )
    session.add(media)
    await session.commit()

    settings = get_settings()
    expires_at = utcnow() + timedelta(seconds=settings.s3_presign_expiry_seconds)
    return MediaUploadUrlOut(media_id=media_id, upload_url=upload_url, expires_at=expires_at)


@router.post(
    "/media/{media_id}/commit",
    response_model=MediaOut,
    status_code=status.HTTP_200_OK,
    summary="Commit an uploaded media file",
    description=(
        "Mark an upload as committed after the client has PUT the file to the presigned URL. "
        "HEADs the real object in S3/MinIO first — never marks `committed` without confirming "
        "the object actually exists. Returns 409 if it can't be found or the store is unreachable."
    ),
)
async def media_commit(
    media_id: UUID,
    body: MediaCommitIn,
    user: CurrentUser,
    session: DbSession,
) -> MediaOut:
    await ensure_pond_access(session, user, body.pond_id)

    media = await session.get(Media, media_id)
    if media is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Media not found")
    if media.pond_id != body.pond_id:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="pond_id does not match the upload's original pond_id.",
        )

    head = s3.head_object(media.s3_key)
    if head is None:
        media.status = "failed"
        await session.commit()
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=(
                "Could not verify the uploaded object in object storage — either it was "
                "never uploaded, or the store is unreachable. Not marking committed."
            ),
        )

    media.status = "committed"
    media.size_bytes = head.size_bytes  # real, verified size — not the client's estimate
    await session.commit()

    return MediaOut(
        media_id=media.id,
        pond_id=body.pond_id,  # same as media.pond_id — verified equal above
        filename=media.filename,
        mime_type=media.mime_type,
        size_bytes=media.size_bytes,
        status=media.status,
        created_at=media.created_at,
    )


# ---------------------------------------------------------------------------
# Sensor ingest (IoT device webhook)
# ---------------------------------------------------------------------------
def device_key_for(pond_id: UUID) -> str:
    """Each pond gets its own sensor key, derived from the app secret.

    A key unlocks one pond only. Changing APP_SECRET_KEY changes every key,
    so sensor units must then be given their new keys.
    """
    secret = get_settings().app_secret_key.encode()
    return hmac.new(secret, f"device-key:{pond_id}".encode(), hashlib.sha256).hexdigest()


async def require_device_key(
    pond_id: UUID, x_device_key: str | None = Header(default=None)
) -> None:
    """Runs before the body is read, so a caller without the key learns nothing."""
    if not x_device_key or not hmac.compare_digest(x_device_key, device_key_for(pond_id)):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Missing or invalid X-Device-Key for this pond.",
        )


@router.post(
    "/ponds/{pond_id}/device-key",
    response_model=DeviceKeyOut,
    status_code=status.HTTP_201_CREATED,
    summary="Issue the sensor key for one pond (staff and admin)",
)
async def issue_device_key(pond_id: UUID, user: CurrentStaff, session: DbSession) -> DeviceKeyOut:
    await ensure_pond_access(session, user, pond_id)
    pond = (await session.execute(select(Pond.id).where(Pond.id == pond_id))).scalar_one_or_none()
    if pond is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Pond not found")
    return DeviceKeyOut(pond_id=pond_id, device_key=device_key_for(pond_id))


@router.post(
    "/ingest/sensor/{pond_id}",
    response_model=SensorIngestOut,
    status_code=status.HTTP_201_CREATED,
    summary="Push a reading from a pond's IoT sensor unit",
    description=(
        "Webhook for pond-side sensor hardware — accepts the device's raw JSON shape "
        "(`ph`, `air_temperature`, `humidity`, `water_temperature`, `turbidity`) directly, "
        'no farmer/staff login required. Persisted as a `Log` row with `source="sensor"`, '
        "timestamped at server receipt time, and immediately visible via "
        "GET /v1/logs and GET /v1/ponds/{pond_id}/timeseries. "
        "Requires the pond's own `X-Device-Key`, issued by POST /v1/ponds/{pond_id}/device-key."
    ),
)
async def ingest_sensor_reading(
    pond_id: UUID,
    body: SensorIngestIn,
    session: DbSession,
    _: None = Depends(require_device_key),
) -> SensorIngestOut:

    pond = (await session.execute(select(Pond).where(Pond.id == pond_id))).scalar_one_or_none()
    if pond is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Pond not found")

    crop_stmt = select(Crop.id).where(Crop.pond_id == pond_id, Crop.status == "active").limit(1)
    active_crop_id = (await session.execute(crop_stmt)).scalar_one_or_none()

    log_entry = Log(
        pond_id=pond_id,
        crop_id=active_crop_id,
        recorded_at=utcnow(),
        recorded_by=_SENSOR_DEVICE_USER_ID,
        temperature_c=body.water_temperature,
        ph=body.ph,
        turbidity_ntu=body.turbidity,
        air_temperature_c=body.air_temperature,
        humidity_pct=body.humidity,
        source="sensor",
    )
    session.add(log_entry)
    await session.commit()
    await session.refresh(log_entry)

    await _raise_alerts_for_log(session, log_entry, pond)

    return SensorIngestOut(
        id=log_entry.id,
        pond_id=log_entry.pond_id,
        recorded_at=log_entry.recorded_at,
        ph=log_entry.ph,
        air_temperature_c=log_entry.air_temperature_c,
        humidity_pct=log_entry.humidity_pct,
        water_temperature_c=log_entry.temperature_c,
        turbidity_ntu=log_entry.turbidity_ntu,
        source=log_entry.source,
    )
