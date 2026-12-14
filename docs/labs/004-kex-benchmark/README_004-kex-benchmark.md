# Lab 004 – Benchmark of Native Post-Quantum Key Exchange Algorithms

## Objective

The objective of this experiment is to compare the performance of the native post-quantum key exchange (KEX) algorithms available in OpenSSH 10.0p2.

Unlike the previous experiment, which validated the negotiation of hybrid post-quantum algorithms, this experiment focuses on measuring the execution time required to establish SSH sessions using different key exchange methods under identical laboratory conditions.

The benchmark provides a baseline for evaluating the computational overhead introduced by the available post-quantum hybrid algorithms.

---

## Background

Since OpenSSH 10.x includes native support for post-quantum hybrid key exchange algorithms, it is possible to compare them directly against traditional elliptic curve Diffie-Hellman without requiring external libraries.

The algorithms evaluated are:

- `curve25519-sha256`
- `sntrup761x25519-sha512@openssh.com`
- `mlkem768x25519-sha256`

All measurements were performed using the same client, server, operating system, OpenSSL version and OpenSSH build in order to isolate the impact of the key exchange algorithm.

---

## Laboratory Environment

### Host

- Ubuntu 24.04 LTS
- Docker Engine
- Docker Compose

### Client

- Ubuntu 24.04
- OpenSSH 10.0p2 (compiled from source)
- OpenSSL 3.0.13

### Server

- Ubuntu 24.04
- OpenSSH 10.0p2 (compiled from source)
- OpenSSL 3.0.13

## Version decision (2026-12-14)

