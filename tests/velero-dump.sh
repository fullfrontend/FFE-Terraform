#!/usr/bin/env bash
# Exercise the exact pipeline without a database or access to a production volume.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export PATH="$work:$PATH" POSTGRES_PASSWORD=fixture MARIADB_ROOT_PASSWORD=fixture
cat >"$work/pg_dumpall" <<'STUB'
#!/bin/bash
head -c 8192 /dev/urandom
exit "${EXIT_CODE:-0}"
STUB
chmod +x "$work/pg_dumpall"
cp "$work/pg_dumpall" "$work/mariadb-dump"
cat >"$work/df" <<'STUB'
#!/bin/bash
echo "disk 5000000 100000 ${SPACE:-4900000} 2% /db"
STUB
chmod +x "$work/df"
mkdir "$work/db"
sed 's|^cd "\$volume"$|cd "$TEST_DB"|' modules/k8s-config/velero-dump.sh >"$work/hook"
export TEST_DB="$work/db"
for db in postgres mariadb; do
  bash "$work/hook" "$db"
  gzip -t "$TEST_DB/.velero.sql.gz"
  cp "$TEST_DB/.velero.sql.gz" "$work/good"
  if EXIT_CODE=3 bash "$work/hook" "$db"; then exit 1; fi
  if SPACE=1000 bash "$work/hook" "$db"; then exit 1; fi
  cmp "$work/good" "$TEST_DB/.velero.sql.gz"
  test -z "$(find "$TEST_DB" -name '.velero-dump.*')"
done
echo 'SQL hook checks passed'
