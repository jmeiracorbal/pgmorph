FROM postgres:16-bookworm@sha256:13549a9e842d6c688c77087e518976f54fa998fb961eeb642e9f86ff0af27caa AS builder

COPY --from=ghcr.io/astral-sh/uv:0.14.0@sha256:32a7bb39b496babbd997b0a39a4d66c126bdaf5661b302bf6f06abda8deca6ff /uv /uvx /bin/

ENV UV_PYTHON_INSTALL_DIR=/opt/pgmorph/python
ENV PATH="/opt/pgmorph/.venv/bin:$PATH"
WORKDIR /opt/pgmorph

COPY pyproject.toml uv.lock ./
COPY src/ ./src/
RUN uv python install 3.12.12 \
    && uv sync --locked --python 3.12.12 --no-dev --no-editable

FROM builder AS lint
RUN uv sync --locked --python 3.12.12 --no-dev --group lint --no-editable
COPY alembic.ini ./
COPY migrations/env.py ./migrations/

FROM lint AS integration-lint
COPY tests/fixtures/v2/ ./migrations/versions/

FROM postgres:16-bookworm@sha256:13549a9e842d6c688c77087e518976f54fa998fb961eeb642e9f86ff0af27caa AS runtime

WORKDIR /opt/pgmorph

COPY --from=builder /opt/pgmorph/python ./python
COPY --from=builder /opt/pgmorph/.venv ./.venv
COPY pyproject.toml uv.lock ./

ENV PATH="/opt/pgmorph/.venv/bin:$PATH"

COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh
COPY docker-entrypoint-initdb.d/10-pgmorph.sh /docker-entrypoint-initdb.d/10-pgmorph.sh
COPY alembic.ini ./
COPY migrations/env.py ./migrations/

RUN mkdir -p /opt/pgmorph/migrations/versions \
    && chmod 755 /usr/local/bin/docker-entrypoint.sh /docker-entrypoint-initdb.d/10-pgmorph.sh

HEALTHCHECK --interval=5s --timeout=5s --retries=20 CMD ["pg_isready", "-h", "127.0.0.1"]

FROM runtime AS integration-v1
COPY tests/fixtures/v1/ /opt/pgmorph/migrations/versions/

FROM runtime AS integration-v2
COPY tests/fixtures/v2/ /opt/pgmorph/migrations/versions/

FROM runtime AS integration-bad
COPY tests/fixtures/bad/ /opt/pgmorph/migrations/versions/

FROM runtime AS final
