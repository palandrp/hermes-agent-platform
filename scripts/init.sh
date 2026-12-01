#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $EUID -ne 0 ]] || { echo 'Run as an unprivileged user with Docker access.' >&2; exit 1; }
umask 077
mkdir -p data/workspace backups
chmod 700 data backups
if [[ ! -e data/config.yaml ]]; then
  install -m 600 config/config.yaml data/config.yaml
fi
if [[ ! -e data/.env ]]; then
  printf '# OpenAI API key (never commit)\n' > data/.env
fi
chmod 600 data/.env
printf 'HERMES_UID=%s\nHERMES_GID=%s\n' "$(id -u)" "$(id -g)" > .runtime.env
printf 'Initialized. Run make auth to set API key (or make oauth after start).\n'
