"""Routes for farm operations, officer field work, notifications and sync."""

from __future__ import annotations

from datetime import datetime, timedelta
from typing import Any
from uuid import UUID, uuid4

from fastapi import APIRouter, BackgroundTasks, HTTPException, Query, Response, status
from pydantic import AwareDatetime
from sqlalchemy import ColumnElement, func, or_, select, update
from sqlalchemy.dialects.postgresql import insert

from app.advisory.schemas import AdvisoryOut
from app.alerts import notify, texts
from app.alerts.schemas import AlertOut
from app.core.client_ops import claim_client_id
from app.core.crops import active_crop_id, crop_id_at
from app.core.pond_access import authorize_pond, user_uuid, visible_ponds
from app.core.timezones import KOLKATA_TZ, utcnow
from app.db.models.advisory import Advisory
from app.db.models.alert import Alert
from app.db.models.crop import Crop
from app.db.models.log import Log
from app.db.models.notification import DeviceToken, Notification
from app.db.models.operations import FeedingRecord, FieldVisit, Intervention, MortalityRecord
from app.db.models.pond import Pond
from app.db.models.user import User
from app.deps import CurrentStaff, CurrentUser, DbSession
from app.ingest.schemas import LogOut
from app.ml_inference.schemas import PondOut
from app.operations import service
from app.operations.schemas import (
    CropCreateIn,
    CropOut,
    CropUpdateIn,
    DeviceIn,
    FarmOut,
    FeedingIn,
    FeedingOut,
    InterventionIn,
    InterventionOut,
    InterventionResolveIn,
    MortalityIn,
    MortalityOut,
    NotificationOut,
    OfficerOverview,
    PondCreateIn,
    PondSummary,
    PondUpdateIn,
    SyncOut,
    VisitIn,
    VisitOut,
    VisitUpdateIn,
)

router = APIRouter()

_CREATED = status.HTTP_201_CREATED


def _conflict(detail: str) -> HTTPException:
    return HTTPException(status.HTTP_409_CONFLICT, detail=detail)


async def _reject_taken_id(session: DbSession, model: type[Any], entity_id: UUID | None) -> None:
    if entity_id is not None and await session.get(model, entity_id) is not None:
        raise _conflict("That id is already in use.")


# ---------------------------------------------------------------------------
# Ponds and crops
# ---------------------------------------------------------------------------
@router.get("/ponds/summary", response_model=list[PondSummary], tags=["Ponds & ML"])
async def pond_summaries(user: CurrentUser, session: DbSession) -> list[PondSummary]:
    """Every pond the caller may see, with status, latest readings and risk."""
    return await service.summarize_visible(session, user)


@router.get("/ponds/{pond_id}/summary", response_model=PondSummary, tags=["Ponds & ML"])
async def pond_summary(pond_id: UUID, user: CurrentUser, session: DbSession) -> PondSummary:
    await authorize_pond(session, user, pond_id)
    return (await service.summarize_visible(session, user, [pond_id]))[0]


@router.post("/ponds", response_model=PondOut, status_code=_CREATED, tags=["Ponds & ML"])
async def create_pond(
    body: PondCreateIn, user: CurrentUser, session: DbSession, response: Response
) -> PondOut:
    """A farmer registers their own pond, one per farmer. Replaying the same `id` is safe."""
    if user.role != "farmer":
        raise HTTPException(status.HTTP_403_FORBIDDEN, detail="Only farmers register ponds.")
    # Locked, so that two requests at once cannot both find no pond.
    owner = await session.get(User, user_uuid(user), with_for_update=True)
    if owner is None or not owner.district:
        raise HTTPException(
            status.HTTP_422_UNPROCESSABLE_ENTITY, detail="Add your district to your profile first."
        )
    if body.id is not None and (existing := await session.get(Pond, body.id)) is not None:
        if existing.owner_user_id != owner.id:
            raise _conflict("That id is already in use.")
        response.status_code = status.HTTP_200_OK
        return PondOut.model_validate(existing, from_attributes=True)
    if await session.scalar(select(Pond.id).where(Pond.owner_user_id == owner.id).limit(1)):
        raise _conflict("You already have a pond.")
    pond = Pond(
        **body.model_dump(exclude={"id", "village"}),
        id=body.id or uuid4(),
        owner_user_id=owner.id,
        district=owner.district,
        village=body.village or owner.village,
    )
    session.add(pond)
    await session.commit()
    return PondOut.model_validate(pond, from_attributes=True)


