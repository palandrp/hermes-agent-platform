#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
# Snapshot state before candidate deployment.
./scripts/backup.sh
if ! ./scripts/build.sh "${1:-latest}" refresh; then
  echo 'Build failed; restarting previous deployment.' >&2
  ./scripts/compose.sh up -d
  exit 1
fi
./scripts/compose.sh up -d --force-recreate
if ! make smoke; then
  echo 'Runtime smoke failed; inspect logs. Restore snapshot if data migrated.' >&2
  exit 1
fi
