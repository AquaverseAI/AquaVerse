"""Defensive preflight checks for the B1 security contract."""

# Commands use fixed argv vectors and run without a shell.
# ruff: noqa: S603, S607

from __future__ import annotations

import ast
import json
import os
import subprocess
import sys
import tempfile
from dataclasses import dataclass
from pathlib import Path

import httpx
import yaml
from evals.checks import Result
from evals.stack import run_setup

METHODS = {"get", "post", "put", "patch", "delete", "head", "options", "trace"}
PUBLIC_PATHS = {
    "/v1/health",
    "/v1/auth/token",
    "/v1/auth/login",
    "/v1/auth/otp/request",
    "/v1/auth/otp/verify",
}
DIRECT_LOGIN = {"CurrentUser", "CurrentStaff", "CurrentFarmer"}
DISTRICT_HANDLERS = {
    "get_pond",
    "list_logs",
    "get_pond_risk",
    "get_do_forecast",
    "get_pond_events",
    "get_twin_state",
    "whatif",
}
HIGH = {"critical", "high"}

EXPECTATIONS = {
    "A1": "Unfiltered log pagination contains no other farmer's records",
    "A2": "All non-exempt /v1 operations return 401 without credentials",
    "A3": "Officers are denied access to out-of-district pond endpoints",
    "A4": "OTP exposure requires both switches and lookup replies match",
    "A5": "Missing, invalid and another pond's keys are rejected with no write",
    "A6": "Attempt 11 returns 429 and correct password works after the wait",
    "A7": "No published password in tracked files or bundle, seed requires the environment",
    "A8": "Production closes docs and metrics and refuses default secrets",
    "A9": "No fixable high or critical finding in either dependency audit",
    "A10": "Image and Ask require sign-in and unavailable routes return clear 503",
}


@dataclass
class Sources:
    files: dict[str, str]
    openapi: dict[str, object]
    composed_environment: dict[str, object]

    def function(self, name: str) -> ast.FunctionDef | ast.AsyncFunctionDef:
        definitions = (
            node
            for source in self.files.values()
            for node in ast.parse(source).body
            if isinstance(node, ast.FunctionDef | ast.AsyncFunctionDef)
        )
        return next(node for node in definitions if node.name == name)


def load_sources(target: Path) -> Sources:
    paths = [
        target / "app/config.py",
        target / "app/main.py",
        *sorted(target.glob("app/**/router.py")),
    ]
    return Sources(
        {str(path.relative_to(target)): path.read_text() for path in paths},
        yaml.safe_load((target / "openapi.yaml").read_text()),
        yaml.safe_load((target / "infra/docker-compose.yml").read_text())["x-common-env"],
    )


def preflight(id_: str, absent: bool, detail: str, evidence: str) -> Result:
    return Result(
        id_,
        "FAIL" if absent else "MISSING",
        EXPECTATIONS[id_],
        detail if absent else "No audited source pattern found; runtime coverage pending",
        evidence + " (source/configuration only)",
    )


def has_login(node: ast.FunctionDef | ast.AsyncFunctionDef) -> bool:
    return any(
        isinstance(child, ast.Name) and child.id in DIRECT_LOGIN for child in ast.walk(node.args)
    )


def log_scope(source: Sources) -> Result:
    body = source.function("list_logs")
    conditional_guard = any(
        isinstance(node, ast.If)
        and "pond_id is not None" in ast.unparse(node.test)
        and "require_pond_scope" in ast.unparse(node)
        for node in body.body
    )
    unrestricted = any(
        isinstance(node, ast.Assign) and ast.unparse(node.value) == "select(Log)"
        for node in body.body
    )
    return preflight(
        "A1",
        conditional_guard and unrestricted,
        "Default log query lacks an ownership predicate",
        "app/ingest/router.py list_logs; no cross-account requests made",
    )


def route_auth(source: Sources) -> Result:
    paths = source.openapi["paths"]
    operations = [
        (method, path, operation)
        for path, config in paths.items()
        if path.startswith("/v1/") and path not in PUBLIC_PATHS
        for method, operation in config.items()
        if method in METHODS
    ]
    resolved = 0
    absent = 0
    for _, _, operation in operations:
        if operation.get("security") or source.openapi.get("security"):
            continue
        name = operation["operationId"].partition("_v1_")[0]
        try:
            handler = source.function(name)
        except StopIteration:
            continue
        resolved += 1
        absent += int(not has_login(handler))
    return preflight(
        "A2",
        absent > 0,
        f"{absent} of {resolved} inspected handlers have no direct user dependency",
        f"openapi.yaml supplied {len(operations)} non-exempt operations",
    )


