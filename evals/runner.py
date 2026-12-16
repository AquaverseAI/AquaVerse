"""Run cumulative AquaVerse checks and retain their evidence."""

# Commands are fixed argv vectors and run without a shell.
# ruff: noqa: S603, S607

from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
from collections import Counter
from collections.abc import Callable
from dataclasses import asdict, replace
from datetime import UTC, datetime
from pathlib import Path
from xml.etree import ElementTree

import yaml
from evals.checks import BASELINE_REASONS, PRODUCT_CHECKS, Result

ROOT = Path(__file__).resolve().parents[1]
STATUSES = ("PASS", "FAIL", "ERROR", "BLOCKED", "MISSING", "STUCK")
EXPECTATIONS = {
    "B0.1": "Audited failures reproduced on b074e9a",
    "B0.2": "Planted errors rejected by the acceptance checks",
    "B0.3": "Lint, format, strict typing, contract and ≥181 backend tests, zero skipped",
    "B0.4": "Eval, dashboard build and Flutter tests run on every pull request",
}


def complete(
    expected: dict[str, str],
    actual: list[Result],
    allowed: dict[str, tuple[str, str]] | None = None,
) -> list[Result]:
    by_id = {row.id: row for row in actual}
    if len(by_id) != len(actual) or by_id.keys() - expected.keys():
        raise ValueError("Unexpected or duplicate check result")
    for row in actual:
        if row.status not in STATUSES:
            raise ValueError(f"Unknown status for {row.id}")
        if row.status != "BLOCKED":
            continue
        hold = (allowed or {}).get(row.id)
        stand_in = row.stand_in
        if (
            hold is None
            or row.input_id != hold[0]
            or hold[1] not in row.got
            or stand_in is None
            or stand_in.id != row.id
            or stand_in.status != "PASS"
            or not stand_in.evidence.strip()
        ):
            by_id[row.id] = replace(
                row,
                status="ERROR",
                got="Invalid BLOCKED result",
                evidence="Requires this check's GOAL.md H input and a passing stand-in result",
            )
    return [
        by_id.get(id_, Result(id_, "MISSING", description, "Not run", "No recorded result"))
        for id_, description in expected.items()
    ]


def counts(rows: list[Result]) -> tuple[Counter[str], int]:
    totals = Counter(row.status.lower() for row in rows)
    return totals, int(any(totals[state] for state in ("fail", "error", "missing", "stuck")))


def contract(build: int) -> tuple[dict[str, str], dict[str, tuple[str, str]]]:
    goal = (ROOT / "docs/GOAL.md").read_text()
    inputs = dict(re.findall(r"^\| (H[1-5]) \| ([^|]+?) \|", goal, re.M))
    rows = {}
    holds = {}
    stage = None
    for line in goal.splitlines():
        if match := re.match(r"### B(\d)\.", line):
            stage = int(match[1])
        if stage is None or stage > build:
            continue
        if match := re.match(r"\| (B0\.\d|[ADRMKFNLE]\d+) \| (.*?) \| (.*?) \|", line):
            id_, _, condition = match.groups()
            rows[id_] = EXPECTATIONS.get(id_, condition)
            if hold := re.search(r"\bH[1-5]\b", condition):
                holds[id_] = (hold[0], inputs[hold[0]])
    mapped = re.findall(r"^\| (\S+) \| B[0-9] \|", (ROOT / "docs/CONTRACT.md").read_text(), re.M)
    if len(mapped) != 60 or list(rows) != mapped[: len(rows)]:
        raise ValueError("CONTRACT.md must map the 60 GOAL.md checks in order")
    return rows, holds


def quality(directory: Path) -> tuple[bool, str]:
    report = directory / "backend.xml"
    commands = {
        "ruff": ["ruff", "check", "app/", "tests/", "scripts/", "evals/"],
        "format": ["ruff", "format", "--check", "app/", "tests/", "scripts/", "evals/"],
        "mypy --strict": ["mypy", "--strict", "app/"],
        "contract": [
            "pytest",
            "tests/contract/",
            "-m",
            "contract",
            "--junitxml",
            str(directory / "contract.xml"),
        ],
        "backend": ["pytest", "tests/unit/", "tests/integration/", "--junitxml", str(report)],
    }
    env = os.environ.copy()
    if not env.get("DOCKER_HOST"):
        env["DOCKER_HOST"] = subprocess.check_output(
            ["docker", "context", "inspect", "--format", "{{.Endpoints.docker.Host}}"],
            text=True,
            cwd=ROOT,
        ).strip()
    codes = {}
    for name, args in commands.items():
        executable = Path(sys.executable).with_name(args[0])
        with (directory / f"{name.split()[0]}.log").open("w") as output:
            codes[name] = subprocess.run(
                [str(executable), *args[1:]],
                cwd=ROOT,
                env=env,
                stdout=output,
                stderr=subprocess.STDOUT,
                check=False,
                timeout=600,
            ).returncode
    backend = test_counts(report)
    contract_counts = test_counts(directory / "contract.xml")
    outcome = ", ".join(f"{name}={value}" for name, value in codes.items())
    if backend is None or contract_counts is None:
        return False, f"{outcome}, missing pytest report"
    passed, skipped, failed = backend
    contract_passed, contract_skipped, contract_failed = contract_counts
    ok = (
        not any(codes.values())
        and passed >= 181
        and skipped == failed == 0
        and contract_passed >= 3
        and contract_skipped == contract_failed == 0
    )
    return ok, (
        f"{outcome}, backend {passed} passed/{skipped} skipped/{failed} failed, "
        f"contract {contract_passed} passed/{contract_skipped} skipped/{contract_failed} failed"
    )


