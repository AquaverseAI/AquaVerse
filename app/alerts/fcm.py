"""Firebase Cloud Messaging HTTP v1 client.

Needs a service-account JSON at `FCM_SERVICE_ACCOUNT_PATH`. Without one every
call reports "not sent"; nothing is ever marked as pushed unless FCM accepted it.
"""

from __future__ import annotations

import json
import time
from enum import StrEnum
from pathlib import Path
from typing import Any

import httpx
import structlog
from jose import jwt

from app.config import get_settings

log = structlog.get_logger(__name__)

_SCOPE = "https://www.googleapis.com/auth/firebase.messaging"
_TOKEN_URL = "https://oauth2.googleapis.com/token"

_cached_token: tuple[str, float] | None = None


class PushResult(StrEnum):
    SENT = "sent"
    FAILED = "failed"
    UNREGISTERED = "unregistered"  # app uninstalled or token rotated


def service_account() -> dict[str, Any] | None:
    path = Path(get_settings().fcm_service_account_path)
    if not path.is_file():
        return None
    data: dict[str, Any] = json.loads(path.read_text())
    return data


async def _access_token(client: httpx.AsyncClient, account: dict[str, Any]) -> str:
    global _cached_token
    now = time.time()
    if _cached_token and _cached_token[1] > now + 60:
        return _cached_token[0]
    claims = {
        "iss": account["client_email"],
        "scope": _SCOPE,
        "aud": _TOKEN_URL,
        "iat": int(now),
        "exp": int(now) + 3600,
    }
    assertion = jwt.encode(claims, account["private_key"], algorithm="RS256")
    res = await client.post(
        _TOKEN_URL,
        data={
            "grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
            "assertion": assertion,
        },
    )
    res.raise_for_status()
    body = res.json()
    _cached_token = (body["access_token"], now + float(body["expires_in"]))
    return _cached_token[0]


async def send(
    client: httpx.AsyncClient,
    account: dict[str, Any],
    device_token: str,
    *,
    title: str,
    body: str,
    channel: str,
    data: dict[str, str],
) -> PushResult:
    try:
        access = await _access_token(client, account)
        res = await client.post(
            f"https://fcm.googleapis.com/v1/projects/{account['project_id']}/messages:send",
            headers={"Authorization": f"Bearer {access}"},
            json={
                "message": {
                    "token": device_token,
                    "notification": {"title": title, "body": body},
                    "data": data,
                    "android": {
                        "priority": "high" if channel == "critical_alerts" else "normal",
                        # The same tag replaces an earlier copy when a retry repeats a message.
                        "notification": {"channel_id": channel, "tag": data["notification_id"]},
                    },
                }
            },
        )
    except httpx.HTTPError as exc:
        log.error("fcm.request_failed", error=type(exc).__name__)
        return PushResult.FAILED
    if res.status_code == 200:
        return PushResult.SENT
    if res.status_code == 404 or "UNREGISTERED" in res.text:
        return PushResult.UNREGISTERED
    log.error("fcm.rejected", status=res.status_code)
    return PushResult.FAILED
