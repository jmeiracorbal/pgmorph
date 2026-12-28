# pgmorph

PostgreSQL container images with built-in, versioned schema evolution.

pgmorph extends the official PostgreSQL image so that a database can initialize on first start and apply pending structural migrations on subsequent starts, without separate migration containers or application-side migration execution.

## Status

Implementation in progress. No image is published or supported yet.

## Scope

- PostgreSQL as the persistent database service.
- Alembic for versioned schema migrations.
- Squawk for migration analysis during build and CI.
- A minimal modification of the official PostgreSQL startup logic.
- Reproducible, idempotent and failure-safe initialization and schema evolution.

The project does not manage major PostgreSQL engine upgrades or high-availability deployments.