@router.patch("/ponds/{pond_id}", response_model=PondOut, tags=["Ponds & ML"])
async def update_pond(
    pond_id: UUID, body: PondUpdateIn, user: CurrentUser, session: DbSession
) -> PondOut:
    pond = await authorize_pond(session, user, pond_id)
    for field, value in body.model_dump(exclude_unset=True).items():
        if field == "name" and value is None:
            continue
        setattr(pond, field, value)
    await session.commit()
    await session.refresh(pond)
    return PondOut.model_validate(pond, from_attributes=True)


@router.get("/ponds/{pond_id}/crops", response_model=list[CropOut], tags=["Crops"])
async def list_crops(pond_id: UUID, user: CurrentUser, session: DbSession) -> list[CropOut]:
    await authorize_pond(session, user, pond_id)
    rows = await session.execute(
        select(Crop).where(Crop.pond_id == pond_id).order_by(Crop.stocking_date.desc())
    )
    return [CropOut.model_validate(c) for c in rows.scalars()]


@router.post("/ponds/{pond_id}/crops", response_model=CropOut, status_code=_CREATED, tags=["Crops"])
async def start_crop(
    pond_id: UUID, body: CropCreateIn, user: CurrentUser, session: DbSession, response: Response
) -> CropOut:
    await authorize_pond(session, user, pond_id)
    if body.id is not None and (existing := await session.get(Crop, body.id)) is not None:
        if existing.pond_id != pond_id:
            raise _conflict("That id is already in use.")
        response.status_code = status.HTTP_200_OK
        return CropOut.model_validate(existing)
    if body.stocking_date > utcnow().astimezone(KOLKATA_TZ).date():
        raise HTTPException(
            status.HTTP_422_UNPROCESSABLE_ENTITY, detail="Stocking date cannot be in the future."
        )
    # Serialise on the pond so two devices cannot both start a cycle.
    await session.execute(select(Pond.id).where(Pond.id == pond_id).with_for_update())
    if await active_crop_id(session, pond_id) is not None:
        raise _conflict("This pond already has an active crop. Close it first.")
    crop = Crop(**body.model_dump(exclude={"id"}), id=body.id or uuid4(), pond_id=pond_id)
    session.add(crop)
    await session.commit()
    await session.refresh(crop)
    return CropOut.model_validate(crop)


@router.patch("/crops/{crop_id}", response_model=CropOut, tags=["Crops"])
async def update_crop(
    crop_id: UUID, body: CropUpdateIn, user: CurrentUser, session: DbSession
) -> CropOut:
    crop = await session.get(Crop, crop_id)
    if crop is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="Crop not found")
    await authorize_pond(session, user, crop.pond_id)
    for field, value in body.model_dump(exclude_none=True).items():
        setattr(crop, field, value)
    if body.status is not None and crop.actual_harvest_date is None:
        crop.actual_harvest_date = utcnow().astimezone(KOLKATA_TZ).date()
    await session.commit()
    await session.refresh(crop)
    return CropOut.model_validate(crop)


# ---------------------------------------------------------------------------
# Feeding and mortality
# ---------------------------------------------------------------------------
async def _create_record(
    session: DbSession,
    user: CurrentUser,
    response: Response,
    model: type[FeedingRecord] | type[MortalityRecord],
    body: FeedingIn | MortalityIn,
) -> FeedingRecord | MortalityRecord:
    await authorize_pond(session, user, body.pond_id)
    user_id = user_uuid(user)
    record_id = uuid4()
    existing_id = await claim_client_id(
        session, user_id, body.client_id, model.__tablename__, record_id
    )
    if existing_id is not None:
        response.status_code = status.HTTP_200_OK
        existing: FeedingRecord | MortalityRecord | None = await session.get(model, existing_id)
        assert existing is not None
        return existing
    record: FeedingRecord | MortalityRecord = model(
        **body.model_dump(),
        id=record_id,
        recorded_by=user_id,
        crop_id=await crop_id_at(session, body.pond_id, body.recorded_at),
        source="manual",
    )
    session.add(record)
    await session.commit()
    return record


@router.post("/feeding", response_model=FeedingOut, status_code=_CREATED, tags=["Operations"])
async def record_feeding(
    body: FeedingIn, user: CurrentUser, session: DbSession, response: Response
) -> FeedingOut:
    return FeedingOut.model_validate(
        await _create_record(session, user, response, FeedingRecord, body)
    )


