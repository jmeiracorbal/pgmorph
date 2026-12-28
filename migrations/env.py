"""Apply a single Alembic head under a PostgreSQL transaction-scoped lock."""

import os
from pathlib import Path

from alembic import context
from alembic.script import ScriptDirectory
from sqlalchemy import create_engine, text
from sqlalchemy.engine import URL
from sqlalchemy.pool import NullPool

config = context.config

if context.is_offline_mode():
    raise RuntimeError("pgmorph does not support offline migrations")

if len(ScriptDirectory.from_config(config).get_heads()) != 1:
    raise RuntimeError("pgmorph requires exactly one schema revision head")

url = URL.create(
    "postgresql+psycopg",
    username=os.environ["POSTGRES_USER"],
    database=os.environ["POSTGRES_DB"],
    query={"host": "/var/run/postgresql"},
)

engine = create_engine(url, poolclass=NullPool)
with engine.connect() as connection:
    with connection.begin():
        connection.execute(
            text(Path(__file__).with_name("lock.sql").read_text(encoding="utf-8"))
        )
        context.configure(
            connection=connection,
            transactional_ddl=True,
            transaction_per_migration=False,
        )
        with context.begin_transaction():
            context.run_migrations()
