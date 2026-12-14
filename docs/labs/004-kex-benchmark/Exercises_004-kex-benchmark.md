# Exercises – Lab 004

These exercises say what a *measurement* is, and are not a repetition of
the negotiation exercises of Labs 002 and 003. There, a single handshake
was observed and forced algorithms were checked one by one. Here, the
same forced algorithms are measured many times, and the work is in
reading the raw data and the statistics honestly: what is being timed,
what was discarded and why, how failures are accounted for, and how
much a second run agrees with the first.

## Prerequisites

From the repository root, generate the shared lab keys once:

```bash
./scripts/generate-keys.sh
```

Then start the laboratory from `labs/004-kex-benchmark/`:

```bash
cd labs/004-kex-benchmark
docker compose up -d --build
```

(The first build compiles OpenSSH 10.0p2 twice — client and server
images — so it takes a few minutes. The server is also published on
host port 2224, distinct from Labs 001–003.)

Command contexts used below:

- **Host** commands run in your terminal inside `labs/004-kex-benchmark/`.
- **Client** commands run inside the client container:
  `docker compose exec client bash` (root shell; type `exit` to return
  to the host). The benchmark script lives at `/scripts/benchmark-kex.sh`
  there, and writes to `/results/raw/`, which is the host's
  `results/raw/` directory mounted read-write.
- The analyzer always runs **on the host**, never inside the container.

As a sanity check before measuring, both ends must report the compiled
version (see Lab 003 if you need the background):

```bash
docker compose exec client /opt/openssh/bin/ssh -V
docker compose exec server /opt/openssh/sbin/sshd -V
```

Expected on both: `OpenSSH_10.0p2, OpenSSL 3.0.13 ...`.

## Exercise 1 – Read the measuring instrument before measuring

On the host, read the benchmark script:

```bash
sed -n '1,120p' scripts/benchmark-kex.sh
```

Answer for yourself (and note the answers before running anything):

1. Which three algorithms are measured, and in which order?
2. What exactly does the timer cover — where are `START`/`END` taken
   relative to the `ssh` invocation?
3. How are the connections ordered across a run, and what happens
   before the first recorded sample?
4. Why is host-key checking disabled, and what would go wrong (in this
   lab) if it were not?
5. What happens to the CSV if the server dies halfway through a run?

Expected: the timer wraps the whole `ssh` invocation (process start-up,
TCP, key exchange, authentication, remote `true`, exit) — it measures
*connection establishment*, not pure key-exchange cryptography. Three
warm-up connections per algorithm run first and are discarded.
Algorithms are interleaved round by round. Each row is appended to the
CSV as soon as it is measured, with an `OK`/`FAIL` status, so an
interrupted run keeps the samples taken so far.

## Exercise 2 – A small smoke run, end to end

Measure just 5 iterations per algorithm:

```bash
docker compose exec client bash
/scripts/benchmark-kex.sh 5
exit
```

Back on the host, identify the raw file and inspect it:

```bash
LATEST=$(ls -t results/raw/kex-benchmark-*.csv | head -1)
echo "$LATEST"
head -10 "$LATEST"
wc -l "$LATEST"
```

Expected: 16 lines (1 header + 15 measured rows: 5 per algorithm;
warm-up connections are not recorded). The rows cycle
`curve25519-sha256`, `sntrup761x25519-sha512@openssh.com`,
`mlkem768x25519-sha256`, `curve25519-sha256`, … and the `iteration`
column stays constant within each round of three — the interleaving
from Exercise 1, visible in the data.

Now analyze it:

```bash
python3 scripts/analyze-results.py
cat results/processed/summary.md
```

Expected: one row per algorithm with `Samples = 5` and `Failures = 0`.
Keep this file name in mind: the next run creates a newer CSV, and the
analyzer without arguments always picks the most recent one.

## Exercise 3 – A measured run: 50 iterations per algorithm

Run the default-sized benchmark (50 measured iterations per algorithm,
plus 9 discarded warm-up connections):

```bash
docker compose exec client bash
/scripts/benchmark-kex.sh 50
exit
```

Verify the raw data before trusting any statistic:

```bash
LATEST=$(ls -t results/raw/kex-benchmark-*.csv | head -1)
awk -F, 'NR>1 {c[$2]++; if ($5=="FAIL") f[$2]++}
         END {for (a in c) printf "%s samples=%d failures=%d\n", a, c[a], f[a]+0}' "$LATEST"
python3 scripts/analyze-results.py
cat results/processed/summary.md
```

Expected: 50 samples per algorithm, 0 failures. If you ever see
`failures > 0`, stop and investigate before interpreting timings: a
mean computed over a subset of successful connections is not comparable
to one over all connections.

## Exercise 4 – Reading the summary like a scientist

Look at `results/processed/summary.md` (and `summary.csv`) from
Exercise 3 and answer:

1. Do the **mean** and **median** rankings of the three algorithms
   agree? Where they differ, which one do you trust more, and why?
