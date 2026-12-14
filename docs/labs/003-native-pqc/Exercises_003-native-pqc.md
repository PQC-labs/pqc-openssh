# Exercises – Lab 003

Practical hands-on exercises for the native PQC laboratory.

Lab 002 compiled a single OpenSSH image and inspected its algorithms. This lab goes one step further: **both** the client and the server run OpenSSH 10.0p2 compiled from source, in the two-container topology of Lab 001. The focus is therefore no longer on listing algorithms, but on observing an actual negotiation between two compiled endpoints, corroborating it from the server side, selecting algorithms explicitly, and understanding what happens when the two sides share no algorithm.

---

## Prerequisite

On first run, generate the shared lab SSH keys from the repository root (they are created locally and not shipped in the repository):

```bash
./scripts/generate-keys.sh
```

(Jobs run from this lab's directory can instead use `../../scripts/generate-keys.sh`.)

Then, from this lab's directory, build and start both containers:

```bash
cd labs/003-native-pqc
docker compose up -d --build
docker compose ps
docker compose logs server | tail -5
```

The first build compiles OpenSSH from source **twice** (client and server images are independent), so it takes a while. The server listens on port 22 inside the container and is published on host port **2223**, so this lab can run alongside Lab 001 (2222) and Lab 002 (2225).

**Context reminder:** `docker compose exec …` commands run from the **host**; paths such as `/opt/openssh/bin/ssh` and `/keys/id_ed25519` are used *inside* the client container. Each exercise says where it runs.

---

## Exercise 1 – Verify both endpoints are the compiled build

From the **host**:

```bash
docker compose exec client /opt/openssh/bin/ssh -V
docker compose exec server /opt/openssh/sbin/sshd -V
```

**Expected result (both):**

```
OpenSSH_10.0p2, OpenSSL 3.0.13 30 Jan 2024
```

**What to check:**
- Unlike Lab 001 (packaged binaries in `/usr/bin/ssh` and `/usr/sbin/sshd`), both endpoints here are the from-source build under `/opt/openssh` — the system OpenSSH is untouched.
- The topology is the Lab 001 one (separate client and server containers on the `pqc-net` network), but every cryptographic binary is the compiled one.

---

## Exercise 2 – Observe the default negotiation (compiled client → compiled server)

Open a shell in the client container: `docker compose exec client bash` (from the **host**, in this lab's directory). Inside the client, connect verbosely with the compiled client:

```
/opt/openssh/bin/ssh -vv -i /keys/id_ed25519 researcher@server
```

Accept the host-key prompt with `yes` on first connection (the server generates its host key when its container starts; if you recreate the server container later, its fingerprint changes — inside the client, `ssh-keygen -f /root/.ssh/known_hosts -R server` removes the stale entry).

**What to check:**

- `debug1: kex: algorithm: mlkem768x25519-sha256` — the hybrid ML-KEM-768 + X25519 exchange is negotiated **by default** between the two compiled endpoints.
- `debug1: kex: server->client cipher: chacha20-poly1305@openssh.com MAC: <implicit>` — an AEAD cipher; MAC protection is implicit.
- `Authenticated to server ... using "publickey"` — authentication is ordinary public-key SSH; only the key exchange is post-quantum.

Exit the session (`exit`), then leave the client shell (`exit`).

---

## Exercise 3 – Corroborate the negotiation from the server

Back on the **host**, inspect the server's effective configuration and its logs. The server runs with `LogLevel DEBUG3`, so it records both sides' proposals and the chosen algorithm:

```bash
docker compose exec server /opt/openssh/sbin/sshd -T | grep -E '^(port|kexalgorithms|ciphers|macs|passwordauthentication|pubkeyauthentication) '
docker compose logs server | grep -E 'KEX algorithms:|kex: algorithm:|Accepted publickey' | tail -20
```

**What to check:**
- `sshd -T` prints the server's *configured* proposal: it starts with `mlkem768x25519-sha256,sntrup761x25519-sha512,sntrup761x25519-sha512@openssh.com,curve25519-sha256,...`, mirroring the compiled client's default list.
- In the logs, `local server KEXINIT proposal` and `peer client KEXINIT proposal` show the two lists; `debug1: kex: algorithm: mlkem768x25519-sha256 [preauth]` shows the winner, and `Accepted publickey for researcher ... ED25519` confirms authentication held separately from the exchange.

---

## Exercise 4 – Force a classical exchange

Inside the client container (`docker compose exec client bash` from the host):

```
/opt/openssh/bin/ssh -vv -o KexAlgorithms=curve25519-sha256 -i /keys/id_ed25519 researcher@server true 2>&1 | grep 'kex: algorithm:'
```

**Expected result:**

```
debug1: kex: algorithm: curve25519-sha256
```

**What to check:** the same two compiled endpoints now negotiate a purely classical elliptic-curve exchange, because the client was restricted to it. Repeat the log check of Exercise 3 on the host to see the server record `curve25519-sha256` this time. (Forcing a classical algorithm is a laboratory comparison only — it deliberately gives up the post-quantum protection.)

---

## Exercise 5 – Force each hybrid explicitly

Inside the client container, select the other hybrid families one at a time:

```
/opt/openssh/bin/ssh -vv -o KexAlgorithms=sntrup761x25519-sha512 -i /keys/id_ed25519 researcher@server true 2>&1 | grep 'kex: algorithm:'
/opt/openssh/bin/ssh -vv -o KexAlgorithms=sntrup761x25519-sha512@openssh.com -i /keys/id_ed25519 researcher@server true 2>&1 | grep 'kex: algorithm:'
/opt/openssh/bin/ssh -vv -o KexAlgorithms=mlkem768x25519-sha256 -i /keys/id_ed25519 researcher@server true 2>&1 | grep 'kex: algorithm:'
```

**What to check:**
- Both SNTRUP761 names (plain and `@openssh.com`) negotiate successfully with the compiled server — they are two names for the same NTRUP-based hybrid in this OpenSSH build.
- Forcing `mlkem768x25519-sha256` reproduces the default result of Exercise 2, confirming it is the first default proposal rather than a server-side imposition.

---

## Exercise 6 – Preliminary timing observation (not a benchmark)

Inside the client container, time ten short logins per algorithm:

```bash
for alg in mlkem768x25519-sha256 curve25519-sha256 sntrup761x25519-sha512; do
    echo "=== $alg ==="
    time for i in $(seq 10); do
        /opt/openssh/bin/ssh -q -o KexAlgorithms=$alg -i /keys/id_ed25519 researcher@server true
    done
done
```

**What to check:** all algorithms authenticate successfully; observe only the relative order of magnitude (in one reference run of this exercise: ML-KEM ≈ classical ≈ 1.6 s for ten logins, SNTRUP761 ≈ 2.4 s, including process-start and authentication overhead). Treat these numbers as a first qualitative observation, not a measurement result: ten sequential runs on one machine, with no repetition statistics, cannot support performance conclusions.

---

## Exercise 7 (advanced) – When there is no common algorithm

Start the Lab 001 server (packaged OpenSSH 9.6p1, host port 2222 — it can run alongside this lab). The commands in this exercise run from **this lab's directory** (`labs/003-native-pqc`), like the previous exercises:

```bash
docker compose -f ../001-docker-laboratory/docker-compose.yml up -d
```

Then use a throwaway container of this lab's compiled client to force ML-KEM against that packaged server. The private key is mounted read-only at `/keys`, `--network host` makes `localhost:2222` reach the Lab 001 server, and `--entrypoint` replaces the image's interactive shell with the compiled `ssh`:

```bash
docker run --rm --network host \
    -v "$PWD/../../docker/keys:/keys:ro" \
    --entrypoint /opt/openssh/bin/ssh \
    pqc_lab003-openssh-client \
    -vv -p 2222 -o KexAlgorithms=mlkem768x25519-sha256 \
    -i /keys/id_ed25519 researcher@localhost true
```

**Expected result:** the connection fails with exit code 255:

```
debug1: kex: algorithm: (no match)
Unable to negotiate with 127.0.0.1 port 2222: no matching key exchange method found. Their offer: sntrup761x25519-sha512@openssh.com,curve25519-sha256,...
```

**What to check:** the client offers *only* `mlkem768x25519-sha256` (forced), and the 9.6p1 server's proposal does not contain it — the intersection of the two lists is empty, so negotiation must fail before any authentication. This is the same mechanism that, in Lab 002, made a packaged client fall back to SNTRUP761 against a compiled server; here the mismatch is total instead of partial.

Clean up Lab 001 afterwards:

```bash
docker compose -f ../001-docker-laboratory/docker-compose.yml down
```

---

## Expected outcome after completing all exercises

By the end of these exercises you should be able to:

- Explain how Lab 003 differs from Labs 001 and 002: same topology as 001, same compiled OpenSSH as 002, but assembled so both endpoints are compiled 10.0p2.
- Show, from both the client's verbose output and the server's DEBUG3 logs, that `mlkem768x25519-sha256` is negotiated by default between the two compiled endpoints.
- Force classical (`curve25519-sha256`) and SNTRUP761 exchanges and predict the negotiated algorithm from the enforced client list and the server proposal.
- Explain and reproduce a negotiation failure when client and server share no algorithm.
- State a preliminary, properly caveated timing observation for the three families.
