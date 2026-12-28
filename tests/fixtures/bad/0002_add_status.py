"""Add a status to records."""

from alembic import op
import sqlalchemy as sa

revision = "0002"
down_revision = "0001"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column(
        "records",
        sa.Column("status", sa.Text, nullable=False, server_default="new"),
    )


def downgrade() -> None:
    op.drop_column("records", "status")
