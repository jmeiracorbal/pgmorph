# Schema validation in CI

[schema-guard](https://github.com/jmeiracorbal/schema-guard) complements pgmorph without becoming a runtime dependency. pgmorph applies migrations; schema-guard inspects the resulting live database and compares its structure against an approved snapshot or evaluates application-defined audit rules.

It does not parse Python migration scripts, plan schema changes or prove that a migration is safe. Run checks against an isolated test database before promoting an application release.

## Workflow boundary

```mermaid
flowchart LR
    A["Build consumer database image"] --> B["Start isolated pgmorph database"]
    B --> C["Wait for successful startup"]
    C --> D["schema-guard check"]
    D --> E{"Expected structure?"}
    E -->|Yes| F["Continue consumer CI"]
    E -->|No| G["Fail consumer CI"]
```

For upgrades, use a test volume initialized by the previously released image, then start the candidate image on that volume. This exercises the actual migration path rather than only testing an empty database. Use test data, not a production database.

## Define the expected schema

Capture an approved schema from a known-good database with schema-guard's `snapshot` command, using a metadata-only database role. Review the resulting canonical JSON and commit it as `schema/expected.json` in the consumer repository. Do not generate the expected snapshot from the same candidate database that CI is checking; doing so would hide unintended drift.

## GitHub Actions example

Add this step to the consumer's existing workflow after its isolated pgmorph database has started successfully and is reachable from the Linux runner. This example uses a database exposed on the runner's loopback interface.

Set the repository variable `SCHEMA_GUARD_IMAGE` to an immutable schema-guard SHA-tagged image or digest from [its registry](https://github.com/jmeiracorbal/schema-guard/pkgs/container/schema-guard). Set the secret `SCHEMA_GUARD_DSN` to a PostgreSQL connection URL for the test database, with a role that can inspect the required metadata. Use the actual host, port, database and TLS settings of the test environment.

```yaml
- name: Validate migrated schema
  env:
    SCHEMA_GUARD_IMAGE: ${{ vars.SCHEMA_GUARD_IMAGE }}
    SCHEMA_GUARD_DSN: ${{ secrets.SCHEMA_GUARD_DSN }}
  run: |
    set -euo pipefail
    : "${SCHEMA_GUARD_IMAGE:?}"
    : "${SCHEMA_GUARD_DSN:?}"
    docker run --rm --network host \
      --env SCHEMA_GUARD_DSN \
      --mount "type=bind,source=$GITHUB_WORKSPACE/schema,target=/workspace/schema,readonly" \
      "$SCHEMA_GUARD_IMAGE" \
      check --engine postgresql --schema public \
      --expected /workspace/schema/expected.json --format json
```

The tool runs only in the consumer's CI. It is not a migration container and does not change the pgmorph image. The consumer must adapt the schema name to the schema covered by the approved snapshot. The mounted snapshot must be readable by the non-root user in the schema-guard image.

Exit code 0 means no structural differences; exit code 1 means an inspection or configuration error; exit code 2 means drift was detected. Both errors and drift fail the step.

## Application-specific audits

If structural comparison is insufficient, the consumer can define an additional schema-guard audit rules file and run the tool's `audit` command against the same test database. Rules can express project-specific invariants; data-reading rules require explicit permission. See the [schema-guard audit documentation](https://github.com/jmeiracorbal/schema-guard#audit-rules).

## Limits

Structural snapshots do not cover every PostgreSQL object or all semantic properties. Data transformations and migration safety require their own tests. A schema-guard failure occurs after migrations have run, so it cannot roll those migrations back. Keeping the validation in CI avoids imposing that limitation on production startup.
