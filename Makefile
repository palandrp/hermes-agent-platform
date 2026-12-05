SHELL := /bin/bash
VERSION ?=
# VERSION is a legacy upstream override; the VERSION file is the platform version.
HERMES_VERSION ?= $(VERSION)
C := ./scripts/compose.sh
.DEFAULT_GOAL := help
.PHONY: help bootstrap init auth build start stop restart chat tui shell status logs smoke test oauth sol astra backup update rollback
help:
	@printf '%s\n' 'bootstrap init auth build start chat tui shell status logs smoke test oauth sol astra backup update rollback stop restart' 'build HERMES_VERSION=X.Y.Z  | update HERMES_VERSION=X.Y.Z (default latest stable)'
bootstrap:
	./scripts/bootstrap-ol9.sh
init:
	./scripts/init.sh
auth:
	./scripts/auth.sh
build:
	./scripts/build.sh "$(HERMES_VERSION)"
start:
	$(C) up -d
stop:
	$(C) stop
restart:
	$(C) restart
chat:
	$(C) exec hermes hermes chat
tui:
	$(C) exec hermes hermes --tui
shell:
	$(C) exec --user hermes -e HOME=/opt/data hermes bash
status:
	$(C) ps
	$(C) exec -T hermes hermes --version
	$(C) exec -T hermes hermes config get model.default
logs:
	$(C) logs --tail 100 -f
smoke:
	$(C) exec -T hermes hermes --version
	$(C) exec -T --user hermes -e HOME=/opt/data hermes sh -c 'test "$$(id -u)" -ne 0 && test -w /opt/data/workspace'
	$(C) exec -T --user hermes -e HOME=/opt/data -w /opt/hermes hermes /opt/hermes/.venv/bin/python -c 'import pm; d = pm.drift(); print("PM drift:", d); raise SystemExit(bool(d))'
	$(C) exec -T hermes hermes config get model.provider
	$(C) exec -T hermes hermes config get model.default
test:
	$(C) exec -T hermes hermes chat -q 'Respond with exactly HERMES_OK. Do not call tools.'
oauth:
	$(C) exec hermes hermes model
sol:
	$(C) exec -T hermes hermes config set model.default gpt-6.2-sol
astra:
	$(C) exec -T hermes hermes config set model.default gpt-6.2-astra
backup:
	./scripts/backup.sh
update:
	./scripts/update.sh "$(or $(HERMES_VERSION),latest)"
rollback:
	./scripts/rollback.sh