@router.post("/mortality", response_model=MortalityOut, status_code=_CREATED, tags=["Operations"])
async def record_mortality(
    body: MortalityIn, user: CurrentUser, session: DbSession, response: Response
) -> MortalityOut:
    return MortalityOut.model_validate(
        await _create_record(session, user, response, MortalityRecord, body)
    )


@router.get("/ponds/{pond_id}/feeding", response_model=list[FeedingOut], tags=["Operations"])
async def list_feeding(
    pond_id: UUID, user: CurrentUser, session: DbSession, days: int = Query(30, ge=1, le=365)
) -> list[FeedingOut]:
    await authorize_pond(session, user, pond_id)
    rows = await session.execute(
        select(FeedingRecord)
        .where(
            FeedingRecord.pond_id == pond_id,
            FeedingRecord.recorded_at >= utcnow() - timedelta(days=days),
        )
        .order_by(FeedingRecord.recorded_at.desc())
    )
    return [FeedingOut.model_validate(r) for r in rows.scalars()]


@router.get("/ponds/{pond_id}/mortality", response_model=list[MortalityOut], tags=["Operations"])
async def list_mortality(
    pond_id: UUID, user: CurrentUser, session: DbSession, days: int = Query(30, ge=1, le=365)
) -> list[MortalityOut]:
    await authorize_pond(session, user, pond_id)
    rows = await session.execute(
        select(MortalityRecord)
        .where(
            MortalityRecord.pond_id == pond_id,
            MortalityRecord.recorded_at >= utcnow() - timedelta(days=days),
        )
        .order_by(MortalityRecord.recorded_at.desc())
    )
    return [MortalityOut.model_validate(r) for r in rows.scalars()]


# ---------------------------------------------------------------------------
# Visits and interventions
# ---------------------------------------------------------------------------
@router.get("/visits", response_model=list[VisitOut], tags=["Field work"])
async def list_visits(
    user: CurrentUser,
    session: DbSession,
    pond_id: UUID | None = None,
    visit_status: str | None = Query(None, alias="status"),
) -> list[VisitOut]:
    stmt = select(FieldVisit).join(Pond, Pond.id == FieldVisit.pond_id).where(visible_ponds(user))
    if pond_id is not None:
        stmt = stmt.where(FieldVisit.pond_id == pond_id)
    if visit_status is not None:
        stmt = stmt.where(FieldVisit.status == visit_status)
    rows = await session.execute(stmt.order_by(FieldVisit.scheduled_for.desc()).limit(200))
    return [VisitOut.model_validate(v) for v in rows.scalars()]


@router.post("/visits", response_model=VisitOut, status_code=_CREATED, tags=["Field work"])
async def plan_visit(
    body: VisitIn,
    user: CurrentStaff,
    session: DbSession,
    response: Response,
    background: BackgroundTasks,
) -> VisitOut:
    pond = await authorize_pond(session, user, body.pond_id)
    officer_id = user_uuid(user)
    visit_id = body.id or uuid4()
    existing_id = await claim_client_id(session, officer_id, body.client_id, "visit", visit_id)
    if existing_id is not None:
        response.status_code = status.HTTP_200_OK
        return VisitOut.model_validate(await session.get(FieldVisit, existing_id))
    await _reject_taken_id(session, FieldVisit, body.id)
    visit = FieldVisit(
        **body.model_dump(exclude={"id"}), id=visit_id, officer_id=officer_id, status="planned"
    )
    session.add(visit)
    when = body.scheduled_for.astimezone(KOLKATA_TZ)
    notes = await notify.for_users(
        session,
        [pond.owner_user_id] if await session.get(User, pond.owner_user_id) else [],
        kind="visit",
        text=texts.for_visit(pond.name, when, body.purpose),
        pond_id=pond.id,
        entity_id=visit_id,
    )
    await session.commit()
    await session.refresh(visit)
    notify.push_later(background, notes)
    return VisitOut.model_validate(visit)


@router.patch("/visits/{visit_id}", response_model=VisitOut, tags=["Field work"])
async def update_visit(
    visit_id: UUID, body: VisitUpdateIn, user: CurrentStaff, session: DbSession
) -> VisitOut:
    visit = (
        await session.execute(select(FieldVisit).where(FieldVisit.id == visit_id).with_for_update())
    ).scalar_one_or_none()
    if visit is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="Visit not found")
    await authorize_pond(session, user, visit.pond_id)
    changes = body.model_dump(exclude_unset=True, exclude={"base_updated_at"})
    if all(getattr(visit, k) == v for k, v in changes.items()):
        return VisitOut.model_validate(visit)  # replay of an edit already applied
    if body.base_updated_at is not None and visit.updated_at > body.base_updated_at:
        raise _conflict("This visit was changed on another device. Review the latest version.")
    for field, value in changes.items():
        setattr(visit, field, value)
    if visit.status == "completed":
        if not visit.observations:
            raise HTTPException(
                status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Record what you observed before completing the visit.",
            )
        visit.completed_at = visit.completed_at or utcnow()
    await session.commit()
    await session.refresh(visit)
    return VisitOut.model_validate(visit)


