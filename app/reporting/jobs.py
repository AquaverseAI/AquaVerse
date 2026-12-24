"""Report export job — the real ARQ task body (P3.2).

`GET /v1/reports/export` used to return a fixture `job_id` that never
progressed. `POST /v1/reports/export`'s router now creates a real
`ReportJob` row and enqueues this task on the ARQ queue (`app/worker.py`);
this is what actually builds the file and uploads it to S3.
"""

from __future__ import annotations

from datetime import date, datetime, time, timedelta
from typing import Any
from uuid import UUID

import structlog
from sqlalchemy import or_, select

from app.core.s3 import put_object
from app.core.timezones import UTC_TZ, utcnow
from app.db.models.log import Log
from app.db.models.pond import Pond
from app.db.models.report_job import ReportJob
from app.db.models.user import User
from app.db.session import get_async_session
from app.deps import TokenPayload
from app.reporting.access import authorize_report
from app.reporting.pdf import render_pond_report_pdf
from app.reporting.xlsx import render_pond_report_xlsx

log = structlog.get_logger(__name__)


def _start_of_day_utc(d: date) -> datetime:
    return datetime.combine(d, time.min, tzinfo=UTC_TZ)


def _end_of_day_utc(d: date) -> datetime:
    """Exclusive upper bound — midnight of the day *after* `d`."""
    return _start_of_day_utc(d) + timedelta(days=1)


_QUEUED_TOO_LONG = timedelta(minutes=2)
_RUNNING_TOO_LONG = timedelta(minutes=15)
_FAILED = "The report could not be generated. Ask for it again."
_MAX_ATTEMPTS = 3


async def requeue_stuck_reports(ctx: dict[str, Any]) -> None:
    """Worker cron: a report whose queue entry was never written, was lost with
    Redis, or whose worker died is queued again, and given up on eventually."""
    now = utcnow()
    async with get_async_session() as session:
        stuck = await session.execute(
            select(ReportJob)
            .where(
                or_(
                    (ReportJob.status == "queued")
                    & (ReportJob.updated_at < now - _QUEUED_TOO_LONG),
                    (ReportJob.status == "running")
                    & (ReportJob.updated_at < now - _RUNNING_TOO_LONG),
                )
            )
            .limit(100)
            .with_for_update(skip_locked=True)
        )
        queue: list[tuple[str, int]] = []
        for job in stuck.scalars():
            if job.attempts >= _MAX_ATTEMPTS:
                job.status = "failed"
                job.error_message = _FAILED
                continue
            job.attempts += 1
            job.status = "queued"
            queue.append((str(job.id), job.attempts))
        await session.commit()
    for job_id, attempt in queue:
        await ctx["redis"].enqueue_job("generate_report_job", job_id, _job_id=f"{job_id}:{attempt}")
        log.info("reporting.job_requeued", report_job_id=job_id, attempt=attempt)


async def generate_report_job(ctx: dict[str, Any], report_job_id: str) -> None:
    """ARQ task body — real DB query, real PDF/XLSX render, real S3 upload.

    `ctx` is ARQ's per-job context dict (unused here — no shared
    connections are stashed on it; each task opens its own DB session via
    `app.db.session`, whose engine `app/worker.py`'s startup hook
    initializes once for the whole worker process).
    """
    session = get_async_session()
    job: ReportJob | None = None
    try:
        # Only one delivery gets past this, however often the job was queued.
        job = (
            await session.execute(
                select(ReportJob)
                .where(ReportJob.id == UUID(report_job_id), ReportJob.status == "queued")
                .with_for_update()
            )
        ).scalar_one_or_none()
        if job is None:
            log.warning("reporting.job_not_queued", report_job_id=report_job_id)
            return
        job.status = "running"
        await session.commit()

        requester = await session.get(User, job.requested_by)
        if requester is None or not requester.is_active or requester.role == "farmer":
            raise PermissionError("The account that asked for this report no longer has access.")
        await authorize_report(
            session,
            TokenPayload(str(requester.id), requester.role, requester.district),
            job,
        )

        pond_stmt = select(Pond)
        if job.pond_id is not None:
            pond_stmt = pond_stmt.where(Pond.id == job.pond_id)
        elif job.district is not None:
            pond_stmt = pond_stmt.where(Pond.district == job.district)
        ponds = list((await session.execute(pond_stmt)).scalars().all())

        logs_by_pond: dict[UUID, list[Log]] = {}
        for pond in ponds:
            log_stmt = select(Log).where(Log.pond_id == pond.id).order_by(Log.recorded_at)
            if job.from_date is not None:
                log_stmt = log_stmt.where(Log.recorded_at >= _start_of_day_utc(job.from_date))
            if job.to_date is not None:
                log_stmt = log_stmt.where(Log.recorded_at < _end_of_day_utc(job.to_date))
            logs_by_pond[pond.id] = list((await session.execute(log_stmt)).scalars().all())

        scope_label = job.district or (ponds[0].name if ponds else "export")
        title = f"AquaVerse Pond Water Quality Report — {scope_label}"

        if job.format == "xlsx":
            body = render_pond_report_xlsx(ponds=ponds, logs_by_pond=logs_by_pond)
            content_type = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
            ext = "xlsx"
        else:
            body = render_pond_report_pdf(
                title=title,
                generated_at_iso=utcnow().isoformat(),
                ponds=ponds,
                logs_by_pond=logs_by_pond,
            )
            content_type = "application/pdf"
            ext = "pdf"

        s3_key = f"reports/{job.id}.{ext}"
        put_object(s3_key, body, content_type)

        job.status = "completed"
        job.s3_key = s3_key
        await session.commit()
        log.info("reporting.job_completed", report_job_id=report_job_id, pond_count=len(ponds))
    except Exception as exc:
        await session.rollback()
        if job is not None:
            refreshed = await session.get(ReportJob, UUID(report_job_id))
            if refreshed is not None:
                refreshed.status = "failed"
                # Shown to the user. The exception names internal hosts; it goes to the log.
                refreshed.error_message = _FAILED
                await session.commit()
        log.warning("reporting.job_failed", report_job_id=report_job_id, error=str(exc))
        raise
    finally:
        await session.close()
