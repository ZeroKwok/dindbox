SHELL := /bin/sh

DOCKER ?= docker

BASE_IMAGE ?= docker:29.1.3-dind
IMAGE ?= dindbox:latest
CONTAINER ?= dindbox

BIND_IP ?= 0.0.0.0
SSH_PORT ?= 7022
HTTP_PORT ?= 7080
HTTPS_PORT ?= 7433
SSH_HOST ?= 127.0.0.1
SSH_KEY ?= dindbox.pem
SSH_PUBKEY ?= dindbox.pem.pub

DATA_VOLUME ?= svc-dind-test-data
WORK_VOLUME ?= svc-dind-test-work

REGISTRY_MIRRORS ?= --registry-mirror=https://docker.1ms.run/ --registry-mirror=https://dockerproxy.net/ --registry-mirror=https://proxy.vvvv.ee/ --registry-mirror=https://dockerproxy.link/

.PHONY: help pull build run stop rm down status logs ssh

help:
	@printf '%s\n' \
		'Usage: make <target>' \
		'' \
		'  pull    Pull $(BASE_IMAGE)' \
		'  build   Build $(IMAGE) from ./dockerfile' \
		'  run     Build and start $(CONTAINER) in privileged DinD mode' \
		'  stop    Stop $(CONTAINER)' \
		'  rm      Force-remove $(CONTAINER) (volumes are kept)' \
		'  down    stop + rm (volumes are kept)' \
		'  status  Show $(CONTAINER) status' \
		'  logs    Follow container logs' \
		'  ssh     SSH into $(CONTAINER) with the test PEM key' \
		'' \
		'Variables (override on the command line):' \
		'  DOCKER=$(DOCKER)' \
		'  BASE_IMAGE=$(BASE_IMAGE)' \
		'  IMAGE=$(IMAGE)' \
		'  CONTAINER=$(CONTAINER)' \
		'  BIND_IP=$(BIND_IP)' \
		'  SSH_PORT=$(SSH_PORT) HTTP_PORT=$(HTTP_PORT) HTTPS_PORT=$(HTTPS_PORT)' \
		'  SSH_HOST=$(SSH_HOST)' \
		'  SSH_KEY=$(SSH_KEY)' \
		'  SSH_PUBKEY=$(SSH_PUBKEY)' \
		'  DATA_VOLUME=$(DATA_VOLUME)' \
		'  WORK_VOLUME=$(WORK_VOLUME)' \
		'  REGISTRY_MIRRORS=$(REGISTRY_MIRRORS)'

pull:
	$(DOCKER) pull $(BASE_IMAGE)

build:
	@test -f "$(SSH_PUBKEY)" || { echo "missing public key: $(SSH_PUBKEY)" >&2; exit 1; }
	$(DOCKER) build -f dockerfile --build-arg SSH_PUBKEY="$(SSH_PUBKEY)" -t $(IMAGE) .

run: build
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

stop:
	-$(DOCKER) stop $(CONTAINER)

rm:
	-$(DOCKER) rm -f $(CONTAINER)

down: stop rm

status:
	$(DOCKER) ps -a --filter name=$(CONTAINER) --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}'

logs:
	$(DOCKER) logs --tail=200 -f $(CONTAINER)

ssh:
	@test -f "$(SSH_KEY)" || { echo "missing private key: $(SSH_KEY)" >&2; exit 1; }
	ssh -i "$(SSH_KEY)" -p $(SSH_PORT) \
		-o StrictHostKeyChecking=no \
		-o UserKnownHostsFile=/dev/null \
		root@$(SSH_HOST)
