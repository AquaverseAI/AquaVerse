"""Two farmers, two officers and extra start-ups on top of a running stack."""

from __future__ import annotations

import asyncio
import secrets
import subprocess
import sys
import time
from contextlib import contextmanager
from dataclasses import dataclass, field
from datetime import UTC, datetime, timedelta
from pathlib import Path
from tempfile import TemporaryDirectory
from typing import TYPE_CHECKING
from uuid import uuid4

import asyncpg
import bcrypt
import httpx
import yaml
from evals.access import LOG_COUNT, Site, StartupRefused
from evals.stack import free_port

if TYPE_CHECKING:
    from collections.abc import Callable, Iterator

    from evals.stack import RunningStack

FIRST_PHONE = 9_000_000_000


@dataclass
class LiveSecurity:
    base: RunningStack
    build: int
    home: Site
    away: Site
    openapi: dict
    compose: dict[str, str]
    lock_accounts: tuple[tuple[str, str], tuple[str, str]]
    spare_phones: list[str]
    unknown_phone: str
    tokens: dict[str, str] = field(default_factory=dict)

    def call(
        self,
        who: str | None,
        method: str,
        path: str,
        body: dict | None = None,
        headers: dict[str, str] | None = None,
    ) -> httpx.Response:
        sent = dict(headers or {})
        if who is not None:
            sent["Authorization"] = f"Bearer {self.tokens[who]}"
        # A new request each time: the shared client carries the admin token.
        return httpx.request(
            method, self.base.api + path, json=body, headers=sent, timeout=35, trust_env=False
        )

    def known_phone(self) -> str:
        return self.spare_phones.pop()

    def wait(self, seconds: float) -> None:
        time.sleep(seconds)

    @contextmanager
    def variant(
        self, env: dict[str, str], unset: tuple[str, ...] = ()
    ) -> Iterator[Callable[..., httpx.Response]]:
        """Start the same code and database again with different settings."""
        merged = {key: value for key, value in self.base.env.items() if key not in unset} | env
        with TemporaryDirectory(prefix="aquaverse-variant-") as directory:
            work = Path(directory) / "tree"
            work.mkdir()
            # A developer's .env would hide the defaults under test, so leave it out.
            for item in self.base.target.iterdir():
                if not item.name.startswith(".env"):
                    (work / item.name).symlink_to(item)
            port = free_port()
            address = f"http://127.0.0.1:{port}"
            with (
                (Path(directory) / "api.log").open("w+") as log,
                subprocess.Popen(  # noqa: S603 - fixed argv, no shell
                    [sys.executable, "-m", "uvicorn", "app.main:app", "--port", str(port)],
                    cwd=work,
                    env=merged,
                    stdout=log,
                    stderr=subprocess.STDOUT,
                ) as process,
            ):
                try:
                    wait_ready(process, address)
                    with httpx.Client(base_url=address, timeout=35, trust_env=False) as client:
                        yield lambda method, path, body=None: client.request(
                            method, path, json=body
                        )
                finally:
                    if process.poll() is None:
                        process.terminate()
                        try:
                            process.wait(timeout=10)
                        except subprocess.TimeoutExpired:
                            process.kill()


def wait_ready(process: subprocess.Popen, address: str) -> None:
    deadline = time.monotonic() + 60
    while time.monotonic() < deadline:
        if process.poll() is not None:
            raise StartupRefused(f"Exited with {process.returncode}")
        try:
            if httpx.get(f"{address}/v1/health", timeout=1, trust_env=False).is_success:
                return
        except httpx.TransportError:
            pass
        time.sleep(0.2)
    raise RuntimeError("Application neither started nor exited within 60 seconds")


