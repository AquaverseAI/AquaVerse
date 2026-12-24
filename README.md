# AquaVerse AI

> Predictive analytics backend + offline-first Flutter mobile app for aquaculture farmers and extension officers in Tamil Nadu.

---

## Mobile app (Flutter)

One Android app for farmers and extension officers, in Tamil (default), English, Telugu and Hindi. It works without a connection: entries are saved on the phone and sent when the server can be reached.

What works, what is partial and what still needs credentials or a device is listed in [docs/MOBILE_APP_STATUS.md](docs/MOBILE_APP_STATUS.md).

### Run it against the demo server

With PostgreSQL and Redis running (see Backend below) and `APP_ENV=demo`, `SMS_PROVIDER=mock` in `.env`:

```bash
make migrate
python scripts/seed_demo.py seed             # prints the demo phone numbers
python scripts/seed_demo.py tick --every 60  # optional: keeps readings arriving
make run
```

Then, with an emulator open:

```bash
flutter run --dart-define=AQUA_ENV=demo
```

The emulator reaches the server at `http://10.0.2.2:8000`. Demo readings are stored and shown as simulated.

To make a demo APK that works on a phone connected by USB as well as on an emulator:

```bash
flutter build apk --debug --dart-define=AQUA_ENV=demo --dart-define=API_BASE_URL=http://127.0.0.1:8000 -P demo=true
adb install build/app/outputs/flutter-apk/app-debug.apk
adb reverse tcp:8000 tcp:8000                # repeat after reconnecting the phone
```

### Build settings

| `--dart-define` | Values |
|---|---|
| `AQUA_ENV` | `development`, `demo`, `staging`, `production`. Release builds default to `production`. |
| `API_BASE_URL` | Server address. Staging and production refuse anything but `https://`. |
| `AQUA_ON_DEVICE_AI` | `true` lets Gemini Nano reword offline answers, for experiments only. Nothing checks yet that a reworded answer keeps its meaning. |

`android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`) signs release builds; without it a release build fails, except the demo app (`-P demo=true`). Check the result with `tool/check_release_signature.sh`. `android/app/google-services.json` turns on push notifications. Neither is committed.

### Where things are

```
lib/core/session/     who is signed in, restoring and ending sessions
lib/core/router/      routes, and the one function that decides who may open what
lib/core/sync/        outbox, sync engine, background sync
lib/core/data/        farm records on this phone (reads and writes)
lib/core/assistant/   server answers, offline guide, Gemini Nano
lib/features/         screens
tool/strings.txt      every text in four languages; run tool/build_strings.py, then flutter gen-l10n
```

Secrets stay in the phone's keystore (`flutter_secure_storage`), farm data in SQLite, and only preferences in `shared_preferences`.

### Check it

```bash
dart run build_runner build   # after changing models, tables or the API client
flutter analyze
flutter test                  # skips test/live
flutter test test/live --run-skipped --concurrency=1 --dart-define=API_BASE_URL=http://127.0.0.1:8000  # needs the demo server
```

`SCREENSHOT_DIR=/some/folder flutter test test/screens_test.dart` also writes a picture of every screen.

---

## Backend — FastAPI Service

Predictive analytics backend for fish/shrimp aquaculture. Modular monolith: FastAPI + PostgreSQL 16 + TimescaleDB + PostGIS + Redis + vLLM.

### Requirements

- Docker with Compose v2 (full stack and infrastructure dependencies)
- Python 3.11 and `uv` (host backend development)
- Node.js 20.19 or later and npm (web frontend development)

Copy `.env.example` to `.env` and replace every `CHANGE_ME` value. Local `.env` files are
ignored by Git. The real FastAPI backend is the default; MSW is enabled only when
`VITE_USE_MSW=true` is set explicitly.

### Full Docker Stack

```bash
cp .env.example .env
docker compose -f infra/docker-compose.yml up -d --build
docker compose -f infra/docker-compose.yml exec app python scripts/seed_db.py
docker compose -f infra/docker-compose.yml ps
curl http://localhost:8000/v1/ready
```

The app container runs `alembic upgrade head` before FastAPI starts. The seed is idempotent.

### Production

`infra/docker-compose.prod.yml` needs `DOMAIN` to point at the server, an S3 or R2 bucket, Twilio Verify, and every secret in `.env`. It stops when one is missing.

```bash
mkdir -p backups && sudo chown 1000 backups   # the database container writes here
docker compose --env-file .env -f infra/docker-compose.prod.yml up -d --build
docker compose --env-file .env -f infra/docker-compose.prod.yml exec -T db backup.sh          # daily, from cron
docker compose --env-file .env -f infra/docker-compose.prod.yml exec -T db restore_drill.sh   # monthly, and before a deployment
```

What has and has not been verified is in `docs/AUDIT_CLOSEOUT.md`.

### Local Development

```bash
# Infrastructure
cp .env.example .env
docker compose -f infra/docker-compose.yml up -d db redis minio minio-init

# Backend terminal
make install
make migrate
make seed
make run

# Worker terminal
source .venv/bin/activate
python -m arq app.worker.WorkerSettings

# Frontend terminal (Vite proxies /v1 to localhost:8000)
cd frontend
cp .env.example .env
npm ci
npm run dev
```

Seeded development logins:

- Admin: `aquaverse_admin`, created only when `ADMIN_PASSWORD` is set for the seed. There is no default.
- Staff: `priya_officer`, with a password only when `OFFICER_PASSWORD` is set.
- Farmer OTP: use the seeded farmer phone printed by `make seed`; development mode returns
  `dev_otp` from `POST /v1/auth/otp/request`.

