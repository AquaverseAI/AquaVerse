"""Aqua AI: what the farmer sees when the LLM is right, wrong, or away.

The LLM here is a real HTTP server on localhost, so the address, headers and
timeouts are tested too.
"""

from __future__ import annotations

import json
import threading
import time
from datetime import timedelta
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from uuid import uuid4

import pytest

from app.advisory import chat
from app.advisory.schemas import ChatTurn
from app.config import get_settings
from app.core.timezones import utcnow
from app.ml_inference.llm import vllm_client
from app.operations.schemas import CropOut, Reading, RiskSummary
from tests.unit.test_assistant import summary

GOOD = "The oxygen is 5.42 mg/L, which is fine. Look at the water again this evening."


class FakeLlm:
    def __init__(self) -> None:
        self.replies: list[object] = []  # text, status code, or a dict for the whole choice
        self.requests: list[dict] = []
        self.auth: list[str | None] = []
        self.delay = 0.0
        fake = self

        class Handler(BaseHTTPRequestHandler):
            def _send(self, code: int, body: object) -> None:
                self.send_response(code)
                self.end_headers()
                self.wfile.write(json.dumps(body).encode())

            def do_GET(self) -> None:
                found = self.path == "/v1/models"
                self._send(200 if found else 404, {"data": [{"id": "Qwen/Qwen3-8B"}]})

            def do_POST(self) -> None:
                size = int(self.headers["Content-Length"])
                fake.requests.append(json.loads(self.rfile.read(size)))
                fake.auth.append(self.headers.get("Authorization"))
                time.sleep(fake.delay)
                if self.path != "/v1/chat/completions":
                    return self._send(404, {})
                reply = fake.replies.pop(0) if len(fake.replies) > 1 else fake.replies[0]
                if isinstance(reply, int):
                    return self._send(reply, {"error": "broken"})
                choice = reply if isinstance(reply, dict) else {"message": {"content": reply}}
                return self._send(200, {"choices": [choice]})

            def log_message(self, *_: object) -> None:
                pass

        self.server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        self.url = f"http://127.0.0.1:{self.server.server_port}"
        threading.Thread(target=self.server.serve_forever, daemon=True).start()


@pytest.fixture
def llm(monkeypatch):
    fake = FakeLlm()
    fake.replies = [GOOD]
    monkeypatch.setattr(get_settings(), "assistant_llm_enabled", True)
    monkeypatch.setattr(get_settings(), "vllm_base_url", fake.url)
    yield fake
    fake.server.shutdown()


def low_oxygen(value: float = 3.1):
    now = utcnow()
    return summary(
        latest={"dissolved_oxygen_mgl": Reading(value=value, recorded_at=now, source="sensor")},
        status="critical",
        deaths_7d=2,
        feed_kg_7d=14.5,
    )


async def ask(message="How is the oxygen?", s=None, history=(), lang="en"):
    return await chat.reply(message, list(history), lang, (s or summary(), []))


async def test_a_grounded_reply_reaches_the_farmer_with_its_sources(llm):
    reply = await ask()
    assert reply.llm == "used"
    assert GOOD in reply.answer.text
    assert [f.key for f in reply.answer.facts] == ["dissolved_oxygen_mgl"]


@pytest.mark.parametrize(
    "bad",
    [
        "The oxygen is 6.8 mg/L.",
        "Two animals died, so give 2 kg.",  # 2 is in the records, as deaths
        "The oxygen is 3.1 kg.",
        "The oxygen is 3.1.",
        "Give five kg of feed tonight.",
        "Give a bag of feed tonight.",
        "Give two bags of feed tonight.",
        "Give 2 bags of feed tonight.",
        "Give five kgs tonight.",
        "Give 2 kgs tonight.",
        "Give 2 buckets of feed tonight.",
        "Add some potassium permanganate to the pond.",
        "ஆக்சிஜன் குறைவாக உள்ளது.",
        "氧气很低，请打开增氧机。",
        "The oxygen is " + "very " * 400 + "low.",
        "<think>The farmer asks",
        "",
    ],
)
async def test_a_reply_the_records_do_not_support_is_replaced(llm, bad):
    llm.replies = [bad]
    reply = await ask(s=low_oxygen())
    assert reply.llm == "rejected"
    assert len(llm.requests) == 2  # it got a second chance
    assert "Oxygen: 3.1 mg/L" in reply.answer.text
    assert not bad or bad not in reply.answer.text


async def test_a_good_second_attempt_is_used(llm):
    llm.replies = ["Oxygen is 9 mg/L.", GOOD]
    assert (await ask()).llm == "used"


@pytest.mark.parametrize(
    ("lang", "good", "bad"),
    [
        ("ta", "ஆக்சிஜன் 5.42 mg/L உள்ளது.", "இன்று 5 கிலோ தீவனம் போடுங்கள்."),
        ("te", "ఆక్సిజన్ 5.42 mg/L ఉంది.", "ఈ రోజు 5 కిలోల మేత వేయండి."),
        ("hi", "ऑक्सीजन 5.42 mg/L है।", "आज 5 किलो चारा डालें।"),
    ],
)
async def test_every_language_is_checked(llm, lang, good, bad):
    llm.replies = [good]
    assert (await ask(lang=lang)).llm == "used"
    llm.replies = [bad]
    assert (await ask(lang=lang)).llm == "rejected"


async def test_warnings_stay_whatever_the_llm_says(llm):
    llm.replies = ["All is well with your pond."]
    reply = await ask("How is my pond?", s=low_oxygen(1.0))
    assert reply.llm == "used"
    assert reply.answer.contact_officer
    text = reply.answer.text
    assert text.index("Oxygen: 1 mg/L") < text.index("dangerously low") < text.index("All is well")
    assert "Contact your extension officer now." in text


