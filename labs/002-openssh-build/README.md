# Lab 002 - OpenSSH Build Laboratory

## Objective

Build OpenSSH 10.0p2 from source inside a controlled Ubuntu 24.04 environment.

Lab 001 used the OpenSSH version packaged by Ubuntu (9.6p1). This lab compiles
OpenSSH 10.0p2 from its official source tarball so you can see which algorithms
the newer release adds — notably the ML-KEM hybrid key exchange — and compare
them with the packaged baseline.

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
```

## Deployment

This lab publishes its server on **host port 2225** (inside the container, `sshd` still listens on port 2222). Lab 001 uses host port 2222, so both labs can even run at the same time, and their SSH host-key entries in `known_hosts` never collide.

First, we build the image using the script: ./build-openssh.sh

The build script generates the shared lab keys if needed (`scripts/generate-keys.sh`) and syncs `authorized_keys` into `./keys/` before building — the private key is never shipped in the repository.

Then we start the container in detached mode, publishing the compiled `sshd` (listening on container port 2222) on host port 2225: ./run-sshd.sh

From the repository root, connect to the compiled server with the shared lab key:

```bash
ssh -p 2225 -i docker/keys/id_ed25519 researcher@localhost
```

To compare the compiled client with the packaged baseline from Lab 001, list the key exchange algorithms of both builds:

```bash
# Compiled OpenSSH 10.0p2 (this lab)
docker exec pqc_lab002-openssh-build /opt/openssh/bin/ssh -Q kex | grep mlkem

# Packaged OpenSSH 9.6p1 (Lab 001's client image)
docker run --rm pqc_lab001-openssh-client ssh -Q kex | grep mlkem || true
```

The first command shows the ML-KEM hybrid algorithm; the second finds nothing in the older packaged build used in Lab 001. (Your host's own `ssh` may be newer than 9.6p1, so compare against the Lab 001 image, not the host.)

See the documentation in docs/labs/002-openssh-build/README_002-openssh-build.md for the results and the issues encountered.

## Validation

The experiment was successfully validated with:

- OpenSSH compiled from source
- Custom sshd running inside the container on port 2222, published on host port 2225
- researcher user authentication
- ED25519 public key authentication

The server uses:

/opt/openssh/sbin/sshd

## Components

### Single container image

- Ubuntu 24.04 base
- OpenSSH 10.0p2 compiled from source under `/opt/openssh` (client and server binaries in the same image)
- Compiled `sshd` published on host port 2225 by `run-sshd.sh` (container port 2222)
- Public key authentication with the shared lab key (generated locally, see Shared Resources)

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
- `docs/labs/002-openssh-build/Exercises_002-openssh-build.md`

---

## Status

✅ Completed