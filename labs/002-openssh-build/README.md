# Experiment 002 - OpenSSH Build Laboratory

## Objective

Build OpenSSH from source inside a controlled Ubuntu 24.04 environment.

This experiment prepares the environment required for future post-quantum
cryptography integration.

## Current status

Phase 1:
- Ubuntu 24.04 base
- OpenSSH source compilation
- Installation under /opt/openssh

## Expected binaries

```
/opt/openssh/bin/ssh

/opt/openssh/bin/ssh-keygen

/opt/openssh/sbin/sshd
````

## Deployment

First, we build the image using the script: ./build-openssh.sh

The build script generates the shared lab keys if needed (`scripts/generate-keys.sh`) and syncs `authorized_keys` into `./keys/` before building — the private key is never shipped in the repository.

Then we create the container: ./run-sshd.sh

See the documentation in docs/labs/002-openssh-build/README_002-openssh-build.md for the results and the issues encountered.

## Validation

The experiment was successfully validated with:

- OpenSSH compiled from source
- Custom sshd running on port 2222
- researcher user authentication
- ED25519 public key authentication

The server uses:

/opt/openssh/sbin/sshd

## Components

### Client

- Ubuntu 24.04
- OpenSSH Client
- Shared SSH private key

### Server

- Ubuntu 24.04
- OpenSSH Server
- Public key authentication

---

## Shared Resources

SSH credentials are stored outside the experiment under:

```
docker/keys/
```

This directory is shared with other experiments in the repository. The keys are generated locally with `scripts/generate-keys.sh` (git-ignored); this experiment syncs `authorized_keys` into its own `./keys/` directory at build time.

## Related Documentation

- Repository README
- `docs/labs/002-openssh-build/README_002-openssh-build.md`

---

## Status

✅ Completed