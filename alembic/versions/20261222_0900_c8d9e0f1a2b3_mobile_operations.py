"""mobile_operations: sessions, idempotency, daily operations, field work, notifications

Revision ID: c8d9e0f1a2b3
Revises: b7c8d9e0f1a2
Create Date: 2026-12-22 09:00:00.000000+00:00

"""

from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision: str = "c8d9e0f1a2b3"
down_revision: str | None = "b7c8d9e0f1a2"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

UUID = postgresql.UUID(as_uuid=True)
TS = sa.DateTime(timezone=True)


def _base() -> list[sa.Column]:
    return [
        sa.Column("id", UUID, primary_key=True),
        sa.Column("created_at", TS, server_default=sa.func.now(), nullable=False),
        sa.Column("updated_at", TS, server_default=sa.func.now(), nullable=False),
    ]


def _fk(name: str, target: str, ondelete: str | None, nullable: bool = False) -> sa.Column:
    return sa.Column(name, UUID, sa.ForeignKey(target, ondelete=ondelete), nullable=nullable)


def _index(table: str, *columns: str) -> None:
    for column in columns:
        op.create_index(f"ix_{table}_{column}", table, [column])


def _record_columns() -> list[sa.Column]:
    return [
        *_base(),
        _fk("pond_id", "ponds.id", "CASCADE"),
        _fk("crop_id", "crops.id", "SET NULL", nullable=True),
        sa.Column("recorded_at", TS, nullable=False),
        sa.Column("recorded_by", UUID, nullable=False),
        sa.Column("notes", sa.Text),
        sa.Column("source", sa.String(20), nullable=False),
        sa.Column("client_id", sa.String(200)),
    ]


def upgrade() -> None:
    op.add_column(
        "users",
        sa.Column("preferred_language", sa.String(10), nullable=False, server_default="ta"),
    )
    op.add_column("users", sa.Column("village", sa.String(200)))

    op.create_table(
        "auth_sessions",
        *_base(),
        _fk("user_id", "users.id", "CASCADE"),
        sa.Column("nonce", sa.String(64), nullable=False),
        sa.Column("counter", sa.Integer, nullable=False),
        sa.Column("rotated_at", TS),
        sa.Column("expires_at", TS, nullable=False),
        sa.Column("revoked_at", TS),
        sa.Column("revoke_reason", sa.String(50)),
        sa.Column("device_label", sa.String(200)),
    )
    _index("auth_sessions", "user_id", "created_at")

    op.create_table(
        "client_operations",
        sa.Column("user_id", UUID, primary_key=True),
        sa.Column("client_id", sa.String(200), primary_key=True),
        sa.Column("entity_type", sa.String(30), nullable=False),
        sa.Column("entity_id", UUID, nullable=False),
        sa.Column("created_at", TS, server_default=sa.func.now(), nullable=False),
    )

    op.create_table(
        "feeding_records",
        *_record_columns(),
        sa.Column("quantity_kg", sa.Float, nullable=False),
        sa.Column("feed_type", sa.String(200)),
        sa.Column("tray_status", sa.String(20)),
        sa.CheckConstraint("quantity_kg >= 0", name="ck_feeding_quantity"),
    )
    _index("feeding_records", "pond_id", "recorded_at", "created_at")

    op.create_table(
        "mortality_records",
        *_record_columns(),
        sa.Column("count", sa.Integer, nullable=False),
        sa.Column("signs", sa.Text),
        sa.CheckConstraint("count >= 0", name="ck_mortality_count"),
    )
    _index("mortality_records", "pond_id", "recorded_at", "created_at")

    op.create_table(
        "field_visits",
        *_base(),
        _fk("pond_id", "ponds.id", "CASCADE"),
        _fk("officer_id", "users.id", None),
        sa.Column("status", sa.String(20), nullable=False),
        sa.Column("scheduled_for", TS, nullable=False),
        sa.Column("completed_at", TS),
        sa.Column("purpose", sa.Text),
        sa.Column("observations", sa.Text),
        sa.Column("recommendations", sa.Text),
        sa.Column("measurements", postgresql.JSONB),
        sa.Column("follow_up_on", sa.Date),
        sa.Column("client_id", sa.String(200)),
    )
    _index("field_visits", "pond_id", "officer_id", "status", "created_at")

    op.create_table(
        "interventions",
        *_base(),
        _fk("pond_id", "ponds.id", "CASCADE"),
        _fk("visit_id", "field_visits.id", "SET NULL", nullable=True),
        _fk("officer_id", "users.id", None),
        sa.Column("kind", sa.String(30), nullable=False),
        sa.Column("instructions", sa.Text, nullable=False),
        sa.Column("due_at", TS),
        sa.Column("status", sa.String(20), nullable=False),
        sa.Column("outcome_note", sa.Text),
        sa.Column("resolved_at", TS),
        sa.Column("resolved_by", UUID),
        sa.Column("client_id", sa.String(200)),
    )
    _index("interventions", "pond_id", "visit_id", "officer_id", "status", "created_at")

    op.create_table(
        "notifications",
        *_base(),
        _fk("user_id", "users.id", "CASCADE"),
        sa.Column("kind", sa.String(30), nullable=False),
        sa.Column("severity", sa.String(20)),
        sa.Column("title", sa.String(500), nullable=False),
        sa.Column("body", sa.Text, nullable=False),
        sa.Column("pond_id", UUID),
        sa.Column("entity_id", UUID),
        sa.Column("read_at", TS),
        sa.Column("pushed_at", TS),
    )
    _index("notifications", "user_id", "created_at")

    op.create_table(
        "device_tokens",
        *_base(),
        _fk("user_id", "users.id", "CASCADE"),
        sa.Column("token", sa.String(512), nullable=False, unique=True),
        sa.Column("platform", sa.String(20), nullable=False),
    )
    _index("device_tokens", "user_id", "created_at")


def downgrade() -> None:
    for table in (
        "device_tokens",
        "notifications",
        "interventions",
        "field_visits",
        "mortality_records",
        "feeding_records",
        "client_operations",
        "auth_sessions",
    ):
        op.drop_table(table)
    op.drop_column("users", "village")
    op.drop_column("users", "preferred_language")
