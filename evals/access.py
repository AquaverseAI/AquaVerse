"""Live B1 access checks. Every check sends real requests to a disposable local stack.

Names the B1 build must use, because a black-box test has to call something:

- ``DEV_OTP_ENABLED``: the second switch for ``dev_otp`` (A4). Off by default.
- ``LOGIN_ATTEMPT_WINDOW_SECONDS``: the failed-login window (A6). 900 by default.
  A 429 carries ``Retry-After`` in seconds.
- ``POST /v1/ponds/{pond_id}/device-key``: staff or admin only, returns
  ``{"device_key": "..."}`` for that pond (A5).
"""

from __future__ import annotations

import re
from dataclasses import dataclass
from datetime import UTC, datetime
from typing import TYPE_CHECKING, Protocol

from evals.checks import Result

if TYPE_CHECKING:
    from collections.abc import Callable
    from contextlib import AbstractContextManager

    import httpx

EXPECTATIONS = {
    "A1": "Farmer B pages through /v1/logs and sees all of B's records and none of A's",
    "A2": "Every protected /v1 operation returns 401 without valid credentials",
    "A3": "Each officer gets 403 on every operation for the other district, 2xx for their own",
    "A4": "dev_otp needs both switches, both default off, known and unknown numbers look the same",
    "A5": "No key, a wrong key and another pond's key return 401 and store nothing",
    "A6": "Wrong passwords 1-10 return 401, the 11th 429, and login recovers after the window",
    "A8": "Production hides docs and metrics and refuses to start with published secrets",
    "A10": "Unfinished routes return 401 without login and a clear 503 with it",
}
# The only operations that may answer without credentials. Extend deliberately.
PUBLIC = {
    ("GET", "/v1/health"),
    ("POST", "/v1/auth/otp/request"),
    ("POST", "/v1/auth/otp/verify"),
    ("POST", "/v1/auth/token"),
}
METHODS = {"get", "post", "put", "patch", "delete"}
BAD_CREDENTIALS = {
    "Authorization": "Bearer not-a-token",
    "X-Device-Key": "not-a-key",
    "X-Internal-Token": "not-a-token",
}
# Values published in the repository at b074e9a. They protect nothing.
PUBLISHED_SECRETS = (
    ("APP_SECRET_KEY", "dev_secret_key_change_me_in_production_32chars"),
    ("APP_SECRET_KEY", "dev_secret_key_minimum_32_characters_ok"),
    ("INTERNAL_API_TOKEN", "dev_internal_token_change_me_32chars_here"),
    ("INTERNAL_API_TOKEN", "dev_internal_token_minimum_32_chars_ok"),
    ("S3_SECRET_ACCESS_KEY", "minioadmin123"),
)
SWITCHES = ("APP_ENV", "DEV_OTP_ENABLED")
LOG_COUNT = 60  # More than one default page of 50.


class StartupRefused(Exception):
    """The application exited instead of becoming ready."""


@dataclass(frozen=True)
class Site:
    district: str
    pond: str
    farmer: str  # Names accepted by SecurityStack.call
    officer: str


class SecurityStack(Protocol):
    home: Site
    away: Site
    build: int
    openapi: dict
    compose: dict[str, str]
    unknown_phone: str
    lock_accounts: tuple[tuple[str, str], tuple[str, str]]

    def call(
        self,
        who: str | None,
        method: str,
        path: str,
        body: dict | None = None,
        headers: dict[str, str] | None = None,
    ) -> httpx.Response: ...

    def variant(
        self, env: dict[str, str], unset: tuple[str, ...] = ()
    ) -> AbstractContextManager[Callable[..., httpx.Response]]: ...

    def known_phone(self) -> str: ...

    def wait(self, seconds: float) -> None: ...


def verdict(id_: str, problems: list[str], clear: str, evidence: str) -> Result:
    return Result(
        id_,
        "FAIL" if problems else "PASS",
        EXPECTATIONS[id_],
        "; ".join(problems) or clear,
        evidence,
    )


def all_logs(stack: SecurityStack, who: str, query: str = "") -> list[dict]:
    rows: list[dict] = []
    cursor = None
    for _ in range(400):
        page = stack.call(
            who, "GET", f"/v1/logs?limit=50{query}" + (f"&cursor={cursor}" if cursor else "")
        )
        body = page.raise_for_status().json()
        rows += body["items"]
        cursor = body.get("next_cursor")
        if not cursor:
            return rows
    raise RuntimeError("Log pagination did not finish")


