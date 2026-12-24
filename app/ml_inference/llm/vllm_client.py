"""Client for the LLM behind Aqua AI: any server with OpenAI's chat API."""

from __future__ import annotations

import httpx
import structlog

from app.config import get_settings

log = structlog.get_logger(__name__)


class LlmUnavailable(Exception):
    """The server could not be reached or did not return a complete reply."""


async def chat_completion(messages: list[dict[str, str]]) -> str:
    settings = get_settings()
    body = {
        "model": settings.vllm_model,
        "temperature": 0.3,
        "max_tokens": 1000,
        "messages": messages,
    }
    try:
        async with _client() as client:
            res = await client.post("chat/completions", json=body)
            res.raise_for_status()
            choice = res.json()["choices"][0]
            content = choice["message"]["content"]
    except (httpx.HTTPError, httpx.InvalidURL, LookupError, TypeError, ValueError) as exc:
        # The address can be a private one and the body can quote the farmer.
        status = exc.response.status_code if isinstance(exc, httpx.HTTPStatusError) else None
        log.warning("llm.unavailable", error=type(exc).__name__, status=status)
        raise LlmUnavailable from exc
    if not isinstance(content, str) or choice.get("finish_reason") == "length":
        log.warning("llm.incomplete_reply", finish_reason=choice.get("finish_reason"))
        raise LlmUnavailable
    return content


async def list_models() -> list[str] | None:
    """The models the server offers, or None when it cannot be reached."""
    try:
        async with _client(timeout=5) as client:
            res = await client.get("models")
            res.raise_for_status()
            return [str(m["id"]) for m in res.json()["data"]]
    except (httpx.HTTPError, httpx.InvalidURL, LookupError, TypeError, ValueError) as exc:
        log.warning("llm.unavailable", error=type(exc).__name__)
        return None


def _client(timeout: float | None = None) -> httpx.AsyncClient:
    settings = get_settings()
    base = settings.vllm_base_url.strip().rstrip("/").removesuffix("/v1")
    key = settings.vllm_api_key.get_secret_value().strip()
    return httpx.AsyncClient(
        base_url=f"{base}/v1/",
        headers={"Authorization": f"Bearer {key}"} if key else {},
        timeout=timeout or settings.assistant_llm_timeout_seconds,
    )
