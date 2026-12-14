# Lab 003 - Native PQC in OpenSSH

## Objective

Study the native post-quantum hybrid key exchange algorithms implemented in OpenSSH 10.0p2, compiled from source at **both** ends of the connection.

This lab is incremental with respect to the previous ones: Lab 001 used the packaged OpenSSH (9.6p1) in a client/server topology, and Lab 002 compiled a single image to inspect the new algorithms. Here, the same two-container topology runs with OpenSSH 10.0p2 compiled on the client and on the server, so the focus moves from *listing* algorithms to *observing and controlling their negotiation* end to end — without modifying the OpenSSH source code.

## Running the Laboratory

First, generate the shared lab SSH keys (once; they are not shipped in the repository):

```bash
../../scripts/generate-keys.sh
```

Then, from the experiment directory:

```bash
docker compose up -d --build
```

The first build compiles OpenSSH from source twice (client and server images are built independently), so it takes considerably longer than Lab 001. The server is published on host port 2223, so this lab can run alongside Lab 001 (2222) and Lab 002 (2225).

Verify that both containers are running:

```bash
docker compose ps
```

Expected output:

```
pqc_lab003-openssh-client   Up
pqc_lab003-openssh-server   Up
```

## Testing SSH Connectivity

Open a shell inside the client container:

```bash
docker compose exec client bash
```

Connect to the server:

```bash
ssh -i /keys/id_ed25519 researcher@server
```

Expected result:

```
researcher@server:~$
```

## Validation

Inside the client container, a verbose connection with the compiled client shows which key exchange is actually negotiated:

```bash
/opt/openssh/bin/ssh -vv -i /keys/id_ed25519 researcher@server
```

Expected key line (the ML-KEM hybrid is the first default proposal and both ends are compiled 10.0p2):

```
debug1: kex: algorithm: mlkem768x25519-sha256
```

The same negotiation can be corroborated from the **host** in the server logs (`LogLevel DEBUG3`):

```bash
docker compose logs server | grep -E 'kex: algorithm:|Accepted publickey'
```

See `docs/labs/003-native-pqc/Exercises_003-native-pqc.md` for the full hands-on exercises (forced classical/hybrid selection, no-common-algorithm failure, and a preliminary timing observation).

## Related Documentation

- Repository README
- `docs/labs/003-native-pqc/README_003-native-pqc.md`
- `docs/labs/003-native-pqc/Exercises_003-native-pqc.md`

---

## Status

✅ Completed