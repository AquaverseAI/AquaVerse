"""Grounded answers for the farmer and officer assistant.

Every number in an answer is read from the database (or is a cited species
threshold) and returned alongside it as a fact. When something was not measured
the answer says so. Aqua AI (chat.py) uses the same facts and warnings.
"""

from __future__ import annotations

import re
from dataclasses import dataclass, field
from datetime import datetime, timedelta
from typing import TYPE_CHECKING

from app.advisory.phrases import PARAMETERS, SOURCES, UNITS, phrase
from app.core.timezones import utcnow
from app.db.models.log import Log
from app.ml_inference.numeric import do_forecast, m2_risk_engine
from app.ml_inference.numeric.m3_engine import _ensure_engine_dir_on_path

if TYPE_CHECKING:
    from app.operations.schemas import PondSummary

_TOPICS: dict[str, tuple[str, ...]] = {
    # Checked in order: safety-critical topics first.
    "treatment": (
        "medicine", "antibiotic", "chemical", "dose", "treat", "drug", "probiotic",
        "மருந்து", "சிகிச்சை", "மருத்துவ", "మందు", "చికిత్స", "दवा", "इलाज", "उपचार",
    ),
    "mortality": (
        "dead", "dying", "death", "mortality", "die", "disease", "sick", "white spot",
        "இறந்", "இறப்பு", "சாவு", "நோய்", "செத்த", "చనిపో", "మరణ", "వ్యాధి", "मर", "मौत", "रोग", "बीमार",
    ),
    "feed": (
        "feed", "food", "fcr", "தீவன", "உணவு", "మేత", "ఆహార", "चारा", "दाना", "फ़ीड", "फीड",
    ),
    "oxygen": (
        "oxygen", "aerat", "gasping", "surface", "ஆக்சிஜன", "ஆக்ஸிஜன", "பிராணவாயு", "ஏரேட்ட",
        "காற்றோட்ட", "ఆక్సిజన", "ఏరేటర", "ऑक्सीजन", "एरेटर",
    ),
    "ammonia": ("ammonia", "smell", "அம்மோனியா", "நாற்ற", "అమ్మోనియా", "వాసన", "अमोनिया", "बदबू"),
    "harvest": ("harvest", "sell", "price", "அறுவடை", "விலை", "కోత", "పట్టుబడి", "ధర", "कटाई", "कीमत"),
    "water": (
        "water", "ph", "salin", "temperature", "தண்ணீர்", "நீர்", "உப்பு", "வெப்ப",
        "నీరు", "నీటి", "ఉప్పు", "ఉష్ణ", "पानी", "खार", "तापमान",
    ),
}  # fmt: skip


@dataclass(frozen=True)
class Fact:
    key: str
    value: float
    unit: str
    source: str
    recorded_at: datetime | None = None


@dataclass
class Answer:
    text: str
    topic: str
    facts: list[Fact] = field(default_factory=list)
    missing: list[str] = field(default_factory=list)
    contact_officer: bool = False
    # Lines of `text` that no other wording may drop or soften.
    warnings: list[str] = field(default_factory=list)


def classify(question: str) -> str:
    q = question.lower()
    for topic, words in _TOPICS.items():
        # Short Latin words need boundaries: "ph" is inside "phone".
        if any(re.search(rf"\b{w}", q) if w.isascii() else w in q for w in words):
            return topic
    return "status"


def general_answer(question: str, lang: str) -> Answer:
    topic = classify(question)
    if topic == "treatment":
        return Answer(phrase("treatment", lang), topic, contact_officer=True)
    return Answer(phrase("choose_pond", lang), topic)


