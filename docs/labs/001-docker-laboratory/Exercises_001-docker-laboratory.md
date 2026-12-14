# Exercises – Lab 001

Practical hands-on exercises to validate the Docker OpenSSH laboratory after setup.

These exercises are intended for a first contact with the laboratory: connect to the server, inspect versions and algorithms, and verify the security configuration. They require only the containers running from `docker compose up -d`.

---

## Prerequisite

On first run, generate the shared lab SSH keys from the repository root (they are created locally and not shipped in the repository):

```bash
./scripts/generate-keys.sh
```

Both containers must be running (from this lab directory):

```bash
docker compose up -d
docker compose ps
```

Expected output:

```
pqc_lab001-openssh-client   Up
pqc_lab001-openssh-server   Up
```

---

## Exercise 1 – Connect to the SSH server

Open a shell inside the client container:

```bash
docker compose exec client bash
```

From inside the client, connect to the server using the shared private key:

```bash
ssh -i /keys/id_ed25519 researcher@server
```

**Expected result:** a shell prompt on the server without being asked for a password:

```
researcher@server:~$
```

**What to check:**
- The connection is established using public key authentication only.
- The user on the server is `researcher`.
- Exit the session with `exit` or `Ctrl-D`.

---

## Exercise 2 – Check OpenSSH versions

From inside the client container, check the client version:

```bash
ssh -V
```

Check the server version in one of these two ways, depending on where you are:

- From the **host** (in this lab's directory):

```bash
docker compose exec server /usr/sbin/sshd -V
```

- Or, once connected to the server over SSH (Exercise 1), from inside the server:

```bash
/usr/sbin/sshd -V
```

**Expected result:** OpenSSH version provided by Ubuntu 24.04 packages (e.g. `OpenSSH_9.6p1 Ubuntu-3ubuntu13`).

---

## Exercise 3 – List available Key Exchange algorithms

From inside the client container:

```bash
ssh -Q kex
```

**Expected output (non-exhaustive):**

```
curve25519-sha256
curve25519-sha256@libssh.org
...
sntrup761x25519-sha512
sntrup761x25519-sha512@openssh.com
```

**What to check:**
- The legacy elliptic-curve KEX algorithms are present.
- The pre-quantum hybrid algorithms (`sntrup761x25519-sha512`) are available in this OpenSSH build.
- Note which algorithms are *not* present in this build (e.g. ML-KEM hybrid KEX, which is introduced in newer OpenSSH releases).

---

## Exercise 4 – List available ciphers

From inside the client container:

```bash
ssh -Q cipher
```

**Expected output (non-exhaustive):**

```
aes128-ctr
aes192-ctr
aes256-ctr
aes128-gcm@openssh.com
aes256-gcm@openssh.com
chacha20-poly1305@openssh.com
...
```

**What to check:**
- Modern authenticated encryption ciphers (AES-GCM, ChaCha20-Poly1305) are available.
- `ssh -Q cipher` lists every cipher this OpenSSH build *supports* (was compiled with), including legacy ones kept for interoperability — so a legacy cipher such as `3des-cbc` **will** appear in this list. Presence here does **not** mean it is enabled by default or negotiated. Truly removed algorithms (e.g. `blowfish-cbc`, `arcfour*`) will not appear at all.
- To see the ciphers actually enabled by default, run: `ssh -G server | grep '^ciphers '` — `3des-cbc` must **not** be in that default list.
- To see the cipher negotiated for a given connection, use a verbose connection (`ssh -vv` in Exercise 6) and look for the `cipher:` line.

---

## Exercise 5 – List available MAC algorithms

From inside the client container:

```bash
ssh -Q mac
```

**Expected output (non-exhaustive):**

```
hmac-sha2-256
hmac-sha2-512
hmac-sha1
...
```

**What to check:**
- Modern SHA-2 based MACs are present.
- As with ciphers (Exercise 4), `ssh -Q mac` lists every MAC this build *supports*, including legacy `hmac-md5`, `hmac-md5-96` and `hmac-sha1` kept for interoperability — so they **will** appear in the `-Q` list without being enabled by default.
- To see the MACs actually enabled by default, run: `ssh -G server | grep '^macs '` — legacy MD5-based MACs must **not** be in that default list.
- To see the MAC negotiated for a given connection, use a verbose connection (`ssh -vv` in Exercise 6) and look for the `MAC:` line.

---

## Exercise 6 – Inspect SSH handshake verbosely

From inside the client container, connect with verbose output:

```bash
ssh -v -i /keys/id_ed25519 researcher@server
```

**What to check:**
- `debug1: kex: algorithm: ...` — which KEX was negotiated.
- `debug1: expecting SSH2_MSG_NEWKEYS` — key exchange completed.
- `debug1: Server host key: ...` — server host key algorithm and fingerprint.
- `debug1: Authentications that can continue: publickey` — only public key is allowed.

Exit the session once the prompt appears.

---

## Exercise 7 – Verify password authentication is rejected

From inside the client container, try to connect with password authentication:

```bash
ssh -o PasswordAuthentication=yes -o PubkeyAuthentication=no researcher@server
```

**Expected result:** the connection should be refused or immediately dropped because `PasswordAuthentication no` is set in `sshd_config`.

---

## Exercise 8 – Verify root login is rejected

From inside the client container:

```bash
ssh -i /keys/id_ed25519 root@server
```

**Expected result:** the connection should be refused because `PermitRootLogin no` is set in `sshd_config`.

---

## Exercise 9 – Inspect the server configuration

Read the active SSH daemon configuration in one of these two ways, depending on where you are:

- From the **host** (in this lab's directory):

```bash
docker compose exec server cat /etc/ssh/sshd_config
```

- Or, once connected to the server over SSH (Exercise 1), from inside the server:

```bash
cat /etc/ssh/sshd_config
```

The `docker` CLI exists only on the host, not inside the containers, so `docker compose exec ...` commands must be run on the host — inside the server use plain shell commands such as `cat`.

**What to check:**
- `Port 22`
- `PermitRootLogin no`
- `PasswordAuthentication no`
- `PubkeyAuthentication yes`
- `AuthorizedKeysFile .ssh/authorized_keys`
- `AllowUsers researcher`
- `LogLevel INFO`

---

## Expected outcome after completing all exercises

By the end of these exercises you should be able to:

- Start the Docker laboratory with `docker compose up -d`.
- Connect from the client container to the server container using public key authentication.
- Explain which OpenSSH version and algorithms are available in the base Ubuntu build.
- Confirm that the server only accepts public key authentication and does not allow root or password login.

Together, these exercises provide a verified baseline for this Docker OpenSSH laboratory.