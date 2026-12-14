#!/usr/bin/env bash

set -euo pipefail

###############################################################################
# OpenSSH Native PQC Key Exchange Benchmark
#
# Measures the SSH connection establishment time for different
# Key Exchange algorithms.
#
# Methodology notes:
#   - The timer covers the whole ssh invocation: process start-up, TCP
#     connection, key exchange, public-key authentication, the remote
#     `true` command and process exit. It is NOT pure KEX crypto time;
#     everything except the KEX is (ideally) identical for every
#     algorithm, so differences isolate the key-exchange cost.
#   - Algorithms are interleaved round by round (round 1: curve, sntrup,
#     mlkem; round 2: ...) instead of measured in one block each, so that
#     slow drift in machine load affects all algorithms roughly equally
#     instead of favouring whichever ran first.
#   - A few warm-up connections per algorithm run first and are discarded
#     (they are not written to the CSV), so cold caches/processes do not
#     contaminate the samples.
#   - Host-key checking is disabled with UserKnownHostsFile=/dev/null.
#     This is a lab-only simplification: it prevents an interactive
#     prompt (or a stale known_hosts entry) from aborting or skewing a
#     150-connection automated run. Never do this outside the lab.
###############################################################################

ITERATIONS="${1:-50}"
WARMUP=3

if ! [[ "${ITERATIONS}" =~ ^[0-9]+$ ]] || [[ "${ITERATIONS}" -lt 1 ]]; then
    echo "Usage: $0 [iterations-per-algorithm]" >&2
    echo "       iterations must be a positive integer (default: 50)" >&2
    exit 1
fi

USER="researcher"
HOST="server"
KEY="/home/researcher/.ssh/id_ed25519"

RESULTS_DIR="/results/raw"
mkdir -p "${RESULTS_DIR}"

TIMESTAMP=$(date +"%Y%m%d-%H%M%S")
OUTPUT="${RESULTS_DIR}/kex-benchmark-${TIMESTAMP}.csv"

KEX_ALGORITHMS=(
    "curve25519-sha256"
    "sntrup761x25519-sha512@openssh.com"
    "mlkem768x25519-sha256"
)

# One timed connection; prints "elapsed status" (status is OK or FAIL)
measure_once() {
    local alg="$1"
    local start end

    start=$(date +%s.%N)

    if /opt/openssh/bin/ssh \
        -o BatchMode=yes \
        -o LogLevel=ERROR \
        -o StrictHostKeyChecking=no \
        -o UserKnownHostsFile=/dev/null \
        -o ConnectTimeout=5 \
        -o KexAlgorithms="${alg}" \
        -i "${KEY}" \
        "${USER}@${HOST}" \
        true >/dev/null 2>&1
    then
        end=$(date +%s.%N)
        awk "BEGIN {printf \"%.6f OK\", ${end}-${start}}"
    else
        end=$(date +%s.%N)
        awk "BEGIN {printf \"%.6f FAIL\", ${end}-${start}}"
    fi
}

echo "========================================================"
echo " OpenSSH Native PQC Key Exchange Benchmark"
echo "========================================================"
echo
echo "Target host : ${HOST}"
echo "User        : ${USER}"
echo "Iterations  : ${ITERATIONS} per algorithm (+${WARMUP} warm-up, discarded)"
echo "Order       : interleaved round by round"
echo "Output file : ${OUTPUT}"
echo

echo "timestamp,algorithm,iteration,time_seconds,status" > "${OUTPUT}"

# Warm-up (not recorded): absorb cold-start effects
echo "Warming up (${WARMUP} connections per algorithm, not recorded)..."
for ALG in "${KEX_ALGORITHMS[@]}"
do
    for ((w=1; w<=WARMUP; w++))
    do
        measure_once "${ALG}" >/dev/null || true
    done
done
echo "Warm-up done."
echo

# Measured rounds, interleaved across algorithms
for ((i=1; i<=ITERATIONS; i++))
do
    printf "\rRound %3d/%3d" "${i}" "${ITERATIONS}"

    for ALG in "${KEX_ALGORITHMS[@]}"
    do
        TS=$(date --iso-8601=seconds)

        read -r ELAPSED STATUS <<< "$(measure_once "${ALG}")"

        echo "${TS},${ALG},${i},${ELAPSED},${STATUS}" >> "${OUTPUT}"
    done
done

echo
echo
echo "========================================================"
echo "Benchmark completed."
echo
echo "Results written to:"
echo "  ${OUTPUT}"
echo "========================================================"
