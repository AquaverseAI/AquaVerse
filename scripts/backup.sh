#!/usr/bin/env bash
# Writes a compressed dump of the database to /backups. Run it from cron:
#
#   docker compose --env-file .env -f infra/docker-compose.prod.yml exec -T db backup.sh
#
# Copy the files to another machine, and prove them with restore_drill.sh.
set -euo pipefail

umask 077 # it holds personal data
target="${BACKUP_FOLDER:-/backups}/aquaverse_$(date -u +%Y%m%d_%H%M%S).sql.gz"
trap 'rm -f "$target.part"' EXIT

pg_dump -U "${POSTGRES_USER:-aquaverse}" "${POSTGRES_DB:-aquaverse}" | gzip > "$target.part"
mv "$target.part" "$target" # an interrupted dump never looks like a backup
echo "$target"
