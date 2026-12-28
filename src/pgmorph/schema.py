"""Execute versioned PostgreSQL schema migrations using the Alembic environment."""

import os
from importlib.resources import files

from alembic import context
from alembic.script import ScriptDirectory
from sqlalchemy import create_engine, text
from sqlalchemy.engine import URL
from sqlalchemy.pool import NullPool


def run() -> None:
    config = context.config
    if len(ScriptDirectory.from_config(config).get_heads()) != 1:
        raise RuntimeError("pgmorph requires exactly one schema revision head")

    if context.is_offline_mode():
        context.configure(
            dialect_name="postgresql",
            literal_binds=True,
            transactional_ddl=True,
        )
        with context.begin_transaction():
            context.run_migrations()
        return

    url = URL.create(
        "postgresql+psycopg",
        username=os.environ["POSTGRES_USER"],
        database=os.environ["POSTGRES_DB"],
        query={"host": "/var/run/postgresql"},
    )

    engine = create_engine(url, poolclass=NullPool)
    with engine.connect() as connection:
        with connection.begin():
            lock_sql = files("pgmorph").joinpath("lock.sql").read_text(encoding="utf-8")
            connection.execute(text(lock_sql))
            context.configure(
                connection=connection,
                transactional_ddl=True,
                transaction_per_migration=False,
            )
            with context.begin_transaction():
                context.run_migrations()
