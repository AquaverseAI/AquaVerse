"""Alert notifications: every rule has wording in every language."""

from types import SimpleNamespace

import pytest

from app.alerts import texts

pytestmark = pytest.mark.unit


def _alert(kind: str, severity: str, value: float, limit: float) -> SimpleNamespace:
    return SimpleNamespace(
        alert_type=kind,
        severity=severity,
        measured_value=value,
        threshold_value=limit,
        title="raw title",
        message="raw message",
    )


@pytest.mark.parametrize("language", ["en", "ta", "te", "hi"])
@pytest.mark.parametrize(
    ("kind", "severity"),
    [
        ("low_dissolved_oxygen", "critical"),
        ("low_dissolved_oxygen", "high"),
        ("high_ammonia", "high"),
        ("ph_out_of_range", "medium"),
    ],
)
def test_every_rule_is_worded(language: str, kind: str, severity: str) -> None:
    title, body = texts.for_alert("Canal pond", _alert(kind, severity, 3.6, 4.0))(language)
    assert title.startswith("Canal pond: ")
    assert "3.6" in body
    assert "{" not in title + body
    assert "raw" not in title + body


def test_unknown_alert_keeps_its_own_text() -> None:
    assert texts.for_alert("P", _alert("other", "high", 1, 2))("ta") == (
        "P: raw title",
        "raw message",
    )
