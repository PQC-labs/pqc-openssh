# Lab 004 – Native PQC Key Exchange Benchmark

## Objective

Measure and compare SSH connection establishment times for three key
exchange algorithms — classical `curve25519-sha256`, hybrid
`sntrup761x25519-sha512@openssh.com` and hybrid
`mlkem768x25519-sha256` — using an OpenSSH 10.0p2 client and server
compiled from source, over many repeated connections, and summarize the
results statistically.

This lab builds on Lab 003 (both ends compiled, algorithm negotiation
observed and forced) and Lab 001's `LogLevel INFO` server policy: here
the point is not to watch one handshake, but to measure many of them
repeatably. Note that the timer covers the whole `ssh` invocation
(process start-up, TCP, key exchange, authentication, remote `true`,
exit) — everything except the key exchange is identical across
algorithms, so differences isolate the key-exchange cost.

## Laboratory architecture

```
Client Container
        │
        │ SSH (with N connections per algorithm,
        │      interleaved round by round)
        ▼
Server
```

## Directory layout

```
├── client
│   ├── Dockerfile
│   └── entrypoint.sh
├── docker-compose.yml
├── README.md
├── results
│   ├── plots        (reserved, currently unused)
│   ├── processed    (summary.csv / summary.md, generated)
│   └── raw          (kex-benchmark-<timestamp>.csv, generated)
├── scripts
│   ├── analyze-results.py
│   └── benchmark-kex.sh
└── server
    ├── Dockerfile
    ├── entrypoint.sh
    └── sshd_config
```

The client mounts `./scripts` read-only at `/scripts` and `./results`
read-write at `/results`, so raw results land directly on the host
filesystem under `results/raw/`.

## Build and start

From this directory, generate the shared lab SSH keys first (once; the
container entrypoints copy them at start-up, so they must exist before
`up`):

```bash
../../scripts/generate-keys.sh
```

Build and start (the first build compiles OpenSSH 10.0p2 twice, once per
image, so it takes a few minutes):

```bash
docker compose up -d --build
```

The server is also published on host port **2224** (container port 22),
distinct from Labs 001–003, so all labs can coexist.

## Execute benchmark

Run it inside the client container (as root; the script uses the key
copied to `/home/researcher/.ssh/id_ed25519` by the client entrypoint).
The argument is the number of **measured iterations per algorithm**
(default 50). A few warm-up connections per algorithm run first and are
discarded:

```bash
docker compose exec client bash
/scripts/benchmark-kex.sh 50
```

Algorithms are measured interleaved, round by round, to reduce bias from
slow drift in machine load. Each sample is appended immediately to
`results/raw/kex-benchmark-<timestamp>.csv` on the host, so a stopped
run still keeps the samples taken so far.

## Analyze results

Exit the container and run the analyzer **on the host**, from this
directory:

```bash
python3 scripts/analyze-results.py
```

It processes the most recent raw CSV (or the file given as an argument,
e.g. `python3 scripts/analyze-results.py results/raw/kex-benchmark-20261214-120000.csv`)
and writes `results/processed/summary.csv` and
`results/processed/summary.md` — note that each run overwrites the
previous summary, while raw CSVs are kept (copy a summary aside if you
want to compare runs). Failed connections (`FAIL` rows) are excluded
from the statistics but counted in a `failures` column, so an algorithm
whose connections all failed shows up with zero samples instead of
vanishing.

## Generated files

- `results/raw/kex-benchmark-<timestamp>.csv` — one row per connection:
  `timestamp,algorithm,iteration,time_seconds,status`
- `results/processed/summary.csv` / `summary.md` — per-algorithm samples,
  failures, mean, median, standard deviation, min and max

Both are git-ignored (except the `.gitkeep` placeholders): they are
output of *your* run on *your* hardware, not checked into the repo.

## Algorithms compared

```
curve25519-sha256
sntrup761x25519-sha512@openssh.com
mlkem768x25519-sha256
```

## Cleanup

```bash
docker compose down
```

## Related Documentation

- Repository README
- `docs/labs/004-kex-benchmark/README_004-kex-benchmark.md`
- `docs/labs/004-kex-benchmark/Exercises_004-kex-benchmark.md`

---

## Status

✅ Completed
