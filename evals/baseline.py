"""Black-box probes of the historical build, using only a disposable local stack."""

# Commands are fixed argv vectors and run without a shell.
# ruff: noqa: S603, S607

from __future__ import annotations

import os
import secrets
import socket
import subprocess
import sys
import time
from contextlib import ExitStack, contextmanager
from dataclasses import dataclass
from datetime import UTC, datetime
from pathlib import Path
from tempfile import TemporaryDirectory
from typing import TYPE_CHECKING

import httpx
from playwright.sync_api import sync_playwright
from testcontainers.postgres import PostgresContainer
from testcontainers.redis import RedisContainer

if TYPE_CHECKING:
    from collections.abc import Iterator

BASELINE = "b074e9a"


@dataclass(frozen=True)
class Probe:
    id: str
    expected: str
    got: str
    evidence: str
    matches_audit: bool


def docker_host() -> str:
    return subprocess.check_output(
        ["docker", "context", "inspect", "--format", "{{.Endpoints.docker.Host}}"],
        text=True,
    ).strip()


def free_port() -> int:
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        return int(sock.getsockname()[1])


def run_setup(command: list[str], cwd: Path, env: dict[str, str]) -> None:
    result = subprocess.run(
        command, cwd=cwd, env=env, capture_output=True, timeout=300, check=False
    )
    if result.returncode:
        # Seed output may contain the disposable credentials. Only retain the exit status.
        if "scripts.seed_db" in command:
            raise RuntimeError(f"Seed setup exited {result.returncode}")
        raise RuntimeError(
            f"{command[0]} setup exited {result.returncode}: "
            f"{result.stderr.decode(errors='replace')[-2500:]}"
        )


@contextmanager
def service(
    command: list[str], cwd: Path, env: dict[str, str], ready: str, log: Path
) -> Iterator[None]:
    with (
        log.open("w+") as output,
        subprocess.Popen(
            command, cwd=cwd, env=env, stdout=output, stderr=subprocess.STDOUT
        ) as process,
    ):
        try:
            deadline = time.monotonic() + 60
            while time.monotonic() < deadline and process.poll() is None:
                try:
                    if httpx.get(ready, timeout=1, trust_env=False).is_success:
                        break
                except httpx.TransportError:
                    pass
                time.sleep(0.2)
            else:
                output.seek(0)
                raise RuntimeError(f"{command[0]} did not start: {output.read()[-2500:]}")
            yield
        finally:
            if process.poll() is None:
                process.terminate()
                try:
                    process.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait()


@contextmanager
def baseline_tree(repo: Path, checkout: Path | None) -> Iterator[Path]:
    revision = subprocess.check_output(["git", "rev-parse", BASELINE], cwd=repo, text=True).strip()
    if checkout is not None:
        actual = subprocess.check_output(
            ["git", "rev-parse", "HEAD"], cwd=checkout, text=True
        ).strip()
        if actual != revision:
            raise ValueError(f"Expected {revision} in baseline checkout, found {actual}")
        if subprocess.check_output(["git", "status", "--porcelain"], cwd=checkout):
            raise ValueError("Baseline checkout has tracked changes or unignored files")
        yield checkout
        return
    with TemporaryDirectory(prefix="aquaverse-audit-") as directory:
        path = Path(directory)
        archive = path / "baseline.tar"
        subprocess.run(["git", "archive", "-o", str(archive), revision], cwd=repo, check=True)
        subprocess.run(["tar", "-xf", str(archive), "-C", str(path)], check=True)
        yield path


def evaluate(repo: Path, checkout: Path | None) -> list[Probe]:
    with (
        baseline_tree(repo, checkout) as target,
        TemporaryDirectory(prefix="aquaverse-eval-") as directory,
        ExitStack() as stack,
    ):
        env = os.environ.copy()
        if not env.get("DOCKER_HOST"):
            env["DOCKER_HOST"] = docker_host()
            os.environ["DOCKER_HOST"] = env["DOCKER_HOST"]
        password = secrets.token_urlsafe(24)
        pg = stack.enter_context(
            PostgresContainer(
                "timescale/timescaledb-ha:pg16", username="eval", password=password, dbname="eval"
            )
        )
        redis = stack.enter_context(RedisContainer("redis:7-alpine"))
        env.update(
            DATABASE_URL=pg.get_connection_url(driver="asyncpg"),
            REDIS_URL=f"redis://{redis.get_container_host_ip()}:{redis.get_exposed_port(6379)}/0",
            ADMIN_PASSWORD=password,
            OFFICER_PASSWORD=secrets.token_urlsafe(24),
            APP_SECRET_KEY=secrets.token_urlsafe(32),
            INTERNAL_API_TOKEN=secrets.token_urlsafe(32),
            APP_ENV="development",
            VITE_USE_MSW="false",
            BROWSER="none",
        )
        run_setup([sys.executable, "-m", "alembic", "upgrade", "head"], target, env)
        run_setup([sys.executable, "-m", "scripts.seed_db"], target, env)
        frontend = target / "frontend"
        run_setup(["npm", "ci", "--no-audit"], frontend, env)
        api_port, dashboard_port = free_port(), free_port()
        while dashboard_port == api_port:
            dashboard_port = free_port()
        api = f"http://127.0.0.1:{api_port}"
        dashboard = f"http://127.0.0.1:{dashboard_port}"
        stack.enter_context(
            service(
                [
                    sys.executable,
                    "-m",
                    "uvicorn",
                    "app.main:app",
                    "--host",
                    "127.0.0.1",
                    "--port",
                    str(api_port),
                ],
                target,
                env,
                f"{api}/v1/health",
                Path(directory) / "api.log",
            )
        )
        env["API_PORT"] = str(api_port)
        stack.enter_context(
            service(
                [
                    "node",
                    "node_modules/vite/bin/vite.js",
                    "--host",
                    "127.0.0.1",
                    "--port",
                    str(dashboard_port),
                    "--strictPort",
                    "--open",
                    "false",
                ],
                frontend,
                env,
                dashboard,
                Path(directory) / "dashboard.log",
            )
        )
        with httpx.Client(base_url=api, timeout=35, trust_env=False) as client:
            login = (
                client.post(
                    "/v1/auth/token",
                    json={
                        "grant_type": "password",
                        "username": "aquaverse_admin",
                        "password": password,
                    },
                )
                .raise_for_status()
                .json()
            )
            token = login["access_token"]
            client.headers["Authorization"] = f"Bearer {token}"
            ponds = client.get("/v1/ponds").raise_for_status().json()["items"]
            if len(ponds) != 1:
                raise ValueError("Expected one pond from the audited fixture")
            pond = ponds[0]["id"]
            return [
                dashboard_risk(client, dashboard, pond, token),
                unknown_log_field(client, pond),
                ask_uses_question(client, pond),
                what_if_aeration(client, pond),
            ]


