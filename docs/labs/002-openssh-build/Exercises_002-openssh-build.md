# Exercises – Lab 002

Practical hands-on exercises for the OpenSSH source-build laboratory.

The goal is comparative: Lab 001 used the OpenSSH version packaged by Ubuntu (9.6p1). This lab compiles OpenSSH 10.0p2 from source under `/opt/openssh`. The exercises below let you verify the compiled build and put it side by side with the packaged baseline of Lab 001 — versions, supported algorithms, default algorithms, and the algorithms actually negotiated in a real connection.

---

## Prerequisite

On first run, generate the shared lab SSH keys from the repository root (they are created locally and not shipped in the repository):

```bash
./scripts/generate-keys.sh
```

This lab's server is published on **host port 2225** (inside the container, `sshd` listens on port 2222, as the log lines below show). Lab 001 uses host port 2222, so the two labs do not collide and can even run at the same time — there is no need to stop Lab 001 first.

Then, from this lab's directory, build the image (this compiles OpenSSH from source, so the first build takes a while) and start the server:

```bash
cd labs/002-openssh-build
./build-openssh.sh
./run-sshd.sh
docker ps
docker logs pqc_lab002-openssh-build
```

**Expected result:** the container is up and the logs end with:

```
Server listening on 0.0.0.0 port 2222.
Server listening on :: port 2222.
```

**Why a different host port?** Each lab image has its own SSH host key, and `known_hosts` stores keys by address *and port*. If two labs shared the same published port (e.g. both on `localhost:2222`), alternating between them would trigger `REMOTE HOST IDENTIFICATION HAS CHANGED!` and you'd have to remove entries from `~/.ssh/known_hosts` every time you switch labs. Giving each lab its own host port (Lab 001: 2222, Lab 002: 2225) makes their `known_hosts` entries coexist — no cleanup needed.

**Context reminder:** `docker exec …` commands are run from the **host**, never from inside a container (there is no `docker` CLI inside). These exercises say explicitly where each command runs.

The packaged-baseline commands below use Lab 001's client image (`pqc_lab001-openssh-client`). If that image does not exist yet on your machine, build it first without starting anything:

```bash
docker compose -f labs/001-docker-laboratory/docker-compose.yml build client
```

(runs from the repository root).

---

## Exercise 1 – Check the compiled version

From the **host**, check the compiled binaries inside the Lab 002 container:

```bash
docker exec pqc_lab002-openssh-build /opt/openssh/bin/ssh -V
docker exec pqc_lab002-openssh-build /opt/openssh/sbin/sshd -V
```

**Expected result:**

```
OpenSSH_10.0p2, OpenSSL 3.0.13 30 Jan 2024
```

Now check the packaged baseline from Lab 001:

```bash
docker run --rm pqc_lab001-openssh-client ssh -V
```

**Expected result:**

```
OpenSSH_9.6p1 Ubuntu-3ubuntu13.20, OpenSSL 3.0.13 30 Jan 2024
```

Notice that both builds link the same OpenSSL 3.0.13: the difference between the labs is the OpenSSH release itself (9.6p1 packaged vs 10.0p2 compiled under `/opt/openssh`, leaving the system installation untouched).

---

## Exercise 2 – Compare supported KEX algorithms

From the **host**, list the key exchange algorithms each build *supports* (`-Q` lists everything compiled in, as in Lab 001):

```bash
# Compiled OpenSSH 10.0p2 (Lab 002)
docker exec pqc_lab002-openssh-build /opt/openssh/bin/ssh -Q kex | tee /tmp/kex-10.0p2.txt | wc -l

# Packaged OpenSSH 9.6p1 (Lab 001 baseline)
docker run --rm pqc_lab001-openssh-client ssh -Q kex | tee /tmp/kex-9.6p1.txt | wc -l

diff /tmp/kex-9.6p1.txt /tmp/kex-10.0p2.txt
```

**Expected result:** 15 algorithms in 10.0p2 vs 13 in 9.6p1, and the diff shows exactly the two additions:

```
> mlkem768x25519-sha256
> sntrup761x25519-sha512
```

**What to check:**
- `mlkem768x25519-sha256` (the ML-KEM hybrid key exchange) exists only in the compiled build.
- The plain `sntrup761x25519-sha512` name is also new; 9.6p1 only lists the `sntrup761x25519-sha512@openssh.com` variant.
- Everything else (Curve25519, ECDH, Diffie-Hellman groups, …) is shared between both builds.

---

## Exercise 3 – Compare default KEX algorithms

Supported is not the same as enabled by default. From the **host**, compare the default KEX proposal list of each build (`ssh -G` prints the effective client configuration, including defaults):

```bash
# Compiled OpenSSH 10.0p2
docker exec pqc_lab002-openssh-build /opt/openssh/bin/ssh -o RequestTTY=no -G localhost | grep '^kexalgorithms'

# Packaged OpenSSH 9.6p1
docker run --rm pqc_lab001-openssh-client ssh -o RequestTTY=no -G localhost | grep '^kexalgorithms'
```

**Expected result (beginning of each list):**