@router.get("/interventions", response_model=list[InterventionOut], tags=["Field work"])
async def list_interventions(
    user: CurrentUser,
    session: DbSession,
    pond_id: UUID | None = None,
    intervention_status: str | None = Query(None, alias="status"),
) -> list[InterventionOut]:
    stmt = (
        select(Intervention).join(Pond, Pond.id == Intervention.pond_id).where(visible_ponds(user))
    )
    if pond_id is not None:
        stmt = stmt.where(Intervention.pond_id == pond_id)
    if intervention_status is not None:
        stmt = stmt.where(Intervention.status == intervention_status)
    rows = await session.execute(stmt.order_by(Intervention.created_at.desc()).limit(200))
    return [InterventionOut.model_validate(i) for i in rows.scalars()]


@router.post(
    "/interventions", response_model=InterventionOut, status_code=_CREATED, tags=["Field work"]
)
async def create_intervention(
    body: InterventionIn,
    user: CurrentStaff,
    session: DbSession,
    response: Response,
    background: BackgroundTasks,
) -> InterventionOut:
    pond = await authorize_pond(session, user, body.pond_id)
    officer_id = user_uuid(user)
    new_id = body.id or uuid4()
    existing_id = await claim_client_id(session, officer_id, body.client_id, "intervention", new_id)
    if existing_id is not None:
        response.status_code = status.HTTP_200_OK
        return InterventionOut.model_validate(await session.get(Intervention, existing_id))
    await _reject_taken_id(session, Intervention, body.id)
    if body.visit_id is not None:
        visit = await session.get(FieldVisit, body.visit_id)
        if visit is None or visit.pond_id != body.pond_id:
            raise HTTPException(
                status.HTTP_422_UNPROCESSABLE_ENTITY, detail="Visit does not belong to this pond."
            )
    row = Intervention(
        **body.model_dump(exclude={"id"}), id=new_id, officer_id=officer_id, status="open"
    )
    session.add(row)
    notes = await notify.for_users(
        session,
        [pond.owner_user_id] if await session.get(User, pond.owner_user_id) else [],
        kind="intervention",
        severity="high",
        text=texts.for_intervention(pond.name, body.instructions),
        pond_id=pond.id,
        entity_id=new_id,
    )
    await session.commit()
    await session.refresh(row)
    notify.push_later(background, notes)
    return InterventionOut.model_validate(row)


@router.post(
    "/interventions/{intervention_id}/resolve",
    response_model=InterventionOut,
    tags=["Field work"],
)
async def resolve_intervention(
    intervention_id: UUID, body: InterventionResolveIn, user: CurrentUser, session: DbSession
) -> InterventionOut:
    """The farmer, or an officer on site, reports what was done."""
    row = (
        await session.execute(
            select(Intervention).where(Intervention.id == intervention_id).with_for_update()
        )
    ).scalar_one_or_none()
    if row is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="Intervention not found")
    await authorize_pond(session, user, row.pond_id)
    if row.status != "open":
        if row.status == body.status:
            return InterventionOut.model_validate(row)
        raise _conflict(f"This action was already marked {row.status}.")
    row.status = body.status
    row.outcome_note = body.outcome_note
    row.resolved_at = utcnow()
    row.resolved_by = user_uuid(user)
    await session.commit()
    await session.refresh(row)
    return InterventionOut.model_validate(row)


