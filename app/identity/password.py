"""Password checks: throttled per account and source, and off the event loop."""

from __future__ import annotations

import hashlib
from typing import TYPE_CHECKING

import bcrypt
from fastapi import HTTPException, status
from fastapi.concurrency import run_in_threadpool

from app.config import get_settings

if TYPE_CHECKING:
    from redis.asyncio import Redis

_WINDOW_SECONDS = 15 * 60
# Checked when the account does not exist, so both cases take as long.
_NOBODY = bcrypt.hashpw(b"nobody", bcrypt.gensalt())


class LoginThrottle:
    """Counts attempts before checking them, so a burst cannot slip through."""

    def __init__(self, redis: Redis, username: str, source: str) -> None:
        s = get_settings()
        self._redis = redis
        self._limits = {
            self._key("source", username, source): s.login_max_failures_per_source,
            self._key("account", username): s.login_max_failures_per_account,
            self._key("address", source): s.login_max_failures_per_account,
        }

    @staticmethod
    def _key(kind: str, *parts: str) -> str:
        # Keep usernames and addresses out of Redis key names.
        digest = hashlib.sha256("\n".join(parts).encode()).hexdigest()[:32]
        return f"login_{kind}:{digest}"

    async def admit(self) -> None:
        for key, limit in self._limits.items():
            count = await self._redis.incr(key)
            if count == 1:
                await self._redis.expire(key, _WINDOW_SECONDS)
            if count > limit:
                wait = max(int(await self._redis.ttl(key)), 1)
                raise HTTPException(
                    status.HTTP_429_TOO_MANY_REQUESTS,
                    detail="Too many failed sign-ins. Try again later.",
                    headers={"Retry-After": str(wait)},
                )

    async def succeeded(self) -> None:
        """This was not a failure: take it back, and forgive this source."""
        source, *shared = self._limits
        await self._redis.delete(source)
        for key in shared:
            await self._redis.decr(key)


async def password_matches(password: str, password_hash: str | None) -> bool:
    stored = password_hash.encode() if password_hash else _NOBODY
    # bcrypt takes tens of milliseconds, in which no other request would run.
    matches = await run_in_threadpool(bcrypt.checkpw, password.encode(), stored)
    return matches and password_hash is not None
