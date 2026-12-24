"""Application configuration — pydantic-settings driven, env-file backed."""

from __future__ import annotations

from functools import lru_cache
from typing import Literal

from pydantic import Field, SecretStr, field_validator, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """
    All configuration is read from environment variables (or .env file).
    Never commit .env — use .env.example as the template.
    """

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        case_sensitive=False,
        extra="ignore",
    )

    # -----------------------------------------------------------------------
    # Application
    # -----------------------------------------------------------------------
    app_env: Literal["development", "demo", "staging", "production"] = "development"
    app_debug: bool = False
    app_version: str = "0.1.0"
    app_secret_key: str = Field(..., min_length=32)
    internal_api_token: str = Field(..., min_length=32)
    # Extra LAN/staging origins (e.g. a dev machine's LAN IP) belong in the
    # CORS_ORIGINS env var, not hardcoded here — see .env.example.
    cors_origins: list[str] = []

    # -----------------------------------------------------------------------
    # Database
    # -----------------------------------------------------------------------
    database_url: str = Field(
        ...,
        description="asyncpg DSN — must include +asyncpg driver prefix",
    )
    database_pool_size: int = 10
    database_max_overflow: int = 20
    database_echo: bool = False

    @field_validator("database_url")
    @classmethod
    def validate_db_url(cls, v: str) -> str:
        if "asyncpg" not in v and "aiosqlite" not in v:
            raise ValueError(
                "DATABASE_URL must use async driver (postgresql+asyncpg://... or sqlite+aiosqlite://...)"
            )
        return v

    # -----------------------------------------------------------------------
    # Redis
    # -----------------------------------------------------------------------
    redis_url: str = "redis://localhost:6379/0"
    redis_cache_ttl_seconds: int = 3600

    # -----------------------------------------------------------------------
    # Auth
    # -----------------------------------------------------------------------
    keycloak_url: str = "http://localhost:8080"
    keycloak_realm: str = "aquaverse"
    keycloak_client_id: str = "aquaverse-backend"
    keycloak_client_secret: str = ""
    jwt_algorithm: str = "RS256"
    jwt_public_key_path: str = "./certs/jwt_public.pem"
    otp_expiry_seconds: int = 300
    otp_length: int = 6
    sms_provider: Literal["mock", "fast2sms", "twilio"] = "mock"
    sms_api_key: str = ""

    # Twilio Verify (server-side only; the mobile app never sees any of these).
    # Prefer an API key pair (SK... + secret); the account auth token also works.
    twilio_account_sid: str = ""
    twilio_auth_token: str = ""
    twilio_api_key_sid: str = ""
    twilio_api_key_secret: str = ""
    twilio_verify_service_sid: str = ""

    # OTP abuse controls, applied whichever provider is active
    otp_resend_cooldown_seconds: int = 30
    otp_max_sends_per_hour: int = 6
    otp_max_sends_per_ip_per_hour: int = 60
    otp_max_verify_attempts: int = 5

    # Password sign-in: failures allowed in a quarter of an hour. The second
    # limit also covers one account being tried from many addresses.
    login_max_failures_per_source: int = 5
    login_max_failures_per_account: int = 30

    # Sessions
    access_token_ttl_seconds: int = 3600
    refresh_token_ttl_days: int = 30
    # A just-rotated refresh token is honoured for this long, so a lost response
    # or a concurrent background sync does not force the user through OTP again.
    refresh_grace_seconds: int = 60

    # Aqua AI (POST /v1/chat) answers with the LLM below. Its numbers, units, language
    # and medicine words are checked, but not whether it understood the pond, so it is
    # refused outside development and demo. Off: answers are built from the records.
    assistant_llm_enabled: bool = False

    # -----------------------------------------------------------------------
    # Rate limiting
    # -----------------------------------------------------------------------
    rate_limit_otp_per_minute: int = 5
    rate_limit_ask_per_minute: int = 30

    # -----------------------------------------------------------------------
    # Object storage
    # -----------------------------------------------------------------------
    s3_endpoint_url: str = "http://localhost:9000"
    # Browser-reachable endpoint used only when signing upload/download URLs.
    # Server-side PUT/HEAD operations continue using s3_endpoint_url.
    s3_public_endpoint_url: str | None = None
    s3_access_key_id: str = "minioadmin"
    s3_secret_access_key: str = ""
    s3_bucket_name: str = "aquaverse-media"
    s3_presign_expiry_seconds: int = 900
    media_max_bytes: int = 10 * 1024 * 1024
    media_uploads_per_day: int = 200  # per account

    # -----------------------------------------------------------------------
    # LLM / vLLM
    # -----------------------------------------------------------------------
    vllm_base_url: str = "http://localhost:8001"
    vllm_model: str = "Qwen/Qwen3-8B"
    vllm_api_key: SecretStr = SecretStr("")
    # For the whole answer, a second attempt included. The app waits 60 s.
    assistant_llm_timeout_seconds: float = Field(default=45, gt=0, le=55)
    vllm_lora_m1: str = "adapters/m1_chemistry"
    vllm_lora_m2: str = "adapters/m2_health"
    vllm_lora_m3: str = "adapters/m3_production"
    ollama_base_url: str = "http://localhost:11434"
    ollama_model: str = "qwen3:8b-q4_K_M"

    # -----------------------------------------------------------------------
    # Numeric models
    # -----------------------------------------------------------------------
    model_artifacts_dir: str = "./ml/artifacts"
    default_model_version: str = "latest"

    # M3 production/feed decision engine (LightGBM, in-process — see
    # app/ml_inference/numeric/m3_engine.py). Directory containing
    # m3_decision_engine.py, its sim/ package, and models/*.txt boosters.
    m3_engine_dir: str = "./ml/serving/m3"

    # -----------------------------------------------------------------------
    # MLflow
    # -----------------------------------------------------------------------
    mlflow_tracking_uri: str = "http://localhost:5000"
    mlflow_experiment_name: str = "aquaverse-production"

    # -----------------------------------------------------------------------
    # Observability
    # -----------------------------------------------------------------------
    sentry_dsn: str = ""
    # Bearer token Prometheus sends to /metrics. Without one, only a request
    # from this machine is answered.
    metrics_token: str = ""
    log_level: Literal["DEBUG", "INFO", "WARNING", "ERROR", "CRITICAL"] = "INFO"
    log_format: Literal["json", "console"] = "json"

    # -----------------------------------------------------------------------
    # i18n
    # -----------------------------------------------------------------------
    bhashini_api_key: str = ""
    bhashini_user_id: str = ""
    bhashini_pipeline_id: str = ""
    ai4bharat_api_url: str = "https://api.ai4bharat.org/inference"

    # -----------------------------------------------------------------------
    # FCM
    # -----------------------------------------------------------------------
    fcm_service_account_path: str = "./certs/fcm_service_account.json"

    # -----------------------------------------------------------------------
    # Geo
    # -----------------------------------------------------------------------
    default_srid: int = 4326

    # -----------------------------------------------------------------------
    # Alerts
    # -----------------------------------------------------------------------
    # Blind-state suppression: a pond with no Log row newer than this is
    # "blind" — any alert for it is suppressed (never silently dropped, see
    # app/alerts/suppression.py) because we can't distinguish "recovered"
    # from "sensor offline".
    alert_stale_threshold_hours: int = 4
    # Threshold-breach dedup window: don't raise a second alert of the same
    # (pond_id, alert_type) while an unacked one from within this window
    # already exists. See app/alerts/rules.py.
    alert_dedup_window_hours: int = 6

    # -----------------------------------------------------------------------
    # Digital Twin
    # -----------------------------------------------------------------------
    # External 3D visualizer URL shown as a button on GET /v1/twin/{id}/view.
    # Empty by default — the button is omitted entirely when unset, rather
    # than rendering a link to a fixed dev-machine LAN IP. See .env.example.
    twin_visualizer_url: str = ""

    @model_validator(mode="after")
    def refuse_unsafe_deployment(self) -> Settings:
        """Staging and production must not boot with development shortcuts."""
        if self.app_env not in ("staging", "production"):
            return self
        problems: list[str] = []
        if self.sms_provider != "twilio":
            problems.append("SMS_PROVIDER must be 'twilio'")
        elif not self.twilio_configured:
            problems.append("Twilio Verify credentials are incomplete")
        weak = ("change_me", "dev_", "test_")
        for name in ("app_secret_key", "internal_api_token"):
            if getattr(self, name).lower().startswith(weak):
                problems.append(f"{name.upper()} is a placeholder value")
        if self.assistant_llm_enabled:
            problems.append(
                "ASSISTANT_LLM_ENABLED must be off: the LLM's advice has no meaning check yet"
            )
        if len(self.metrics_token) < 16:
            problems.append("METRICS_TOKEN must be set (at least 16 characters)")
        if not self.s3_secret_access_key:
            problems.append("S3_SECRET_ACCESS_KEY must be set")
        if problems:
            raise ValueError(f"Unsafe {self.app_env} configuration: " + "; ".join(problems))
        return self

    @property
    def twilio_configured(self) -> bool:
        has_key = bool(self.twilio_api_key_sid and self.twilio_api_key_secret)
        has_token = bool(self.twilio_account_sid and self.twilio_auth_token)
        return bool(self.twilio_verify_service_sid) and (has_key or has_token)

    @property
    def exposes_test_otp(self) -> bool:
        """True only where the mock provider may echo the code to the client."""
        return self.app_env in ("development", "demo") and self.sms_provider == "mock"

    @property
    def is_production(self) -> bool:
        return self.app_env == "production"

    @property
    def is_development(self) -> bool:
        return self.app_env == "development"


@lru_cache(maxsize=1)
def get_settings() -> Settings:
    """Return the cached Settings singleton. Use Depends(get_settings) in FastAPI."""
    return Settings()
