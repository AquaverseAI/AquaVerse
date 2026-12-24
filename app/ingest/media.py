"""Photo uploads for /v1/media: the client sends the file straight to storage."""

from __future__ import annotations

from datetime import timedelta
from typing import Any
from uuid import UUID, uuid4

import structlog
from fastapi import APIRouter, HTTPException, Query, Response, status
from fastapi.concurrency import run_in_threadpool
from pydantic import AwareDatetime
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError

from app.config import get_settings
from app.core import s3
from app.core.pond_access import authorize_pond, user_uuid
from app.core.timezones import utcnow
from app.db.models.log import Log
from app.db.models.media import Media
from app.deps import CurrentUser, DbSession
from app.ingest.schemas import (
    MediaCommitIn,
    MediaOut,
    MediaUploadUrlIn,
    MediaUploadUrlOut,
    PhotoOut,
)
from app.ml_inference.numeric.m2_risk_engine import STALE_LOG_THRESHOLD_HOURS
from app.operations.service import latest_readings

log = structlog.get_logger(__name__)
router = APIRouter(tags=["Ingest"])

# Long after the upload link has expired and any phone has retried.
_ABANDONED_AFTER = timedelta(days=2)
# A reading older than this does not describe the water in a photo.
_SAME_TIME = timedelta(hours=STALE_LOG_THRESHOLD_HOURS)


def _looks_like(mime_type: str, start: bytes) -> bool:
    if mime_type == "image/jpeg":
        return start.startswith(b"\xff\xd8\xff")
    if mime_type == "image/png":
        return start.startswith(b"\x89PNG\r\n\x1a\n")
    return start.startswith(b"RIFF") and start[8:12] == b"WEBP"


@router.post(
    "/media/upload-url",
    response_model=MediaUploadUrlOut,
    status_code=status.HTTP_201_CREATED,
    summary="Request a presigned upload URL",
    description=(
        "Returns a presigned S3/R2 PUT URL that accepts exactly the declared type and size. "
        "Upload to it, then call POST /v1/media/{media_id}/commit. Send your own `id` so that a "
        "retry continues the same upload; once it is committed, `status` says so and there is "
        "no URL."
    ),
)
async def media_upload_url(
    body: MediaUploadUrlIn, user: CurrentUser, session: DbSession, response: Response
) -> MediaUploadUrlOut:
    await authorize_pond(session, user, body.pond_id)
    user_id = user_uuid(user)
    settings = get_settings()
    if body.size_bytes > settings.media_max_bytes:
        raise HTTPException(
            status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
            detail=f"Photos can be at most {settings.media_max_bytes // 1024**2} MB.",
        )

    media = await session.get(Media, body.id) if body.id else None
    if media is not None:
        if media.uploaded_by != user_id or media.pond_id != body.pond_id:
            raise HTTPException(status.HTTP_409_CONFLICT, detail="That id is already in use.")
        response.status_code = status.HTTP_200_OK
        if media.status == "committed":
            return MediaUploadUrlOut(media_id=media.id, status="committed")
        media.mime_type, media.size_bytes, media.status = body.mime_type, body.size_bytes, "pending"
    else:
        today = await session.scalar(
            select(func.count())
            .select_from(Media)
            .where(Media.uploaded_by == user_id, Media.created_at > utcnow() - timedelta(days=1))
        )
        if (today or 0) >= settings.media_uploads_per_day:
            raise HTTPException(
                status.HTTP_429_TOO_MANY_REQUESTS,
                detail="Too many photos today. Try again tomorrow.",
                headers={"Retry-After": "3600"},
            )
        media_id = body.id or uuid4()
        media = Media(
            id=media_id,
            pond_id=body.pond_id,
            uploaded_by=user_id,
            filename=body.filename,
            mime_type=body.mime_type,
            size_bytes=body.size_bytes,
            # Never the client's file name: it could contain anything.
            s3_key=f"ponds/{body.pond_id}/{media_id}",
            status="pending",
            client_log_id=body.client_log_id,
            taken_at=body.taken_at,
        )
        session.add(media)
    try:
        await session.commit()
    except IntegrityError as exc:  # the same id arrived twice at once
        raise HTTPException(
            status.HTTP_503_SERVICE_UNAVAILABLE, detail="Try again in a moment."
        ) from exc
    return MediaUploadUrlOut(
        media_id=media.id,
        status="pending",
        upload_url=s3.generate_presigned_put_url(media.s3_key, body.mime_type, body.size_bytes),
        expires_at=utcnow() + timedelta(seconds=settings.s3_presign_expiry_seconds),
    )


