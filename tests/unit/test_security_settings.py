"""Build B1: settings that must be safe by default."""

from __future__ import annotations

from uuid import uuid4

import pytest
from pydantic import ValidationError

from app.config import Settings

STRONG = {
    "database_url": "postgresql+asyncpg://u:p@localhost/db",
    "app_secret_key": "s" * 40,
    "internal_api_token": "t" * 40,
    "s3_secret_access_key": "x" * 30,
}


@pytest.mark.unit
def test_login_code_switch_is_off_by_default() -> None:
    assert Settings(**STRONG).dev_otp_enabled is False


@pytest.mark.unit
def test_production_starts_with_strong_secrets() -> None:
    assert Settings(**STRONG, app_env="production").is_production


@pytest.mark.unit
@pytest.mark.parametrize(
    ("name", "value"),
    [
        ("app_secret_key", "dev_secret_key_change_me_in_production_32chars"),
        ("internal_api_token", "dev_internal_token_minimum_32_chars_ok"),
        ("s3_secret_access_key", "minioadmin123"),
    ],
)
def test_production_refuses_published_secrets(name: str, value: str) -> None:
    with pytest.raises(ValidationError, match="published"):
        Settings(**(STRONG | {name: value}), app_env="production")


@pytest.mark.unit
def test_development_still_accepts_example_secrets() -> None:
    Settings(**(STRONG | {"app_secret_key": "dev_secret_key_minimum_32_characters_ok"}))


@pytest.mark.unit
def test_each_pond_gets_its_own_device_key(monkeypatch: pytest.MonkeyPatch) -> None:
    for key, value in STRONG.items():
        monkeypatch.setenv(key.upper(), value)
    from app.config import get_settings
    from app.ingest.router import device_key_for

    get_settings.cache_clear()
    first, second = uuid4(), uuid4()
    assert device_key_for(first) == device_key_for(first)
    assert device_key_for(first) != device_key_for(second)
    get_settings.cache_clear()
