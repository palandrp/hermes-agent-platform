#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ -f data/.env ]] || { echo 'Run make init first.' >&2; exit 1; }
umask 077
read -rsp 'OpenAI API key: ' key; echo
[[ "$key" =~ ^[a-zA-Z0-9_-]+$ ]] || { echo 'Unexpected key format; no changes made.' >&2; exit 1; }
tmp=$(mktemp data/.env.XXXXXX)
trap 'rm -f "$tmp"' EXIT
awk '!/^[[:space:]]*(export[[:space:]]+)?OPENAI_API_KEY[[:space:]]*=/' data/.env > "$tmp"
printf 'OPENAI_API_KEY=%s\n' "$key" >> "$tmp"
unset key
mv "$tmp" data/.env
