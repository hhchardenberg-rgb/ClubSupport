#!/usr/bin/env bash
# Maakt een versleutelde back-up van de productiedatabase (pg_dump, custom-formaat, AES-256 via gpg).
# Gebruik:  DATABASE_URL_UNPOOLED=… BACKUP_PASSPHRASE=… scripts/backup/backup.sh [uitvoerbestand]
# De passphrase bewaar je los van de back-up (wachtwoordkluis). Zonder passphrase is de back-up onleesbaar.
set -euo pipefail
: "${DATABASE_URL_UNPOOLED:?DATABASE_URL_UNPOOLED ontbreekt (directe, niet-gepoolde verbinding)}"
: "${BACKUP_PASSPHRASE:?BACKUP_PASSPHRASE ontbreekt}"
out="${1:-clubsupport-$(date -u +%Y%m%dT%H%M%SZ).dump.gpg}"
umask 077
pg_dump --format=custom --no-owner --no-privileges --dbname "$DATABASE_URL_UNPOOLED" \
  | gpg --batch --yes --pinentry-mode loopback --passphrase-fd 3 --symmetric --cipher-algo AES256 --output "$out" 3<<<"$BACKUP_PASSPHRASE"
test -s "$out" || { echo "Back-up is leeg" >&2; exit 1; }
echo "Back-up gemaakt: $out ($(du -h "$out" | cut -f1))"
