# pgmorph

PostgreSQL container images with automatic, versioned schema migrations. Extend the image with Python revisions written using Alembic and SQLAlchemy. Pending revisions run before PostgreSQL accepts external connections, including when an existing data volume is reused.

```mermaid
flowchart LR
    A["Python revisions"] --> B["Derived pgmorph image"]
    B --> C["Alembic upgrade head"]
    C --> D[("PostgreSQL data volume")]
    D --> E["Database ready"]
```

- [Architecture](Architecture): build, runtime, persistence and component boundaries.
- [Migration lifecycle](Migration-Lifecycle): incremental execution, idempotence, transactional recovery and reproducibility.
- [Schema validation in CI](Schema-Validation): optional structural checks and audits with schema-guard in the consumer's workflow.

See the [README](https://github.com/jmeiracorbal/pgmorph#use-it) for the minimal consumer Dockerfile and [releases](https://github.com/jmeiracorbal/pgmorph/releases) for available versions.
