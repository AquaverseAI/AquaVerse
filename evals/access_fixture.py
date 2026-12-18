"""A small correct app in memory, with one planted fault at a time, for the access checks."""

from __future__ import annotations

import re
from collections import Counter
from contextlib import contextmanager
from typing import TYPE_CHECKING

import httpx
from evals.access import LOG_COUNT, PUBLISHED_SECRETS, Site, StartupRefused, pond_operations

if TYPE_CHECKING:
    from collections.abc import Callable, Iterator

# fault -> the check that must catch it
FAULTS = {
    "another farmer's logs listed": "A1",
    "another farmer's logs on page two only": "A1",
    "own logs missing": "A1",
    "one route open": "A2",
    "bad token accepted": "A2",
    "everything returns 401": "A2",
    "one cross-district route open": "A3",
    "officer locked out of own district": "A3",
    "officer lists every log": "A3",
    "officer writes across districts": "A3",
    "code shown on one switch": "A4",
    "code shown in production": "A4",
    "code never shown": "A4",
    "development default": "A4",
    "unknown number revealed": "A4",
    "unknown number revealed by the limit": "A4",
    "key not required": "A5",
    "shared device key": "A5",
    "rejected reading still stored": "A5",
    "farmer issues keys": "A5",
    "no login limit": "A6",
    "locked too early": "A6",
    "correct password breaks the lock": "A6",
    "never unlocks": "A6",
    "one-minute default window": "A6",
    "metrics public": "A8",
    "published secret accepted": "A8",
    "image route open": "A10",
    "image route crashes": "A10",
    "ask still answers": "A10",
}


