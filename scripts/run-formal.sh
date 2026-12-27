#!/usr/bin/env bash

set -euo pipefail

cd "$(dirname "$0")/.."

mkdir -p build/formal waveforms/formal

if [[ -z "${LIB:-}" ]]; then
    LIB="${PDK_ROOT:?Set PDK_ROOT or LIB}/${PDK:-sky130A}/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib"
fi

if [[ ! -s "$LIB" ]]; then
    echo "SKY130 Liberty file unavailable"
    exit 1
fi

ln -sfn "$(realpath "$LIB")" build/formal/sky130.lib

python3 scripts/prepare-gate.py

run_proof() {
    local name="$1"
    local expected="$2"
    local log="build/formal/${name}.log"

    echo "========================================"
    echo "Running ${name}"
    echo "========================================"

    if ! yosys -Q \
        -s "verification/formal/${name}.ys" \
        > "$log" 2>&1
    then
        tail -35 "$log"
        return 1
    fi

    local count

    count=$(grep -c \
        'SAT proof finished - no model found: SUCCESS!' \
        "$log" || true)

    echo "Successful proofs: $count"

    if [[ "$count" -ne "$expected" ]]; then
        echo "Unexpected proof count"
        tail -35 "$log"
        return 1
    fi

    grep -E 'SAT proof finished|problems\.' "$log"

    echo "${name}: PASS"
}

run_proof bounded-equivalence 2

run_proof state-invariant 2

echo "========================================"
echo "SELECTED FORMAL CHECKS PASSED"
echo "========================================"
