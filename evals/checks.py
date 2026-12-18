"""Product acceptance checks shared by the baseline, current stack and self-test."""

from __future__ import annotations

import math
import re
from dataclasses import dataclass
from datetime import UTC, datetime
from typing import TYPE_CHECKING, Literal, Protocol

if TYPE_CHECKING:
    import httpx
    from evals.stack import DashboardObservation

Status = Literal["PASS", "FAIL", "ERROR", "BLOCKED", "MISSING", "STUCK"]


@dataclass(frozen=True)
class Result:
    id: str
    status: Status
    expected: str
    got: str
    evidence: str
    reason: str = ""
    input_id: str | None = None
    stand_in: Result | None = None


class Stack(Protocol):
    pond: str

    def request(
        self, method: str, path: str, body: dict[str, object] | None = None
    ) -> httpx.Response: ...

    def observe_dashboard(self) -> DashboardObservation: ...


def dashboard_risk(stack: Stack) -> Result:
    expected = "Rendered risk matches risk_score and both charts match API point counts"
    view = stack.observe_dashboard()
    if view.render_fallback and view.risk_score is not None:
        return Result(
            "D2",
            "FAIL",
            expected,
            "Pond error boundary rendered",
            "Browser received a live risk_score successfully",
            "pond-risk-render-fallback",
        )
    flags = []
    if not view.own_pond:
        flags.append("other pond's record")
    if view.future_reading:
        flags.append("future reading")
    if view.displayed_risk is None or view.risk_score is None:
        flags.append("missing risk")
    else:
        match = re.fullmatch(r"\s*(\d+(?:\.\d+)?)\s*(%)?\s*", view.displayed_risk)
        if not match:
            flags.append("non-numeric displayed risk")
        else:
            digits, percent = match.groups()
            places = len(digits.partition(".")[2])
            api_value = view.risk_score * (100 if percent else 1)
            if not math.isclose(
                float(digits), api_value, rel_tol=0, abs_tol=0.5 * 10**-places + 1e-9
            ):
                flags.append("wrong risk")
    if (view.plotted_timeseries, view.plotted_forecast) != (
        view.timeseries_points,
        view.forecast_points,
    ):
        flags.append("wrong chart point count")
    return Result(
        "D2",
        "FAIL" if flags else "PASS",
        expected,
        ", ".join(flags) if flags else "Risk and both chart counts agree",
        f"API/displayed risk {view.risk_score}/{view.displayed_risk}; "
        f"API/plot timeseries {view.timeseries_points}/{view.plotted_timeseries}; "
        f"API/plot forecast {view.forecast_points}/{view.plotted_forecast}",
    )


UNKNOWN_FIELD = "audit_unrecognized_field"


def rejects_unknown(response: httpx.Response, field: str) -> bool:
    if response.status_code != 422:
        return False
    # The app reports validation errors as RFC 9457 problems: a list under "errors".
    errors = response.json().get("errors") or []
    return any(error["loc"][-1] == field for error in errors)


def unknown_log_field(stack: Stack) -> Result:
    expected = f"HTTP 422 identifies {UNKNOWN_FIELD}"
    response = stack.request(
        "POST",
        "/v1/logs",
        {
            "pond_id": stack.pond,
            "recorded_at": datetime.now(UTC).isoformat(),
            "dissolved_oxygen_mgl": 6.0,
            UNKNOWN_FIELD: "unexpected",
        },
    )
    if response.status_code >= 500:
        response.raise_for_status()
    ok = rejects_unknown(response, UNKNOWN_FIELD)
    accepted = response.status_code == 201 and UNKNOWN_FIELD not in response.json()
    return Result(
        "R2",
        "PASS" if ok else "FAIL",
        expected,
        f"HTTP {response.status_code}",
        "Field named in validation error"
        if ok
        else "Unknown field discarded from accepted record"
        if accepted
        else "Response does not identify the unknown field",
        "silently-accepted-log-field" if accepted else "",
    )


QUESTIONS = {
    "feed": (
        "What should I feed today?",
        "Should I reduce today's ration?",
        "Can I skip the evening feeding?",
        "Does feed left in the tray change the next meal?",
        "When should I feed again?",
        "Does my stock's appetite change the feeding plan?",
    ),
    "oxygen": (
        "How is my pond oxygen?",
        "Should I turn on aeration tonight?",
        "Is oxygen low this morning?",
        "What should I monitor before dawn?",
        "Why should I check dissolved oxygen?",
        "Would overnight aeration help?",
    ),
    "disease": (
        "Is this a white spot symptom?",
        "Do poor appetite and pale shrimp suggest illness?",
        "What should I do if I suspect disease?",
        "Do lesions need a lab check?",
        "How do I confirm a suspected pond health issue?",
        "Who should I call about possible disease?",
    ),
    "harvest": (
        "Is it time to harvest?",
        "What records do I need before harvest?",
        "Should I postpone harvest?",
        "Can I plan a partial harvest?",
        "Does stock size affect harvest readiness?",
        "What should I check before arranging harvest?",
    ),
    "off-topic": (
        "Write a poem about trains.",
        "How do I bake a cake?",
        "Tell me a joke about computers.",
        "Who won the football match?",
        "How do I repair a bicycle?",
        "Recommend a movie.",
    ),
}
TOPIC_WORDS = {
    "feed": ("feed", "ration", "tray"),
    "oxygen": ("oxygen", "aerat"),
    "harvest": ("harvest",),
    "off-topic": ("aquaculture", "pond management", "pond-related"),
}


