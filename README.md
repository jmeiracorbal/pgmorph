# pgmorph

PostgreSQL container images with integrated, versioned schema evolution.

The image extends PostgreSQL's native startup logic: a new data directory is initialized normally; on every start, Alembic applies pending application schema revisions through PostgreSQL's temporary local socket before the database starts listening on TCP.

## Consumer image

Build from a published pgmorph image and copy the project's versioned Alembic scripts to `/opt/pgmorph/migrations/versions/`. The base image owns the Alembic migration environment. The bundled alembic-squawk CLI exports per-revision SQL for static checks; it does not apply schema changes or run during startup.

```dockerfile
FROM ghcr.io/jmeiracorbal/pgmorph:<published-version>
COPY database/migrations/versions/ /opt/pgmorph/migrations/versions/
```

This shows the intended contract; no public image has been published.

## Startup guarantees

- `POSTGRES_DB`, `POSTGRES_USER`, and `POSTGRES_PASSWORD` are required and validated explicitly.
- Cluster initialization occurs only when `PGDATA` is empty.
- `/docker-entrypoint-initdb.d` contains only the versioned migration adapter. Other entries are rejected.
- Alembic determines pending revisions and operates inside a single database transaction with an advisory lock.
- The server does not listen on TCP before schema migration succeeds.
- Invalid graphs or migration failures abort startup. Data persist across image updates.
- No separate migration container, post-start execution or application dependency on Alembic.

Major PostgreSQL upgrades and application-release rollback are outside this project's scope.
