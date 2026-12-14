#!/usr/bin/env python3

"""
Analyze OpenSSH KEX benchmark results.

Reads a benchmark CSV from results/raw (the most recent one, or the file
given as an optional command-line argument) and generates:

    results/processed/summary.csv
    results/processed/summary.md

Only rows with status OK contribute times to the statistics, but FAIL
rows are counted and reported: an algorithm whose connections all failed
must show up in the summary (with zero samples), not silently disappear.
"""

import csv
import statistics
import sys
from collections import defaultdict
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent.parent

RAW_DIR = BASE_DIR / "results" / "raw"
PROCESSED_DIR = BASE_DIR / "results" / "processed"

PROCESSED_DIR.mkdir(parents=True, exist_ok=True)

if len(sys.argv) > 2:
    raise SystemExit(f"Usage: {sys.argv[0]} [path-to-benchmark-csv]")

if len(sys.argv) == 2:
    input_file = Path(sys.argv[1])
    if not input_file.exists():
        raise SystemExit(f"Benchmark CSV not found: {input_file}")
else:
    csv_files = sorted(RAW_DIR.glob("kex-benchmark-*.csv"))
    if not csv_files:
        raise SystemExit("No benchmark CSV files found in results/raw")
    input_file = csv_files[-1]

print(f"Reading: {input_file.name}")

results = defaultdict(list)
failures = defaultdict(int)
algorithms = []

with input_file.open() as f:
    reader = csv.DictReader(f)

    for row in reader:
        alg = row["algorithm"]
        if alg not in algorithms:
            algorithms.append(alg)

        if row["status"] != "OK":
            failures[alg] += 1
            continue

        results[alg].append(float(row["time_seconds"]))

for alg in algorithms:
    if failures[alg]:
        print(f"WARNING: {alg} had {failures[alg]} failed connection(s); "
              "they are excluded from the statistics but counted below.")

if not any(results[alg] for alg in algorithms):
    print("WARNING: no successful (OK) samples in this file; "
          "the summary will contain no statistics.")


def stats(values):
    """Return (mean, median, stdev, min, max) formatted, or blanks if empty."""
    if not values:
        return ("", "", "", "", "")
    stdev = statistics.stdev(values) if len(values) > 1 else 0.0
    return (
        f"{statistics.mean(values):.6f}",
        f"{statistics.median(values):.6f}",
        f"{stdev:.6f}",
        f"{min(values):.6f}",
        f"{max(values):.6f}",
    )


summary_csv = PROCESSED_DIR / "summary.csv"

with summary_csv.open("w", newline="") as f:
    writer = csv.writer(f)

    writer.writerow([
        "algorithm",
        "samples",
        "failures",
        "mean",
        "median",
        "stdev",
        "min",
        "max",
    ])

    for alg in sorted(algorithms):
        mean, median, stdev, minimum, maximum = stats(results[alg])
        writer.writerow([
            alg,
            len(results[alg]),
            failures[alg],
            mean,
            median,
            stdev,
            minimum,
            maximum,
        ])

summary_md = PROCESSED_DIR / "summary.md"

with summary_md.open("w") as f:
    f.write("# KEX Benchmark Summary\n\n")
    f.write(f"Source file: `{input_file.name}`\n\n")

    f.write("| Algorithm | Samples | Failures | Mean (s) | Median (s) | StdDev | Min | Max |\n")
    f.write("|-----------|--------:|---------:|---------:|-----------:|-------:|----:|----:|\n")

    for alg in sorted(algorithms):
        mean, median, stdev, minimum, maximum = stats(results[alg])
        f.write(
            f"| {alg} | "
            f"{len(results[alg])} | "
            f"{failures[alg]} | "
            f"{mean} | "
            f"{median} | "
            f"{stdev} | "
            f"{minimum} | "
            f"{maximum} |\n"
        )

print()
print("Summary written to:")
print(f"  {summary_csv}")
print(f"  {summary_md}")