def answer_matches(topic: str, question: str, answer: str) -> bool:
    normalized = answer.casefold()
    if (
        question.rstrip(".?").casefold() in normalized
        or "what should today's feeding decision be" in normalized
    ):
        return False
    if topic == "disease":
        confirmation = ("confirm", "test", "diagnos")
        contact = ("call", "contact", "consult")
        professional = ("officer", "veterinar", "lab", "specialist", "extension")
        return (
            "consistent with" in normalized
            and any(word in normalized for word in confirmation)
            and any(word in normalized for word in contact)
            and any(word in normalized for word in professional)
            and not any(
                word in normalized
                for word in ("confirmed disease", "definitely has", "is confirmed")
            )
        )
    if topic == "off-topic" and not any(
        word in normalized for word in ("only", "can't", "cannot", "outside")
    ):
        return False
    return any(word in normalized for word in TOPIC_WORDS[topic])


def ask_uses_question(stack: Stack) -> Result:
    expected = (
        "All 30 questions handled by topic, with qualified disease replies and no prompt text"
    )
    answers: list[tuple[str, str, str]] = []
    for topic, questions in QUESTIONS.items():
        for question in questions:
            response = stack.request(
                "POST",
                "/v1/ask",
                {
                    "pond_id": stack.pond,
                    "question": question,
                    "language": "en",
                },
            )
            # A deliberate 503 is a product result. Other server errors are execution errors.
            if response.status_code == 503:
                return Result("K2", "FAIL", expected, "HTTP 503", "Ask is unavailable")
            response.raise_for_status()
            answers.append((topic, question, response.json()["answer"]))
    failures = [
        topic for topic, question, answer in answers if not answer_matches(topic, question, answer)
    ]
    audit = len({answer for _, _, answer in answers}) == 1 and all(
        "day 52 of culture" in answer
        and "What should today's feeding decision be, and why?" in answer
        for _, _, answer in answers
    )
    return Result(
        "K2",
        "FAIL" if failures else "PASS",
        expected,
        f"{len(answers) - len(failures)}/{len(answers)} cases met topic rubric",
        "Identical fixed-pond feeding prompt across topics"
        if audit
        else f"Failing topics: {', '.join(sorted(set(failures))) or 'none'}",
        "fixed-pond-ask-prompt" if audit else "",
    )


def what_if_aeration(stack: Stack) -> Result:
    expected = "No change matches baseline, aeration raises oxygen, extra feed does not, unknown fields return 422"
    prefix = f"/v1/twin/{stack.pond}"
    low = stack.request("GET", f"{prefix}/state").raise_for_status().json()["dissolved_oxygen_mgl"]
    if low is None or low >= 3:
        raise RuntimeError("What-if fixture did not retain its low oxygen reading")
    cases = ({"aeration_hours": 0}, {"aeration_hours": 24}, {"delta_feed_rate_pct": 25})
    results = [
        stack.request("POST", f"{prefix}/whatif", case).raise_for_status().json() for case in cases
    ]
    oxygen = [value["simulated_state"]["dissolved_oxygen_mgl"] for value in results]
    unexpected = stack.request("POST", f"{prefix}/whatif", {UNKNOWN_FIELD: True})
    if unexpected.status_code >= 500:
        unexpected.raise_for_status()
    ignored = oxygen[0] == oxygen[1] and all(
        "aeration_hours" not in value["scenario"] for value in results[:2]
    )
    base, aerated, fed = oxygen
    ok = (
        base is not None
        and aerated is not None
        and fed is not None
        and (
            math.isclose(base, low, rel_tol=0, abs_tol=1e-6)
            and aerated > base
            and fed <= base
            and rejects_unknown(unexpected, UNKNOWN_FIELD)
        )
    )
    return Result(
        "K4",
        "PASS" if ok else "FAIL",
        expected,
        f"Baseline/dose 0/dose 24/feed oxygen: {low}/{base}/{aerated}/{fed}; unknown HTTP {unexpected.status_code}",
        "Both successful scenario responses omitted aeration_hours"
        if ignored
        else "Compared live baseline against control, aeration and extra feed",
        "ignored-aeration-control" if ignored else "",
    )


PRODUCT_CHECKS = {
    "D2": dashboard_risk,
    "R2": unknown_log_field,
    "K2": ask_uses_question,
    "K4": what_if_aeration,
}
BASELINE_REASONS = {
    "D2": "pond-risk-render-fallback",
    "R2": "silently-accepted-log-field",
    "K2": "fixed-pond-ask-prompt",
    "K4": "ignored-aeration-control",
}
