"""sensor device identities; retry state for push delivery and report jobs

Revision ID: d9e0f1a2b3c4
Revises: c8d9e0f1a2b3
Create Date: 2026-12-23 09:00:00.000000+00:00

"""

from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision: str = "d9e0f1a2b3c4"
down_revision: str | None = "c8d9e0f1a2b3"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

UUID = postgresql.UUID(as_uuid=True)
TS = sa.DateTime(timezone=True)


def upgrade() -> None:
    op.create_table(
        "sensor_devices",
        sa.Column("id", UUID, primary_key=True),
        sa.Column("created_at", TS, server_default=sa.func.now(), nullable=False),
        sa.Column("updated_at", TS, server_default=sa.func.now(), nullable=False),
        sa.Column("pond_id", UUID, sa.ForeignKey("ponds.id", ondelete="CASCADE"), nullable=False),
        sa.Column("name", sa.String(200), nullable=False),
        sa.Column("key_hash", sa.String(64), nullable=False),
        sa.Column("created_by", UUID, nullable=False),
        sa.Column("last_seen_at", TS),
        sa.Column("revoked_at", TS),
    )
    op.create_index("ix_sensor_devices_pond_id", "sensor_devices", ["pond_id"])
    op.create_index("ix_sensor_devices_created_at", "sensor_devices", ["created_at"])
    attempts = {"type_": sa.Integer, "nullable": False, "server_default": "0"}
    op.add_column("notifications", sa.Column("push_attempts", **attempts))
    op.add_column("notifications", sa.Column("push_after", TS))
    op.add_column("report_jobs", sa.Column("attempts", **attempts))

    # A reading can have several photos; uploads are deduplicated by their own id.
    op.drop_index("ix_media_client_log_id", "media")
    op.execute("ALTER TABLE media DROP CONSTRAINT IF EXISTS media_client_log_id_key")
    op.create_index("ix_media_client_log_id", "media", ["client_log_id"])

    # Declared by the models but never migrated.
    op.create_index("ix_media_log_id", "media", ["log_id"])
    op.create_index("ix_report_jobs_created_at", "report_jobs", ["created_at"])
    op.create_index("ix_users_created_at", "users", ["created_at"])
    for column in ("phone", "username"):
        op.drop_index(f"ix_users_{column}", "users")
        op.create_index(f"ix_users_{column}", "users", [column], unique=True)


def downgrade() -> None:
    # Media keeps the plain index: rows stored since may repeat a client_log_id.
    for column in ("phone", "username"):
        op.drop_index(f"ix_users_{column}", "users")
        op.create_index(f"ix_users_{column}", "users", [column])
    op.drop_index("ix_users_created_at", "users")
    op.drop_index("ix_report_jobs_created_at", "report_jobs")
    op.drop_index("ix_media_log_id", "media")
    op.drop_column("report_jobs", "attempts")
    op.drop_column("notifications", "push_after")
    op.drop_column("notifications", "push_attempts")
    op.drop_table("sensor_devices")