@router.post(
    "/media/{media_id}/commit",
    response_model=MediaOut,
    status_code=status.HTTP_200_OK,
    summary="Commit an uploaded media file",
    description=(
        "Checks the stored object itself (it exists, has the declared size, and its content is "
        "the declared type) and only then marks it `committed`. 409 if it is not there, 422 if "
        "it is something else (the object is removed), 503 if storage cannot be reached."
    ),
)
async def media_commit(
    media_id: UUID, body: MediaCommitIn, user: CurrentUser, session: DbSession
) -> MediaOut:
    await authorize_pond(session, user, body.pond_id)
    media = await session.get(Media, media_id, with_for_update=True)
    if media is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Media not found")
    if media.pond_id != body.pond_id:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="pond_id does not match the upload's original pond_id.",
        )
    if media.status != "committed":
        await _verify(session, media)
    return MediaOut(
        media_id=media.id,
        pond_id=body.pond_id,  # same as media.pond_id — verified equal above
        filename=media.filename,
        mime_type=media.mime_type,
        size_bytes=media.size_bytes,
        status=media.status,
        created_at=media.created_at,
    )


@router.get(
    "/ponds/{pond_id}/photos",
    response_model=list[PhotoOut],
    summary="A pond's photos with the readings of that moment",
    description=(
        "Newest first. Each photo comes with the pond's own measurements from the 4 hours before "
        "it was taken. Nothing is read from the photo itself. Page with `before`."
    ),
)
async def list_photos(
    pond_id: UUID,
    user: CurrentUser,
    session: DbSession,
    before: AwareDatetime | None = Query(default=None, description="Only photos taken earlier"),
    limit: int = Query(default=10, ge=1, le=30),
) -> list[PhotoOut]:
    await authorize_pond(session, user, pond_id)
    taken = func.coalesce(Media.taken_at, Media.created_at)
    stmt = select(Media, taken).where(
        Media.pond_id == pond_id,
        Media.status == "committed",
        Media.mime_type.startswith("image/"),
    )
    if before is not None:
        stmt = stmt.where(taken < before)
    rows = (await session.execute(stmt.order_by(taken.desc(), Media.id).limit(limit))).all()
    expires_at = utcnow() + timedelta(seconds=get_settings().s3_presign_expiry_seconds)
    photos = []
    for media, taken_at in rows:
        logs = await session.scalars(
            select(Log)
            .where(Log.pond_id == pond_id, Log.recorded_at.between(taken_at - _SAME_TIME, taken_at))
            .order_by(Log.recorded_at.desc())
            .limit(100)
        )
        photos.append(
            PhotoOut(
                media_id=media.id,
                pond_id=pond_id,
                taken_at=taken_at,
                url=s3.generate_presigned_get_url(media.s3_key),
                url_expires_at=expires_at,
                readings=latest_readings(logs.all()),
            )
        )
    return photos


async def _verify(session: DbSession, media: Media) -> None:
    try:
        found = await run_in_threadpool(s3.inspect_object, media.s3_key)
    except s3.StorageUnavailable as exc:
        raise HTTPException(
            status.HTTP_503_SERVICE_UNAVAILABLE, detail="Photo storage cannot be reached."
        ) from exc
    if found is None:
        media.status = "failed"
        await session.commit()
        raise HTTPException(status.HTTP_409_CONFLICT, detail="The file was never uploaded.")
    # Uploads started before sizes were required announced none.
    announced = media.size_bytes is None or found.size_bytes == media.size_bytes
    small_enough = found.size_bytes <= get_settings().media_max_bytes
    if not announced or not small_enough or not _looks_like(media.mime_type, found.start):
        media.status = "failed"
        await session.commit()
        await run_in_threadpool(s3.delete_object, media.s3_key)
        raise HTTPException(
            status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="The uploaded file is not the photo that was announced.",
        )
    media.size_bytes = found.size_bytes
    media.status = "committed"
    await session.commit()


async def discard_abandoned_uploads(_: dict[str, Any]) -> None:
    """Worker cron: remove uploads that were started and never committed."""
    from app.db.session import get_async_session

    async with get_async_session() as session:
        rows = await session.execute(
            select(Media)
            .where(Media.status != "committed", Media.updated_at < utcnow() - _ABANDONED_AFTER)
            .limit(500)
            .with_for_update(skip_locked=True)
        )
        for media in rows.scalars():
            try:
                await run_in_threadpool(s3.delete_object, media.s3_key)
            except s3.StorageUnavailable:
                break  # keep the row, so the object is not forgotten
            await session.delete(media)
        await session.commit()
