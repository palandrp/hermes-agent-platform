#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077
repo=nousresearch/hermes-agent
default_version=$(cat VERSION)
if [[ -f .release.env ]]; then
  default_version=$(sed -n 's/^HERMES_VERSION=//p' .release.env)
fi
version=${1:-$default_version}
mode=${2:-locked}
if [[ "$version" == latest ]]; then
  version=$(curl --fail --silent --show-error --location --retry 2 https://api.github.com/repos/NousResearch/hermes-agent/releases/latest | jq -er '.tag_name')
  mode=refresh
fi
version=${version#v}
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo 'Expected stable X.Y.Z version' >&2; exit 1; }
if [[ "$mode" == locked && -f .release.env ]] && grep -Fxq "HERMES_VERSION=$version" .release.env; then
  base=$(sed -n 's/^HERMES_BASE=//p' .release.env)
else
  docker pull "$repo:v$version"
  base=$(docker image inspect "$repo:v$version" --format '{{range .RepoDigests}}{{println .}}{{end}}' | awk -v p="$repo@" 'index($0,p)==1 {print; exit}')
fi
[[ "$base" =~ ^nousresearch/hermes-agent@sha256:[a-f0-9]{64}$ ]] || { echo 'Could not resolve immutable upstream digest' >&2; exit 1; }
digest=${base##*:}
# Each Dockerfile/config revision receives a unique local tag as well.
recipe=$(sha256sum Dockerfile config/config.yaml .dockerignore | sha256sum | cut -c1-12)
image="hermes-agent-platform:${version}-${digest:0:12}-${recipe}"
docker buildx build --load --pull \
  --build-arg "HERMES_BASE=$base" --build-arg "HERMES_VERSION=$version" \
  --tag "$image" .
# Test candidate before changing deployment pointer. No API key or state.
out=$(docker run --rm --network none "$image" --version 2>&1)
printf '%s\n' "$out"
grep -Fq "$version" <<< "$out" || { echo 'Version check failed' >&2; exit 1; }
docker run --rm --network none "$image" chat --help >/dev/null
# Exercise actual init/dispatch and PM facts as the agent UID, not just metadata.
# No host data, no credentials, no network. Fail before promoting a bad image.
if ! out=$(docker run --rm --network none "$image" sh -ec '
  test "$(id -u)" -ne 0
  cd /opt/hermes
  /opt/hermes/.venv/bin/python -c "import pm; d = pm.drift(); print(\"PM drift:\", d); raise SystemExit(bool(d))"
  hermes memory --help
' 2>&1); then
  printf '%s\n' "$out" >&2
  echo 'Runtime PM gate failed; previous deployment pointer preserved.' >&2
  exit 1
fi
printf '%s\n' "$out"
if grep -Fq 'install out of sync' <<< "$out"; then
  echo 'Runtime initialization/CLI reported dependency drift; refusing promotion.' >&2
  exit 1
fi
# Do not replace previous pointer on a no-op rebuild.
tmp=$(mktemp .release.XXXXXX.tmp)
trap 'rm -f "$tmp"' EXIT
printf 'HERMES_VERSION=%s\nHERMES_BASE=%s\nHERMES_IMAGE=%s\n' "$version" "$base" "$image" > "$tmp"
if [[ -f .release.env ]] && cmp -s "$tmp" .release.env; then exit 0; fi
[[ ! -f .release.env ]] || cp .release.env .release.previous.env
mv "$tmp" .release.env
printf 'Candidate verified: %s\n' "$image"