async def add_people(url: str, users: list[tuple], ponds: list[tuple], logs: list[tuple]) -> None:
    db = await asyncpg.connect(url.replace("+asyncpg", ""))
    try:
        async with db.transaction():
            await db.executemany(
                "INSERT INTO users (id, phone, username, password_hash, role, name, district,"
                " is_active, created_at, updated_at)"
                " VALUES ($1, $2, $3, $4, $5, $6, $7, true, now(), now())",
                users,
            )
            await db.executemany(
                "INSERT INTO ponds (id, owner_user_id, name, district, species, created_at,"
                " updated_at) VALUES ($1, $2, $3, $4, 'Litopenaeus vannamei', now(), now())",
                ponds,
            )
            await db.executemany(
                "INSERT INTO logs (id, pond_id, recorded_by, recorded_at, source, temperature_c,"
                " dissolved_oxygen_mgl, ph, created_at, updated_at)"
                " VALUES ($1, $2, $3, $4, 'manual', 28, 6, 7.8, now(), now())",
                logs,
            )
    finally:
        await db.close()


def live_security(base: RunningStack, build: int) -> LiveSecurity:
    now = datetime.now(UTC)
    number = iter(range(FIRST_PHONE, FIRST_PHONE + 100))
    users: list[tuple] = []
    ponds: list[tuple] = []
    logs: list[tuple] = []
    passwords: dict[str, str] = {}

    def person(role: str, district: str, username: str | None = None) -> tuple:
        digest = None
        if username:
            passwords[username] = secrets.token_urlsafe(18)
            digest = bcrypt.hashpw(passwords[username].encode(), bcrypt.gensalt(4)).decode()
        phone = f"+91{next(number)}"
        users.append((uuid4(), phone, username, digest, role, f"Eval {role}", district))
        return users[-1]

    sites, farmer_phones = [], {}
    for district, letter in (("Nagapattinam", "a"), ("Thanjavur", "b")):
        farmer = person("farmer", district)
        person("staff", district, f"eval_officer_{letter}")
        pond = uuid4()
        ponds.append((pond, farmer[0], f"Eval pond {letter}", district))
        # Both farmers log at the same times, so their records share pages.
        logs += [
            (uuid4(), pond, farmer[0], now - timedelta(hours=hour + 1)) for hour in range(LOG_COUNT)
        ]
        sites.append(Site(district, str(pond), f"farmer_{letter}", f"eval_officer_{letter}"))
        farmer_phones[f"farmer_{letter}"] = farmer[1]
    for username in ("eval_lock_short", "eval_lock_default"):
        person("staff", "Nagapattinam", username)
    spare = [person("farmer", "Nagapattinam")[1] for _ in range(10)]
    asyncio.run(add_people(base.env["DATABASE_URL"], users, ponds, logs))

    stack = LiveSecurity(
        base=base,
        build=build,
        home=sites[0],
        away=sites[1],
        openapi=yaml.safe_load((base.target / "openapi.yaml").read_text()),
        compose=yaml.safe_load((base.target / "infra/docker-compose.yml").read_text())[
            "x-common-env"
        ],
        lock_accounts=tuple(
            (name, passwords[name]) for name in ("eval_lock_short", "eval_lock_default")
        ),
        spare_phones=spare,
        unknown_phone=f"+91{next(number)}",
        tokens={"admin": base.token},
    )
    for site in sites:
        stack.tokens[site.officer] = signed_in(
            stack.call(
                None,
                "POST",
                "/v1/auth/token",
                {
                    "grant_type": "password",
                    "username": site.officer,
                    "password": passwords[site.officer],
                },
            )
        )
        phone = farmer_phones[site.farmer]
        sent = stack.call(None, "POST", "/v1/auth/otp/request", {"phone": phone})
        code = sent.raise_for_status().json()
        if not code.get("dev_otp"):
            raise RuntimeError("Test stack did not return dev_otp with both switches on")
        stack.tokens[site.farmer] = signed_in(
            stack.call(
                None,
                "POST",
                "/v1/auth/otp/verify",
                {"phone": phone, "otp": code["dev_otp"], "request_id": code["request_id"]},
            )
        )
    return stack


def signed_in(response: httpx.Response) -> str:
    return response.raise_for_status().json()["access_token"]
