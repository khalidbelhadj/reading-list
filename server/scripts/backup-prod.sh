#!/bin/zsh
# Dumps the production database (read-only) into backups/<timestamp>/, using
# DATABASE_URL from .env.prod without printing it. pg_dump runs inside the
# local Supabase Postgres container, so nothing needs installing.
#   scripts/backup-prod.sh
# Restore into the local stack later with psql -f on the .sql files.
set -euo pipefail
cd "${0:A:h}/.."
envfile=${ENV_FILE:-.env.prod}
[[ -f $envfile ]] || envfile="$(git rev-parse --path-format=absolute --git-common-dir)/../server/.env.prod"
url=$(grep -E '^DATABASE_URL=' "$envfile" | head -1 | cut -d= -f2- | sed -e 's/^"//' -e 's/"$//')
[[ -n $url ]] || { print -u2 "backup: no DATABASE_URL in $envfile"; exit 1; }
container=$(docker ps --format '{{.Names}}' | grep -m1 '^supabase_db_') \
  || { print -u2 "backup: start the local stack first (bunx supabase start), it provides pg_dump"; exit 1; }

out="backups/$(date +%Y-%m-%d-%H%M)"
mkdir -p "$out"
dump() { docker exec -e PGURL="$url" "$container" sh -c "pg_dump \"\$PGURL\" $1"; }
# The app's own tables, schema and data; the auth users, data only, so a
# restore keeps every row's owner.
dump "--schema=public --no-owner --no-privileges" >"$out/public.sql"
dump "--schema=auth --data-only --table=auth.users --table=auth.identities" >"$out/auth-users.sql"
# Uploaded images.
dump "--schema=storage --data-only --table=storage.objects --table=storage.buckets" >"$out/storage-rows.sql"
for f in "$out"/*.sql; do print "backup: $f $(du -h "$f" | cut -f1)"; done
