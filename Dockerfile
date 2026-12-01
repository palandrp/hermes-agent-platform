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
# Use PM build API: ensure() targets the mutable store in sealed images.
# Skip automatically once upstream no longer flags omitted pnpm.
RUN <<'SH'
set -eu
# Do not let a volume-backed store satisfy the build-time check.
HERMES_HOME="$(mktemp -d)"
export HERMES_HOME
trap 'rm -rf "$HERMES_HOME"' EXIT
cd /opt/hermes
/opt/hermes/.venv/bin/python - <<'PYTHON'
from pathlib import Path
import pm
import subprocess
from pm import paths

if "pnpm" in pm.drift(include_venv=False):
    store = paths.store_root().resolve()
    if store != Path("/opt/hermes/tools"):
        raise RuntimeError(f"Unexpected PM store: {store}; review workaround")
    pm.prepare_tools(["pnpm"], out=store, target=pm.current_target())
    installed = pm.installed_package("pnpm")
    if installed is None or installed.binary is None:
        raise RuntimeError("PM did not record the installed pnpm binary")
    binary = Path(installed.binary).resolve(strict=True)
    if not binary.is_relative_to(store):
        raise RuntimeError(f"pnpm not baked into the image: {binary}")
    entry = Path(installed.path).resolve(strict=True)
    if not entry.is_relative_to(store) or entry == store:
        raise RuntimeError(f"Unexpected pnpm entry: {entry}")
    subprocess.run(["chmod", "-R", "a+rX,go-w", str(entry)], check=True)
    link = Path("/usr/local/bin/pnpm")
    if not link.exists() and not link.is_symlink():
        link.symlink_to(binary)
    elif link.resolve() != binary:
        raise RuntimeError(f"Unexpected existing pnpm launcher: {link}")
    paths.facts_path().chmod(0o644)
    if "pnpm" in pm.drift(include_venv=False):
        raise RuntimeError("pnpm still reported as drift")
    subprocess.run([str(link), "--version"], check=True)
    print(f"pnpm baked into {entry}")
PYTHON
SH
# Never COPY credentials.
COPY config/config.yaml /opt/platform/config.example.yaml