# ---------------------------------------------------------------------------
# Officer views
# ---------------------------------------------------------------------------
@router.get("/officer/overview", response_model=OfficerOverview, tags=["Field work"])
async def officer_overview(user: CurrentStaff, session: DbSession) -> OfficerOverview:
    summaries = await service.summarize_visible(session, user)
    counts = dict.fromkeys(("critical", "watch", "unknown", "good"), 0)
    for s in summaries:
        counts[s.status] += 1
    pond_ids = [s.pond.id for s in summaries]
    now = utcnow()
    day_start = now.astimezone(KOLKATA_TZ).replace(hour=0, minute=0, second=0, microsecond=0)

    async def count(model: type[Any], *where: ColumnElement[bool]) -> int:
        stmt = select(func.count()).select_from(model).where(model.pond_id.in_(pond_ids), *where)
        return await session.scalar(stmt) or 0

    planned = FieldVisit.status == "planned"
    return OfficerOverview(
        district=user.district,
        farmers=len({s.pond.owner_user_id for s in summaries}),
        ponds=len(summaries),
        status_counts=counts,
        open_critical_alerts=await count(
            Alert,
            Alert.severity == "critical",
            Alert.acked.is_(False),
            Alert.suppressed.is_(False),
        ),
        visits_today=await count(
            FieldVisit,
            planned,
            FieldVisit.scheduled_for >= day_start,
            FieldVisit.scheduled_for < day_start + timedelta(days=1),
        ),
        overdue_visits=await count(FieldVisit, planned, FieldVisit.scheduled_for < day_start),
        open_interventions=await count(Intervention, Intervention.status == "open"),
    )


@router.get("/officer/farms", response_model=list[FarmOut], tags=["Field work"])
async def officer_farms(user: CurrentStaff, session: DbSession) -> list[FarmOut]:
    """Farmers in scope, worst pond first."""
    farms: dict[UUID, list[PondSummary]] = {}
    for s in await service.summarize_visible(session, user):
        farms.setdefault(s.pond.owner_user_id, []).append(s)
    return [
        FarmOut(
            farmer_id=farmer_id,
            farmer_name=ponds[0].owner_name,
            phone=ponds[0].owner_phone,
            village=ponds[0].pond.village,
            ponds=len(ponds),
            worst_status=ponds[0].status,  # summaries arrive worst first
            open_alerts=sum(p.open_alerts for p in ponds),
            last_reading_at=max(
                (p.last_reading_at for p in ponds if p.last_reading_at), default=None
            ),
        )
        for farmer_id, ponds in farms.items()
    ]


# ---------------------------------------------------------------------------
# Notifications
# ---------------------------------------------------------------------------
@router.post("/devices", status_code=status.HTTP_204_NO_CONTENT, tags=["Notifications"])
async def register_device(body: DeviceIn, user: CurrentUser, session: DbSession) -> None:
    """Attach a push token to this account, taking it over from any previous one."""
    user_id = user_uuid(user)
    await session.execute(
        insert(DeviceToken)
        .values(user_id=user_id, token=body.token, platform=body.platform)
        .on_conflict_do_update(
            index_elements=[DeviceToken.token],
            set_={"user_id": user_id, "platform": body.platform, "updated_at": func.now()},
        )
    )
    await session.commit()


@router.get("/notifications", response_model=list[NotificationOut], tags=["Notifications"])
async def list_notifications(
    user: CurrentUser,
    session: DbSession,
    unread: bool = False,
    limit: int = Query(100, ge=1, le=200),
) -> list[NotificationOut]:
    stmt = select(Notification).where(Notification.user_id == user_uuid(user))
    if unread:
        stmt = stmt.where(Notification.read_at.is_(None))
    rows = await session.execute(stmt.order_by(Notification.created_at.desc()).limit(limit))
    return [NotificationOut.model_validate(n) for n in rows.scalars()]


@router.post(
    "/notifications/{notification_id}/read",
    status_code=status.HTTP_204_NO_CONTENT,
    tags=["Notifications"],
)
async def mark_read(notification_id: UUID, user: CurrentUser, session: DbSession) -> None:
    await session.execute(
        update(Notification)
        .where(
            Notification.id == notification_id,
            Notification.user_id == user_uuid(user),
            Notification.read_at.is_(None),
        )
        .values(read_at=utcnow())
    )
    await session.commit()


# ---------------------------------------------------------------------------
# Incremental sync
# ---------------------------------------------------------------------------
_SYNC_PAGE = 500
# How far back a new phone goes: measurements are bulky, the rest is not.
_SYNC_BACKFILL = timedelta(days=90)
_SYNC_BACKFILL_READINGS = timedelta(days=14)
# `updated_at` is the transaction's start time, so a slow transaction can become
# visible after a later one. Re-reading a short overlap covers it; clients upsert.
_SYNC_OVERLAP = timedelta(minutes=2)


