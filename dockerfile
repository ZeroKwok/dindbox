# Test-only Docker-in-Docker image with SSH access.
# The root password and committed test key are intentionally weak; do not use in production.
FROM docker:29.1.3-dind

ARG SSH_PUBKEY=dindbox.pem.pub

RUN apk add --no-cache \
        bash \
        bind-tools \
        ca-certificates \
        curl \
        file \
        git \
        gzip \
        htop \
        iproute2 \
        jq \
        less \
        make \
        nano \
        net-tools \
        openssh-client \
        openssh-server \
        openssl \
        procps \
        python3 \
        rsync \
        shadow \
        socat \
        sqlite \
        tar \
        tzdata \
        unzip \
        vim \
        wget \
    && echo 'root:test' | chpasswd \
    && mkdir -p /run/sshd /root/.ssh \
    && chmod 700 /root/.ssh \
    && rm -f /etc/ssh/ssh_host_*

COPY ${SSH_PUBKEY} /root/.ssh/authorized_keys
RUN chmod 600 /root/.ssh/authorized_keys

RUN printf '%s\n' \
        'Port 22' \
        'PermitRootLogin yes' \
        'PasswordAuthentication yes' \
        'KbdInteractiveAuthentication no' \
        'PubkeyAuthentication yes' \
        'AuthorizedKeysFile .ssh/authorized_keys' \
        > /etc/ssh/sshd_config

RUN cat > /usr/local/bin/dindbox-entrypoint.sh <<'EOF'
#!/bin/sh
set -eu

mkdir -p /run/sshd /root/.ssh
chmod 700 /root/.ssh
ssh-keygen -A
rm -f /var/run/docker.pid

dockerd "$@" &
dockerd_pid=$!

/usr/sbin/sshd -D -e &
sshd_pid=$!

cleanup() {
    kill "$sshd_pid" "$dockerd_pid" 2>/dev/null || true
}
trap cleanup TERM INT

while kill -0 "$dockerd_pid" 2>/dev/null && kill -0 "$sshd_pid" 2>/dev/null; do
    sleep 2
done

cleanup
wait "$sshd_pid" 2>/dev/null || true
EOF
RUN chmod 0755 /usr/local/bin/dindbox-entrypoint.sh

EXPOSE 22 80 443
ENTRYPOINT ["/usr/local/bin/dindbox-entrypoint.sh"]