### Validation

```bash
make lint
make typecheck
make test-unit
make test-integration
make test-cov
make smoke

cd frontend
npm ci
npm run build
npm run lint
npm run test:contract

# Against a running, migrated, seeded stack
cd ..
python scripts/e2e_smoke.py
```

Override smoke credentials with `AQUAVERSE_SMOKE_USERNAME`,
`AQUAVERSE_SMOKE_PASSWORD`, and `AQUAVERSE_BASE_URL`.

Local URLs: frontend `http://localhost:5173`, FastAPI `http://localhost:8000`, Swagger
`http://localhost:8000/docs`, ReDoc `http://localhost:8000/redoc`, MinIO console
`http://localhost:9001`, Prometheus `http://localhost:9090`, and Grafana
`http://localhost:3000`.

If migrations fail because extensions are unavailable, use the Compose `db` image; it bundles
TimescaleDB and PostGIS. If reports remain queued, verify Redis and the `worker` service are
healthy. Translation and outbound notification delivery require their external credentials;
the base application does not require them.

### Architecture

```
Client
  │
  ▼
Caddy (TLS termination)
  │
  ▼
FastAPI (uvicorn, async)
  ├── /v1/auth/*          ← identity (OTP + Keycloak RBAC)
  ├── /v1/ponds/*         ← pond CRUD, timeseries, events
  ├── /v1/logs            ← water-quality log ingestion
  ├── /v1/media/*         ← presigned upload / commit
  ├── /v1/risk/*          ← ML risk scores (LightGBM/EBM)
  ├── /v1/ponds/*/forecast/do ← empirical seasonal DO baseline
  ├── /v1/geo/*           ← GeoJSON endpoints, space-time clustering
  ├── /v1/twin/*          ← digital twin state + what-if simulation
  ├── /v1/reason          ← internal-only: Qwen3-8B + LoRA advisory
  ├── /v1/ask             ← farmer-facing conversational Q&A
  ├── /v1/chat            ← Aqua AI, see docs/AQUA_AI_ENDPOINTS.md
  ├── /v1/alerts/*        ← alert rules, suppression, ack, feedback
  ├── /v1/advisories/*    ← broadcast advisories
  ├── /v1/models/*        ← model registry, metrics, drift
  ├── /v1/translate       ← IndicTrans2 / Bhashini + TTS
  ├── /v1/data-quality    ← sensor/data quality signals
  └── /v1/reports/*       ← PDF/XLSX exports
  │
  ├── PostgreSQL 16 + TimescaleDB + PostGIS (single DB)
  ├── Redis (cache + ARQ broker + rate limiting)
  ├── MinIO / R2 (object storage)
  └── vLLM (Qwen3-8B + 3 LoRA adapters) / llama.cpp fallback
```

### Two-Layer Architecture (Non-Negotiable)

```
┌─────────────────────────────────────────────────────┐
│  Quantitative Core                                   │
│  LightGBM / EBM / TCN / TFT / PatchTST              │
│  → produces ALL numbers: scores, forecasts, SHAP     │
└─────────────────────────────────────────────────────┘
           │  tool-call payload (scores + SHAP)
           ▼
┌─────────────────────────────────────────────────────┐
│  Reasoning Layer (Qwen3-8B + LoRA)                  │
│  → explains, diagnoses, converses                   │
│  → FORBIDDEN from emitting any numeral it didn't    │
│    receive in the tool-call payload                 │
│  → number_validator.py enforces this server-side    │
└─────────────────────────────────────────────────────┘
```

### Project Structure

```
aquaverse-backend/
├── app/               # FastAPI application
│   ├── core/          # security, rbac, errors, pagination, timezones
│   ├── db/            # SQLAlchemy models, session, base
│   ├── identity/      # OTP, Keycloak, audit
│   ├── ingest/        # log + media ingestion
│   ├── ml_inference/  # numeric models + vLLM client
│   ├── advisory/      # LLM guardrail lives here
│   ├── alerts/        # rules, suppression, fan-out
│   ├── twin/          # digital twin
│   ├── geo/           # geospatial endpoints
│   ├── i18n/          # translation + TTS
│   ├── reporting/     # PDF/XLSX exports
│   └── features/      # point-in-time feature views
├── alembic/           # DB migrations
├── ml/                # training configs, dataset manifest
├── tests/             # unit, integration, contract (schemathesis)
├── scripts/           # seed, restore drill, validator smoke test
├── infra/             # Docker Compose, Dockerfile, Caddy, Prometheus, Grafana
└── .github/workflows/ # CI: lint, mypy, pytest, openapi-diff; sdk-gen
```

### CI / CD

Every pull request runs:
1. `ruff check` + `ruff format --check`
2. `mypy --strict app/`
3. `pytest tests/unit tests/integration` (testcontainers)
4. `schemathesis run openapi.yaml` (contract tests)
5. `openapi-diff` — fails on unversioned breaking changes
6. Dashboard: known vulnerabilities, lint, contract, build without demo accounts
7. Mobile app: analysis, tests, and that a release without its key fails
8. Deployment files: configuration checks and image builds

Merges to `main` additionally run:
9. SDK regeneration (`.github/workflows/sdk-gen.yml`)

### Free Tier Compliance

Every infrastructure component runs on a single VPS with no paid cloud services required:
- PostgreSQL 16 + TimescaleDB + PostGIS: self-hosted
- Redis: self-hosted
- MinIO: self-hosted (or Cloudflare R2 free tier)
- Caddy: free, open source
- Grafana + Prometheus: free, open source
- MLflow: self-hosted
- vLLM / llama.cpp: self-hosted