@router.get("/sync", response_model=SyncOut, tags=["Sync"])
async def sync(
    user: CurrentUser,
    session: DbSession,
    since: AwareDatetime | None = Query(None, description="`next_since` from the last response"),
    pond_id: UUID | None = Query(None, description="Only this pond's records"),
) -> SyncOut:
    """Changes since the client's last sync. Rows may repeat; upsert by id.

    A pond that becomes visible later has records older than the client's
    cursor: fetch those with `pond_id` and no `since`. A pond missing from
    `ponds` is no longer visible, and its records should be dropped.

    Officers do not receive every raw log for the district; they load a pond's
    history when they open it.
    """
    started = utcnow()
    start = max(since or started - _SYNC_BACKFILL, started - _SYNC_BACKFILL)
    pond_scope = select(Pond.id).where(visible_ponds(user))
    if pond_id is not None:
        await authorize_pond(session, user, pond_id)
        pond_scope = pond_scope.where(Pond.id == pond_id)
    scope = pond_scope.scalar_subquery()
    page_cursors: list[datetime] = []

    async def changed(
        model: type[Any],
        *where: Any,  # noqa: ANN401
        backfill: timedelta = _SYNC_BACKFILL,
    ) -> list[Any]:
        after = max(start, started - backfill)
        rows = list(
            (
                await session.execute(
                    select(model)
                    .where(model.updated_at > after, *where)
                    .order_by(model.updated_at)
                    .limit(_SYNC_PAGE + 1)
                )
            ).scalars()
        )
        if len(rows) > _SYNC_PAGE:
            # The cursor is exclusive, so never stop part-way through rows that
            # share a timestamp (a bulk import gives them all the same one).
            last = rows[-1].updated_at
            whole = [r for r in rows if r.updated_at < last]
            rows = whole or list(
                (await session.execute(select(model).where(model.updated_at == last, *where)))
                .scalars()
                .all()
            )
            page_cursors.append(rows[-1].updated_at)
        return rows

    logs = (
        []
        if user.role != "farmer"
        else await changed(Log, Log.pond_id.in_(scope), backfill=_SYNC_BACKFILL_READINGS)
    )
    feeding = await changed(FeedingRecord, FeedingRecord.pond_id.in_(scope))
    mortality = await changed(MortalityRecord, MortalityRecord.pond_id.in_(scope))
    alerts = await changed(Alert, Alert.pond_id.in_(scope))
    visits = await changed(FieldVisit, FieldVisit.pond_id.in_(scope))
    interventions = await changed(Intervention, Intervention.pond_id.in_(scope))
    notifications, advisories = [], []
    if pond_id is None:
        notifications = await changed(Notification, Notification.user_id == user_uuid(user))
        advisory_scope = or_(Advisory.expires_at.is_(None), Advisory.expires_at > started)
        if user.role != "admin":
            advisory_scope = advisory_scope & or_(
                Advisory.target_district.is_(None), Advisory.target_district == user.district
            )
        advisories = await changed(Advisory, advisory_scope)
    # Scoring every pond is the expensive part: once per sync, not per page.
    summaries = None
    if pond_id is None and not page_cursors:
        summaries = await service.summarize_visible(session, user)
    name_rows = await session.execute(
        select(Pond.id, Pond.name).where(Pond.id.in_({a.pond_id for a in alerts}))
    )
    names = {row.id: row.name for row in name_rows}

    return SyncOut(
        ponds=summaries,
        logs=[LogOut.model_validate(x, from_attributes=True) for x in logs],
        feeding=[FeedingOut.model_validate(x) for x in feeding],
        mortality=[MortalityOut.model_validate(x) for x in mortality],
        alerts=[_alert_out(a, names.get(a.pond_id)) for a in alerts],
        visits=[VisitOut.model_validate(x) for x in visits],
        interventions=[InterventionOut.model_validate(x) for x in interventions],
        notifications=[NotificationOut.model_validate(x) for x in notifications],
        advisories=[_advisory_out(a) for a in advisories],
        next_since=(min(page_cursors) if page_cursors else max(started - _SYNC_OVERLAP, start)),
        has_more=bool(page_cursors),
    )


def _alert_out(alert: Alert, pond_name: str | None) -> AlertOut:
    out = AlertOut.model_validate(alert, from_attributes=True)
    out.pond_name = pond_name
    return out


def _advisory_out(a: Advisory) -> AdvisoryOut:
    return AdvisoryOut(
        id=a.id,
        title=a.title,
        body=a.body,
        language=a.language,
        target_district=a.target_district,
        target_species=a.target_species,
        severity=a.severity,
        issued_at=a.created_at,
        expires_at=a.expires_at,
    )
