"""Sensor units: provisioning, key rotation, revocation and authentication."""

from __future__ import annotations

import hashlib
import hmac
import secrets
from datetime import datetime
from typing import Annotated
from uuid import UUID, uuid4

import structlog
from fastapi import APIRouter, Depends, Header, HTTPException, status
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy import select

from app.core.pond_access import authorize_pond, user_uuid
from app.core.timezones import utcnow
from app.db.models.sensor_device import SensorDevice
from app.deps import CurrentUser, DbSession, TokenPayload

log = structlog.get_logger(__name__)
router = APIRouter(tags=["Sensor devices"])


class SensorDeviceIn(BaseModel):
    model_config = ConfigDict(extra="forbid")
    name: str = Field(..., min_length=1, max_length=200, description="e.g. the serial number")


class SensorDeviceOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: UUID
    pond_id: UUID
    name: str
    created_at: datetime
    last_seen_at: datetime | None = None
    revoked_at: datetime | None = None


class SensorDeviceKeyOut(SensorDeviceOut):
    key: str = Field(..., description="Send as `X-Device-Key`. Shown only in this response.")


def _hash(secret: str) -> str:
    return hashlib.sha256(secret.encode()).hexdigest()


def _with_new_key(device: SensorDevice) -> str:
    secret = secrets.token_urlsafe(32)
    device.key_hash = _hash(secret)
    return f"{device.id}.{secret}"


async def _admin(user: CurrentUser) -> TokenPayload:
    if user.role != "admin":
        raise HTTPException(status.HTTP_403_FORBIDDEN, detail="Administrator role required")
    return user


Admin = Annotated[TokenPayload, Depends(_admin)]


async def _live_device(session: DbSession, device_id: UUID) -> SensorDevice:
    device = await session.get(SensorDevice, device_id, with_for_update=True)
    if device is None or device.revoked_at is not None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="No active device with that id.")
    return device


@router.post(
    "/ponds/{pond_id}/sensor-devices",
    response_model=SensorDeviceKeyOut,
    status_code=status.HTTP_201_CREATED,
    summary="Register a sensor unit for one pond (admin only)",
)
async def register_sensor(
    pond_id: UUID, body: SensorDeviceIn, user: Admin, session: DbSession
) -> SensorDeviceKeyOut:
    await authorize_pond(session, user, pond_id)
    device = SensorDevice(id=uuid4(), pond_id=pond_id, name=body.name, created_by=user_uuid(user))
    key = _with_new_key(device)
    session.add(device)
    await session.commit()
    log.info("sensor.registered", device_id=str(device.id), by=user.sub)
    return SensorDeviceKeyOut(**SensorDeviceOut.model_validate(device).model_dump(), key=key)


@router.get(
    "/ponds/{pond_id}/sensor-devices",
    response_model=list[SensorDeviceOut],
    summary="Sensor units of a pond, revoked ones included (admin only)",
)
async def list_sensors(pond_id: UUID, user: Admin, session: DbSession) -> list[SensorDeviceOut]:
    await authorize_pond(session, user, pond_id)
    rows = await session.execute(
        select(SensorDevice)
        .where(SensorDevice.pond_id == pond_id)
        .order_by(SensorDevice.created_at.desc())
    )
    return [SensorDeviceOut.model_validate(d) for d in rows.scalars()]


@router.post(
    "/sensor-devices/{device_id}/rotate",
    response_model=SensorDeviceKeyOut,
    summary="Replace a sensor's key; the old one stops working at once (admin only)",
)
async def rotate_sensor_key(device_id: UUID, user: Admin, session: DbSession) -> SensorDeviceKeyOut:
    device = await _live_device(session, device_id)
    key = _with_new_key(device)
    await session.commit()
    await session.refresh(device)
    log.info("sensor.key_rotated", device_id=str(device.id), by=user.sub)
    return SensorDeviceKeyOut(**SensorDeviceOut.model_validate(device).model_dump(), key=key)


@router.delete(
    "/sensor-devices/{device_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Revoke a sensor; its past readings stay (admin only)",
)
async def revoke_sensor(device_id: UUID, user: Admin, session: DbSession) -> None:
    device = await _live_device(session, device_id)
    device.revoked_at = utcnow()
    await session.commit()
    log.info("sensor.revoked", device_id=str(device.id), by=user.sub)


async def authenticate_sensor(
    pond_id: UUID, session: DbSession, x_device_key: str = Header(default="")
) -> SensorDevice:
    """The device that owns this key, if it may write to `pond_id`."""
    raw_id, _, secret = x_device_key.partition(".")
    try:
        device = await session.get(SensorDevice, UUID(raw_id))
    except ValueError:
        device = None
    if (
        device is None
        or device.revoked_at is not None
        or not hmac.compare_digest(device.key_hash, _hash(secret))
    ):
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, detail="Missing or invalid X-Device-Key.")
    if device.pond_id != pond_id:
        log.warning("sensor.wrong_pond", device_id=str(device.id), pond_id=str(pond_id))
        raise HTTPException(
            status.HTTP_403_FORBIDDEN, detail="This device is registered to another pond."
        )
    return device


Sensor = Annotated[SensorDevice, Depends(authenticate_sensor)]