- Component: OpenSSH
- Version: 10.0p2
- Source: official tarball (https://cdn.openbsd.org/pub/OpenBSD/OpenSSH/portable/openssh-10.0p2.tar.gz)
- Reason: same compiled version as Labs 002 and 003, so this benchmark characterizes exactly the build those labs validated.
- Resolved inconsistency: both Dockerfiles previously downloaded `openssh-10.0p1.tar.gz` while this document declared 10.0p2. Note also that `openssh-10.0p2.tar.gz` extracts to an `openssh-10.0p1/` directory (upstream naming quirk; the sources inside report `OpenSSH_10.0p2`), so the Dockerfiles enter it with a glob (`cd openssh-*`).

---

## Experiment Architecture

The laboratory consists of two Docker containers connected through an isolated bridge network.

```
+--------------------+
|      Client        |
| OpenSSH 10.0p2     |
| benchmark-kex.sh   |
+---------+----------+
          |
          |
     Docker network
          |
+---------+----------+
|      Server        |
| OpenSSH 10.0p2     |
+--------------------+
```

Authentication uses the shared ED25519 lab key pair generated locally by `scripts/generate-keys.sh`: the private key is mounted into the client and the public key (as `authorized_keys`) into the server.

---

## Methodology

For each supported key exchange algorithm:

1. Force the desired KEX algorithm using the OpenSSH client option:

```
-o KexAlgorithms=<algorithm>
```

2. Disable password authentication.

3. Authenticate using the ED25519 key pair.

4. Execute multiple SSH connections. The measured time covers the
   whole `ssh` invocation — process start-up, TCP connection, key
   exchange, public-key authentication, the remote `true` command and
   process exit — not the key-exchange cryptography alone. Everything
   except the key exchange is identical across algorithms, so
   differences between them isolate the key-exchange cost; absolute
   values, however, are connection-establishment times, not pure KEX
   times.

5. Measure the elapsed wall-clock time for every connection, store the
   measurements in CSV format, and record `OK`/`FAIL` per connection.

Two methodology details protect the comparison:

- **Warm-up:** a few connections per algorithm run first and are
  discarded, so cold caches and first-process effects do not become
  samples.
- **Interleaving:** algorithms are measured round by round (classical,
  SNTRUP, ML-KEM, classical, …) rather than in one block each, so slow
  drift in machine load affects all three roughly equally instead of
  favouring whichever algorithm happened to run first.

The server runs with `LogLevel INFO` (Lab 003 used `DEBUG3` to observe
negotiation). Verbose per-connection logging is itself work the server
does during the measured window; keeping it out avoids perturbing the
timings.

Host-key checking is disabled inside the benchmark
(`StrictHostKeyChecking=no`, `UserKnownHostsFile=/dev/null`) purely so
that an interactive prompt or a stale `known_hosts` entry cannot abort
or skew an automated run of 150+ connections. This is acceptable only
inside this isolated lab network and must never be copied to real use.

---

## Automation

Two scripts were developed as part of this experiment.

### benchmark-kex.sh

Runs repeated SSH connections for every compared key exchange algorithm (interleaved round by round, after discarded warm-up connections; the numeric argument is the number of measured iterations per algorithm, default 50) and stores the raw measurements in:

```
results/raw/
```

Generated file format:

```
timestamp,algorithm,iteration,time_seconds,status
```

---

### analyze-results.py

Processes the latest benchmark CSV file (or a CSV given as an argument) and generates:

```
results/processed/summary.csv
results/processed/summary.md
```

The script computes, per algorithm:

- Number of samples and number of failed connections (`failures`;
  failed connections are excluded from the statistics but counted, so
  an algorithm whose connections all failed appears with zero samples
  instead of disappearing from the summary)
- Mean execution time
- Median
- Standard deviation
- Minimum value
- Maximum value

---

## Execution

From `labs/004-kex-benchmark/`, generate the shared lab keys first
(once; the container entrypoints copy them at start-up):

```bash
../../scripts/generate-keys.sh
```

Build and start the laboratory (the first build compiles OpenSSH
10.0p2 twice, once per image):

```bash
docker compose up -d --build
```

Run the benchmark inside the client container (the argument is the
number of measured iterations per algorithm; default 50):

```bash
docker compose exec client bash

/scripts/benchmark-kex.sh 50
```

Exit the container and generate the statistical summary **on the host**:

```bash
python3 scripts/analyze-results.py
```

Raw CSVs accumulate under `results/raw/`; each analysis overwrites
`results/processed/summary.csv` and `summary.md`, so copy them aside if
you want to keep several runs side by side.

---

## Example Results

Example output generated during the validation of this experiment:

| Algorithm | Mean (s) | Median (s) | StdDev |
|-----------|---------:|-----------:|--------:|
| curve25519-sha256 | 0.144132 | 0.144006 | 0.001332 |
| mlkem768x25519-sha256 | 0.144881 | 0.144756 | 0.001029 |
| sntrup761x25519-sha512@openssh.com | 0.219083 | 0.221737 | 0.006677 |

These values are provided only as an example obtained in the laboratory environment used during development; the table is an excerpt (mean/median/standard deviation) of the full generated summary, which also reports samples, failures, minimum and maximum per algorithm. Treat them as an order of magnitude, not as a result to reproduce exactly: actual timings vary with hardware, virtualization overhead and system load at run time — which is precisely why this lab ships the measurement scripts rather than relying on someone else's numbers.

---

## Observations

The benchmark successfully demonstrates that OpenSSH allows deterministic selection of individual key exchange algorithms.

The measurement workflow is fully automated and reproducible.

Separating raw benchmark data from processed statistical summaries keeps the evidence (timestamped CSVs) independent of any particular statistic computed from it.

---

## Conclusions

This experiment establishes a reusable benchmarking framework for evaluating native OpenSSH key exchange algorithms: forced algorithm selection, interleaved measurement rounds with discarded warm-up, per-connection raw data with explicit success/failure status, and a statistical summary that cannot silently hide failed connections.

In the example development run above, the ML-KEM hybrid's connection time was indistinguishable from classical X25519 at this measurement scale, while the SNTRUP761 hybrid was clearly slower. Your numbers will differ in detail — the reusable result of this lab is the measurement procedure and the raw data it produces on your hardware, not any particular row of the example table.

---

## Deliverables

The experiment produces:

- Docker laboratory
- Automated benchmark script
- Automated statistical analysis script
- Raw benchmark results (generated during execution)
- Processed statistical summaries
- Complete experiment documentation

---

## References

- OpenSSH 10.0 Release Notes
- NIST Post-Quantum Cryptography Standardization
- FIPS 203 – Module-Lattice-Based Key-Encapsulation Mechanism (ML-KEM)
