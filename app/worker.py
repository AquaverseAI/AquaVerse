"""ARQ worker process entrypoint (P3.2).

`infra/docker-compose.yml` has always run `python -m arq
app.worker.WorkerSettings`, but this module didn't exist — the container
crashed on start. This wires it to the one real background job so far:
report export generation (`app/reporting/jobs.py`). The cron jobs finish what an
API process committed but did not live to complete.
"""

from __future__ import annotations

from typing import Any, ClassVar

import structlog
from arq import cron
from arq.connections import RedisSettings

from app.config import get_settings
from app.db.session import close_db, init_db
from app.reporting.jobs import generate_report_job

log = structlog.get_logger(__name__)


async def startup(ctx: dict[str, Any]) -> None:
    await init_db()
    log.info("worker.started")


async def shutdown(ctx: dict[str, Any]) -> None:
    await close_db()
    log.info("worker.stopped")


class WorkerSettings:
    functions: ClassVar = [generate_report_job]
    cron_jobs: ClassVar = [
        cron("app.alerts.notify.deliver_due", second={0, 30}, run_at_startup=True),
        cron("app.reporting.jobs.requeue_stuck_reports", second=15),
        cron("app.ingest.media.discard_abandoned_uploads", minute=7),
    ]
    # `arq --check` reads this, for the container health check.
    health_check_interval = 30
    on_startup = startup
    on_shutdown = shutdown
    redis_settings = RedisSettings.from_dsn(get_settings().redis_url)
