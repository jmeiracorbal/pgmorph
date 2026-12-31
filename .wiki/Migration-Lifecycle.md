# Migration lifecycle

pgmorph automatically applies pending Alembic revisions each time the PostgreSQL container starts, before it accepts external connections. The consumer defines the revision graph in Python. pgmorph does not generate revision identifiers, migration files or a new migration engine.

## Incremental execution

Consider four revisions with a linear dependency chain. The identifiers below are illustrative; Alembic follows the `revision` and `down_revision` metadata, not filename ordering.

```mermaid
flowchart TD
    subgraph First["1. First deployment — image with revisions 0001 and 0002"]
        direction LR
        A1["0001: execute"] --> A2["0002: execute"] --> A3[("Stored revision: 0002")]
    end
    subgraph Upgrade["2. Upgrade — image adds revisions 0003 and 0004"]
        direction LR
        B1["0001: already applied"] --> B2["0002: already applied"] --> B3["0003: execute"] --> B4["0004: execute"] --> B5[("Stored revision: 0004")]
    end
    subgraph Restart["3. Restart — same image and data volume"]
        direction LR
        C1["0001: already applied"] --> C2["0002: already applied"] --> C3["0003: already applied"] --> C4["0004: already applied"] --> C5[("Stored revision: 0004")]
    end
    A3 --> B1
    B5 --> C1
    classDef pending fill:#dcfce7,stroke:#15803d,color:#14532d
    classDef applied fill:#e5e7eb,stroke:#6b7280,color:#1f2937
    class A1,A2,B3,B4 pending
    class B1,B2,C1,C2,C3,C4 applied
```

Green nodes are revisions executed during that startup; gray nodes are revisions already applied. On a subsequent startup, Alembic resolves the path from the persisted revision state to the image's head. If the database is already at head, no migration runs.

## Idempotence

The migration hook invokes Alembic's native `upgrade head` on every PostgreSQL startup. The `alembic_version` table lives in the persistent database alongside the application schema. It records the current revision state, not a separate list of every executed file.

```mermaid
flowchart TD
    A["Start pgmorph with persistent data volume"] --> B["Read Alembic revision state"]
    B --> C{"Database at image head?"}
    C -->|Yes| D["No migration operations"]
    C -->|No| E["Resolve pending revisions"]
    E --> F["Execute pending revisions"]
    F --> G["Persist revision state on success"]
    D --> H["Normal PostgreSQL startup"]
    G --> H
```

This diagram describes successful startup. Missing or invalid revision history and failed migrations prevent normal startup. Idempotence is revision-based: it does not mean that each Python migration can safely be executed again in isolation. Keep applied revisions immutable and retain their history in derived images.

## Transactional execution and failure recovery

The native Alembic online environment opens a SQLAlchemy transaction, acquires a PostgreSQL transaction-level advisory lock, and configures transactional DDL with `transaction_per_migration=False`.

```mermaid
sequenceDiagram
    participant E as Entrypoint
    participant A as Alembic
    participant P as PostgreSQL (local socket)
    E->>P: Start socket-only server
    E->>A: upgrade head
    A->>P: Begin transaction and acquire advisory lock
    A->>P: Read revision state and execute pending revisions
    alt All transactional operations succeed
        A->>P: Persist revision state and commit
        P-->>A: Commit successful
        A-->>E: Success
        E->>P: Stop temporary server and start normal server
    else Migration raises an error
        A->>P: Roll back transaction
        A-->>E: Nonzero exit
        E->>P: Stop temporary server
        Note over E,P: Normal startup fails
    end
```

The lock coordinates executions using the same advisory lock key in the target database. It is not a distributed deployment coordinator or protection against arbitrary external DDL. For transaction-compatible migrations, a failure rolls back the transaction, including revision-state updates. Scripts that explicitly commit, use autocommit blocks or perform nontransactional operations or external side effects may not have this guarantee. pgmorph does not repair migrations or automatically downgrade a database.

## Reproducible schema evolution

```mermaid
flowchart LR
    A["Pinned PostgreSQL base"] --> D["pgmorph image"]
    B["Locked Python dependencies"] --> D
    D --> E["Derived database image"]
    C["Versioned consumer revisions"] --> E
    E --> F["Alembic upgrade head"]
    G[("Same initial schema and relevant data")] --> F
    F --> H[("Expected target schema")]
```

Reproducibility means equivalent schema evolution under equivalent starting conditions, engine configuration, image contents and deterministic migration code. The base catalog pins PostgreSQL images by digest and the Python environment uses the committed dependency lock. Consumer builds should likewise select immutable image references and retain the exact revision files. The project does not compare per-revision checksums or guarantee byte-identical images or results for arbitrary nondeterministic scripts.

## Verified scenarios

The integration matrix covers 20 PostgreSQL variants and exercises:

- Initialization from an empty volume, including standard first-start hooks.
- Upgrade from revision 0001 to 0002 on the same persistent volume.
- Preservation of existing rows.
- Repeated startup without reapplying successful revisions.
- Startup failure when a transactional revision fails.
- Recovery with the valid image and verification of the preserved revision and data.

See the [integration workflow](https://github.com/jmeiracorbal/pgmorph/actions/workflows/ci.yml) and [integration tests](https://github.com/jmeiracorbal/pgmorph/blob/main/tests/integration.sh). These scenarios validate the example revisions; application-specific migrations require their own tests. See [Schema validation in CI](Schema-Validation) for optional checks against the resulting schema.

For component boundaries and the complete startup lifecycle, see [Architecture](Architecture).
