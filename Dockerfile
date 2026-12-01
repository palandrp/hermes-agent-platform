# syntax=docker/dockerfile:1
ARG HERMES_BASE=nousresearch/hermes-agent:v0.23.5
FROM ${HERMES_BASE}
ARG HERMES_VERSION
LABEL org.opencontainers.image.title="Hermes Agent Platform" \
      org.opencontainers.image.version="${HERMES_VERSION}" \
      org.opencontainers.image.base.name="nousresearch/hermes-agent" \
      org.opencontainers.image.description="Locally managed Hermes Agent runtime"
# Keep upstream ENTRYPOINT, CMD, user mapping, s6 and locked dependencies.
# Temporary upstream workaround: #156311 / #152519.
# Use the same lock-pinned PM install as upstream frontend_build.
# Skip automatically once upstream no longer flags omitted pnpm.
RUN <<'SH'
set -eu
cd /opt/hermes
/opt/hermes/.venv/bin/python - <<'PYTHON'
from pathlib import Path
import pm
from pm import paths

if "pnpm" in pm.drift(include_venv=False):
    store = paths.store_root().resolve()
    if store != Path("/opt/hermes/tools"):
        raise RuntimeError(f"Unexpected PM store: {store}; review workaround")
    pm.ensure("pnpm", explicit=True)
    binary = Path(pm.installed_package("pnpm").binary).resolve(strict=True)
    if not binary.is_relative_to(store):
        raise RuntimeError(f"pnpm not baked into the image: {binary}")
    link = Path("/usr/local/bin/pnpm")
    if not link.exists() and not link.is_symlink():
        link.symlink_to(binary)
    elif link.resolve() != binary:
        raise RuntimeError(f"Unexpected existing pnpm launcher: {link}")
    paths.facts_path().chmod(0o644)
    if "pnpm" in pm.drift(include_venv=False):
        raise RuntimeError("pnpm still reported as drift")
PYTHON
SH

# Never COPY credentials.
COPY config/config.yaml /opt/platform/config.example.yaml
