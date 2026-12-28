"""Alembic environment for pgmorph database images."""

import os
from logging.config import fileConfig
from pathlib import Path

from alembic import context
from sqlalchemy import create_engine, text
from sqlalchemy.engine import URL
from sqlalchemy.pool import NullPool

config = context.config

if config.config_file_name is not None:
    fileConfig(config.config_file_name)


def run_migrations_offline() -> None:
    context.configure(
        dialect_name="postgresql",
        literal_binds=True,
        transactional_ddl=True,
    )
    with context.begin_transaction():
        context.run_migrations()


def run_migrations_online() -> None:
    url = URL.create(
        "postgresql+psycopg",
        username=os.environ["POSTGRES_USER"],
        database=os.environ["POSTGRES_DB"],
        query={"host": "/var/run/postgresql"},
    )
    engine = create_engine(url, poolclass=NullPool)
    with engine.connect() as connection:
        with connection.begin():
            lock_sql = Path(__file__).with_name("lock.sql").read_text(encoding="utf-8")
            connection.execute(text(lock_sql))
            context.configure(
                connection=connection,
                transactional_ddl=True,
                transaction_per_migration=False,
            )
            with context.begin_transaction():
                context.run_migrations()


if context.is_offline_mode():
    run_migrations_offline()
else:
    run_migrations_online()
