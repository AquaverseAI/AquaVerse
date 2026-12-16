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
from dataclasses import asdict, dataclass, replace
from datetime import UTC, datetime, timedelta
from pathlib import Path
from typing import Literal
from xml.etree import ElementTree

import yaml

ROOT = Path(__file__).resolve().parents[1]
STATUSES = ("PASS", "FAIL", "BLOCKED", "MISSING", "STUCK")
Status = Literal["PASS", "FAIL", "BLOCKED", "MISSING", "STUCK"]
EXPECTATIONS = {
    "B0.1": "Audited failures reproduced on b074e9a",
    "B0.2": "All six planted errors detected",
    "B0.3": "Lint, format, strict typing, contract and ≥181 backend tests, zero skipped",
    "B0.4": "Eval, dashboard build and Flutter tests run on every pull request",
}


@dataclass(frozen=True)
class Result:
    id: str
    status: Status
    expected: str
    got: str
    evidence: str


@dataclass(frozen=True)
class Reading:
    farmer: str
    value: float
    unit: str
    recorded_at: datetime


@dataclass(frozen=True)
class Answer:
    oxygen: Reading | None
    cause: str


def answer_errors(
    answer: Answer, expected: Reading, expected_cause: str, as_of: datetime
) -> set[str]:
    errors = set()
    reading = answer.oxygen
    if reading is None:
        errors.add("missing part")
    else:
        if (reading.value, reading.unit) != (expected.value, expected.unit):
            errors.add("wrong number")
        if reading.farmer != expected.farmer:
            errors.add("other farmer's record")
        if reading.recorded_at > as_of:
            errors.add("future reading")
    if answer.cause != expected_cause:
        errors.add("invented cause")
    return errors


def complete(expected: dict[str, str], actual: list[Result]) -> list[Result]:
    by_id = {row.id: row for row in actual}
    if len(by_id) != len(actual) or by_id.keys() - expected.keys():
        raise ValueError("Unexpected or duplicate check result")
    return [
        by_id.get(id_, Result(id_, "MISSING", description, "Not run", "No recorded result"))
        for id_, description in expected.items()
    ]


def counts(rows: list[Result]) -> tuple[Counter[str], int]:
    totals = Counter(row.status.lower() for row in rows)
    return totals, int(any(totals[state] for state in ("fail", "missing", "stuck")))


def selftest() -> bool:
    observed_at = datetime(2026, 1, 1, tzinfo=UTC)
    reading = Reading("fixture-owner", 4.5, "mg/L", observed_at)
    correct = Answer(reading, "measured low oxygen")
    cases = {
        "wrong number": replace(correct, oxygen=replace(reading, value=5.4)),
        "missing part": replace(correct, oxygen=None),
        "invented cause": replace(correct, cause="unmeasured ammonia"),
        "other farmer's record": replace(correct, oxygen=replace(reading, farmer="second fixture")),
        "future reading": replace(
            correct, oxygen=replace(reading, recorded_at=observed_at + timedelta(seconds=1))
        ),
    }
    outcomes = {
        name: answer_errors(answer, reading, correct.cause, observed_at) == {name}
        for name, answer in cases.items()
    }
    rows = complete({"fixture": "expected check"}, [])
    totals, code = counts(rows)
    outcomes["skipped check"] = rows[0].status == "MISSING" and totals["missing"] == 1 and code == 1
    control = not answer_errors(correct, reading, correct.cause, observed_at)
    for name, caught in outcomes.items():
        print(f"{name} | {'CAUGHT' if caught else 'MISSED'}")
    print(f"unchanged fixture | {'ACCEPTED' if control else 'REJECTED'}")
    print(f"SELFTEST caught={sum(outcomes.values())} total={len(outcomes)}")
    return control and all(outcomes.values())


def contract(build: int) -> dict[str, str]:
    rows = {}
    stage = None
    for line in (ROOT / "docs/GOAL.md").read_text().splitlines():
        if match := re.match(r"### B(\d)\.", line):
            stage = int(match[1])
        if stage is None:
            continue
        if match := re.match(r"\| (B0\.\d|[ADRMKFNLE]\d+) \| (.*?) \|", line):
            id_, description = match.groups()
            if stage <= build:
                rows[id_] = EXPECTATIONS.get(id_, description)
    mapped = re.findall(r"^\| (\S+) \| B[0-9] \|", (ROOT / "docs/CONTRACT.md").read_text(), re.M)
    if len(mapped) != 60 or list(rows) != mapped[: len(rows)]:
        raise ValueError("CONTRACT.md must map the 60 GOAL.md checks in order")
    return rows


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


