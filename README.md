<p align="center">
  <img src="assets/pgmorph.svg" alt="pgmorph" width="360">
</p>

<p align="center">
  <a href="https://github.com/jmeiracorbal/pgmorph/actions/workflows/ci.yml"><img src="https://github.com/jmeiracorbal/pgmorph/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI"></a>
  <img src="https://img.shields.io/badge/PostgreSQL-15--19-336791?logo=postgresql&logoColor=white" alt="PostgreSQL 15–19">
  <img src="https://img.shields.io/badge/variants-20-64748b" alt="20 variants">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-64748b" alt="MIT license"></a>
</p>

<p align="center"><strong>PostgreSQL images with built-in, versioned schema evolution.</strong></p>

## The idea

The official PostgreSQL image runs `/docker-entrypoint-initdb.d` only for an empty data directory. **pgmorph** extends its startup behavior to apply pending Alembic migrations on every start, including when a persistent volume already exists. No separate migration container or application-side migration command.

## How it works

1. Preserve PostgreSQL's native entrypoint, configuration, and first-boot initialization scripts.
2. Run Alembic against the built-in, socket-only temporary PostgreSQL process **inside the same container**.
3. Start the regular PostgreSQL server only after migrations succeed. Migration errors abort startup; fixing the revisions remains the schema author's responsibility.

## Images and releases

A [single multistage Dockerfile](Dockerfile) supports **PostgreSQL 15–19** on Debian Bookworm, Debian Trixie, Alpine 3.24 and Alpine 3.25. The [pinned image catalog](postgres-variants.json) supplies the same 20 variants to CI and release builds. Python dependencies are installed inside Docker from `uv.lock`; uv and Squawk do not ship in the runtime image.

Publishing a GitHub release tagged `vX.Y.Z` runs the full integration matrix, then publishes each passing variant to GHCR for `linux/amd64` and `linux/arm64`. Tags explicitly include both the pgmorph release and PostgreSQL variant; there is no floating `latest` tag.

```dockerfile
FROM ghcr.io/jmeiracorbal/pgmorph:0.1.0-pg16-bookworm
COPY database/migrations/versions/ /opt/pgmorph/migrations/versions/
```

*Example tag only. No container images have been published yet.*
