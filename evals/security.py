"""A7 and A9: scans of tracked files, the built dashboard and locked dependencies."""

# Commands use fixed argv vectors and run without a shell.
# ruff: noqa: S603, S607

from __future__ import annotations

import ast
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

import httpx
from evals.checks import Result
from evals.stack import run_setup

HIGH = {"critical", "high"}

EXPECTATIONS = {
    "A7": "No published password in tracked files or bundle, seed requires the environment",
    "A9": "No fixable high or critical finding in either dependency audit",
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
