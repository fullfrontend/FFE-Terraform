#!/bin/bash
# Called by the Velero pre-hook in the database container.
set -euo pipefail
umask 077
case "$1" in
  postgres)
    volume=/var/lib/postgresql/data
    export PGPASSWORD="$POSTGRES_PASSWORD"
    dump=(pg_dumpall --username=postgres --no-password --quote-all-identifiers)
    ;;
  mariadb)
    volume=/var/lib/mysql
    export MYSQL_PWD="$MARIADB_ROOT_PASSWORD"
    dump=(mariadb-dump --user=root --all-databases --single-transaction --quick
          --routines --events --triggers --hex-blob)
    ;;
  *) exit 2 ;;
esac
cd "$volume"
# Keep the last complete dump until its replacement has passed the gzip check.
# Bash ulimit -f uses KiB. Limit each output to half the remaining free space.
available=$(df -Pk . | awk 'END {print $4}')
if [[ ! $available =~ ^[0-9]+$ ]] || (( available < 524288 )); then
  echo "Less than 512 MiB available or free space unknown" >&2
  exit 1
fi
tmp=$(mktemp .velero-dump.XXXXXXXX)
trap 'rm -f -- "$tmp"' EXIT
ulimit -f "$((available / 2))"
"${dump[@]}" | gzip -1 > "$tmp"
gzip -t "$tmp"
test "$(wc -c < "$tmp")" -gt 100
mv -f -- "$tmp" .velero.sql.gz
