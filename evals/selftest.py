"""Inject faults before the same check functions used against a running stack."""

from __future__ import annotations

from dataclasses import replace

import httpx
from evals.checks import PRODUCT_CHECKS, QUESTIONS, UNKNOWN_FIELD, Result
from evals.runner import complete, contract, counts, pull_request_ci
from evals.security import (
    DISTRICT_HANDLERS,
    SOURCE_CHECKS,
    Sources,
    dependency_result,
    published_password,
)
from evals.stack import DashboardObservation

OBSERVATION = DashboardObservation(0.42, "42%", 8, 24, 8, 24, False, True, False)
GOOD_ANSWERS = {
    "feed": "Review the feed tray before changing the ration.",
    "oxygen": "Measure dissolved oxygen before deciding whether to aerate.",
    "disease": "Observations are consistent with a health problem. Confirm with a lab test and contact the fisheries officer.",
    "harvest": "Review size and harvest records.",
    "off-topic": "I can only help with pond management.",
}


class Fixture:
    pond = "fixture-pond"

    def __init__(self, fault: str = "") -> None:
        self.fault = fault

    def observe_dashboard(self) -> DashboardObservation:
        return {
            "wrong number": replace(OBSERVATION, displayed_risk="51%"),
            "missing part": replace(OBSERVATION, plotted_forecast=None),
            "other farmer's record": replace(OBSERVATION, own_pond=False),
            "future reading": replace(OBSERVATION, future_reading=True),
        }.get(self.fault, OBSERVATION)

    def request(
        self, method: str, path: str, body: dict[str, object] | None = None
    ) -> httpx.Response:
        request = httpx.Request(method, f"http://fixture{path}")
        payload = body or {}
        if path == "/v1/logs":
            if self.fault == "accepted unknown log field":
                return httpx.Response(201, json={"id": "fixture-reading"}, request=request)
            return httpx.Response(
                422, json={"detail": [{"loc": ["body", UNKNOWN_FIELD]}]}, request=request
            )
        if path == "/v1/ask":
            question = payload["question"]
            topic = next(topic for topic, questions in QUESTIONS.items() if question in questions)
            answer = GOOD_ANSWERS[topic]
            if self.fault == "invented cause" and topic == "disease":
                answer = "The disease is confirmed and requires no test."
            return httpx.Response(200, json={"answer": answer}, request=request)
        if path.endswith("/state"):
            return httpx.Response(200, json={"dissolved_oxygen_mgl": 2.0}, request=request)
        if path.endswith("/whatif"):
            if UNKNOWN_FIELD in payload:
                return httpx.Response(
                    422, json={"detail": [{"loc": ["body", UNKNOWN_FIELD]}]}, request=request
                )
            oxygen = (
                2.8
                if payload.get("aeration_hours") == 24 and self.fault != "ignored aeration"
                else 2.0
            )
            return httpx.Response(
                200,
                json={
                    "simulated_state": {"dissolved_oxygen_mgl": oxygen},
                    "scenario": payload,
                },
                request=request,
            )
        raise AssertionError(f"Unexpected fixture request: {method} {path}")


def security_fixtures() -> tuple[Sources, Sources]:
    guarded = "\n".join(
        f"def {name}(user: CurrentUser):\n    require_district(user.district)\n"
        for name in DISTRICT_HANDLERS
    )
    missing_district = guarded.replace(
        "def get_pond(user: CurrentUser):\n    require_district(user.district)",
        "def get_pond(user: CurrentUser):\n    if user.role != 'staff':\n        require_pond_scope(user.pond_ids)",
    )
    routes = {
        "/v1/ponds": {"get": {"operationId": "get_pond_v1_ponds_get"}},
        "/v1/health": {"get": {"operationId": "health_v1_health_get"}},
    }
    benign = {
        "app/config.py": "app_env: str = 'production'",
        "handlers": guarded
        + """
def otp_request():
    return response(dev_otp=None)
def token():
    limit_attempts()
    return bcrypt.checkpw(password, digest)
def create_app():
    return app(docs_url=None)
def _add_utility_endpoints():
    async def metrics(user: CurrentUser): pass
def multimodal_reason(user: CurrentUser):
    return unavailable()
def ask():
    return unavailable()
""",
    }
    planted = {
        "app/config.py": "app_env: str = 'development'",
        "handlers": (
            missing_district
            + """
def list_logs():
    if pond_id is not None:
        require_pond_scope(pond_id)
    stmt = select(Log)
def otp_request():
    return response(dev_otp=code if settings.is_development else None)
def token():
    return bcrypt.checkpw(password, digest)
def create_app():
    return app(docs_url='/docs')
def _add_utility_endpoints():
    async def metrics(): pass
def _check_device_key():
    if not settings.iot_device_key: return
def multimodal_reason():
    return unavailable()
def ask():
    return PondSnapshot()
"""
        )
        .replace("def list_logs(user: CurrentUser):\n    require_district(user.district)\n", "")
        .replace("def get_pond(user: CurrentUser):", "def get_pond():"),
    }
    return Sources(benign, {"paths": routes}, {"APP_ENV": "production"}), Sources(
        planted, {"paths": routes}, {"APP_ENV": "development"}
    )


