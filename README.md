# Hermes Agent Platform

Digest-pinned Docker build and deployment pipeline for [Hermes Agent](https://github.com/NousResearch/hermes-agent) on Oracle Linux 9. Baseline: Hermes (`HERMES_VERSION`), OpenAI GPT-6.2 Sol, medium reasoning. The upstream container OS is independent of the host OS.

## Requirements

- Oracle Linux 9 or an existing Docker host (including Docker Desktop/WSL2).
- Docker Engine, Buildx, Compose v2, Bash, Make, curl, jq.
- OpenAI API key or eligible ChatGPT/Codex OAuth account.

## Quick start

Native OL9, regular user with sudo:

```sh
sudo dnf install -y make
make bootstrap
```

Bootstrap preserves existing container runtimes and prompts before installing Docker packages. On WSL2 with Docker Desktop, skip bootstrap and use the existing Docker context.

If Docker group access is required (root-equivalent):

```sh
sudo usermod -aG docker "$USER"
newgrp docker
```

```sh
docker info
make init
make auth
make build
make start
make smoke
make tui
```

For OAuth, skip `make auth`; run `make oauth` after `make start` and select the subscription provider and an available model. `make test` sends a billable or quota-consuming inference request; inspect the response for `HERMES_OK`.

## Commands

| Target | Operation |
|---|---|
| `bootstrap` | Install OL9 prerequisites and Docker |
| `init` | Initialize state and host UID/GID |
| `auth`, `oauth` | API key setup / interactive provider selection |
| `build [HERMES_VERSION=X.Y.Z]` | Build and validate; select image |
| `start`, `stop`, `restart` | Apply selected image, stop, restart existing container |
| `chat`, `tui`, `shell` | Classic CLI, TUI, container shell |
| `status`, `logs` | Container/model status, follow logs |
| `smoke`, `test` | Runtime checks, manual inference check |
| `sol`, `astra` | Set default model; preserve provider |
| `backup` | Stop and archive state |
| `update [HERMES_VERSION=X.Y.Z]` | Backup, refresh upstream pin, build, recreate, smoke |
| `rollback` | Swap release pointers and recreate |

Run targets with `make`. Model aliases `sol` and `astra` in the default config target the direct API, not OAuth. Existing sessions may retain their model.

## Build pipeline

`VERSION` is the platform version; `HERMES_VERSION` pins the initial upstream release. Subsequent builds reuse the selected digest; `make update` resolves a fresh stable release (or specified upstream version). Buildx uses `nousresearch/hermes-agent@sha256:...`, resolved from `vX.Y.Z`. The `VERSION=X.Y.Z` Make override remains an alias for `HERMES_VERSION=X.Y.Z`.

Image tag: `hermes-agent-platform:<hermes-version>-<digest12>-<recipe12>`. The recipe hashes Dockerfile, config template, `.dockerignore` and `VERSION`. OCI image version identifies the platform; `io.github.palandrp.hermes-agent-platform.hermes.version` identifies the upstream version. Digest-pinned inputs do not guarantee byte-identical rebuilds.

Offline gates verify version output, CLI dispatch, non-root UID, empty PM drift and absence of `install out of sync` in the runtime gate output. `.release.env` changes only after validation. GitHub Actions runs native AMD64/ARM64 builds and Compose smoke tests without credentials or registry pushes.

### Upstream compatibility

[Issue #156311](https://github.com/NousResearch/hermes-agent/issues/156311), [#152519](https://github.com/NousResearch/hermes-agent/issues/152519): Hermes omits pnpm from the sealed runtime but PM expects it. Dockerfile uses `pm.prepare_tools()` with the upstream lock and `/opt/hermes/tools`; `pm.ensure()` would target mutable state. Installation is conditional on pnpm drift. Plugin-related venv stamp drift remains an upstream issue; checks are not suppressed.

## Persistent state

| Path | Contents |
|---|---|
| `config/config.yaml` | Initial configuration template |
| `data/` | Live config, credentials, memory, sessions, skills, workspace |
| `.runtime.env` | Host UID/GID |
| `.release.env` | Selected version, digest, image |
| `.release.previous.env` | Previous release |
| `backups/` | State archives and checksums |

`make init` preserves existing configuration and keys. Edit `data/config.yaml` for live configuration. Agent sessions run on demand inside a persistent container (`sleep infinity`). Terminal tools execute inside the container. The 40-turn agent limit is not a spending cap.

## Backup and recovery

`make backup` stops the container; `make start` resumes it. Failed update builds attempt to restart the previous deployment. After a runtime failure, inspect logs and use `make rollback`. Image rollback does not restore data or reverse schema changes.

Full restore from a trusted pre-upgrade archive:

```sh
backup=backups/hermes-YYYYMMDDTHHMMSSZ-PID.tar.gz
sha256sum -c "$backup.sha256"
./scripts/compose.sh down
mv data "data.failed.$(date +%s)"
tar -xzf "$backup"
make init
# Rebuild only if the restored image is absent.
make build
make start
make smoke
```

Restore rewinds state to snapshot time. Retain previous images and off-host backups. Serialize lifecycle operations; close active sessions before backup/update.

## Security

No published ports, privileged mode, host network or Docker socket. Outbound network is unrestricted by this configuration. Upstream init runs as root and drops to the mapped agent UID. API credentials remain accessible to agent code. Backups and displaced `data.failed.*` contain unencrypted secrets; archives use mode `0600`.

Resource limits: 2 CPUs, 4 GB RAM, 512 PIDs; logs rotate at 3 × 10 MB. SELinux bind mount: `:Z`. Docker daemon configuration is unchanged. Verify confinement on the host:

```sh
getenforce
docker info --format '{{json .SecurityOptions}}'
ls -Zd data
```

## References

[Hermes Docker](https://hermes-agent.nousresearch.com/docs/user-guide/docker) · [Configuration](https://hermes-agent.nousresearch.com/docs/user-guide/configuration) · [Providers](https://hermes-agent.nousresearch.com/docs/integrations/providers) · [Docker on OL9](https://docs.docker.com/engine/install/oraclelinux/)
