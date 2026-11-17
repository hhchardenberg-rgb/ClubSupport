#!/usr/bin/env bash
# Test of een back-up echt terug te zetten is: ontsleutelen, terugzetten in een wegwerpdatabase en tellen.
# Gebruik:  RESTORE_ADMIN_URL=postgres://…/postgres BACKUP_PASSPHRASE=… [SOURCE_URL=…] scripts/backup/restore-test.sh back-up.dump.gpg
#   RESTORE_ADMIN_URL: een Postgres-server waarop een tijdelijke database mag worden gemaakt (nooit productie!)
#   SOURCE_URL (optioneel): de bron-database; dan worden de aantallen per tabel vergeleken.
set -euo pipefail
file="${1:?Geef het back-upbestand op}"
: "${RESTORE_ADMIN_URL:?RESTORE_ADMIN_URL ontbreekt}"
: "${BACKUP_PASSPHRASE:?BACKUP_PASSPHRASE ontbreekt}"
umask 077
tmp="$(mktemp -d)"; db="restoretest_$$"
admin_base="${RESTORE_ADMIN_URL%/*}"
cleanup() { psql "$RESTORE_ADMIN_URL" -qc "drop database if exists $db with (force)" >/dev/null 2>&1 || true; rm -rf "$tmp"; }
trap cleanup EXIT
gpg --batch --yes --pinentry-mode loopback --passphrase-fd 3 --decrypt --output "$tmp/dump" "$file" 3<<<"$BACKUP_PASSPHRASE" 2>/dev/null
psql "$RESTORE_ADMIN_URL" -qc "create database $db" >/dev/null
pg_restore --no-owner --no-privileges --exit-on-error --dbname "$admin_base/$db" "$tmp/dump"
tables="user member membership pass account_member_access audit_event scan_event newsletter email_outbox"
echo "Tabel                    teruggezet   bron"
fail=0
for t in $tables; do
  r="$(psql "$admin_base/$db" -Atc "select count(*) from \"$t\"")"
  s="-"
  if [ -n "${SOURCE_URL:-}" ]; then
    s="$(psql "$SOURCE_URL" -Atc "select count(*) from \"$t\"")"
    [ "$r" = "$s" ] || fail=1
  fi
  printf '%-24s %10s %6s\n' "$t" "$r" "$s"
done
m="$(psql "$admin_base/$db" -Atc "select count(*) from drizzle.__drizzle_migrations" 2>/dev/null || echo "?")"
echo "Toegepaste migraties in de terugzetting: $m"
[ "$fail" = 0 ] || { echo "AFWIJKING tussen bron en terugzetting" >&2; exit 1; }
echo "TERUGZETTEN GESLAAGD"
