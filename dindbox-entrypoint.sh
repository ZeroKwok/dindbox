#!/bin/sh
set -eu

mkdir -p /run/sshd /root/.ssh
chmod 700 /root/.ssh
rm -f /var/run/docker.pid

dockerd "$@" &
dockerd_pid=$!

/usr/sbin/sshd -D -e &
sshd_pid=$!

/usr/sbin/crond -f &
crond_pid=$!

cleanup() {
    kill "$sshd_pid" "$dockerd_pid" "$crond_pid" 2>/dev/null || true
}
trap cleanup TERM INT

while kill -0 "$dockerd_pid" 2>/dev/null && kill -0 "$sshd_pid" 2>/dev/null && kill -0 "$crond_pid" 2>/dev/null; do
    sleep 2
done

cleanup
wait "$sshd_pid" 2>/dev/null || true
