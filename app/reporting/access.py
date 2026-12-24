"""Who may have a report: checked when it is asked for, built and downloaded."""

from __future__ import annotations

from typing import TYPE_CHECKING

from fastapi import HTTPException, status

from app.core import rbac
from app.core.pond_access import authorize_pond

if TYPE_CHECKING:
    from sqlalchemy.ext.asyncio import AsyncSession

    from app.db.models.report_job import ReportJob
    from app.deps import TokenPayload


async def authorize_report(session: AsyncSession, user: TokenPayload, job: ReportJob) -> None:
    """The scope was checked when the report was asked for; it may have changed."""
    if job.pond_id is not None:
        await authorize_pond(session, user, job.pond_id)
    elif job.district is not None:
        rbac.require_district(user.district, job.district, user.role)
    elif user.role != "admin":  # every district, or a pond that no longer exists
        raise HTTPException(
            status.HTTP_403_FORBIDDEN, detail="You no longer have access to this report."
        )
