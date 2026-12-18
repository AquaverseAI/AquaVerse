"""Disposable loopback HTTP and browser stack for an AquaVerse checkout."""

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
class DashboardObservation:
    risk_score: float | None
    displayed_risk: str | None
    timeseries_points: int
    forecast_points: int
    plotted_timeseries: int | None
    plotted_forecast: int | None
    render_fallback: bool
    own_pond: bool
    future_reading: bool


@dataclass
class RunningStack:
    target: Path
    client: httpx.Client
    dashboard: str
    pond: str
    token: str
    api: str
    env: dict[str, str]

    def request(
        self, method: str, path: str, body: dict[str, object] | None = None
    ) -> httpx.Response:
        return self.client.request(method, path, json=body)

    def observe_dashboard(self) -> DashboardObservation:
        prefix = f"/v1/ponds/{self.pond}"
        observed_at = datetime.now(UTC)
        risk_data = self.request("GET", f"{prefix}/risk").raise_for_status().json()
        risk = risk_data["risk_score"]
        timeseries = self.request("GET", f"{prefix}/timeseries").raise_for_status().json()
        forecast = self.request("GET", f"{prefix}/forecast/do").raise_for_status().json()
        own_pond = all(body["pond_id"] == self.pond for body in (risk_data, timeseries, forecast))
        future_reading = any(
            datetime.fromisoformat(point["recorded_at"]) > observed_at
            for point in timeseries["points"]
        )
        errors: list[str] = []
        with (
            sync_playwright() as playwright,
            playwright.chromium.launch(executable_path=os.environ.get("EVAL_CHROMIUM")) as browser,
        ):
            page = browser.new_page()
            page.on("crash", lambda _: errors.append("browser page crashed"))
            page.on("pageerror", lambda error: errors.append(str(error)))
            page.add_init_script(f"""
                localStorage.setItem('auth_token', {self.token!r});
                localStorage.setItem('auth_user', JSON.stringify({{username: 'Evaluator', role: 'admin'}}));
            """)
            with page.expect_response(
                lambda response: response.url.endswith(f"{prefix}/risk")
            ) as received:
                page.goto(f"{self.dashboard}/ponds/{self.pond}", wait_until="domcontentloaded")
            risk_response = received.value
            if not risk_response.ok or risk_response.json()["risk_score"] != risk:
                raise RuntimeError("Browser did not receive the expected live risk response")
            fallback = page.get_by_text("Something went wrong!", exact=False)
            displayed = page.get_by_test_id("pond-risk-score")
            series_chart = page.get_by_test_id("pond-timeseries-chart")
            forecast_chart = page.get_by_test_id("pond-forecast-chart")
            fallback.or_(displayed).first.wait_for(timeout=10_000)
            if errors:
                raise RuntimeError("Browser error: " + errors[0])
            if fallback.is_visible():
                return DashboardObservation(
                    risk,
                    None,
                    len(timeseries["points"]),
                    len(forecast["points"]),
                    None,
                    None,
                    True,
                    own_pond,
                    future_reading,
                )
            return DashboardObservation(
                risk,
                displayed.inner_text(),
                len(timeseries["points"]),
                len(forecast["points"]),
                int(series_chart.get_attribute("data-point-count") or "-1"),
                int(forecast_chart.get_attribute("data-point-count") or "-1"),
                False,
                own_pond,
                future_reading,
            )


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


@contextmanager
def running_stack(target: Path) -> Iterator[RunningStack]:
    with (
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
            DEV_OTP_ENABLED="true",
            S3_ACCESS_KEY_ID=secrets.token_hex(10),
            S3_SECRET_ACCESS_KEY=secrets.token_urlsafe(24),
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
            reading = client.post(
                "/v1/logs",
                json={
                    "pond_id": pond,
                    "recorded_at": datetime.now(UTC).isoformat(),
                    "dissolved_oxygen_mgl": 2.0,
                },
            )
            reading.raise_for_status()
            yield RunningStack(target, client, dashboard, pond, token, api, env)
