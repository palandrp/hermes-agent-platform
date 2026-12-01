#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
# Consistent state backup before candidate is permitted to touch the live data.
./scripts/backup.sh
if ! ./scripts/build.sh "${1:-latest}" refresh; then
  echo 'Candidate build failed; starting previous deployment.' >&2
  ./scripts/compose.sh up -d
  exit 1
fi
./scripts/compose.sh up -d --force-recreate
if ! make smoke; then
  echo 'Runtime smoke failed. Review logs; use pre-upgrade backup if schema changed.' >&2
  exit 1
fi
