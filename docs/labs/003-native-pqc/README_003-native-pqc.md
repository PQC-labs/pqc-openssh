# Lab 003 - Native Post-Quantum Cryptography in OpenSSH

## Objective

Evaluate the native post-quantum cryptographic capabilities introduced in recent OpenSSH releases, focusing on the hybrid key exchange algorithm ML-KEM-768 + X25519, without relying on external cryptographic libraries.

## Hypothesis

OpenSSH 10.x includes native support for the hybrid post-quantum key exchange algorithm `mlkem768x25519-sha256`, allowing secure SSH connections resistant to "Harvest Now, Decrypt Later" attacks while maintaining compatibility with classical elliptic-curve cryptography.

## Laboratory

Two Docker containers were created:

- OpenSSH 10.0p2 client (compiled from source)
- OpenSSH 10.0p2 server (compiled from source)

Authentication uses the same shared lab ED25519 key pair as Lab 001 (`docker/keys/`, generated locally with `scripts/generate-keys.sh`) to ensure that only the key exchange mechanism changes between experiments.

## Version decision (2026-12-15)

- Component: OpenSSH
- Version: 10.0p2
- Source: official tarball (https://cdn.openbsd.org/pub/OpenBSD/OpenSSH/portable/openssh-10.0p2.tar.gz)
- Reason: same compiled baseline validated in Lab 002; 10.0p2 is the bugfix update of the 10.0p1 series and matches the version declared throughout this documentation.
- Resolved inconsistency: both Dockerfiles (client and server) previously downloaded openssh-10.0p1.tar.gz while this document described version 10.0p2; they now download the 10.0p2 tarball. Note the upstream quirk also seen in Lab 002: the 10.0p2 tarball extracts to an `openssh-10.0p1/` directory (the sources inside report OpenSSH_10.0p2), so the Dockerfiles enter it with a glob (`cd openssh-*`) instead of a hardcoded path.

Both images compile the same source independently (each lab directory is standalone and clonable on its own), installing under `/opt/openssh`:

```
wget https://cdn.openbsd.org/pub/OpenBSD/OpenSSH/portable/openssh-10.0p2.tar.gz
tar xzf openssh-10.0p2.tar.gz
cd openssh-*
./configure --prefix=/opt/openssh --sysconfdir=/opt/openssh/etc --with-ssl-engine
make -j$(nproc) && make install
```

## Hybrid key exchange concept

`mlkem768x25519-sha256` is a hybrid KEX: the peers run an ML-KEM-768 encapsulation and a classical X25519 exchange, and both shared secrets are combined into the key exchange hash from which the session keys are derived. ML-KEM-768 moves much larger values than X25519 (encapsulation key 1184 bytes, ciphertext 1088 bytes, versus 32 bytes for an X25519 public value), which is the price of post-quantum resistance — notably against "Harvest Now, Decrypt Later" collection of today's handshakes. If either component is ever broken, the security of the combination rests on the other.

## Verification of Supported Algorithms

First, open a bash session in client:

docker compose exec client bash

The client was queried using:

/opt/openssh/bin/ssh -Q kex

Among the supported algorithms, the following native post-quantum hybrid algorithms were available:

sntrup761x25519-sha512
sntrup761x25519-sha512@openssh.com
mlkem768x25519-sha256

This confirms that the compiled OpenSSH version provides native post-quantum capabilities.

## Negotiated Key Exchange

A verbose SSH connection was established using:

/opt/openssh/bin/ssh -vvv \
    -i /home/researcher/.ssh/id_ed25519 \
    researcher@server

The client reported:

debug1: kex: algorithm: mlkem768x25519-sha256

This confirms that both endpoints successfully negotiated the hybrid ML-KEM-768 + X25519 key exchange algorithm during the SSH handshake.

The server independently corroborates the same negotiation in its logs (`LogLevel DEBUG3` in `labs/003-native-pqc/server/sshd_config`), visible from the host with `docker compose logs server`:

```
debug2: local server KEXINIT proposal [preauth]
debug2: KEX algorithms: mlkem768x25519-sha256,sntrup761x25519-sha512,...
debug2: peer client KEXINIT proposal [preauth]
debug1: kex: algorithm: mlkem768x25519-sha256 [preauth]
Accepted publickey for researcher from ... ssh2: ED25519 SHA256:...
```

The server's effective proposal can also be inspected inside the server container with `/opt/openssh/sbin/sshd -T`, which prints the configured (not merely compiled) `kexalgorithms`, `ciphers` and `macs` lists.

Algorithm selection can also be forced from the client for comparison, e.g. `-o KexAlgorithms=curve25519-sha256` negotiates the classical algorithm instead, and `-o KexAlgorithms=sntrup761x25519-sha512` negotiates the SNTRUP761 hybrid; in each case the `debug1: kex: algorithm:` line (and the server log) shows the algorithm that was actually selected.

## Initial Results

The experiment successfully demonstrates that:

OpenSSH 10.0p2 supports native post-quantum cryptography.
No external PQC libraries were required.
The negotiated algorithm was mlkem768x25519-sha256.
Public key authentication remained unchanged, so only the key exchange mechanism differs from the earlier labs.

## Conclusions

With OpenSSH 10.0p2 compiled at both ends, the ML-KEM hybrid is negotiated by default, the classical and SNTRUP761 alternatives can be selected explicitly, and both endpoints log the same chosen algorithm. The negotiation layer is therefore observable and controllable independently of authentication, which is exactly the variable this laboratory isolates.
