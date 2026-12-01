#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ -f .release.previous.env ]] || { echo 'No previous build pointer.' >&2; exit 1; }
image=$(sed -n 's/^HERMES_IMAGE=//p' .release.previous.env)
docker image inspect "$image" >/dev/null
./scripts/compose.sh stop
# Image-only rollback. Restore pre-upgrade snapshot manually if data migrated.
cp .release.env .release.rollback.tmp
cp .release.previous.env .release.env
mv .release.rollback.tmp .release.previous.env
./scripts/compose.sh up -d --force-recreate
./scripts/compose.sh exec -T hermes hermes --version
