#!/usr/bin/env bash
set -euo pipefail
. /etc/os-release
[[ "$ID" == ol && "$VERSION_ID" == 9* ]] || { echo 'Requires Oracle Linux 9' >&2; exit 1; }
[[ $EUID -ne 0 ]] || { echo 'Run as your regular user with sudo.' >&2; exit 1; }
sudo dnf install -y dnf-plugins-core git make curl jq tar gzip unzip
if ! command -v docker >/dev/null; then
  # Do not automatically remove Podman/runc or other existing runtimes.
  sudo dnf config-manager --add-repo https://download.docker.com/linux/oracle/docker-ce.repo
  sudo dnf install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
fi
# Docker Desktop/WSL2 users should instead use the existing Docker integration.
if ! docker info >/dev/null 2>&1; then
  sudo systemctl enable --now docker
fi
sudo docker version
sudo docker compose version
sudo docker buildx version
if ! docker info >/dev/null 2>&1; then
  echo 'Docker access requires group membership (root-equivalent).'
  echo "If appropriate: sudo usermod -aG docker $(id -un); then log out/in."
fi
