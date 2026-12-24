"""The assistant may only state what was recorded."""

from __future__ import annotations

import string
from datetime import timedelta
from uuid import uuid4

import pytest

from app.advisory import assistant, phrases
from app.core.timezones import utcnow
from app.ml_inference.numeric import do_forecast
from app.ml_inference.schemas import PondOut
from app.operations.schemas import PondSummary, Reading, RiskSummary
from app.operations.service import derive_status


def summary(**overrides) -> PondSummary:
    now = utcnow()
    base = {
        "pond": PondOut(
            id=uuid4(),
            name="North",
            district="Nagapattinam",
            species="Litopenaeus vannamei",
            owner_user_id=uuid4(),
            created_at=now,
            updated_at=now,
        ),
        "status": "good",
        "latest": {
            "dissolved_oxygen_mgl": Reading(value=5.42, recorded_at=now, source="manual"),
            "ph": Reading(value=7.9, recorded_at=now, source="sensor"),
        },
        "last_reading_at": now,
        "is_stale": False,
        "has_simulated_data": False,
        "risk": RiskSummary(score=0.12, level="low"),
        "open_alerts": 0,
    }
    return PondSummary(**{**base, **overrides})


def test_every_phrase_exists_in_every_language_with_the_same_fields():
    for key, texts in phrases._PHRASES.items():
        assert set(texts) == set(phrases.LANGUAGES), key
        fields = {
            lang: {f for _, f, _, _ in string.Formatter().parse(t) if f}
            for lang, t in texts.items()
        }
        assert len({frozenset(f) for f in fields.values()}) == 1, key


@pytest.mark.parametrize("lang", phrases.LANGUAGES)
@pytest.mark.parametrize(
    "question", ["How is my pond?", "oxygen", "feed", "dead shrimp", "harvest", "ammonia"]
)
def test_answers_render_in_every_language(lang, question):
    assert assistant.compose(summary(), [], question, lang).text


def test_missing_measurements_are_named_not_filled_in():
    answer = assistant.compose(summary(), [], "How is my pond?", "en")
    assert set(answer.missing) == {"temperature_c", "salinity_ppt", "ammonia_nh3_mgl"}
    assert "Not measured recently: Water temperature, Salinity, Ammonia." in answer.text
    assert "Oxygen: 5.42 mg/L" in answer.text


def test_stale_pond_gets_no_current_verdict():
    old = utcnow() - timedelta(hours=30)
    s = summary(
        latest={"dissolved_oxygen_mgl": Reading(value=6.0, recorded_at=old, source="manual")},
        last_reading_at=old,
        is_stale=True,
        status="unknown",
        risk=RiskSummary(),
    )
    text = assistant.compose(s, [], "is the oxygen ok", "en").text
    assert "30 hours old" in text
    assert "above the" not in text


def test_low_oxygen_stops_feeding_and_never_gives_a_quantity():
    now = utcnow()
    s = summary(
        latest={"dissolved_oxygen_mgl": Reading(value=2.0, recorded_at=now, source="manual")}
    )
    text = assistant.compose(s, [], "How much feed tonight?", "en").text
    assert "Do not feed while oxygen is low." in text
    assert "cannot give a feed quantity" in text


@pytest.mark.parametrize("question", ["Which antibiotic dose?", "என்ன மருந்து போடலாம்?", "कौन सी दवा?"])
def test_treatment_questions_go_to_the_officer(question):
    answer = assistant.compose(summary(), [], question, "en")
    assert answer.topic == "treatment"
    assert answer.contact_officer
    assert "do not recommend medicines" in answer.text


def test_simulated_data_is_disclosed():
    assert (
        "simulated demo data"
        in assistant.compose(summary(has_simulated_data=True), [], "status", "en").text
    )


def test_status_never_reports_missing_data_as_good():
    scored = RiskSummary(score=0.1, level="low")
    assert derive_status(False, scored, []) == "good"
    assert derive_status(True, scored, []) == "unknown"
    assert derive_status(False, RiskSummary(), []) == "unknown"
    assert derive_status(True, RiskSummary(), ["critical"]) == "critical"


@pytest.mark.parametrize(("measured", "is_shown"), [(3.6, False), (6.4, True)])
def test_no_estimate_that_promises_more_than_was_measured(monkeypatch, measured, is_shown):
    band = do_forecast.DoBand(p10=5.8, p50=6.2, p90=6.7)
    monkeypatch.setattr(assistant, "_night_band", lambda logs, now: band)
    s = summary(
        latest={
            "dissolved_oxygen_mgl": Reading(value=measured, recorded_at=utcnow(), source="sensor")
        }
    )
    answer = assistant.compose(s, [], "Is the oxygen safe tonight?", "en")
    assert ("5.8 to 6.7" in answer.text) is is_shown
    assert ("already lower" in answer.text) is not is_shown
    assert any(f.key == "night_oxygen_p10" for f in answer.facts) is is_shown