2. How large is the spread within an algorithm? Compute the relative
   standard deviation per algorithm:

   ```bash
   awk -F, 'NR>1 {printf "%s stdev/mean = %.1f%%\n", $1, 100*$6/$4}' \
       results/processed/summary.csv
   ```

3. What do `min` and `max` add that mean/stdev do not? (Think about a
   single slow connection — a scheduling hiccup, a noisy neighbour —
   in 50.)

Expected: mean and median should tell the same story when the
distribution is well behaved; a large `max` next to a small stdev
usually means one outlier. The summary is the beginning of the
analysis, not the end of it.

## Exercise 5 – Overhead relative to the classical baseline

Absolute connection times include process start-up, TCP and
authentication, which are identical for every algorithm. The
interesting question is the *relative* overhead of each PQC hybrid
over classical `curve25519-sha256`:

```bash
awk -F, 'NR==2 {base=$4; baseMed=$5}
         NR>1 {printf "%s overhead vs curve25519: %+.1f%% (mean), %+.1f%% (median)\n", $1, 100*($4-base)/base, 100*($5-baseMed)/baseMed}' \
    results/processed/summary.csv
```

(The first data row of `summary.csv` is `curve25519-sha256`, since the
analyzer sorts algorithm names alphabetically.)

Expected: compute the percentages from your own Exercise 3 summary and
write down the conclusion in one sentence, e.g. "the ML-KEM hybrid costs
about X% over classical connection establishment on this machine, the
SNTRUP761 hybrid about Y%". Then add the caveat yourself: because the
timer includes everything else `ssh` does, these percentages are
*connection-establishment* overheads; the pure key-exchange share is
larger than the percentages suggest, and cannot be isolated with this
script alone.

## Exercise 6 – Repeatability: does a second run agree with the first?

The analyzer overwrites `summary.csv`/`summary.md` on every run, while
raw CSVs accumulate. Preserve the first summary, run again, and compare:

```bash
cp results/processed/summary.csv results/processed/summary-run1.csv
cp results/processed/summary.md  results/processed/summary-run1.md

docker compose exec client bash
/scripts/benchmark-kex.sh 50
exit

python3 scripts/analyze-results.py
diff results/processed/summary-run1.md results/processed/summary.md || true
```

Answer:

1. Is the algorithm ranking the same in both runs?
2. Compare the *change in the means between runs* with the *standard
   deviation within a run* (Exercise 4). Which is bigger, and what does
   that tell you about how many digits of the mean are meaningful?
3. If a run-to-run shift is comparable to the differences between
   algorithms, what size of claimed "overhead" in Exercise 5 would you
   refuse to believe?

Expected: rankings of clearly separated algorithms (typically the
SNTRUP761 hybrid) are stable; small differences between close
algorithms can swap between runs. That is not a failure of the lab — it
is the empirical noise floor of the measurement, and noticing it is
part of the exercise.

## Exercise 7 (advanced) – Failure accounting, without breaking anything

The analyzer excludes `FAIL` rows from the statistics but counts them.
Verify that behaviour on a synthetic file (this does not touch the
running containers):

```bash
cat > /tmp/fail-test.csv <<'EOF'
timestamp,algorithm,iteration,time_seconds,status
2026-12-14T12:00:00,curve25519-sha256,1,0.150000,OK
2026-12-14T12:00:01,mlkem768x25519-sha256,1,5.000000,FAIL
2026-12-14T12:00:02,mlkem768x25519-sha256,2,5.000000,FAIL
EOF
python3 scripts/analyze-results.py /tmp/fail-test.csv
cat results/processed/summary.md
```

Expected: a warning on stderr/stdout about the 2 failures, and a
summary where `mlkem768x25519-sha256` still appears with
`Samples = 0`, `Failures = 2` and blank statistics — instead of
silently vanishing, which is what a naive "skip non-OK rows" analyzer
would do. An algorithm that always fails has *no* timing, and the
summary must say so.

Restore the summary of your real latest run afterwards:

```bash
python3 scripts/analyze-results.py
```

## Exercise 8 – Write the conclusion, then clean up

In your own words (a few lines in a scratch note — not committed),
answer:

1. What exactly did you measure, and what did you *not* measure?
2. Which choices in the script (warm-up, interleaving, `LogLevel INFO`
   on the server, disabled host-key checking) protect the comparison,
   and what would each omission do to the numbers?
3. What is your one-sentence overhead conclusion from Exercise 5, with
   the noise caveat from Exercise 6 attached?

Then stop the laboratory and confirm that your generated results are
not tracked by Git (they are ignored; only the `.gitkeep` placeholders
in `results/{raw,processed,plots}` are):

```bash
docker compose down
git status --short
```

Expected: `git status` shows no new files under `results/` — the raw
CSVs and summaries are output of your run on your hardware, kept
locally, while the repository tracks the scripts that reproduce them.

Note: `results/plots/` exists as a placeholder (`.gitkeep`) but no
script currently writes plots into it. Producing a box plot from the
raw CSV is a good follow-up exercise once you are comfortable reading
the summary tables.