def district_scope(source: Sources) -> Result:
    missing = []
    for name in sorted(DISTRICT_HANDLERS):
        handler = source.function(name)
        code = ast.unparse(handler)
        if "require_pond_scope" in code and "require_district" not in code and "'staff'" in code:
            missing.append(name)
    return preflight(
        "A3",
        bool(missing),
        f"{len(missing)} of {len(DISTRICT_HANDLERS)} handlers lack a direct district guard",
        "Pond, log, forecast, event and twin handler source; no cross-district requests made",
    )


def otp_policy(source: Sources) -> Result:
    handler = source.function("otp_request")
    single_switch = any(
        isinstance(node, ast.keyword)
        and node.arg == "dev_otp"
        and isinstance(node.value, ast.IfExp)
        and ast.unparse(node.value.test) == "settings.is_development"
        for node in ast.walk(handler)
    )
    default_dev = any(
        isinstance(node, ast.AnnAssign)
        and isinstance(node.target, ast.Name)
        and node.target.id == "app_env"
        and isinstance(node.value, ast.Constant)
        and node.value.value == "development"
        for node in ast.walk(ast.parse(source.files["app/config.py"]))
    )
    compose_dev = source.composed_environment.get("APP_ENV") == "development"
    differentiates_users = any(
        isinstance(node, ast.If)
        and ast.unparse(node.test) == "user is None"
        and any(isinstance(child, ast.Raise) for child in node.body)
        for node in ast.walk(handler)
    )
    return preflight(
        "A4",
        single_switch or compose_dev or differentiates_users,
        f"Single switch={single_switch}, default development={default_dev}, "
        f"Compose development={compose_dev}, distinct missing-user branch={differentiates_users}",
        "OTP handler, settings and Compose; no OTP requested",
    )


def device_policy(source: Sources) -> Result:
    try:
        body = source.function("_check_device_key")
    except StopIteration:
        return preflight("A5", False, "", "Sensor credential configuration")
    fail_open = any(
        isinstance(node, ast.If)
        and ast.unparse(node.test) == "not settings.iot_device_key"
        and any(isinstance(child, ast.Return) and child.value is None for child in node.body)
        for node in ast.walk(body)
    )
    return preflight(
        "A5",
        fail_open,
        "Empty device key disables the guard",
        "app/ingest/router.py device guard; no sensor records written",
    )


def password_limit(source: Sources) -> Result:
    handler = source.function("token")
    code = ast.unparse(handler)
    unguarded = (
        "bcrypt.checkpw" in code
        and "RateLimitExceeded" not in code
        and "429" not in code
        and "limit" not in code
    )
    return preflight(
        "A6",
        unguarded,
        "Password verification has no visible attempt limiter",
        "app/identity/router.py password handler; no password guesses sent",
    )


def production_policy(source: Sources) -> Result:
    constructor = source.function("create_app")
    docs_fixed = any(
        isinstance(node, ast.keyword)
        and node.arg == "docs_url"
        and isinstance(node.value, ast.Constant)
        and node.value.value == "/docs"
        for node in ast.walk(constructor)
    )
    public_metrics = not has_login(source.function("_add_utility_endpoints")) and (
        "async def metrics()" in ast.unparse(source.function("_add_utility_endpoints"))
    )
    return preflight(
        "A8",
        docs_fixed or public_metrics,
        f"Unconditional docs path={docs_fixed}, unguarded metrics handler={public_metrics}",
        "app/main.py; production startup with default secrets remains unverified",
    )


def unfinished_policy(source: Sources) -> Result:
    handlers = ("multimodal_reason", "ask")
    unfinished = [
        name
        for name in handlers
        if (body := source.function(name))
        and (
            (name == "multimodal_reason" and not has_login(body))
            or (name == "ask" and "PondSnapshot" in ast.unparse(body))
        )
    ]
    return preflight(
        "A10",
        bool(unfinished),
        f"Unauthenticated image handler or active placeholder: {', '.join(unfinished)}",
        "Advisory endpoint source; no unguarded route invoked",
    )


SOURCE_CHECKS = {
    "A1": log_scope,
    "A2": route_auth,
    "A3": district_scope,
    "A4": otp_policy,
    "A5": device_policy,
    "A6": password_limit,
    "A8": production_policy,
    "A10": unfinished_policy,
}


def seed_fallback(source: str) -> str | None:
    for node in ast.walk(ast.parse(source)):
        if (
            isinstance(node, ast.Call)
            and ast.unparse(node.func) in {"os.environ.get", "os.getenv"}
            and len(node.args) == 2
            and isinstance(node.args[0], ast.Constant)
            and node.args[0].value == "ADMIN_PASSWORD"
            and isinstance(node.args[1], ast.Constant)
            and isinstance(node.args[1].value, str)
        ):
            return node.args[1].value
    return None


