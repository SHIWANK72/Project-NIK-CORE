#!/usr/bin/env bash

set -euo pipefail

cd "$(dirname "$0")/../../.."

REPO="$PWD"

ROOT="$REPO/build/experiments/gate-sizing"

MODELS="${CELL_MODELS:?CELL_MODELS missing}"

MODELS="$(realpath "$MODELS")"

test -s "$MODELS/primitives.v"
test -s "$MODELS/sky130_fd_sc_hd.v"

python3 timing/experiments/gate-sizing/verify-structure.py

COUNT=0
CHECKS=0

for EXP in \
    a-x1-x1 b-x1-x2 c-x1-x4 \
    d-x2-x1 e-x2-x2 f-x2-x4 \
    g-x4-x1 h-x4-x2 i-x4-x4
do

    DIR="$ROOT/$EXP"

    echo "========================================"
    echo "GLS EXPERIMENT: $EXP"
    echo "========================================"

    (
        cd "$DIR"

        mkdir -p build/gls waveforms/gls

        cmp processor-top.v \
            build/synthesis/nik-core-sky130.v

        python3 "$REPO/scripts/prepare-gls.py"

        if ! iverilog -g2012 \
            -DFUNCTIONAL \
            -DUNIT_DELAY= \
            -s tb_rtl_vs_gate \
            -o build/gls/rtl-vs-gate.vvp \
            "$REPO/verification/gls/tb-rtl-vs-gate.sv" \
            "$REPO"/rtl/*.v \
            build/gls/processor-top-gate.v \
            "$MODELS/primitives.v" \
            "$MODELS/sky130_fd_sc_hd.v" \
            > build/gls/compile.log 2>&1
        then
            tail -30 build/gls/compile.log
            exit 1
        fi

        if ! vvp build/gls/rtl-vs-gate.vvp \
            > build/gls/simulation.log 2>&1
        then
            tail -30 build/gls/simulation.log
            exit 1
        fi

        LOG="build/gls/simulation.log"

        tail -7 "$LOG"

        grep -Eq \
            '^Passed[[:space:]]*:[[:space:]]*770$' \
            "$LOG"

        grep -Eq \
            '^Failed[[:space:]]*:[[:space:]]*0$' \
            "$LOG"

        grep -Eq \
            '^FINAL STATUS[[:space:]]*:[[:space:]]*PASS$' \
            "$LOG"

        test -s waveforms/gls/rtl_vs_gate.vcd

        echo "$EXP GLS PASSED"
    )

    COUNT=$((COUNT + 1))

    CHECKS=$((CHECKS + 770))

done

echo "========================================"
echo "GATE SIZING GLS SUMMARY"
echo "========================================"

echo "Configurations passed: $COUNT"
echo "Total comparisons passed: $CHECKS"

test "$COUNT" -eq 9
test "$CHECKS" -eq 6930

echo "ALL GLS CONFIGURATIONS PASSED"