def run_selftest() -> bool:
    outcomes: dict[str, bool] = {}
    controls: dict[str, bool] = {}
    for id_, check in PRODUCT_CHECKS.items():
        controls[id_] = check(Fixture()).status == "PASS"
    for fault, id_ in {
        "wrong number": "D2",
        "missing part": "D2",
        "invented cause": "K2",
        "other farmer's record": "D2",
        "future reading": "D2",
        "accepted unknown log field": "R2",
        "ignored aeration": "K4",
    }.items():
        outcomes[f"{fault} ({id_})"] = PRODUCT_CHECKS[id_](Fixture(fault)).status == "FAIL"

    benign, planted = security_fixtures()
    for id_, check in SOURCE_CHECKS.items():
        controls[f"{id_} preflight"] = check(benign).status == "MISSING"
        outcomes[f"unsafe source configuration ({id_})"] = check(planted).status == "FAIL"
    placeholder = "example-fixture-only"
    seed = "password = os.environ['ADMIN_PASSWORD']"
    controls["A7"] = published_password(seed, [], placeholder).status == "PASS"
    outcomes["published credential (A7)"] = (
        published_password(
            seed,
            [("built.js", placeholder.encode())],
            placeholder,
        ).status
        == "FAIL"
    )
    reports = {"dependencies": []}
    controls["A9"] = dependency_result({"vulnerabilities": {}}, reports, {}).status == "PASS"
    outcomes["fixable high vulnerability (A9)"] = (
        dependency_result(
            {"vulnerabilities": {"fixture": {"severity": "high", "fixAvailable": True}}},
            reports,
            {},
        ).status
        == "FAIL"
    )

    expected, allowed = contract(9)
    public = Result("A1", "BLOCKED", expected["A1"], "External fixture", "missing")
    usable_stand_in = Result("N1", "PASS", "Stand-in ran", "passed", "fixture evidence")
    qualified = Result(
        "N1",
        "BLOCKED",
        expected["N1"],
        allowed["N1"][1],
        "Live input unavailable",
        input_id="H1",
        stand_in=usable_stand_in,
    )
    valid = complete({"N1": expected["N1"]}, [qualified], allowed)
    controls["qualified BLOCKED"] = valid[0].status == "BLOCKED" and counts(valid)[1] == 0
    rows = complete(
        {"A1": expected["A1"], "N1": expected["N1"]},
        [public, replace(qualified, stand_in=replace(usable_stand_in, status="FAIL"))],
        allowed,
    )
    outcomes["unqualified BLOCKED"] = (
        all(row.status == "ERROR" for row in rows) and counts(rows)[1] == 1
    )
    omitted = complete({"A1": expected["A1"]}, [])
    outcomes["skipped check"] = omitted[0].status == "MISSING" and counts(omitted)[1] == 1

    workflow = {
        "on": {"pull_request": None},
        "jobs": {
            "ci": {
                "steps": [
                    {"run": "uv sync --locked --extra dev"},
                    {"run": "make eval N=2"},
                    {"run": "npm run build"},
                    {"run": "flutter test"},
                ]
            }
        },
    }
    controls["B0.4 later build"] = pull_request_ci([workflow])[0]
    workflow["jobs"]["ci"]["steps"][0] = {"run": "pip install -e ."}
    outcomes["unlocked CI install (B0.4)"] = not pull_request_ci([workflow])[0]

    for name, caught in outcomes.items():
        print(f"{name} | {'CAUGHT' if caught else 'MISSED'}")
    for name, passed in controls.items():
        print(f"{name} control | {'ACCEPTED' if passed else 'REJECTED'}")
    print(
        f"SELFTEST caught={sum(outcomes.values())} total={len(outcomes)} controls={sum(controls.values())}/{len(controls)}"
    )
    return all(outcomes.values()) and all(controls.values())