def published_password(seed: str, files: list[tuple[str, bytes]], previous: str) -> Result:
    matches = [name for name, contents in files if previous.encode() in contents]
    fallback = seed_fallback(seed) is not None
    missing_env = "ADMIN_PASSWORD" not in seed
    return Result(
        "A7",
        "FAIL" if matches or fallback or missing_env else "PASS",
        EXPECTATIONS["A7"],
        f"Literal present in {len(matches)} files, seed has hardcoded fallback={fallback}, "
        f"environment variable reference missing={missing_env}",
        ", ".join(matches)
        or "Tracked source and fresh dashboard bundle searched; literal withheld",
    )


def password_review(target: Path, repo: Path, revision: str | None) -> Result:
    baseline_seed = subprocess.check_output(
        ["git", "show", "b074e9a:scripts/seed_db.py"],
        cwd=repo,
        text=True,
    )
    previous = seed_fallback(baseline_seed)
    if not previous:
        raise RuntimeError("Unable to identify published password fixture")
    command = (
        ["git", "ls-tree", "-r", "-z", "--name-only", revision]
        if revision
        else ["git", "ls-files", "-z"]
    )
    names = subprocess.check_output(command, cwd=repo).decode().strip("\0").split("\0")
    matches = []
    needle = previous.encode()
    for name in names:
        path = target / name
        if path.is_file() and needle in path.read_bytes():
            matches.append((name, needle))
    with tempfile.TemporaryDirectory(prefix="aquaverse-dashboard-") as temporary:
        output = Path(temporary)
        run_setup(
            ["npm", "run", "build", "--", "--outDir", temporary],
            target / "frontend",
            os.environ.copy(),
        )
        if not (output / "index.html").exists():
            raise RuntimeError("No dashboard bundle was built")
        for path in output.rglob("*"):
            if path.is_file() and needle in path.read_bytes():
                matches.append((f"fresh bundle/{path.relative_to(output)}", needle))
    return published_password((target / "scripts/seed_db.py").read_text(), matches, previous)


def dependency_result(npm: dict, pip: dict, severities: dict[str, str]) -> Result:
    if "vulnerabilities" not in npm or "dependencies" not in pip:
        raise ValueError("Dependency audit output is incomplete")
    js = [
        name
        for name, report in npm["vulnerabilities"].items()
        if report["severity"] in HIGH and report["fixAvailable"]
    ]
    python = []
    unknown = []
    for dependency in pip["dependencies"]:
        for finding in dependency.get("vulns", []):
            if finding["fix_versions"]:
                severity = severities.get(finding["id"])
                if severity is None:
                    unknown.append(finding["id"])
                elif severity in HIGH:
                    python.append(dependency["name"])
    status = "FAIL" if js or python else "MISSING" if unknown else "PASS"
    return Result(
        "A9",
        status,
        EXPECTATIONS["A9"],
        f"Fixable high/critical npm={len(js)}, Python confirmed={len(python)}, Python severity unknown={len(unknown)}",
        "npm audit --omit=dev and pip-audit against locked production dependencies",
    )


def audit_process(command: list[str], directory: Path) -> dict:
    completed = subprocess.run(
        command, cwd=directory, capture_output=True, text=True, timeout=240, check=False
    )
    if completed.returncode not in (0, 1):
        raise RuntimeError(f"{command[0]} audit exited {completed.returncode}")
    return json.loads(completed.stdout)


def dependency_review(target: Path) -> Result:
    npm = audit_process(["npm", "audit", "--omit=dev", "--json"], target / "frontend")
    with tempfile.TemporaryDirectory(prefix="aquaverse-dependencies-") as temp:
        locked = subprocess.check_output(
            ["uv", "export", "--frozen", "--no-dev", "--no-emit-project", "--no-hashes"],
            cwd=target,
            text=True,
            timeout=60,
        )
        requirements = Path(temp) / "requirements.txt"
        requirements.write_text(locked)
        pip = audit_process(
            [
                str(Path(sys.executable).with_name("pip-audit")),
                "--no-deps",
                "--disable-pip",
                "-r",
                str(requirements),
                "--format=json",
            ],
            target,
        )
    # The npm result alone settles a failure. Still run and account for the
    # Python report before deferring individual advisory severity lookups.
    preliminary = dependency_result(npm, pip, {})
    if preliminary.status == "FAIL":
        return preliminary
    severities = {}
    with httpx.Client(timeout=5) as client:
        for dependency in pip["dependencies"]:
            for finding in dependency.get("vulns", []):
                if not finding["fix_versions"]:
                    continue
                ghsa = next(
                    (
                        id_
                        for id_ in [finding["id"], *finding.get("aliases", [])]
                        if id_.startswith("GHSA-")
                    ),
                    None,
                )
                if ghsa is not None:
                    try:
                        response = client.get(f"https://api.github.com/advisories/{ghsa}")
                    except httpx.TransportError:
                        continue
                    if response.is_success and response.json().get("severity"):
                        severities[finding["id"]] = response.json()["severity"]
    return dependency_result(npm, pip, severities)
