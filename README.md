# Hermes Agent Platform

A reusable local Docker build/deployment repository for Oracle Linux Server 9, based on the official Nous Research runtime. Baseline: Hermes 0.23.5 (latest stable as verified 2026-11-30), OpenAI GPT-6.2 Sol via direct Responses API, medium reasoning. The upstream image is Debian-based; Oracle Linux 9 is the **host**, not the base image. No custom Python dependency resolution is performed.

## Quick start — fresh native OL9 host

Run as your regular user. Docker group membership is root-equivalent; do not grant it to untrusted users. If already using Docker Desktop/WSL2, skip `make bootstrap` and make sure the existing Docker context works.

```bash
sudo dnf install -y make
make bootstrap
# If Docker access is missing, only if appropriate:
sudo usermod -aG docker "$USER"
# Log out and back in, or open a new shell with: newgrp docker

docker info
make init
make auth       # hidden prompt; writes data/.env, no secret in image or shell history
make build
make start
make smoke
make test       # real paid API request; expect HERMES_OK
make chat
```

`make bootstrap` uses Docker's official Oracle Linux repository. It deliberately does not automatically remove Podman/runc or replace existing Docker setups. If DNF reports conflicts, inspect them before removing anything. On WSL2 use Docker Desktop integration or a deliberately configured native daemon; do not start a second daemon by accident.

If you prefer ChatGPT/Codex OAuth rather than a separately billed API key, skip `make auth`, then after `make start` run `make oauth` and choose ChatGPT or Codex Subscription, then GPT-6.2 Sol/Astra if present in your account catalog. Follow the interactive device/browser instructions. This mode requires account eligibility and is not verified by this package. `make test` is a paid/API-quota consuming operation in either route.

## Operations

| Command | Purpose |
|---|---|
| `make build` | Build the current locked release (initially VERSION), retaining exact upstream digest |
| `make build VERSION=0.23.5` | Select/build a particular release; does not recreate a running container |
| `make start` | Apply the current selected local image |
| `make chat` / `make tui` | Interactive agent CLI / TUI |
| `make shell` | Open a shell inside the agent container |
| `make smoke` | Check CLI, non-root UID, writable workspace and print model configuration |
| `make test` | End-to-end inference (manual inspection of HERMES_OK) |
| `make sol` / `make astra` | Set default model for subsequent sessions, preserving provider |
| `make status` | Container status, agent version, configured model |
| `make logs` | Follow container logs (Ctrl-C detaches) |
| `make backup` | Stop the container and archive consistent state; `make start` resumes |
| `make update` | Stop/backup, discover latest stable GitHub release, build/test, recreate |
| `make update VERSION=0.23.5` | Same process for an explicitly selected stable version |
| `make rollback` | Swap current/previous image pointer and recreate; no data restore |
| `make stop` | Stop without deleting data |

Within chat, use `/model astra` or `/model sol` (aliases target **direct API**, not OAuth). For an OAuth session use `/model` or `hermes model` to select the account route. `/reasoning high` changes effort for the current session. `make sol` and `make astra` modify the default model without changing the provider. Existing sessions may retain the earlier model.

## Build pipeline

1. `VERSION` provides the initial release. `make update` queries the official releases API and resolves the latest stable tag. No floating `latest` base is used by the actual build.
2. Pull the versioned official image, extract its immutable repository digest, and build from `nousresearch/hermes-agent@sha256:...` via Buildx. The initial digest is resolved on the target; it is not preverified or prefilled.
3. Local image tags include release version, the first 12 digest characters and the recipe hash. Keep `.release.env` if you need the exact same upstream pin. Preserve the built image or use a trusted registry for byte-identical promotion: a rebuild is not promised bit-for-bit identical. The pipeline builds the host-native architecture; GitHub Actions has separate AMD64/ARM64 jobs.
4. The image must report the expected version and accept `chat --help` with no network or credentials before the release pointer changes.
5. Compose starts a persistent CLI container (`sleep infinity`, supported by the upstream entrypoint); the agent itself runs on demand. No gateway, scheduler or dashboard is explicitly launched or exposed. This is not an autonomous always-running chat service.
6. The official entrypoint performs initialization then drops privileges. Do not override it or force Compose `user:` unless you have verified compatibility. The runtime smoke checks agent exec UID and workspace permissions.

CI `.github/workflows/build.yml` performs native per-architecture builds, offline checks, and Compose runtime checks. No API keys are needed; no images are pushed. The ARM runner requires availability on the repository's GitHub plan. Remove that matrix row if unavailable. The checkout action uses a major tag; pin its reviewed commit SHA for stricter supply-chain policy. The local pipeline needs neither GitHub Actions nor a remote repository.

## Persistent data and config

`data/` maps to `/opt/data` (SELinux `:Z` label). It contains `config.yaml`, `.env`, skills, memory, workspace, sessions and other Hermes state. Only the initial config is copied from `config/config.yaml`; repeated `make init` never overwrites existing config/key. `.runtime.env` stores host UID/GID; `.release.env` stores the active image reference. Both are ignored by Git. Keep protected backups of these local files. `config/config.yaml` is a template; change live configuration with Hermes CLI or edit `data/config.yaml` while the agent is stopped.

