#!/usr/bin/env bash
# Proves that a backup can be restored: loads it into a new database, checks
# what arrived, and drops that database again. Run it monthly and before a
# deployment. It never touches the live database.
#
#   docker compose --env-file .env -f infra/docker-compose.prod.yml exec -T db \
#     restore_drill.sh [/backups/file.sql.gz]
#
# Without a file it takes the newest one. Any failure ends with a non-zero exit.
set -euo pipefail

backup="${1:-$(find "${BACKUP_FOLDER:-/backups}" -maxdepth 1 -name '*.sql.gz' | sort | tail -n 1)}"
[ -n "$backup" ] || { echo "FAIL: there is no backup" >&2; exit 1; }
[ -r "$backup" ] || { echo "FAIL: cannot read $backup" >&2; exit 1; }

user="${POSTGRES_USER:-aquaverse}"
drill="aquaverse_restore_drill_$$"
# Without ON_ERROR_STOP psql reports success after failed statements.
run() { psql -v ON_ERROR_STOP=1 -qAtX -U "$user" "$@"; }

result=FAIL
finish() {
    # TimescaleDB's own worker keeps reconnecting, and FORCE does not end it.
    run -d postgres -c "ALTER DATABASE $drill ALLOW_CONNECTIONS false" || true
    local dropped=
    for _ in 1 2 3 4 5; do
        run -d postgres -c "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname = '$drill'" > /dev/null
        run -d postgres -c "DROP DATABASE $drill WITH (FORCE)" 2> /dev/null && dropped=yes && break
        sleep 1
    done
    [ -n "$dropped" ] || { echo "Could not drop $drill" >&2; result=FAIL; }
    echo "$result: restore of $backup"
    [ "$result" = PASS ] || exit 1
}

# psql accepts a dump that stops half-way through a table.
if ! gzip -dc "$backup" | tail -n 10 | grep -q "PostgreSQL database dump complete"; then
    echo "FAIL: $backup is incomplete" >&2
    exit 1
fi

run -d postgres -c "CREATE DATABASE $drill"
trap finish EXIT
run -d "$drill" -c "CREATE EXTENSION IF NOT EXISTS timescaledb" -c "SELECT timescaledb_pre_restore()" > /dev/null
gzip -dc "$backup" | run -d "$drill" > /dev/null
run -d "$drill" -c "SELECT timescaledb_post_restore()" > /dev/null

revision=$(run -d "$drill" -c "SELECT version_num FROM alembic_version")
[ -n "$revision" ] || { echo "The backup has no schema version" >&2; exit 1; }
echo "schema version: $revision"
for table in users ponds logs alerts; do
    count=$(run -d "$drill" -c "SELECT count(*) FROM $table")
    echo "$table: $count"
    if [ "$table" = users ] && [ "$count" -eq 0 ]; then
        echo "A backup without users is not a backup of a running system" >&2
        exit 1
    fi
done
result=PASS
