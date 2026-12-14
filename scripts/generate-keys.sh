#!/usr/bin/env bash
#
# Project : PQC OpenSSH Lab
# Script  : generate-keys.sh
# Purpose : Generate the shared ED25519 lab key pair in docker/keys/ (idempotent)
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KEYS_DIR="${SCRIPT_DIR}/../docker/keys"
PRIVATE_KEY="${KEYS_DIR}/id_ed25519"
PUBLIC_KEY="${PRIVATE_KEY}.pub"
AUTHORIZED_KEYS="${KEYS_DIR}/authorized_keys"

mkdir -p "$KEYS_DIR"
KEYS_DIR="$(cd "$KEYS_DIR" && pwd)"
PRIVATE_KEY="${KEYS_DIR}/id_ed25519"
PUBLIC_KEY="${PRIVATE_KEY}.pub"
AUTHORIZED_KEYS="${KEYS_DIR}/authorized_keys"

if [[ -f "$PRIVATE_KEY" ]]; then
    echo "[*] Private key already exists, keeping it: $PRIVATE_KEY"
else
    echo "[+] Generating ED25519 key pair..."
    ssh-keygen -t ed25519 -f "$PRIVATE_KEY" -N "" -C "pqc-labs-lab-key"
fi

chmod 600 "$PRIVATE_KEY"
chmod 644 "$PUBLIC_KEY"

# (Re)create authorized_keys from the public key
cat "$PUBLIC_KEY" > "$AUTHORIZED_KEYS"
chmod 644 "$AUTHORIZED_KEYS"

echo "[+] Lab keys ready in $KEYS_DIR"
echo "    fingerprint: $(ssh-keygen -lf "$PUBLIC_KEY" | awk '{print $2}')"