class AccessFixture:
    home = Site("Nagapattinam", "pond-a", "farmer_a", "officer_a")
    away = Site("Thanjavur", "pond-b", "farmer_b", "officer_b")
    unknown_phone = "+919000000099"
    lock_accounts = (("short", "right-1"), ("default", "right-2"))
    build = 1

    def __init__(self, fault: str = "") -> None:
        self.fault = fault
        self.clock = 0.0
        self.phones = 0
        self.requests: Counter[str] = Counter()
        self.failures: dict[str, list[float]] = {}
        self.main_env = {"APP_ENV": "development", "DEV_OTP_ENABLED": "true"}
        self.compose = {"APP_ENV": "${APP_ENV:-production}"}
        self.logs = [
            {"pond_id": pond, "turbidity_ntu": None}
            for _ in range(LOG_COUNT)
            for pond in (self.home.pond, self.away.pond)
        ]
        paths = {
            request[1].partition("?")[0].replace(self.home.pond, "{pond_id}"): {
                request[0].lower(): {}
            }
            for request in pond_operations(self.home.pond).values()
        }
        self.openapi = {"paths": paths | {"/v1/health": {"get": {}}, "/v1/ponds": {"get": {}}}}

    def wait(self, seconds: float) -> None:
        self.clock += seconds

    def known_phone(self) -> str:
        self.phones += 1
        return f"+9190000000{self.phones:02}"

    def call(
        self,
        who: str | None,
        method: str,
        path: str,
        body: dict | None = None,
        headers: dict[str, str] | None = None,
    ) -> httpx.Response:
        status, reply, extra = self.answer(
            self.main_env, who, method, path, body or {}, headers or {}
        )
        return httpx.Response(
            status,
            json=reply,
            headers=extra,
            request=httpx.Request(method, f"http://fixture{path}"),
        )

    @contextmanager
    def variant(
        self, env: dict[str, str], unset: tuple[str, ...] = ()
    ) -> Iterator[Callable[..., httpx.Response]]:
        merged = {key: value for key, value in self.main_env.items() if key not in unset} | env
        merged.setdefault(
            "APP_ENV", "development" if self.fault == "development default" else "production"
        )
        if self.fault == "development default":
            merged.setdefault("DEV_OTP_ENABLED", "true")
        published = any(merged.get(name) == value for name, value in PUBLISHED_SECRETS)
        refuses = self.fault != "published secret accepted"
        if merged["APP_ENV"] == "production" and published and refuses:
            raise StartupRefused("published secret")

        def call(method: str, path: str, body: dict | None = None) -> httpx.Response:
            status, reply, extra = self.answer(merged, None, method, path, body or {}, {})
            return httpx.Response(
                status,
                json=reply,
                headers=extra,
                request=httpx.Request(method, f"http://fixture{path}"),
            )

        yield call

    def answer(
        self,
        env: dict[str, str],
        who: str | None,
        method: str,
        path: str,
        body: dict,
        headers: dict[str, str],
    ) -> tuple[int, dict, dict[str, str]]:
        route, _, query = path.partition("?")
        if route in ("/docs", "/redoc", "/openapi.json", "/metrics"):
            is_open = self.fault == "metrics public" and route == "/metrics"
            return (200 if is_open else 404), {}, {}
        if route == "/v1/auth/otp/request":
            return (*self.otp(env, body["phone"]), {})
        if route == "/v1/auth/token":
            return self.login(env, body)
        if route.startswith("/v1/ingest/sensor/"):
            return (*self.sensor(route, body, headers), {})
        return (*self.signed_in_route(who, method, route, query, body, headers), {})

    def otp(self, env: dict[str, str], phone: str) -> tuple[int, dict]:
        known = phone != self.unknown_phone
        if self.fault == "unknown number revealed" and not known:
            return 404, {"detail": "No account"}
        if known or self.fault != "unknown number revealed by the limit":
            self.requests[phone] += 1
        if self.requests[phone] > 5:
            return 429, {"detail": f"Too many requests for {phone}"}
        development = env["APP_ENV"] == "development"
        switch = env.get("DEV_OTP_ENABLED") == "true"
        shown = {
            "code shown on one switch": development,
            "code shown in production": switch,
            "code never shown": False,
        }.get(self.fault, development and switch)
        reply: dict[str, object] = {"message": "If registered, a code is on its way"}
        return 200, reply | {"request_id": "req_0", "dev_otp": "123456" if shown else None}

    def login(self, env: dict[str, str], body: dict) -> tuple[int, dict, dict[str, str]]:
        name, password = body["username"], body["password"]
        default = "60" if self.fault == "one-minute default window" else "900"
        window = int(env.get("LOGIN_ATTEMPT_WINDOW_SECONDS", default))
        recent = [
            at
            for at in self.failures.get(name, [])
            if self.clock - at < window or self.fault == "never unlocks"
        ]
        correct = password == dict(self.lock_accounts)[name]
        limit = 3 if self.fault == "locked too early" else 10
        locked = len(recent) >= limit and self.fault != "no login limit"
        if locked and not (correct and self.fault == "correct password breaks the lock"):
            return 429, {}, {"Retry-After": str(window)}
        if correct:
            return 200, {}, {}
        self.failures[name] = [*recent, self.clock]
        return 401, {}, {}

    def sensor(self, route: str, body: dict, headers: dict[str, str]) -> tuple[int, dict]:
        pond = route.rsplit("/", 1)[1]
        key = headers.get("X-Device-Key")
        valid = key == self.device_key(pond) or (self.fault == "key not required" and key is None)
        if valid or self.fault == "rejected reading still stored":
            self.logs.insert(0, {"pond_id": pond, "turbidity_ntu": body.get("turbidity")})
        return (201 if valid else 401), {}

    def device_key(self, pond: str) -> str:
        return "one-key" if self.fault == "shared device key" else f"key-{pond}"

    def signed_in_route(
        self,
        who: str | None,
        method: str,
        route: str,
        query: str,
        body: dict,
        headers: dict[str, str],
    ) -> tuple[int, dict]:
        if self.fault == "everything returns 401":
            return 401, {}
        if who is None:
            is_open = (
                (self.fault == "one route open" and route.endswith("/events"))
                or (self.fault == "bad token accepted" and "Authorization" in headers)
                or (self.fault == "image route open" and "multimodal" in route)
            )
            return (200 if is_open else 401), {}
        if "multimodal" in route:
            return (
                (500, {})
                if self.fault == "image route crashes"
                else (503, {"detail": "Not available yet"})
            )
        if route == "/v1/ask":
            ok = self.fault == "ask still answers"
            return (200, {"answer": "Feed"}) if ok else (503, {"detail": "Unavailable"})
        if route.endswith("/device-key"):
            if who.startswith("farmer") and self.fault != "farmer issues keys":
                return 403, {}
            return 201, {"device_key": self.device_key(route.split("/")[3])}
        site = {"a": self.home, "b": self.away}.get(who[-1]) if who != "admin" else None
        asked = re.search(r"pond-[ab]", f"{route}?{query}{body.get('pond_id', '')}")
        leaky = self.fault == "one cross-district route open" and route.endswith("/whatif")
        leaky |= self.fault == "officer writes across districts" and bool(body)
        if site and asked and asked[0] != site.pond and not leaky:
            return 403, {}
        if self.fault == "officer locked out of own district" and site and asked:
            return 403, {}
        if route == "/v1/logs" and method == "GET":
            if self.fault == "officer lists every log" and who.startswith("officer"):
                site = None
            return 200, self.page(site, asked[0] if asked else None, query)
        return 200, {}

    def page(self, site: Site | None, pond: str | None, query: str) -> dict:
        rows = self.logs
        if pond or site:
            rows = [row for row in rows if row["pond_id"] == (pond or site.pond)]
        others = [row for row in self.logs if site and row["pond_id"] != site.pond]
        if not pond and self.fault == "another farmer's logs listed":
            rows = self.logs
        if not pond and self.fault == "another farmer's logs on page two only":
            rows = rows + others[:1]
        if self.fault == "own logs missing":
            rows = rows[5:]
        cursor = re.search(r"cursor=(\d+)", query)
        start = int(cursor[1]) if cursor else 0
        following = start + 50
        return {
            "items": rows[start:following],
            "next_cursor": str(following) if following < len(rows) else None,
        }
