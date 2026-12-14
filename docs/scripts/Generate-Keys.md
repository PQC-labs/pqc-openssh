# Generate Lab Keys

Script: `scripts/generate-keys.sh` (repository root)

## Purpose

Generate the shared ED25519 key pair used by all OpenSSH labs. The keys live in `docker/keys/` and are mounted read-only as `/keys` inside the client and server containers:

- `id_ed25519` — private key used by the client to authenticate.
- `id_ed25519.pub` — public key.
- `authorized_keys` — copy of the public key; the server entrypoint installs it as the `researcher` user's `authorized_keys`.

The key files are **generated locally and are not shipped in the repository**. The private key is covered by `.gitignore` and must never be committed.

## Usage

Run once, from the repository root, before the first `docker compose up -d`:

```bash
./scripts/generate-keys.sh
```

## Behavior

- Creates `docker/keys/` if missing.
- Generates the ED25519 pair with `ssh-keygen` **only if the private key does not exist** (existing keys are never overwritten).
- Sets permissions: private key `600`, public key and `authorized_keys` `644`.
- (Re)creates `authorized_keys` from the public key and prints the key fingerprint.

## Notes

- Lab 002 (`labs/002-openssh-build`) builds its image with a local `keys/authorized_keys`; its `build-openssh.sh` runs this script and syncs that file automatically before building.
- To rotate the keys, delete `docker/keys/id_ed25519*` and `docker/keys/authorized_keys`, then re-run the script.
