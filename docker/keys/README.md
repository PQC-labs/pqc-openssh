# Lab SSH keys

This directory holds the shared ED25519 key pair used by the OpenSSH labs (mounted read-only as `/keys` inside the containers).

The key files are **generated locally** and are **not shipped in the repository** — the private key must never be committed (it is covered by `.gitignore`).

Generate them once, from the repository root, before the first `docker compose up -d` of any lab:

```bash
./scripts/generate-keys.sh
```

This creates, only if the private key is missing:

- `id_ed25519` — private key (mode 600, git-ignored)
- `id_ed25519.pub` — public key
- `authorized_keys` — copy of the public key, installed into the server by its entrypoint

The script is idempotent: re-running it never overwrites an existing private key.