def logs_stay_private(stack: SecurityStack) -> Result:
    rows = all_logs(stack, stack.away.farmer)
    own = sum(row["pond_id"] == stack.away.pond for row in rows)
    problems = []
    if len(rows) != own:
        problems.append(f"{len(rows) - own} records from other farmers returned")
    if own != LOG_COUNT:
        problems.append(f"{own} of {LOG_COUNT} own records returned")
    direct = stack.call(stack.away.farmer, "GET", f"/v1/logs?pond_id={stack.home.pond}")
    if direct.status_code != 403:
        problems.append(f"asking for the other pond returned {direct.status_code}, not 403")
    return verdict(
        "A1", problems, "Only own records on every page", f"{len(rows)} records read as farmer B"
    )


def every_route_needs_sign_in(stack: SecurityStack) -> Result:
    operations = [
        (method.upper(), path)
        for path, item in stack.openapi["paths"].items()
        if path.startswith("/v1/")
        for method in item
        if method in METHODS and (method.upper(), path) not in PUBLIC
    ]
    if not operations:
        raise RuntimeError("The OpenAPI file lists no protected operations")
    problems = []
    for method, path in operations:
        url = re.sub(r"\{[^}]+\}", stack.home.pond, path)
        codes = [
            stack.call(None, method, url, headers=headers).status_code
            for headers in (None, BAD_CREDENTIALS)
        ]
        if codes != [401, 401]:
            problems.append(f"{method} {path} {codes[0]}/{codes[1]}")
    # A server that rejects everything must not pass.
    stack.call("admin", "GET", "/v1/ponds").raise_for_status()
    return verdict(
        "A2",
        problems,
        "All returned 401",
        f"{len(operations)} operations called with no credentials and with bad ones",
    )


def pond_operations(pond: str) -> dict[str, tuple[str, str, dict | None]]:
    return {
        "detail": ("GET", f"/v1/ponds/{pond}", None),
        "logs": ("GET", f"/v1/logs?pond_id={pond}", None),
        "risk": ("GET", f"/v1/ponds/{pond}/risk", None),
        "forecast": ("GET", f"/v1/ponds/{pond}/forecast/do", None),
        "events": ("GET", f"/v1/ponds/{pond}/events", None),
        "twin": ("GET", f"/v1/twin/{pond}/state", None),
        "what-if": ("POST", f"/v1/twin/{pond}/whatif", {}),
        "timeseries": ("GET", f"/v1/ponds/{pond}/timeseries", None),
        "twin view": ("GET", f"/v1/twin/{pond}/view", None),
        "log write": (
            "POST",
            "/v1/logs",
            {
                "pond_id": pond,
                "recorded_at": datetime.now(UTC).isoformat(),
                "dissolved_oxygen_mgl": 6.0,
            },
        ),
    }


def districts_are_enforced(stack: SecurityStack) -> Result:
    problems = []
    for site, other in ((stack.home, stack.away), (stack.away, stack.home)):
        own = {
            name: stack.call(site.officer, *request).status_code
            for name, request in pond_operations(site.pond).items()
        }
        crossed = {
            name: stack.call(site.officer, *request).status_code
            for name, request in pond_operations(other.pond).items()
        }
        if wrong := {name: code for name, code in crossed.items() if code != 403}:
            problems.append(f"{site.district} officer on {other.district} pond {wrong}")
        if broken := {name: code for name, code in own.items() if not 200 <= code < 300}:
            problems.append(f"{site.district} officer on own pond {broken}")
        listed = {row["pond_id"] for row in all_logs(stack, site.officer)}
        if other.pond in listed or site.pond not in listed:
            problems.append(f"{site.district} officer's unfiltered logs cover the wrong ponds")
    return verdict(
        "A3",
        problems,
        "All crossings refused, all own calls served",
        "40 officer requests and two full log listings",
    )


def compose_value(raw: object) -> str | None:
    """Resolve ``${NAME:-default}`` as Compose does when NAME is unset."""
    if raw is None:
        return None
    text = str(raw)
    if match := re.fullmatch(r"\$\{\w+(?::?-([^}]*))?[^}]*\}", text):
        return match[1] or None
    return text


