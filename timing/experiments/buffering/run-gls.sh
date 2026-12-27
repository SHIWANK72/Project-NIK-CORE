#!/usr/bin/env bash

set -euo pipefail

cd "$(dirname "$0")/../../.."

REPO="$PWD"

ROOT="$REPO/build/experiments/buffering"

MODELS="$(realpath "${CELL_MODELS:?CELL_MODELS missing}")"

test -s "$MODELS/primitives.v"
test -s "$MODELS/sky130_fd_sc_hd.v"

COUNT=0
CHECKS=0

for EXP in \
    b0-reference \
    b1-output \
    b2-internal \
    b3-both \
    b4-fanout \
    b5-reset \
    b6-strength1 \
    b7-strength4
do

    DIR="$ROOT/$EXP"

    echo "========================================"
    echo "BUFFER GLS: $EXP"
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
echo "BUFFER GLS SUMMARY"
echo "========================================"

echo "Configurations passed: $COUNT"
echo "Total comparisons passed: $CHECKS"

test "$COUNT" -eq 8
test "$CHECKS" -eq 6160

echo "ALL BUFFER GLS CONFIGURATIONS PASSED"
