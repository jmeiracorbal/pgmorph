# pgmorph

PostgreSQL images that apply versioned Alembic schema migrations at startup, including when a persistent data volume already exists.

pgmorph extends the official PostgreSQL entrypoint. A new volume retains the upstream initialization process, including the `/docker-entrypoint-initdb.d` hooks. Existing volumes are not reinitialized. In either case, migrations run before PostgreSQL starts accepting TCP connections.

## Building a variant

A single Dockerfile builds on a selected official PostgreSQL image. Builder and runtime stages use the same base image to keep their libc and Python dependencies compatible across Debian and Alpine.

```sh
docker build --build-arg POSTGRES_IMAGE=postgres:18-trixie --target runtime -t pgmorph:18-trixie .
docker build --build-arg POSTGRES_IMAGE=postgres:19-alpine3.25 --target runtime -t pgmorph:19-alpine .
```

Pin the PostgreSQL image by digest for a reproducible production build. Versions and variants available depend on the upstream PostgreSQL image.

The builder copies the committed `pyproject.toml` and `uv.lock` and creates Python and its virtual environment exclusively within Docker using `uv sync --locked --no-dev`. pgmorph is an image extension, not a Python package, so `package = false` is intentional. The runtime copies only Python and runtime dependencies; it does not contain uv or lint dependencies. The `lint` stage adds Squawk for SQL analysis during CI only.

## Consumer schema

The consumer image supplies its Alembic revision files; pgmorph provides the Alembic environment and its initialization hook.

```dockerfile
FROM pgmorph:18-trixie
COPY database/migrations/versions/ /opt/pgmorph/migrations/versions/
```

The example uses a locally built image. No OCI release is published yet.

## Migration lifecycle

- On the first start, PostgreSQL initializes its data directory and processes the standard `/docker-entrypoint-initdb.d` directory, which includes the pgmorph migration hook.
- On subsequent starts, only the pgmorph migration hook runs; other initialization scripts retain their official first-run semantics.
- Alembic applies the revisions declared by the consumer. Previously applied revisions are skipped; migration errors abort startup. The author of the migration is responsible for corrections.
- PostgreSQL uses its built-in, socket-only temporary server during initialization and schema migrations, then starts the normal server.
- Default PostgreSQL settings, `POSTGRES_USER`, `POSTGRES_DB`, supported file-based passwords and trust-mode configuration retain the semantics of the official image.

## Development validation

```sh
docker build --target integration-v1 -t pgmorph:integration-v1 .
docker build --target integration-v2 -t pgmorph:integration-v2 .
docker build --target integration-bad -t pgmorph:integration-bad .
bash tests/integration.sh
```

The integration suite validates a new cluster, upgrades with a persistent volume, repeated startup and a failed revision. The CI additionally runs these cases on several official PostgreSQL versions and on both Debian and Alpine.

Major PostgreSQL upgrades and application-release rollback are outside this project's scope.
