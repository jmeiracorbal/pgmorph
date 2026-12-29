<p align="center">
  <img src="site/assets/pgmorph.svg" alt="pgmorph" width="360">
</p>

<p align="center">
  <a href="https://github.com/jmeiracorbal/pgmorph/actions/workflows/ci.yml"><img src="https://github.com/jmeiracorbal/pgmorph/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI"></a>
  <img src="https://img.shields.io/badge/PostgreSQL-15--19-336791?logo=postgresql&logoColor=white" alt="PostgreSQL 15–19">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-64748b" alt="MIT license"></a>
</p>

<p align="center"><strong>PostgreSQL with automatic, versioned schema migrations.</strong></p>

## Why pgmorph?

The official PostgreSQL image runs initialization scripts only when the data directory is empty. **pgmorph** also runs pending Alembic migrations when an existing database starts, so your schema evolves alongside your PostgreSQL image.

No separate migration container, manual migration command, or changes to your application's startup process.

## How it works

1. PostgreSQL retains its standard configuration, persistent storage, and first-start initialization scripts.
2. On each start, Alembic applies any pending revisions before PostgreSQL accepts external connections.
3. If a revision fails, startup stops and Alembic reports the error. Your data directory is preserved.

## Use it

Choose a pgmorph image matching your PostgreSQL version and distribution. Copy your Alembic revision files from any directory in your build context to `/database/migrations/` in your derived image:

```dockerfile
COPY migrations/ /database/migrations/
```

The source directory `migrations/` is just an example; only the container destination is required. pgmorph handles schema upgrades during startup. You remain in control of your migration scripts.

## Documentation

See the [wiki](https://github.com/jmeiracorbal/pgmorph/wiki) for architecture and an optional [schema-guard integration in consumer CI](https://github.com/jmeiracorbal/pgmorph/wiki/Schema-Validation).