def test_counts(report: Path) -> tuple[int, int, int] | None:
    if not report.exists():
        return None
    cases = ElementTree.parse(report).findall(".//testcase")  # noqa: S314 - pytest wrote the file
    skipped = sum(case.find("skipped") is not None for case in cases)
    failed = sum(
        case.find("failure") is not None or case.find("error") is not None for case in cases
    )
    return len(cases) - skipped - failed, skipped, failed


def pull_request_ci(workflows: list[dict] | None = None) -> tuple[bool, str]:
    if workflows is None:
        workflows = [
            yaml.safe_load(path.read_text()) for path in (ROOT / ".github/workflows").glob("*.yml")
        ]
    required = {"eval", "npm run build", "flutter test"}
    configured = set()
    unlocked = []
    for workflow in workflows:
        events = workflow.get(True, workflow.get("on", {}))
        if not isinstance(events, dict) or "pull_request" not in events or events["pull_request"]:
            continue
        for name, job in workflow["jobs"].items():
            commands = [
                line.strip()
                for step in job.get("steps", [])
                if "if" not in step and not step.get("continue-on-error", False)
                for line in step.get("run", "").splitlines()
            ]
            python_job = any(
                re.search(r"(?:^|/)(?:python|pytest|ruff|mypy)(?: |$)|^make eval ", command)
                for command in commands
            )
            locked = any(re.match(r"uv sync --locked(?: |$)", cmd) for cmd in commands)
            if python_job and not locked:
                unlocked.append(name)
            if job.get("if") or job.get("continue-on-error") or job.get("needs"):
                continue
            for command in commands:
                configured.add("eval" if re.fullmatch(r"make eval N=[0-9]", command) else command)
    missing = required - configured
    problems = []
    if missing:
        problems.append(f"Missing unconditional jobs: {', '.join(sorted(missing))}")
    if unlocked:
        problems.append(f"Python jobs without locked sync: {', '.join(unlocked)}")
    return not problems, "; ".join(
        problems
    ) or "Eval, dashboard and Flutter configured; Python jobs use uv.lock"


def checked(id_: str, run: Callable[[], Result]) -> Result:
    try:
        result = run()
        if result.id != id_:
            raise ValueError("Check returned an unexpected identifier")
        return result
    except Exception as exc:
        return Result(
            id_,
            "ERROR",
            "Check completes with evidence",
            type(exc).__name__,
            str(exc).splitlines()[0] if str(exc) else type(exc).__name__,
        )


def run_target(target: Path, directory: Path, *, baseline: bool, security: bool) -> list[Result]:
    from evals.security import SOURCE_CHECKS, dependency_review, load_sources, password_review
    from evals.stack import running_stack

    rows = {}
    sources = None
    if security:
        try:
            sources = load_sources(target)
        except Exception as exc:
            rows.update(
                {
                    id_: Result(id_, "ERROR", "Read source", type(exc).__name__, str(exc))
                    for id_ in SOURCE_CHECKS
                }
            )
        if sources is not None:
            for id_, check in SOURCE_CHECKS.items():
                rows[id_] = checked(id_, lambda check=check: check(sources))
        rows["A9"] = checked("A9", lambda: dependency_review(target))
    try:
        with running_stack(target) as stack:
            # R2 can insert a reading on old code. Run it after the low-oxygen scenario.
            for id_ in ("D2", "K2", "K4", "R2"):
                rows[id_] = checked(id_, lambda id_=id_: PRODUCT_CHECKS[id_](stack))
            if security:
                rows["A7"] = checked(
                    "A7",
                    lambda: password_review(
                        target,
                        ROOT,
                        "b074e9a" if baseline else None,
                    ),
                )
    except Exception as exc:
        (directory / "setup-error.log").write_text(f"{type(exc).__name__}: {exc}\n")
        for id_ in (*PRODUCT_CHECKS, *(("A7",) if security else ())):
            rows.setdefault(
                id_,
                Result(
                    id_,
                    "ERROR",
                    "Disposable stack completes",
                    type(exc).__name__,
                    "setup-error.log",
                ),
            )
        # Teardown failure is an execution error even if observations completed.
        rows["setup"] = Result(
            "setup", "ERROR", "Disposable stack completes", type(exc).__name__, "setup-error.log"
        )
    return [
        rows[id_]
        for id_ in (*PRODUCT_CHECKS, *(f"A{i}" for i in range(1, 11)), "setup")
        if id_ in rows
    ]


def write_json(path: Path, value: object) -> None:
    path.write_text(json.dumps(value, indent=2) + "\n")


