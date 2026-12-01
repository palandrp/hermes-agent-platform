#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ -d data && -f .release.env ]] || { echo 'Initialize and build first.' >&2; exit 1; }
umask 077
mkdir -p backups
# Stop for consistent SQLite and file snapshots. Caller decides when to restart.
./scripts/compose.sh stop
name="backups/hermes-$(date -u +%Y%m%dT%H%M%SZ)-$$.tar.gz"
tar -czf "$name" data .release.env .runtime.env
chmod 600 "$name"
sha256sum "$name" > "$name.sha256"
printf 'Backup: %s (includes credentials; service stopped)\n' "$name"
