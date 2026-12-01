# syntax=docker/dockerfile:1
ARG HERMES_BASE
FROM ${HERMES_BASE}
ARG HERMES_VERSION
LABEL org.opencontainers.image.title="Hermes Agent Platform" \
      org.opencontainers.image.version="${HERMES_VERSION}" \
      org.opencontainers.image.base.name="nousresearch/hermes-agent" \
      org.opencontainers.image.description="Locally managed Hermes Agent runtime"
# Keep upstream ENTRYPOINT, CMD, user mapping, s6 and locked dependencies.
# Add explicitly pinned tools here if needed. Never COPY credentials.
COPY config/config.yaml /opt/platform/config.example.yaml