```
# 10.0p2
kexalgorithms mlkem768x25519-sha256,sntrup761x25519-sha512,sntrup761x25519-sha512@openssh.com,curve25519-sha256,...

# 9.6p1
kexalgorithms sntrup761x25519-sha512@openssh.com,curve25519-sha256,curve25519-sha256@libssh.org,...
```

**What to check:**
- In 10.0p2 the **first** (most preferred) default KEX is the post-quantum ML-KEM hybrid.
- In 9.6p1 the first default is the pre-quantum SNTRUP761 hybrid.
- The lists are ordered preferences: the negotiated algorithm will be the first mutually supported one (Exercise 6 and 7 show this in practice).

---

## Exercise 4 – Compare default ciphers and MACs

From the **host**:

```bash
docker exec pqc_lab002-openssh-build /opt/openssh/bin/ssh -o RequestTTY=no -G localhost | grep -E '^(ciphers|macs) '
docker run --rm pqc_lab001-openssh-client ssh -o RequestTTY=no -G localhost | grep -E '^(ciphers|macs) '
```

**What to check:**
- The **MACs** default list is identical in both builds.
- The **ciphers** default list contains the same modern set in both, but the *order* changed: 10.0p2 moves the AES-GCM ciphers ahead of the AES-CTR ones (9.6p1 proposes CTR first).
- As in Lab 001, legacy algorithms such as `3des-cbc` or `hmac-md5` still appear in `ssh -Q` (supported) but in neither default list.

---

## Exercise 5 – Connect to the compiled server and inspect its configuration

From the **host**, in this lab's directory, connect with the shared lab key:

```bash
ssh -p 2225 -i ../../docker/keys/id_ed25519 researcher@localhost
whoami
exit
```

**Expected result:** a shell on the server as `researcher`, without a password prompt (accept the host-key prompt with `yes` on first connection).

Then read the compiled server's configuration from the **host**:

```bash
docker exec pqc_lab002-openssh-build cat /opt/openssh/etc/sshd_config
```

**What to check:**
- `Port 2222` (inside the container; `run-sshd.sh` publishes it on host port 2225), `PermitRootLogin no`, `PasswordAuthentication no`, `PubkeyAuthentication yes`, `AllowUsers researcher` — the same policy as Lab 001.
- Differences from Lab 001's `/etc/ssh/sshd_config`: `HostKey /opt/openssh/etc/ssh_host_ed25519_key` and `Subsystem sftp /opt/openssh/libexec/sftp-server` point into the compiled prefix.

---

## Exercise 6 – Negotiate with the compiled client

Your host's own `ssh` is some other build, so to test the *compiled* client, run a throwaway client container from the Lab 002 image. The shared private key is mounted read-only at `/keys` (the same pattern as Lab 001; the key is never baked into the image), and `--network host` lets it reach the published port 2225 on `localhost`.

From the **host**, in this lab's directory:

```bash
docker run --rm -it --network host \
    -v "$PWD/../../docker/keys:/keys:ro" \
    pqc_lab002-openssh-build \
    /opt/openssh/bin/ssh -vv -p 2225 -i /keys/id_ed25519 researcher@localhost
```

**What to check in the verbose output:**

- `debug1: kex: algorithm: mlkem768x25519-sha256` — the compiled client and server negotiate the post-quantum hybrid by default.
- `debug1: kex: server->client cipher: chacha20-poly1305@openssh.com MAC: <implicit>` — an AEAD cipher, so MAC protection is implicit.
- `Authenticated to localhost ... using "publickey"`.

Exit the session with `exit` or `Ctrl-D`.

---

## Exercise 7 – Same server, packaged client: a different negotiation

Now repeat the connection with Lab 001's packaged client against the **same** compiled server:

```bash
docker run --rm -it --network host \
    -v "$PWD/../../docker/keys:/keys:ro" \
    pqc_lab001-openssh-client \
    ssh -vv -p 2225 -i /keys/id_ed25519 researcher@localhost
```

**What to check:**

- `debug1: kex: algorithm: sntrup761x25519-sha512@openssh.com` — although the server offers ML-KEM first, the 9.6p1 client does not implement it, so both sides fall back to the first mutually supported algorithm.

This is the practical difference between the labs: identical server, identical key, and the negotiated key exchange changes purely because of the client build.

Exit with `exit` or `Ctrl-D`, then stop this lab's container:

```bash
docker rm -f pqc_lab002-openssh-build
```

---

## Expected outcome after completing all exercises

By the end of these exercises you should be able to:

- Build OpenSSH 10.0p2 from source and run its `sshd` from `/opt/openssh`.
- Explain, with command output, what 10.0p2 adds over the packaged 9.6p1 baseline: two more supported KEX algorithms, `mlkem768x25519-sha256` first in the default list, and a reordered default cipher list.
- Show a real connection negotiating `mlkem768x25519-sha256` with the compiled client, and `sntrup761x25519-sha512@openssh.com` with the packaged client — same server, different negotiation.
- Confirm that the security policy is unchanged (public-key only, no root login) and lives now in `/opt/openssh/etc/sshd_config`.