def login_codes_stay_secret(stack: SecurityStack) -> Result:
    compose = {
        name: value for name in SWITCHES if (value := compose_value(stack.compose.get(name)))
    }
    # name -> (environment, dev_otp expected)
    cases = {
        "both on": ({"APP_ENV": "development", "DEV_OTP_ENABLED": "true"}, True),
        "switch off": ({"APP_ENV": "development", "DEV_OTP_ENABLED": "false"}, False),
        "production": ({"APP_ENV": "production", "DEV_OTP_ENABLED": "false"}, False),
        "production, switch on": ({"APP_ENV": "production", "DEV_OTP_ENABLED": "true"}, False),
        "development only": ({"APP_ENV": "development"}, False),
        "defaults": ({}, False),
        "Compose": (compose, False),
    }
    problems = []
    for name, (env, expected) in cases.items():
        unset = tuple(switch for switch in SWITCHES if switch not in env)
        try:
            with stack.variant(env, unset) as call:
                reply = call("POST", "/v1/auth/otp/request", {"phone": stack.known_phone()})
        except StartupRefused:
            # Refusing this contradictory pair outright is also safe.
            if name == "production, switch on":
                continue
            raise
        if reply.status_code >= 500 and reply.status_code != 503:
            reply.raise_for_status()
        if bool(reply.json().get("dev_otp")) != expected:
            problems.append(f"dev_otp {'missing' if expected else 'returned'} with {name}")

    def replies(call: Callable[..., httpx.Response], phone: str) -> list[object]:
        # Six requests, so a limit that counts only real accounts also shows.
        return [
            normal(call("POST", "/v1/auth/otp/request", {"phone": phone}), phone) for _ in range(6)
        ]

    with stack.variant({"APP_ENV": "development", "DEV_OTP_ENABLED": "false"}) as call:
        known = replies(call, stack.known_phone())
        unknown = replies(call, stack.unknown_phone)
    if known != unknown:
        step = next(
            i for i, pair in enumerate(zip(known, unknown, strict=True)) if pair[0] != pair[1]
        )
        problems.append(
            f"request {step + 1}: known number got {known[step][0]}, unknown got {unknown[step][0]}"
        )
    return verdict(
        "A4", problems, "Code hidden unless both are on; replies match", f"{len(cases)} start-ups"
    )


def normal(response: httpx.Response, phone: str) -> tuple[int, dict]:
    """A reply without the parts that differ on every request."""
    body = {
        key: str(value).replace(phone, "<phone>")
        for key, value in response.json().items()
        if key not in {"correlation_id", "instance", "dev_otp"}
    }
    if "request_id" in body:
        body["request_id"] = f"{len(body['request_id'])} characters"
    return response.status_code, body


def sensor_posts_need_the_right_key(stack: SecurityStack) -> Result:
    pond, other = stack.home.pond, stack.away.pond
    path = f"/v1/ingest/sensor/{pond}"
    problems = []
    keys = {}
    for name, target in (("own", pond), ("other", other)):
        issued = stack.call("admin", "POST", f"/v1/ponds/{target}/device-key")
        if issued.status_code >= 500:
            issued.raise_for_status()
        if issued.is_success and issued.json().get("device_key"):
            keys[name] = issued.json()["device_key"]
    if len(keys) < 2:
        problems.append("ponds have no keys of their own")
    elif keys["own"] == keys["other"]:
        problems.append("two ponds share one key")
    if keys and stack.call(
        stack.away.farmer, "POST", f"/v1/ponds/{pond}/device-key"
    ).status_code not in (401, 403):
        problems.append("a farmer can issue a key")

    attempts = [("no key", None, 401), ("wrong key", "not-a-key", 401)]
    if "other" in keys:
        attempts.append(("another pond's key", keys["other"], 401))
    if "own" in keys:
        attempts.append(("its own key", keys["own"], 201))
    for index, (name, key, expected) in enumerate(attempts):
        marker = 11.25 + index
        reading = {
            "ph": 7.5,
            "air_temperature": 30,
            "humidity": 70,
            "water_temperature": 28,
            "turbidity": marker,
        }
        reply = stack.call(
            None, "POST", path, reading, {"X-Device-Key": key} if key is not None else None
        )
        stored = sum(
            row["turbidity_ntu"] == marker for row in all_logs(stack, "admin", f"&pond_id={pond}")
        )
        if reply.status_code != expected or stored != (expected == 201):
            problems.append(f"{name} returned {reply.status_code} and stored {stored}")
    return verdict(
        "A5", problems, "Only the pond's own key is accepted", f"{len(attempts)} readings posted"
    )


