"""Identity — Pydantic v2 schemas for auth endpoints."""

from __future__ import annotations

import re
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator

Language = Literal["ta", "en", "te", "hi"]


def normalize_phone(v: str) -> str:
    v = re.sub(r"[\s-]", "", v)
    if not re.fullmatch(r"\+91[6-9]\d{9}", v):
        raise ValueError("Phone must be a valid Indian mobile number in E.164 format")
    return v


class OtpRequestIn(BaseModel):
    phone: str = Field(..., description="E.164 format phone number, e.g. +919876543210")
    purpose: str = Field(default="login", description="login | register")

    _phone = field_validator("phone")(normalize_phone)


class OtpRequestOut(BaseModel):
    message: str
    expires_in_seconds: int
    resend_after_seconds: int
    request_id: str  # opaque ID used to correlate the verify call
    dev_otp: str | None = Field(
        default=None,
        description="Only present in development/demo with the mock provider.",
    )


class OtpVerifyIn(BaseModel):
    request_id: str = Field(..., max_length=100)
    phone: str
    otp: str = Field(..., min_length=4, max_length=8, pattern=r"^\d+$")
    preferred_language: Language | None = None
    device_label: str | None = Field(default=None, max_length=200)

    _phone = field_validator("phone")(normalize_phone)


class SessionOut(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    expires_in: int  # seconds
    role: str
    name: str
    district: str | None = None


class OtpVerifyOut(SessionOut):
    is_new_user: bool
    profile_complete: bool


class TokenIn(BaseModel):
    grant_type: str = Field(default="password", description="password | refresh_token")
    username: str | None = Field(default=None, max_length=100)
    password: str | None = Field(default=None, max_length=72, description="bcrypt reads 72 bytes")
    refresh_token: str | None = Field(default=None, max_length=300)

    @field_validator("password")
    @classmethod
    def fits_bcrypt(cls, value: str | None) -> str | None:
        if value is not None and len(value.encode()) > 72:
            raise ValueError("The password is too long.")
        return value


class TokenOut(SessionOut):
    pass


class RefreshIn(BaseModel):
    refresh_token: str = Field(..., max_length=300)


class LogoutIn(BaseModel):
    refresh_token: str = Field(..., max_length=300)
    all_devices: bool = False
    push_token: str | None = Field(
        default=None, max_length=512, description="FCM token to stop notifying"
    )


class UserMeOut(BaseModel):
    sub: str
    role: str
    name: str | None = None
    phone: str | None = None
    district: str | None = None
    village: str | None = None
    preferred_language: str = "ta"
    profile_complete: bool = False
    pond_ids: list[str] = []


class UserMeUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    name: str | None = Field(default=None, min_length=1, max_length=200)
    village: str | None = Field(default=None, max_length=200)
    district: str | None = Field(default=None, min_length=1, max_length=100)
    preferred_language: Language | None = None


class OfficerCreateIn(BaseModel):
    """Administrators provision officers; nobody can self-select the role."""

    phone: str
    name: str = Field(..., min_length=1, max_length=200)
    district: str = Field(..., min_length=1, max_length=100)

    _phone = field_validator("phone")(normalize_phone)


class OfficerOut(BaseModel):
    id: UUID
    phone: str
    name: str
    district: str
    role: str