def print_table(rows: list[Result]) -> None:
    print("id | status | expected | got | evidence")
    for row in rows:
        values = (row.id, row.status, row.expected, row.got, row.evidence)
        print(" | ".join(value.replace("|", r"\|").replace("\n", " ") for value in values))


def evaluate(
    build: int,
    baseline: Path | None,
    *,
    baseline_only: bool = False,
    compare: bool = False,
) -> int:
    from evals.stack import baseline_tree

    commit = subprocess.check_output(
        ["git", "rev-parse", "--short", "HEAD"],
        cwd=ROOT,
        text=True,
    ).strip()
    directory = ROOT / "evals/results" / datetime.now(UTC).strftime("%Y%m%dT%H%M%S%fZ")
    directory.mkdir(parents=True)
    history_dir = directory / "baseline"
    history_dir.mkdir()
    expected, holds = contract(build)
    try:
        with baseline_tree(ROOT, baseline) as target:
            history = run_target(target, history_dir, baseline=True, security=build >= 1)
    except Exception as exc:
        history = [
            Result("setup", "ERROR", "Audited checkout available", type(exc).__name__, str(exc))
        ]
    write_json(directory / "baseline.json", [asdict(row) for row in history])
    by_id = {row.id: row for row in history}
    reproduced = [
        id_
        for id_, reason in BASELINE_REASONS.items()
        if id_ in by_id and by_id[id_].status == "FAIL" and by_id[id_].reason == reason
    ]
    if baseline_only or compare:
        print("BASELINE b074e9a")
        print_table(history)
        print(f"Audited functional defects reproduced: {len(reproduced)}/{len(BASELINE_REASONS)}")
    if baseline_only:
        return int(
            len(reproduced) != len(BASELINE_REASONS)
            or any(row.status == "ERROR" for row in history)
        )

    current_dir = directory / "current"
    current_dir.mkdir()
    current = run_target(ROOT, current_dir, baseline=False, security=build >= 1)
    write_json(directory / "current.json", [asdict(row) for row in current])
    if compare:
        print(f"CURRENT {commit}")
        print_table(current)
        print(f"Comparison evidence: {directory.relative_to(ROOT)}")
        return int(any(row.status == "ERROR" for row in history + current))

    rows = [row for row in current if row.id in expected]
    runtime_error = any(
        row.status == "ERROR" and (row.id in PRODUCT_CHECKS or row.id == "setup")
        for row in history + current
    )
    rows.append(
        Result(
            "B0.1",
            "ERROR"
            if runtime_error
            else "PASS"
            if len(reproduced) == len(BASELINE_REASONS)
            else "FAIL",
            expected["B0.1"],
            f"Baseline reproduced {len(reproduced)}/{len(BASELINE_REASONS)}; current stack ran"
            if not runtime_error
            else "Baseline or current stack reported an execution error",
            f"{directory.relative_to(ROOT)}/baseline.json and current.json",
        )
    )
    with (directory / "selftest.log").open("w") as output:
        planted = (
            subprocess.run(
                [sys.executable, "-m", "evals.runner", "--selftest"],
                cwd=ROOT,
                stdout=output,
                stderr=subprocess.STDOUT,
                check=False,
            ).returncode
            == 0
        )
    rows.append(
        Result(
            "B0.2",
            "PASS" if planted else "FAIL",
            expected["B0.2"],
            "All mutations caught" if planted else "Self-test failed",
            f"{directory.relative_to(ROOT)}/selftest.log",
        )
    )
    for id_, run in (("B0.3", lambda: quality(directory)), ("B0.4", pull_request_ci)):

        def run_gate(id_: str = id_, run: Callable = run) -> Result:
            ok, got = run()
            evidence = str(directory.relative_to(ROOT)) if id_ == "B0.3" else ".github/workflows/"
            return Result(id_, "PASS" if ok else "FAIL", expected[id_], got, evidence)

        rows.append(checked(id_, run_gate))

    rows = complete(expected, rows, holds)
    totals, code = counts(rows)
    write_json(
        directory / "results.json",
        {
            "build": build,
            "commit": commit,
            "rows": [asdict(row) for row in rows],
            "counts": {status.lower(): totals[status.lower()] for status in STATUSES},
        },
    )
    print_table(rows)
    summary = " ".join(f"{status.lower()}={totals[status.lower()]}" for status in STATUSES)
    print(f"EVAL build={build} {summary} commit={commit}")
    return code


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build", type=int, choices=range(10), default=0)
    parser.add_argument("--baseline-tree", type=Path)
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--baseline-only", action="store_true")
    modes.add_argument("--compare", action="store_true")
    modes.add_argument("--selftest", action="store_true")
    args = parser.parse_args()
    if args.selftest:
        from evals.selftest import run_selftest

        return int(not run_selftest())
    baseline = args.baseline_tree or os.environ.get("EVAL_BASELINE_TREE")
    return evaluate(
        args.build,
        Path(baseline).resolve() if baseline else None,
        baseline_only=args.baseline_only,
        compare=args.compare,
    )


if __name__ == "__main__":
    sys.exit(main())