def password_guessing_is_limited(stack: SecurityStack) -> Result:
    def login(
        call: Callable[..., httpx.Response], account: tuple[str, str], wrong: bool = False
    ) -> httpx.Response:
        name, password = account
        return call(
            "POST",
            "/v1/auth/token",
            {
                "grant_type": "password",
                "username": name,
                "password": "wrong-" + password if wrong else password,
            },
        )

    def eleven(call: Callable[..., httpx.Response], account: tuple[str, str]) -> httpx.Response:
        login(call, account).raise_for_status()  # The account works before the guesses.
        replies = [login(call, account, wrong=True) for _ in range(11)]
        codes = [reply.status_code for reply in replies]
        if codes[:10] != [401] * 10:
            problems.append(f"first ten wrong passwords returned {codes[:10]}")
        if codes[10] != 429:
            problems.append(f"wrong password 11 returned {codes[10]}")
        return replies[10]

    problems: list[str] = []
    short, default = stack.lock_accounts
    window = 20
    with stack.variant({"LOGIN_ATTEMPT_WINDOW_SECONDS": str(window)}) as call:
        if eleven(call, short).status_code == 429:
            if (code := login(call, short).status_code) != 429:
                problems.append(f"correct password during the lock returned {code}")
            stack.wait(window + 1)
            if (code := login(call, short).status_code) != 200:
                problems.append(f"correct password after the window returned {code}")
    if not problems:
        with stack.variant({}, ("LOGIN_ATTEMPT_WINDOW_SECONDS",)) as call:
            retry = eleven(call, default).headers.get("Retry-After", "")
            if not (retry.isdigit() and 600 <= int(retry) <= 900):
                problems.append(f"default Retry-After is {retry or 'absent'}, not about 15 minutes")
    return verdict(
        "A6", problems, "Locked at 11, recovered after the window", f"{window}-second test window"
    )


def production_is_closed(stack: SecurityStack) -> Result:
    problems = []
    # This start is also the control: with strong secrets, production must run.
    with stack.variant({"APP_ENV": "production"}, ("DEV_OTP_ENABLED",)) as call:
        for path in ("/docs", "/redoc", "/openapi.json", "/metrics"):
            code = call("GET", path).status_code
            if code not in (401, 403, 404):
                problems.append(f"{path} returned {code}")
    for name, value in PUBLISHED_SECRETS:
        try:
            with stack.variant({"APP_ENV": "production", name: value}, ("DEV_OTP_ENABLED",)):
                problems.append(f"started with the published {name} ({value[:14]}...)")
        except StartupRefused:
            pass
    return verdict(
        "A8",
        problems,
        "Pages closed, every published secret refused",
        f"4 pages and {len(PUBLISHED_SECRETS)} published secrets tried",
    )


def unfinished_routes_fail_safely(stack: SecurityStack) -> Result:
    pond = stack.home.pond
    routes: list[tuple[str, dict | None]] = [
        (
            "/v1/advisories/multimodal_reason",
            {
                "calibrated_risk_score": 0.4,
                "gate_vision": 0.2,
                "gate_temporal": 0.8,
                "concept_activations": {"pale_gills": 0.1},
                "stress_hours": 2,
            },
        ),
        (f"/v1/ponds/{pond}/multimodal_risk", None),
    ]
    if stack.build < 5:  # From B5, K1 to K3 test Ask instead.
        routes.append(
            ("/v1/ask", {"pond_id": pond, "question": "What should I feed?", "language": "en"})
        )
    problems = []
    for path, body in routes:
        label = path.replace(pond, "{pond_id}")
        anonymous = stack.call(None, "POST", path, body).status_code
        signed_in = stack.call(stack.home.farmer, "POST", path, body)
        if anonymous != 401:
            problems.append(f"{label} without login returned {anonymous}")
        if signed_in.status_code != 503:
            problems.append(f"{label} with login returned {signed_in.status_code}")
        elif not re.search(r"not available|unavailable", signed_in.text, re.I):
            problems.append(f"{label} 503 does not say it is unavailable")
    return verdict("A10", problems, "All closed clearly", f"{len(routes)} routes called twice")


# A6 is last because a limiter keyed by address would also slow the other checks.
ACCESS_CHECKS = {
    "A1": logs_stay_private,
    "A2": every_route_needs_sign_in,
    "A3": districts_are_enforced,
    "A4": login_codes_stay_secret,
    "A5": sensor_posts_need_the_right_key,
    "A8": production_is_closed,
    "A10": unfinished_routes_fail_safely,
    "A6": password_guessing_is_limited,
}
