#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ -f .release.env && -f .runtime.env ]] || { echo 'Run make init build first.' >&2; exit 1; }
exec docker compose --env-file .runtime.env --env-file .release.env "$@"
