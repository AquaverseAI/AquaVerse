"""Guard shared by every script that writes made-up accounts or readings."""

from __future__ import annotations

import sys

from app.config import get_settings


def require_demo_env() -> None:
    """APP_ENV has to be set, not merely defaulted: a server somebody forgot to
    configure must not count as a demo."""
    settings = get_settings()
    if "app_env" not in settings.model_fields_set:
        sys.exit("Refusing to write demo data: set APP_ENV to development or demo first.")
    if settings.app_env not in ("development", "demo"):
        sys.exit(f"Refusing to write demo data while APP_ENV={settings.app_env}.")
