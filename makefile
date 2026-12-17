SHELL := /bin/sh

DOCKER ?= docker

IMAGE ?= dindbox:latest

PREFIX ?=
NAMESPACE := $(if $(strip $(PREFIX)),$(strip $(PREFIX))-)
CONTAINER ?= $(NAMESPACE)dindbox

PORT_BASE ?= 7000
BIND_IP ?= 0.0.0.0
SSH_PORT ?= $(shell expr $(PORT_BASE) + 22)
HTTP_PORT ?= $(shell expr $(PORT_BASE) + 80)
HTTPS_PORT ?= $(shell expr $(PORT_BASE) + 433)
SSH_HOST ?= 127.0.0.1
SSH_KEY ?= dindbox.pem
SSH_PUBKEY ?= dindbox.pem.pub

DATA_VOLUME ?= $(NAMESPACE)dindbox-test-data
WORK_VOLUME ?= $(NAMESPACE)dindbox-test-work

REGISTRY_MIRRORS ?= --registry-mirror=https://docker.1ms.run/ --registry-mirror=https://dockerproxy.net/ --registry-mirror=https://proxy.vvvv.ee/ --registry-mirror=https://dockerproxy.link/

.PHONY: help validate pull build run stop rm down down-volumes status logs ssh

help:
	@printf '%s\n' \
		'Usage: make <target>' \
		'' \
		'  pull    Pull the base image from ./dockerfile' \
		'  build   Build $(IMAGE) from ./dockerfile' \
		'  run     Build and start $(CONTAINER) in privileged DinD mode' \
		'  stop    Stop $(CONTAINER)' \
		'  rm      Force-remove $(CONTAINER) (volumes are kept)' \
		'  down    stop + rm (volumes are kept)' \
		'  down-volumes  Stop and remove $(CONTAINER) and delete $(DATA_VOLUME) and $(WORK_VOLUME)' \
		'  status  Show $(CONTAINER) status' \
		'  logs    Follow container logs' \
		'  ssh     SSH into $(CONTAINER) with the test PEM key' \
		'' \
		'Variables (override on the command line):' \
		'  PREFIX=$(PREFIX)  (optional namespace; e.g. PREFIX=lab1 gives lab1-dindbox)' \
		'  PORT_BASE=$(PORT_BASE)  (SSH=PORT_BASE+22, HTTP=PORT_BASE+80, HTTPS=PORT_BASE+433)' \
		'  DOCKER=$(DOCKER)' \
		'  IMAGE=$(IMAGE)' \
		'  CONTAINER=$(CONTAINER)' \
		'  BIND_IP=$(BIND_IP)' \
		'  SSH_PORT=$(SSH_PORT) HTTP_PORT=$(HTTP_PORT) HTTPS_PORT=$(HTTPS_PORT)' \
		'  SSH_HOST=$(SSH_HOST)' \
		'  SSH_KEY=$(SSH_KEY)' \
		'  SSH_PUBKEY=$(SSH_PUBKEY)' \
		'  DATA_VOLUME=$(DATA_VOLUME)' \
		'  WORK_VOLUME=$(WORK_VOLUME)' \
		'  REGISTRY_MIRRORS=$(REGISTRY_MIRRORS)' \
		'' \
		'Multiple instances:' \
		'  make run PREFIX=lab1 PORT_BASE=8000' \
		'  make ssh PREFIX=lab1 PORT_BASE=8000'

validate:
	@if [ -n "$(PREFIX)" ]; then \
		printf '%s\n' "$(PREFIX)" | grep -Eq '^[a-z0-9]([a-z0-9-]{0,53}[a-z0-9])?$$' || { \
			echo "invalid PREFIX: $(PREFIX) (use lowercase letters, digits, and hyphens; max 55 chars)" >&2; \
			exit 1; \
		}; \
	fi
	@case "$(PORT_BASE)" in \
		''|*[!0-9]*) echo "invalid PORT_BASE: $(PORT_BASE) (expected integer 1..65102)" >&2; exit 1 ;; \
	esac
	@if [ "$(PORT_BASE)" -lt 1 ] || [ "$(PORT_BASE)" -gt 65102 ]; then \
		echo "invalid PORT_BASE: $(PORT_BASE) (expected integer 1..65102)" >&2; \
		exit 1; \
	fi

pull:
	$(DOCKER) pull "$$(awk '$$1 == "FROM" { sub(/\r$$/, "", $$2); print $$2; exit }' dockerfile)"

build:
	@test -f "$(SSH_PUBKEY)" || { echo "missing public key: $(SSH_PUBKEY)" >&2; exit 1; }
	$(DOCKER) build -f dockerfile --build-arg SSH_PUBKEY="$(SSH_PUBKEY)" -t $(IMAGE) .

run: validate build
	$(DOCKER) run -d \
		--name $(CONTAINER) \
		--hostname $(CONTAINER) \
		--privileged \
		--restart=unless-stopped \
		-p $(BIND_IP):$(SSH_PORT):22 \
		-p $(BIND_IP):$(HTTP_PORT):80 \
		-p $(BIND_IP):$(HTTPS_PORT):443 \
		-v $(DATA_VOLUME):/var/lib/docker \
		-v $(WORK_VOLUME):/workspace \
		$(IMAGE) $(REGISTRY_MIRRORS)

stop: validate
	-$(DOCKER) stop $(CONTAINER)

rm: validate
	-$(DOCKER) rm -f $(CONTAINER)

down: stop rm

down-volumes: validate
	@set -e; \
	containers="$$( $(DOCKER) ps -a --format '{{.Names}} {{.ID}}' )"; \
	container_id="$$(printf '%s\n' "$$containers" | awk -v name="$(CONTAINER)" '$$1 == name { print $$2 }')"; \
	if [ -n "$$container_id" ]; then \
		mounts="$$( $(DOCKER) container inspect --format '{{range .Mounts}}{{if eq .Type "volume"}}{{println .Destination .Name}}{{end}}{{end}}' "$$container_id" )"; \
		if ! printf '%s\n' "$$mounts" | grep -Fxq -- '/var/lib/docker $(DATA_VOLUME)' || \
		   ! printf '%s\n' "$$mounts" | grep -Fxq -- '/workspace $(WORK_VOLUME)'; then \
			echo 'Volume names do not match the container mounts. Set DATA_VOLUME and WORK_VOLUME to the names used for make run.' >&2; \
			exit 1; \
		fi; \
		$(DOCKER) stop "$$container_id"; \
		$(DOCKER) rm "$$container_id"; \
	fi; \
	volumes="$$( $(DOCKER) volume ls --format '{{.Name}}' )"; \
	for volume in $$volumes; do \
		case "$$volume" in \
			'$(DATA_VOLUME)'|'$(WORK_VOLUME)') $(DOCKER) volume rm -- "$$volume" ;; \
		esac; \
	done

status: validate
	$(DOCKER) ps -a --filter "name=^/$(CONTAINER)$$" --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}'

logs: validate
	$(DOCKER) logs --tail=200 -f $(CONTAINER)

ssh: validate
	@test -f "$(SSH_KEY)" || { echo "missing private key: $(SSH_KEY)" >&2; exit 1; }
	@chmod 600 "$(SSH_KEY)"
	ssh -i "$(SSH_KEY)" -p $(SSH_PORT) \
		-o StrictHostKeyChecking=no \
		-o UserKnownHostsFile=/dev/null \
		root@$(SSH_HOST)