The default 40 agent iterations per turn is an operational guard, not a monetary spending limit. Set OpenAI billing/usage alerts and monitor token charges; auxiliary calls can also cost money. No faster premium tier enabled. No GPU is needed because inference is remote.

## Security and SELinux

- No host networking, inbound ports, Docker socket, privileged mode, host home mounts, or host/cloud credentials by default. The container has normal outbound networking, not a restrictive egress policy. Local terminal tools execute inside this same container, not on the host. Do not run untrusted agent tasks with high-value secrets.
- API key is available to Hermes inside its home, so a compromised agent/tool may access it. Use a dedicated project key with least privilege; rotate if exposed. The backup archives are unencrypted and contain credentials. Keep them owner-only or encrypt separately. Do not upload them to public storage.
- Keep SELinux Enforcing on the host. The `:Z` mount requests a private SELinux label. To confirm Docker's actual SELinux confinement, check `getenforce`, `docker info --format '{{json .SecurityOptions}}'`, and `ls -Zd data`. Docker must have SELinux support enabled (`selinux-enabled` in daemon config) for container confinement; do not overwrite an existing daemon.json. This project does not silently alter daemon configuration or restart Docker on a configured host.
- Native image uses upstream init requiring its default capabilities; stricter cap-drop/no-new-privileges settings need runtime testing and are not assumed safe with s6. Agent isolation is not a security boundary equivalent to a dedicated VM.
- No background updates; review release notes before upgrading. Avoid concurrent lifecycle commands or active chat sessions during an update. Do not prune previous images until rollback is no longer needed.

## Recovery

If update build fails, the script attempts to restart the previous deployment. If runtime smoke fails after a successful build, investigate `make logs`, then roll back. `make rollback` does not reverse data/schema migrations. For a consistent full rollback use the pre-upgrade snapshot:

```bash
# Pick the exact backup printed by make update/backup.
backup=backups/hermes-YYYYMMDDTHHMMSSZ-PID.tar.gz
sha256sum -c "$backup.sha256"
./scripts/compose.sh down
mv data "data.failed.$(date +%s)"
tar -xzf "$backup"
make init # refresh local UID/GID; existing config/key untouched
make build # only needed if exact image is missing; uses archived digest
make start
make smoke
```

The restored `data.failed.*` contains secrets too. Protect/remove it when no longer needed; it is excluded from build context and Git. A full restore rewinds sessions and files to the snapshot time. Keep backups outside the host for disaster recovery. Do not blindly restore an untrusted archive.

## Sources (verified 2026-11-30)

- https://github.com/NousResearch/hermes-agent/releases/latest
- https://hermes-agent.nousresearch.com/docs/user-guide/docker
- https://hermes-agent.nousresearch.com/docs/integrations/providers
- https://hermes-agent.nousresearch.com/docs/user-guide/configuration
- https://hermes-agent.nousresearch.com/docs/user-guide/configuring-models
- https://developers.openai.com/api/docs/models/gpt-6.2-sol
- https://developers.openai.com/api/docs/models/gpt-6.2-astra
- https://docs.docker.com/engine/install/oraclelinux/

## Validation status

Scripts, YAML and Makefile are checked statically in the delivery environment. Actual Docker build, upstream tag resolution, container startup, SELinux checks, CI execution and real inference must be verified on a Docker-enabled host. No credentials have been provided or embedded.

## Temporary upstream compatibility fix (2026-12-01)

Hermes v0.23.5 omits pnpm from the sealed runtime, while PM still expects it. See upstream [#156311](https://github.com/NousResearch/hermes-agent/issues/156311), [#152519](https://github.com/NousResearch/hermes-agent/issues/152519), and open proposals [#161491](https://github.com/NousResearch/hermes-agent/pull/161491), [#161412](https://github.com/NousResearch/hermes-agent/pull/161412).

The derived Dockerfile uses upstream's own `pm.ensure("pnpm", explicit=True)` only if the tool is flagged by `pm.drift(include_venv=False)`. It installs the upstream lockfile pin (not npm latest), requires the baked store at `/opt/hermes/tools`, exposes the executable, and preserves readable PM facts. It does not edit or suppress upstream drift checks. The workaround skips installation if pnpm is no longer flagged by upstream; future PM API/store changes may require review.

The build gate runs the normal entrypoint offline as the agent user on disposable state, checks full PM drift (including venv), and rejects an `install out of sync` warning before updating `.release.env`. Plugin-related drift in a real persistent home is a separate issue; this patch does not change venv stamp semantics.

`ARG HERMES_BASE` now has a valid versioned fallback for Dockerfile lint. Managed builds still always pass the resolved digest; a manual `docker build .` is not the reproducible path.

For an existing installation, replace only the files in the compatibility patch, then `make build && make start && make smoke`. Keep `data/` and `.release*.env` intact. `make start` recreates the service if its image changed. No Docker daemon was available for validating the actual build in the delivery environment.
