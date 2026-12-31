# Architecture

pgmorph extends the official PostgreSQL container image. It owns the startup lifecycle and migration execution, not the consumer's schema or application.

## Component boundaries

| Component | Responsibility |
| --- | --- |
| PostgreSQL base image | Database server, data directory and standard initialization |
| pgmorph entrypoint | Run pending migrations before accepting external connections |
| Alembic | Resolve revision dependencies, track applied revisions and execute upgrades |
| SQLAlchemy and Psycopg | Construct SQL and connect to PostgreSQL |
| Consumer | Define revisions and decide how to validate their application-specific schema |

## Build

One multistage Dockerfile builds the Python environment with uv and the committed dependency lock. The runtime stage uses the corresponding pinned PostgreSQL base image and includes the Python environment, Alembic configuration and migration hook. uv is not required at runtime.

The consumer extends a versioned pgmorph image and copies Python revisions from any directory in its build context:

```dockerfile
ARG PGMORPH_IMAGE
FROM ${PGMORPH_IMAGE}
COPY migrations/ /database/migrations/
```

The public container destination is fixed; the source directory is not. Internal configuration remains in `/opt/pgmorph/`.

```text
/opt/pgmorph/
  alembic.ini
  migrations/
    env.py
    lock.sql
/database/migrations/
  <consumer Python revisions>
/docker-entrypoint-initdb.d/
  10-pgmorph.sh
```

No compilation command, SQL export or second migration image is required.

## Startup lifecycle

```mermaid
flowchart TD
    A["PostgreSQL entrypoint"] --> B{"Existing data directory?"}
    B -->|No| C["Initialize PostgreSQL cluster"]
    C --> D["Start socket-only server"]
    B -->|Yes| E["Start socket-only server"]
    D --> F["Run first-start hooks, including pgmorph"]
    E --> G["Run pgmorph hook only"]
    F --> H{"All hooks successful?"}
    G --> H
    H -->|No| I["Stop server and fail startup"]
    H -->|Yes| J["Stop socket-only server"]
    J --> K["Start normal PostgreSQL server"]
```

The migration hook runs Alembic's native `upgrade head` in the same container. Alembic resolves revision dependencies using revision identifiers, not alphabetical filenames. The PostgreSQL advisory transaction lock serializes pgmorph migrations. The migration environment requests transactional DDL and one transaction for the upgrade. A migration failure prevents normal startup. Migration authors must still respect PostgreSQL's transactional limitations and avoid operations that deliberately escape transaction boundaries.

See [Migration lifecycle](Migration-Lifecycle) for illustrated incremental execution, idempotence, transaction recovery and reproducibility.

## Persistence and scope

The standard PostgreSQL data directory persists the database and Alembic's revision table. Consumer migration files are image contents, not data-volume contents. A new image can therefore evolve an existing database while preserving its data. First-start initialization files are not repeated on subsequent starts.

The project does not perform PostgreSQL major-version upgrades, static SQL linting, schema repair or schema drift detection. Such checks belong to the consumer's development and release workflow; see [Schema validation in CI](Schema-Validation).

## Validation

The CI matrix builds integration images and exercises initialization, upgrades on an existing volume, repeated startup and failure recovery. The catalog defines the supported pinned PostgreSQL versions and variants. Native offline SQL extraction is a test of the example revisions, not a requirement for consumer migrations.
