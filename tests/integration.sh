#!/usr/bin/env bash
set -Eeuo pipefail

volume=pgmorph-integration
container=pgmorph-integration

cleanup() {
    if docker container inspect "$container" >/dev/null 2>&1; then
        docker rm -f "$container" >/dev/null
    fi
    if docker volume inspect "$volume" >/dev/null 2>&1; then
        docker volume rm "$volume" >/dev/null
    fi
}
trap cleanup EXIT

docker volume create "$volume" > /dev/null

start() {
    local image="$1"
    docker run --detach --name "$container" \
      --env POSTGRES_DB=pgmorph_test \
      --env POSTGRES_USER=pgmorph_test \
      --env POSTGRES_PASSWORD=pgmorph_test \
      --volume "$volume:$(docker image inspect --format '{{range $path, $_ := .Config.Volumes}}{{$path}}{{end}}' "$image")" \
      --volume "$PWD/tests/fixtures/initdb.d/20-initialization.sql:/docker-entrypoint-initdb.d/20-initialization.sql:ro" \
      "$image" > /dev/null
}

wait_healthy() {
    local status
    for attempt in {1..120}; do
        status="$(docker inspect --format '{{.State.Health.Status}}' "$container")"
        if [[ "$status" == "healthy" ]]; then
            return
        fi
        if [[ "$(docker inspect --format '{{.State.Running}}' "$container")" == "false" ]]; then
            docker logs "$container"
            return 1
        fi
        sleep 1
    done
    docker logs "$container"
    return 1
}

sql() {
    docker exec "$container" psql -U pgmorph_test -d pgmorph_test --no-psqlrc --tuples-only --no-align --set ON_ERROR_STOP=1 --command "$1"
}

stop() {
    docker stop "$container" > /dev/null
    docker rm "$container" > /dev/null
}

for image in pgmorph:integration-v1 pgmorph:integration-v2 pgmorph:integration-bad; do
    docker run --rm --entrypoint bash "$image" -ec '
        test -d /database/migrations
        test ! -e /opt/pgmorph/migrations/versions
        test -n "$(find /database/migrations -maxdepth 1 -name "*.py" -type f -print -quit)"
        grep -Fx "version_locations = /database/migrations" /opt/pgmorph/alembic.ini
    '
done

start pgmorph:integration-v1
wait_healthy
[[ "$(sql 'SELECT version_num FROM alembic_version')" == "0001" ]]
[[ "$(sql 'SELECT COUNT(*) FROM initialization_marker')" == "1" ]]
sql "INSERT INTO records (id, label) VALUES (1, 'preserved')" >/dev/null
stop

start pgmorph:integration-v2
wait_healthy
# Validate native offline SQL without exporting files or starting another container.
docker exec "$container" bash -o pipefail -ec '
    alembic -c /opt/pgmorph/alembic.ini upgrade base:0001 --sql | grep -F "CREATE TABLE records ("
    alembic -c /opt/pgmorph/alembic.ini upgrade 0001:0002 --sql | grep -F "ALTER TABLE records ADD COLUMN status"
'
[[ "$(sql 'SELECT version_num FROM alembic_version')" == "0002" ]]
[[ "$(sql "SELECT label || ':' || status FROM records WHERE id = 1")" == "preserved:new" ]]
stop

start pgmorph:integration-v2
wait_healthy
[[ "$(sql 'SELECT COUNT(*) FROM records')" == "1" ]]
stop

start pgmorph:integration-bad
for attempt in {1..120}; do
    if [[ "$(docker inspect --format '{{.State.Running}}' "$container")" == "false" ]]; then
        break
    fi
    sleep 1
done
[[ "$(docker inspect --format '{{.State.Running}}' "$container")" == "false" ]]
[[ "$(docker inspect --format '{{.State.ExitCode}}' "$container")" != "0" ]]
stop

start pgmorph:integration-v2
wait_healthy
[[ "$(sql 'SELECT version_num FROM alembic_version')" == "0002" ]]
[[ "$(sql "SELECT COUNT(*) FROM information_schema.columns WHERE table_name = 'records' AND column_name = 'invalid'")" == "0" ]]
[[ "$(sql 'SELECT COUNT(*) FROM records')" == "1" ]]
stop
