# Aqua AI and the other new endpoints

The app talks only to this backend. The backend calls your LLM, so its address and key are never in the app.

## Connect your LLM

Any server with OpenAI's chat API works (vLLM, Ollama, LM Studio). Set these in the backend's `.env` and restart it:

```
VLLM_BASE_URL=http://your-server:8001     # with or without /v1
VLLM_MODEL=Qwen/Qwen3-8B                  # the name your server lists under /v1/models
VLLM_API_KEY=                             # only if your server asks for one
ASSISTANT_LLM_ENABLED=true
ASSISTANT_LLM_TIMEOUT_SECONDS=45          # whole answer; at most 55
```

For Ollama the address is `http://localhost:11434`. When the backend runs in Docker, `localhost` is its own container, so use the address of the LLM's machine. `ml/serving/m3/serve_m3.py` also uses port 8001, but it does not have this API.

Check the connection as an officer with `GET /v1/chat/status`: `reachable` and `model_found` must both be `true`.

The switch works with `APP_ENV=development` and `demo`. The backend refuses to start with it in `staging` and `production`, because nothing yet checks whether the LLM's advice makes sense for the pond. Remove that check in `app/config.py` only after an aquaculture expert has reviewed real answers in all four languages.

## New endpoints

| Endpoint | Who | What it does |
|---|---|---|
| `POST /v1/chat` | Farmer, officer | Aqua AI |
| `GET /v1/chat/status` | Officer, admin | Whether the LLM is on, reachable, and has the model |
| `GET /v1/ponds/{pond_id}/photos` | Farmer, officer | Water photos, each with the readings from the 4 hours before it |

## Changed endpoints (old requests still work)

| Endpoint | New, all optional |
|---|---|
| `POST /v1/ingest/sensor/{pond_id}` | `dissolved_oxygen` (mg/L), `salinity` (ppt), `ammonia` (NH3, mg/L) |
| `POST /v1/media/upload-url` | `taken_at` |

**A sensor unit without an oxygen probe must leave `dissolved_oxygen` out.** Sending 0 means "no oxygen in the water" and raises a critical alert.

The database needs `alembic upgrade head` (adds `media.taken_at`).

## POST /v1/chat

```bash
curl -X POST http://localhost:8000/v1/chat \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d '{
    "pond_id": "…",
    "message": "Is the oxygen safe tonight?",
    "language": "en",
    "history": [
      {"role": "user", "content": "How is my pond?"},
      {"role": "assistant", "content": "…"}
    ]
  }'
```

`message` is required. `language` is `ta` (default), `te`, `hi` or `en`. Without `pond_id` it is a general question. `history` holds at most 10 earlier turns; the server stores none of them.

```json
{
  "pond_id": "…",
  "answer": "The last oxygen reading is 5.6 mg/L. …",
  "language": "en",
  "topic": "oxygen",
  "facts": [{"key": "dissolved_oxygen_mgl", "value": 5.6, "unit": "mg/L", "source": "sensor", "recorded_at": "…"}],
  "missing": [],
  "contact_officer": false,
  "composed_by": "llm",
  "llm": "used",
  "generated_at": "…"
}
```

`llm` says what happened. In every case but `used`, the farmer gets an answer built from the pond's records:

| `llm` | Meaning |
|---|---|
| `used` | The LLM wrote the answer and it passed the checks |
| `off` | `ASSISTANT_LLM_ENABLED` is false |
| `unavailable` | Not reachable, too slow, or an incomplete reply |
| `rejected` | Two replies in a row failed a check |
| `not_asked` | A question about medicines; those go to the officer |

What the backend checks in each reply:

- Every number, with its unit, is one of the pond's facts. Numbers from the question or the history do not count.
- No medicine or chemical is named, and no amount is written in words with a unit ("five kg").
- It is in the farmer's language, finished, and not too long.

Warnings about low oxygen, high ammonia, old readings and simulated data are added by the backend, whatever the LLM wrote. The LLM is not sent the pond's name or the owner's name and phone number, unless the farmer types them.

Answers are not streamed: the checks need the whole reply.

## Existing endpoints the app uses

Sign-in `/v1/auth/*`, `/v1/sync` (ponds, readings, risk result, alerts, tasks), `/v1/logs`, `/v1/ponds`, `/v1/ponds/{id}/crops`, `/v1/crops/{id}`, `/v1/ponds/{id}/forecast/do`, `/v1/alerts/{id}/*`, `/v1/interventions`, `/v1/visits`, `/v1/notifications`, `/v1/devices`, `/v1/media/*`. `/v1/feeding` and `/v1/mortality` only receive entries made before the update. `/v1/ask` still works and never uses an LLM.

## The three models

This work did not touch them. Of their results, this backend returns the mortality risk (`risk` in `/v1/sync`), and the app shows it. No route here returns the overnight-oxygen or the growth model. The oxygen forecast in the app is calculated from the pond's own past readings, not by a model.
