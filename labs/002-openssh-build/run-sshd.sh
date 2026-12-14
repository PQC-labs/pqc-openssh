#!/bin/bash
set -e

IMAGE=pqc_lab002-openssh-build
CONTAINER=pqc_lab002-openssh-build
# Host port 2225 (container port 2222): distinct from Lab 001's host port 2222
# so both labs can coexist and their known_hosts entries do not collide.
HOST_PORT=2225

echo "[+] Starting OpenSSH laboratory container (sshd on port ${HOST_PORT})"

# Replace any previous instance of this lab container
docker rm -f "${CONTAINER}" >/dev/null 2>&1 || true

# The image CMD starts the compiled sshd in the foreground (-D) with error
# logging (-e); -d detaches it and -p publishes sshd's port on the host.
docker run -d \
    --rm \
    --name "${CONTAINER}" \
    -p "${HOST_PORT}:2222" \
    "${IMAGE}"

echo "[+] Container running. Useful checks:"
echo "    docker logs ${CONTAINER}"
echo "    docker exec ${CONTAINER} /opt/openssh/bin/ssh -V"
echo "    docker exec ${CONTAINER} /opt/openssh/bin/ssh -Q kex | grep mlkem"
echo "    ssh -p ${HOST_PORT} -i docker/keys/id_ed25519 researcher@localhost"
