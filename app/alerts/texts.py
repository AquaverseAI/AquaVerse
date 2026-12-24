"""Notification wording in the reader's language.

Same caveat as app/advisory/phrases.py: Tamil, Telugu and Hindi still need
review by a native speaker who works in aquaculture.
"""

from __future__ import annotations

from collections.abc import Callable
from typing import TYPE_CHECKING

if TYPE_CHECKING:
    from datetime import datetime

    from app.db.models.alert import Alert

# Given a language code, the title and body.
Text = Callable[[str], tuple[str, str]]

_TEXTS: dict[str, dict[str, tuple[str, str]]] = {
    "low_dissolved_oxygen.critical": {
        "en": (
            "{pond}: oxygen dangerously low",
            "Measured {value} mg/L. Animals can die. Run every aerator now and stop feeding.",
        ),
        "ta": (
            "{pond}: ஆக்சிஜன் ஆபத்தான அளவில் குறைவு",
            "அளவீடு {value} mg/L. உயிரினங்கள் இறக்கலாம். எல்லா ஏரேட்டர்களையும் உடனே இயக்குங்கள்; தீவனத்தை நிறுத்துங்கள்.",
        ),
        "te": (
            "{pond}: ఆక్సిజన్ ప్రమాదకరంగా తక్కువ",
            "కొలత {value} mg/L. జీవులు చనిపోవచ్చు. అన్ని ఏరేటర్లను వెంటనే నడపండి, మేత ఆపండి.",
        ),
        "hi": (
            "{pond}: ऑक्सीजन खतरनाक रूप से कम",
            "माप {value} mg/L. जीव मर सकते हैं। सभी एरेटर तुरंत चलाएँ और चारा रोकें।",
        ),
    },
    "low_dissolved_oxygen": {
        "en": (
            "{pond}: oxygen below the safe limit",
            "Measured {value} mg/L, limit {limit} mg/L. Run the aerators and do not feed.",
        ),
        "ta": (
            "{pond}: ஆக்சிஜன் பாதுகாப்பு வரம்பை விடக் குறைவு",
            "அளவீடு {value} mg/L, வரம்பு {limit} mg/L. ஏரேட்டரை இயக்குங்கள்; தீவனம் போடாதீர்கள்.",
        ),
        "te": (
            "{pond}: ఆక్సిజన్ సురక్షిత పరిమితి కంటే తక్కువ",
            "కొలత {value} mg/L, పరిమితి {limit} mg/L. ఏరేటర్లు నడపండి, మేత వేయకండి.",
        ),
        "hi": (
            "{pond}: ऑक्सीजन सुरक्षित सीमा से कम",
            "माप {value} mg/L, सीमा {limit} mg/L. एरेटर चलाएँ और चारा न दें।",
        ),
    },
    "high_ammonia": {
        "en": ("{pond}: ammonia is high", "Measured {value} mg/L, limit {limit} mg/L."),
        "ta": ("{pond}: அம்மோனியா அதிகம்", "அளவீடு {value} mg/L, வரம்பு {limit} mg/L."),
        "te": ("{pond}: అమ్మోనియా ఎక్కువ", "కొలత {value} mg/L, పరిమితి {limit} mg/L."),
        "hi": ("{pond}: अमोनिया ज़्यादा है", "माप {value} mg/L, सीमा {limit} mg/L."),
    },
    "ph_out_of_range": {
        "en": ("{pond}: pH outside the safe range", "Measured {value}, limit {limit}."),
        "ta": ("{pond}: pH பாதுகாப்பு வரம்பிற்கு வெளியே", "அளவீடு {value}, வரம்பு {limit}."),
        "te": ("{pond}: pH సురక్షిత పరిధి బయట ఉంది", "కొలత {value}, పరిమితి {limit}."),
        "hi": ("{pond}: pH सुरक्षित दायरे से बाहर", "माप {value}, सीमा {limit}."),
    },
    "visit": {
        "en": ("{pond}: officer visit planned", "Your officer plans to visit on {when}."),
        "ta": ("{pond}: அதிகாரி வருகை", "உங்கள் அதிகாரி {when} அன்று வரத் திட்டமிட்டுள்ளார்."),
        "te": ("{pond}: అధికారి సందర్శన", "మీ అధికారి {when} న రావాలని అనుకుంటున్నారు."),
        "hi": ("{pond}: अधिकारी का दौरा", "आपके अधिकारी {when} को आने वाले हैं।"),
    },
    "intervention": {
        "en": ("{pond}: task from your officer", "{instructions}"),
        "ta": ("{pond}: உங்கள் அதிகாரி தந்த பணி", "{instructions}"),
        "te": ("{pond}: మీ అధికారి ఇచ్చిన పని", "{instructions}"),
        "hi": ("{pond}: आपके अधिकारी का काम", "{instructions}"),
    },
}


def _text(key: str, **values: str) -> Text:
    def render(language: str) -> tuple[str, str]:
        title, body = _TEXTS[key].get(language) or _TEXTS[key]["en"]
        return title.format(**values), body.format(**values)

    return render


def for_alert(pond: str, alert: Alert) -> Text:
    key = f"{alert.alert_type}.{alert.severity}"
    key = key if key in _TEXTS else alert.alert_type
    if key not in _TEXTS or alert.measured_value is None or alert.threshold_value is None:
        return as_written(f"{pond}: {alert.title}", alert.message)
    return _text(
        key, pond=pond, value=f"{alert.measured_value:.4g}", limit=f"{alert.threshold_value:.4g}"
    )


def for_visit(pond: str, when: datetime, purpose: str | None) -> Text:
    render = _text("visit", pond=pond, when=when.strftime("%d/%m, %H:%M"))

    def with_purpose(language: str) -> tuple[str, str]:
        title, body = render(language)
        return title, f"{body} {purpose}" if purpose else body

    return with_purpose


def for_intervention(pond: str, instructions: str) -> Text:
    return _text("intervention", pond=pond, instructions=instructions)


def as_written(title: str, body: str) -> Text:
    """Text a person wrote, in whatever language they used."""
    return lambda _language: (title, body)