async def test_old_and_simulated_readings_are_always_called_that(llm):
    old = utcnow() - timedelta(hours=30)
    llm.replies = ["Look at the water."]
    reply = await ask(
        s=summary(
            latest={"ph": Reading(value=7, recorded_at=old, source="simulated")},
            last_reading_at=old,
            is_stale=True,
            has_simulated_data=True,
            risk=RiskSummary(),
        )
    )
    assert "30 hours old" in reply.answer.text
    assert "simulated demo data" in reply.answer.text


@pytest.mark.parametrize(
    ("message", "history"),
    [
        ("Which antibiotic?", []),
        ("Can I use formalin?", []),
        ("How much of it?", [ChatTurn(role="user", content="Can I use an antibiotic?")]),
        ("எவ்வளவு?", [ChatTurn(role="user", content="என்ன மருந்து போடலாம்?")]),
    ],
)
async def test_medicine_questions_never_reach_the_llm(llm, message, history):
    reply = await ask(message, history=history)
    assert reply.llm == "not_asked"
    assert reply.answer.contact_officer
    assert "do not recommend medicines" in reply.answer.text
    assert not llm.requests


async def test_numbers_in_the_conversation_do_not_count_as_facts(llm):
    llm.replies = ["As you said, the oxygen is 8 mg/L."]
    history = [ChatTurn(role="assistant", content="The oxygen is 8 mg/L.")]
    assert (await ask("Oxygen is 8 mg/L, right?", history=history)).llm == "rejected"


async def test_names_with_digits_and_reading_ages_are_not_new_numbers(llm):
    s = summary()
    s.latest["dissolved_oxygen_mgl"].recorded_at = utcnow() - timedelta(hours=2)
    llm.replies = ["NH3 was not measured. Oxygen was 5.42 mg/L 2 hours ago, risk is 12%."]
    assert (await ask(s=s)).llm == "used"


@pytest.mark.parametrize(
    ("lang", "text"),
    [
        ("en", "Oxygen was 5.42 mg/L 12 minutes ago. The crop is 47 days old."),
        ("en", "Oxygen was 5.42 mg/L 12 mins ago."),
        ("ta", "12 நிமிடங்களுக்கு முன் ஆக்சிஜன் 5.42 mg/L. பயிருக்கு 47 நாட்கள்."),
        ("te", "12 నిమిషాల క్రితం ఆక్సిజన్ 5.42 mg/L. పంటకు 47 రోజులు."),
        ("hi", "12 मिनट पहले ऑक्सीजन 5.42 mg/L थी। फसल 47 दिन की है।"),
        ("hi", "अमोनिया की कोई माप नहीं मिली।"),
    ],
)
async def test_ages_and_everyday_words_are_accepted(llm, lang, text):
    now = utcnow()
    s = summary(crop=CropOut(
        id=uuid4(), pond_id=uuid4(), species="vannamei", status="active",
        stocking_date=now.date() - timedelta(days=47), created_at=now, updated_at=now,
    ))  # fmt: skip
    s.latest["dissolved_oxygen_mgl"].recorded_at = now - timedelta(minutes=12)
    llm.replies = [text]
    assert (await ask(s=s, lang=lang)).llm == "used"


async def test_reasoning_and_markdown_are_removed(llm):
    llm.replies = [f"<think>5 kg? 9 mg/L?</think>\n\n**{GOOD}**"]
    reply = await ask()
    assert reply.answer.text == GOOD


@pytest.mark.parametrize(
    "broken",
    [
        500,
        {"message": {"content": None}},
        {"message": {"content": GOOD}, "finish_reason": "length"},
    ],
)
async def test_a_failing_llm_leaves_the_answer_from_the_records(llm, broken):
    llm.replies = [broken]
    reply = await ask()
    assert reply.llm == "unavailable"
    assert "Oxygen: 5.42 mg/L" in reply.answer.text


@pytest.mark.parametrize("url", ["http://127.0.0.1:1", "http://[bad", "not a url", ""])
async def test_a_wrong_address_is_not_an_error_for_the_farmer(llm, monkeypatch, url):
    monkeypatch.setattr(get_settings(), "vllm_base_url", url)
    assert (await ask()).llm == "unavailable"
    assert await vllm_client.list_models() is None


async def test_a_slow_llm_is_given_up_on(llm, monkeypatch):
    monkeypatch.setattr(get_settings(), "assistant_llm_timeout_seconds", 0.3)
    llm.delay = 1
    started = time.monotonic()
    assert (await ask()).llm == "unavailable"
    assert time.monotonic() - started < 0.9


@pytest.mark.parametrize("suffix", ["", "/", "/v1", "/v1/"])
async def test_the_address_works_with_and_without_v1(llm, monkeypatch, suffix):
    monkeypatch.setattr(get_settings(), "vllm_base_url", llm.url + suffix)
    assert (await ask()).llm == "used"
    assert await vllm_client.list_models() == ["Qwen/Qwen3-8B"]


async def test_the_llm_is_told_no_names_and_gets_the_key(llm, monkeypatch):
    monkeypatch.setattr(get_settings(), "vllm_api_key", type(get_settings().vllm_api_key)("k-1"))
    await ask(s=summary(owner_name="Selvi", owner_phone="+919000000001", last_reading_at=None,
                        is_stale=True))  # fmt: skip
    assert llm.auth == ["Bearer k-1"]
    sent = json.dumps(llm.requests)
    assert not any(private in sent for private in ("Selvi", "9000000001", "North"))


async def test_switched_off_means_no_request(llm, monkeypatch):
    monkeypatch.setattr(get_settings(), "assistant_llm_enabled", False)
    reply = await ask()
    assert (reply.llm, llm.requests) == ("off", [])
