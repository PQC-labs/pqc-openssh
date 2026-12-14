#!/bin/bash
set -e

IMAGE=pqc_lab002-openssh-build

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"

# Ensure the shared lab keys exist and sync authorized_keys for this image
"${REPO_ROOT}/scripts/generate-keys.sh"
mkdir -p "${SCRIPT_DIR}/keys"
cp "${REPO_ROOT}/docker/keys/authorized_keys" "${SCRIPT_DIR}/keys/authorized_keys"

echo "[+] Building OpenSSH laboratory image"

docker build \
    -t "${IMAGE}" \
    -f "${SCRIPT_DIR}/Dockerfile" \
    "${SCRIPT_DIR}"

echo "[+] Build complete"
