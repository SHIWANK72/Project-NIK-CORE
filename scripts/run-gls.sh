#!/usr/bin/env bash

set -euo pipefail

cd "$(dirname "$0")/.."

mkdir -p build/gls waveforms/gls

if [[ -z "${CELL_MODELS:-}" ]]; then
    CELL_MODELS="${PDK_ROOT:?Set PDK_ROOT or CELL_MODELS}/${PDK:-sky130A}/libs.ref/sky130_fd_sc_hd/verilog"
fi

test -s "$CELL_MODELS/primitives.v"
test -s "$CELL_MODELS/sky130_fd_sc_hd.v"
test -s build/synthesis/nik-core-sky130.v

python3 scripts/prepare-gls.py

echo "Compiling gate-level simulation"

iverilog -g2012 \
    -DFUNCTIONAL \
    -DUNIT_DELAY= \
    -s tb_rtl_vs_gate \
    -o build/gls/rtl-vs-gate.vvp \
    verification/gls/tb-rtl-vs-gate.sv \
    rtl/*.v \
    build/gls/processor-top-gate.v \
    "$CELL_MODELS/primitives.v" \
    "$CELL_MODELS/sky130_fd_sc_hd.v" \
    2>&1 | tee build/gls/compile.log

echo "Running gate-level simulation"

vvp build/gls/rtl-vs-gate.vvp \
    2>&1 | tee build/gls/simulation.log

LOG="build/gls/simulation.log"

grep -Eq 'Passed[[:space:]]*:[[:space:]]*770$' "$LOG"

grep -Eq 'Failed[[:space:]]*:[[:space:]]*0$' "$LOG"

grep -Eq 'FINAL STATUS[[:space:]]*:[[:space:]]*PASS' "$LOG"

test -s waveforms/gls/rtl_vs_gate.vcd

echo "Gate-level regression passed"
