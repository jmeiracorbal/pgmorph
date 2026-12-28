"""Exercise rollback on a failing schema update."""

from alembic import op
import sqlalchemy as sa

revision = "0003"
down_revision = "0002"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column("records", sa.Column("invalid", sa.Integer))
    raise RuntimeError("intentional migration failure")


def downgrade() -> None:
    op.drop_column("records", "invalid")