def compose(
    summary: PondSummary, logs: list[Log], question: str, lang: str, topic: str | None = None
) -> Answer:
    """`logs` is the pond's recent history, used only for the oxygen range."""
    _ensure_engine_dir_on_path()
    from sim.species import get_species  # type: ignore[import-not-found]

    species_key = m2_risk_engine.resolve_species_key(summary.pond.species)
    species = get_species(species_key)
    topic = topic or classify(question)
    answer = Answer("", topic)
    lines: list[str] = []
    now = utcnow()

    def warn(text: str) -> None:
        lines.append(text)
        answer.warnings.append(text)

    if summary.has_simulated_data:
        warn(phrase("simulated", lang))

    if summary.is_stale:
        if summary.last_reading_at is None:
            warn(phrase("no_readings", lang, pond=summary.pond.name))
        else:
            hours = round((now - summary.last_reading_at).total_seconds() / 3600)
            warn(phrase("stale", lang, hours=hours))
            answer.facts.append(Fact("hours_since_reading", hours, "h", "records"))

    def tell_reading(key: str) -> float | None:
        """State a reading. Returns its value only while it is still current."""
        reading = summary.latest.get(key)
        if reading is None:
            answer.missing.append(key)
            return None
        value = round(reading.value, 2)
        age_h = (now - reading.recorded_at).total_seconds() / 3600
        lines.append(
            phrase(
                "reading",
                lang,
                name=PARAMETERS[key][lang],
                value=f"{value:g}",
                unit=UNITS[key],
                when=_ago(age_h, lang),
                source=SOURCES.get(reading.source, SOURCES["manual"])[lang],
            )
        )
        answer.facts.append(Fact(key, value, UNITS[key], reading.source, reading.recorded_at))
        return value if not summary.is_stale and age_h <= 24 else None

    def tell_oxygen() -> bool:
        do = tell_reading("dissolved_oxygen_mgl")
        if do is None:
            return False
        limit = species.do_stress_threshold_mg_l
        answer.facts.append(Fact("oxygen_stress_limit", limit, "mg/L", "species threshold"))
        if do >= limit:
            lines.append(phrase("oxygen_ok", lang, limit=f"{limit:g}"))
            return False
        answer.warnings.append(lines[-1])  # the reading the next line is about
        if do < species.do_lethal_mg_l:
            answer.contact_officer = True
            warn(phrase("oxygen_lethal", lang))
        else:
            warn(phrase("oxygen_low", lang, limit=f"{limit:g}"))
        return True

    if topic == "treatment":
        answer.contact_officer = True
        lines.append(phrase("treatment", lang))
    elif topic == "oxygen":
        tell_oxygen()
        band = _night_band(logs, now)
        oxygen = summary.latest.get("dissolved_oxygen_mgl")
        # The estimate knows past days only. Once the pond is below it, a
        # farmer would read it as "it will be fine".
        if (
            band is not None
            and oxygen is not None
            and now - oxygen.recorded_at <= timedelta(hours=24)
            and oxygen.value < band.p50
        ):
            lines.append(phrase("oxygen_night_unknown", lang))
        elif band is not None:
            lines.append(phrase("oxygen_night", lang, low=band.p10, high=band.p90))
            answer.facts += [
                Fact("night_oxygen_p10", band.p10, "mg/L", "forecast"),
                Fact("night_oxygen_p90", band.p90, "mg/L", "forecast"),
            ]
    elif topic == "ammonia":
        ammonia = tell_reading("ammonia_nh3_mgl")
        if ammonia is not None:
            if ammonia > 1.0:
                answer.warnings.append(lines[-1])
                warn(phrase("ammonia_high", lang))
            else:
                lines.append(phrase("ammonia_ok", lang))
        tell_reading("ph")
    elif topic == "feed":
        low_oxygen = tell_oxygen()
        if low_oxygen:
            warn(phrase("feed_hold", lang))
        if summary.feed_kg_7d is None:
            answer.missing.append("feeding")
            lines.append(phrase("feed_none", lang))
        else:
            lines.append(phrase("feed_week", lang, kg=f"{summary.feed_kg_7d:g}"))
            answer.facts.append(Fact("feed_kg_7d", summary.feed_kg_7d, "kg", "records"))
        lines.append(phrase("feed_amount_unknown", lang))
    elif topic == "mortality":
        if summary.deaths_7d is None:
            answer.missing.append("mortality")
            lines.append(phrase("deaths_none", lang))
        else:
            lines.append(phrase("deaths_week", lang, count=summary.deaths_7d))
            answer.facts.append(Fact("deaths_7d", summary.deaths_7d, "", "records"))
        tell_oxygen()
        answer.contact_officer = True
        lines.append(phrase("deaths_action", lang))
    elif topic == "harvest":
        if summary.crop is None:
            answer.missing.append("crop")
            lines.append(phrase("crop_none", lang))
        else:
            day = (now.date() - summary.crop.stocking_date).days
            lines.append(phrase("crop_day", lang, day=day))
            answer.facts.append(Fact("day_of_culture", day, "d", "records"))
        lines.append(phrase("harvest_unknown", lang))
    else:
        if summary.risk.score is not None:
            percent = round(summary.risk.score * 100)
            level = phrase(f"level_{summary.risk.level}", lang)
            lines.append(phrase("risk", lang, level=level, percent=percent))
            answer.facts.append(Fact("risk_percent", percent, "%", "M2 model"))
        elif not summary.is_stale:
            lines.append(phrase("risk_unknown", lang))
        if summary.open_alerts:
            lines.append(phrase("alerts", lang, count=summary.open_alerts))
            answer.facts.append(Fact("open_alerts", summary.open_alerts, "", "records"))
        tell_oxygen()
        for key in ("ph", "temperature_c", "salinity_ppt", "ammonia_nh3_mgl"):
            tell_reading(key)

    not_measured = [PARAMETERS[k][lang] for k in answer.missing if k in PARAMETERS]
    if not_measured:
        lines.append(phrase("not_measured", lang, names=", ".join(not_measured)))
    if summary.status == "critical":
        answer.contact_officer = True
    if answer.contact_officer:
        lines.append(phrase("call_officer", lang))
    answer.text = "\n".join(lines)
    return answer


def _ago(hours: float, lang: str) -> str:
    if hours < 1:
        return phrase("ago_minutes", lang, n=max(round(hours * 60), 1))
    if hours < 48:
        return phrase("ago_hours", lang, n=round(hours))
    return phrase("ago_days", lang, n=round(hours / 24))


def _night_band(logs: list[Log], now: datetime) -> do_forecast.DoBand | None:
    """The widest-risk hour of the next 12, or None without real history."""
    readings = [
        (entry.recorded_at, entry.dissolved_oxygen_mgl)
        for entry in logs
        if entry.dissolved_oxygen_mgl is not None
    ]
    forecast = do_forecast.build_do_forecast(
        readings, [now + timedelta(hours=h) for h in range(1, 13)]
    )
    if forecast is None:
        return None
    lowest = min((band for _, band in forecast.bands_by_timestamp), key=lambda b: b.p10)
    return do_forecast.DoBand(round(lowest.p10, 1), round(lowest.p50, 1), round(lowest.p90, 1))