def dashboard_risk(client: httpx.Client, dashboard: str, pond: str, token: str) -> Probe:
    endpoint = f"/v1/ponds/{pond}/risk"
    risk = client.get(endpoint).raise_for_status().json()
    errors: list[str] = []
    with (
        sync_playwright() as playwright,
        playwright.chromium.launch(executable_path=os.environ.get("EVAL_CHROMIUM")) as browser,
    ):
        page = browser.new_page()
        page.on("pageerror", lambda error: errors.append(str(error)))
        page.add_init_script(f"""
            localStorage.setItem('auth_token', {token!r});
            localStorage.setItem('auth_user', JSON.stringify({{username: 'Evaluator', role: 'admin'}}));
        """)
        with page.expect_response(lambda response: response.url.endswith(endpoint)) as received:
            page.goto(f"{dashboard}/ponds/{pond}", wait_until="domcontentloaded")
        live_risk = received.value.json()
        page.get_by_text("Something went wrong!", exact=False).wait_for(timeout=10_000)
    matched = (
        "risk_score" in risk
        and "risk_score" in live_risk
        and "risk" not in live_risk
        and received.value.status == 200
    )
    return Probe(
        "D2",
        "Live risk renders the pond view",
        "Pond error boundary rendered",
        f"Browser risk response HTTP {received.value.status} includes risk_score, "
        f"excludes risk; {len(errors)} uncaught browser errors",
        matched,
    )


def unknown_log_field(client: httpx.Client, pond: str) -> Probe:
    field = "audit_unrecognized_field"
    response = client.post(
        "/v1/logs",
        json={
            "pond_id": pond,
            "recorded_at": datetime.now(UTC).isoformat(),
            "dissolved_oxygen_mgl": 6.0,
            field: "planted input",
        },
    )
    accepted = response.status_code == 201 and field not in response.json()
    return Probe(
        "R2",
        f"HTTP 422 naming {field}",
        f"HTTP {response.status_code}",
        f"{field} was discarded from the accepted response"
        if accepted
        else "Did not reproduce silent acceptance",
        accepted,
    )


def ask_uses_question(client: httpx.Client, pond: str) -> Probe:
    answers = []
    for question in ("What should I feed today?", "Is this a white spot symptom?"):
        result = client.post(
            "/v1/ask",
            json={
                "pond_id": pond,
                "question": question,
                "language": "en",
            },
        ).raise_for_status()
        answers.append(result.json()["answer"])
    same = answers[0] == answers[1]
    matched = (
        same
        and "day 52 of culture" in answers[0]
        and ("What should today's feeding decision be, and why?" in answers[0])
    )
    return Probe(
        "K2",
        "Feed and disease questions receive topic-specific answers",
        "Identical answers" if same else "Different answers",
        "Both replies embed the audited fixed culture day and feeding prompt"
        if matched
        else "Did not reproduce the audited reply",
        matched,
    )


def what_if_aeration(client: httpx.Client, pond: str) -> Probe:
    doses = (0, 24)
    results = [
        client.post(f"/v1/twin/{pond}/whatif", json={"aeration_hours": dose})
        .raise_for_status()
        .json()
        for dose in doses
    ]
    oxygen = [value["simulated_state"]["dissolved_oxygen_mgl"] for value in results]
    matched = (
        oxygen[0] is not None
        and oxygen[0] == oxygen[1]
        and all("aeration_hours" not in value["scenario"] for value in results)
    )
    return Probe(
        "K4",
        "Aeration input is applied and changes simulated oxygen",
        f"Oxygen with 0 and 24 hours of aeration: {oxygen}",
        "Both HTTP 200 responses dropped aeration_hours"
        if matched
        else "Did not reproduce the ignored control",
        matched,
    )
