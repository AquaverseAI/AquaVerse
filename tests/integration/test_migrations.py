"""The migrations, run on an empty database, build what the models describe."""

from __future__ import annotations

import os
import subprocess
import sys
from pathlib import Path
from uuid import uuid4

import pytest
from alembic.autogenerate import compare_metadata
from alembic.migration import MigrationContext
from sqlalchemy import text
from sqlalchemy.ext.asyncio import create_async_engine

import app.db.models  # noqa: F401 — registers every table
from app.db.base import Base

ROOT = Path(__file__).parents[2]


@pytest.mark.integration
@pytest.mark.asyncio(loop_scope="session")
async def test_migrations_match_the_models(postgres_container, db_engine) -> None:
    name = f"migrated_{uuid4().hex}"
    async with db_engine.connect() as conn:
        await (await conn.execution_options(isolation_level="AUTOCOMMIT")).execute(
            text(f"CREATE DATABASE {name}")
        )
    url = postgres_container.get_connection_url().replace("psycopg2", "asyncpg")
    url = url.rsplit("/", 1)[0] + f"/{name}"

    def alembic(*args: str) -> None:
        subprocess.run(
            [sys.executable, "-m", "alembic", *args],
            cwd=ROOT,
            env={**os.environ, "DATABASE_URL": url},
            check=True,
            capture_output=True,
        )

    alembic("upgrade", "head")
    alembic("downgrade", "-1")
    alembic("upgrade", "head")

    engine = create_async_engine(url)
    async with engine.connect() as conn:

        def differences(sync_conn):
            tables = Base.metadata.tables
            context = MigrationContext.configure(
                sync_conn,
                opts={
                    # PostGIS and TimescaleDB keep tables and indexes of their own.
                    "include_object": lambda obj, name, kind, reflected, other: (
                        not (reflected and other is None and (kind != "column"))
                        and (kind != "table" or name in tables)
                    ),
                },
            )
            return compare_metadata(context, Base.metadata)

        found = await conn.run_sync(differences)
    await engine.dispose()
    assert not found, "\n".join(str(item) for item in found)