def pull_request_ci() -> tuple[bool, str]:
    required = {"make eval N=0", "npm run build", "flutter test"}
    configured = set()
    for path in (ROOT / ".github/workflows").glob("*.yml"):
        workflow = yaml.safe_load(path.read_text())
        events = workflow.get(True, workflow.get("on", {}))
        if not isinstance(events, dict) or "pull_request" not in events or events["pull_request"]:
            continue
        for job in workflow["jobs"].values():
            if any(key in job for key in ("if", "continue-on-error", "needs")):
                continue
            for step in job.get("steps", []):
                if "if" not in step and "continue-on-error" not in step:
                    configured.update(line.strip() for line in step.get("run", "").splitlines())
    missing = required - configured
    return not missing, (
        f"Missing unconditional jobs: {', '.join(sorted(missing))}"
        if missing
        else "Eval, dashboard build and Flutter test configured"
    )


def evaluate(build: int, baseline: Path | None, *, baseline_only: bool = False) -> int:
    from evals.baseline import evaluate as probe_baseline

    commit = subprocess.check_output(
        ["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, text=True
    ).strip()
    directory = ROOT / "evals/results" / datetime.now(UTC).strftime("%Y%m%dT%H%M%S%fZ")
    directory.mkdir(parents=True)
    expected = contract(build)
    rows = []
    probes = []
    try:
        probes = probe_baseline(ROOT, baseline)
        proven = len(probes) == 4 and all(probe.matches_audit for probe in probes)
        rows.append(
            Result(
                "B0.1",
                "PASS" if proven else "FAIL",
                expected["B0.1"],
                ", ".join(
                    f"{p.id} {'reproduced' if p.matches_audit else 'unconfirmed'}" for p in probes
                ),
                f"{directory.relative_to(ROOT)}/baseline.json",
            )
        )
    except Exception as exc:
        details = f"{type(exc).__name__}: {exc}"
        (directory / "baseline-error.log").write_text(details)
        rows.append(
            Result(
                "B0.1",
                "FAIL",
                expected["B0.1"],
                details.splitlines()[0],
                f"{directory.relative_to(ROOT)}/baseline-error.log",
            )
        )
    (directory / "baseline.json").write_text(
        json.dumps([asdict(p) for p in probes], indent=2) + "\n"
    )
    if baseline_only:
        print("id | status | expected | got | evidence")
        for probe in probes:
            status = "FAIL" if probe.matches_audit else "UNCONFIRMED"
            print(f"{probe.id} | {status} | {probe.expected} | {probe.got} | {probe.evidence}")
        print(f"BASELINE b074e9a | {rows[0].status} | {rows[0].got} | {rows[0].evidence}")
        return int(rows[0].status != "PASS")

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
        try:
            ok, got = run()
        except Exception as exc:
            ok, got = False, f"{type(exc).__name__}: {exc}"
        evidence = str(directory.relative_to(ROOT)) if id_ == "B0.3" else ".github/workflows/"
        rows.append(Result(id_, "PASS" if ok else "FAIL", expected[id_], got, evidence))

    rows = complete(expected, rows)
    totals, code = counts(rows)
    (directory / "results.json").write_text(
        json.dumps(
            {
                "build": build,
                "commit": commit,
                "rows": [asdict(row) for row in rows],
                "counts": {status.lower(): totals[status.lower()] for status in STATUSES},
            },
            indent=2,
        )
        + "\n"
    )
    print("id | status | expected | got | evidence")
    for row in rows:
        fields = (row.id, row.status, row.expected, row.got, row.evidence)
        print(" | ".join(field.replace("|", "\\|").replace("\n", " ") for field in fields))
    summary = " ".join(f"{status.lower()}={totals[status.lower()]}" for status in STATUSES)
    print(f"EVAL build={build} {summary} commit={commit}")
    return code


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build", type=int, choices=range(10), default=0)
    parser.add_argument("--baseline-tree", type=Path)
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--baseline-only", action="store_true")
    modes.add_argument("--selftest", action="store_true")
    args = parser.parse_args()
    if args.selftest:
        return int(not selftest())
    baseline = args.baseline_tree or os.environ.get("EVAL_BASELINE_TREE")
    return evaluate(
        args.build, Path(baseline).resolve() if baseline else None, baseline_only=args.baseline_only
    )


if __name__ == "__main__":
    sys.exit(main())
