# pgmorph

PostgreSQL container images with built-in, versioned Alembic schema evolution.

pgmorph extends the official PostgreSQL startup behavior. It runs migrations when a data directory is first initialized and when an existing data directory starts again, without migration containers or application-owned startup scripts. The original first-initialization hooks remain available.

## Image variants

A single multistage Dockerfile builds on multiple official PostgreSQL versions and distributions. The source of truth is `postgres-variants.json`: every official base image has a version, distribution and immutable OCI digest.

The catalog currently pins PostgreSQL 15–19, with Debian Bookworm, Debian Trixie, Alpine 3.24 and Alpine 3.25 variants (20 combinations). Builder and runtime stages use the **same selected official image** to avoid mixing incompatible libraries between Debian and Alpine.

For a local build, select the exact upstream image from the catalog:

```sh
POSTGRES_IMAGE="$(jq -r '.variants[] | select(.major == "16" and .variant == "bookworm") | .image' postgres-variants.json)"
docker build --build-arg POSTGRES_IMAGE="$POSTGRES_IMAGE" --target final -t pgmorph:16-bookworm .
```

The `POSTGRES_IMAGE` build argument is required. There is no implicit default or floating base-image selection.

The builder copies the committed `pyproject.toml` and `uv.lock` and installs runtime dependencies with `uv sync --locked --no-dev`. Python and its virtual environment are created only within Docker. The final image contains PostgreSQL, Python and the runtime dependencies, not uv, Squawk or development dependencies. The `lint` stage adds Squawk exclusively for static SQL analysis.

## Schema from the consumer

Copy the versioned Alembic revisions into the consumer's PostgreSQL image:

```dockerfile
FROM ghcr.io/jmeiracorbal/pgmorph:0.1.0-pg16-bookworm
COPY database/migrations/versions/ /opt/pgmorph/migrations/versions/
```

The tag above illustrates the publishing convention; it is **not published yet**.

## Startup behavior

- With an empty data directory, PostgreSQL follows its upstream initialization process and runs the normal scripts in `/docker-entrypoint-initdb.d`, including pgmorph's Alembic adapter.
- With an existing data directory, only the Alembic adapter runs. Arbitrary initialization scripts are not repeated.
- PostgreSQL uses a socket-only temporary server during this startup phase, in the **same container**. It starts accepting TCP connections only after the revisions have completed.
- Alembic maintains the revision history and reports migration errors. Fixing invalid migrations remains the responsibility of the schema author.
- The image does not upgrade the major PostgreSQL engine version or automatically downgrade schemas.

## Releases

A published GitHub release with a semantic version tag such as `v0.1.0` triggers the release workflow. The same pinned catalog is used for testing and publication. After the integration matrix passes, GitHub Actions publishes one GHCR image per catalog entry using tags in this format:

```text
ghcr.io/jmeiracorbal/pgmorph:0.1.0-pg15-bookworm
ghcr.io/jmeiracorbal/pgmorph:0.1.0-pg16-alpine3.25
ghcr.io/jmeiracorbal/pgmorph:0.1.0-pg18-trixie
```

Each published tag is intended to contain `linux/amd64` and `linux/arm64` manifests. Neither a generic `latest` tag nor an unqualified PostgreSQL-major tag is published, to avoid silently upgrading database engines on existing volumes.

**No images are published merely by merging a PR.** Publication requires a separate GitHub release.

## Local integration checks

The CI uses all entries of `postgres-variants.json`. To test one pinned base locally:

```sh
POSTGRES_IMAGE="$(jq -r '.variants[] | select(.major == "16" and .variant == "bookworm") | .image' postgres-variants.json)"
docker build --build-arg POSTGRES_IMAGE="$POSTGRES_IMAGE" --target integration-v1 -t pgmorph:integration-v1 .
docker build --build-arg POSTGRES_IMAGE="$POSTGRES_IMAGE" --target integration-v2 -t pgmorph:integration-v2 .
docker build --build-arg POSTGRES_IMAGE="$POSTGRES_IMAGE" --target integration-bad -t pgmorph:integration-bad .
bash tests/integration.sh
```
