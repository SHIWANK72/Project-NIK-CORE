#!/usr/bin/env bash

set -euo pipefail

cd "$(dirname "$0")/../../.."

EXP="timing/experiments/buffering"

ROOT="build/experiments/buffering"

mkdir -p "$ROOT"

PDK="${PDK:-sky130A}"

if [[ "$PDK" != "sky130A" ]]; then
    echo "This experiment requires sky130A"
    exit 1
fi

: "${PDK_ROOT:?Set PDK_ROOT before running the experiment}"

CELL_ROOT="$PDK_ROOT/$PDK/libs.ref/sky130_fd_sc_hd"

export LIB_DIR="${LIB_DIR:-$CELL_ROOT/lib}"

export LIB_TT="${LIB_TT:-$LIB_DIR/sky130_fd_sc_hd__tt_025C_1v80.lib}"

export LIB_SS="${LIB_SS:-$LIB_DIR/sky130_fd_sc_hd__ss_100C_1v60.lib}"

export LIB_FF="${LIB_FF:-$LIB_DIR/sky130_fd_sc_hd__ff_n40C_1v95.lib}"

export CELL_MODELS="${CELL_MODELS:-$CELL_ROOT/verilog}"

echo "========== ENVIRONMENT VALIDATION =========="

for TOOL in yosys iverilog vvp python3 docker
do
    command -v "$TOOL" >/dev/null
    echo "$TOOL available"
done

for FILE in \
    "$LIB_TT" \
    "$LIB_SS" \
    "$LIB_FF" \
    "$CELL_MODELS/primitives.v" \
    "$CELL_MODELS/sky130_fd_sc_hd.v"
do
    test -s "$FILE"
    echo "Verified: $(basename "$FILE")"
done

echo "========== REFERENCE NETLIST =========="

cmp \
    synthesis/netlist/nik-core-sky130.v \
    build/synthesis/nik-core-sky130.v

echo "Reference netlist matched"

echo "========== BASELINE CHECKSUM =========="

if [[ -s "$ROOT/baseline.sha256" ]]; then

    sha256sum -c "$ROOT/baseline.sha256" --quiet

    echo "Existing baseline verified"

else

    sha256sum \
        build/synthesis/nik-core-sky130.v \
        synthesis/netlist/nik-core-sky130.v \
        timing/constraints/interface.sdc \
        timing/scripts/sta.tcl \
        timing/scripts/interface-checks.tcl \
        scripts/run-sta.sh \
        > "$ROOT/baseline.sha256"

    sha256sum -c "$ROOT/baseline.sha256" --quiet

    echo "Baseline manifest generated"

fi

echo "========== BUFFER GENERATION =========="

python3 "$EXP/generate.py" \
    2>&1 | tee "$ROOT/generation.log"

echo "========== MULTI-CORNER STA =========="

bash "$EXP/run.sh" \
    2>&1 | tee "$ROOT/experiment.log"

echo "========== STRUCTURAL VERIFICATION =========="

python3 "$EXP/verify-structure.py" \
    2>&1 | tee "$ROOT/structural-verification.log"

echo "========== RESULTS EXTRACTION =========="

python3 "$EXP/analyze.py" \
    2>&1 | tee "$ROOT/analysis.log"

echo "========== CELL FORMAL VERIFICATION =========="

bash "$EXP/prove-cells.sh" \
    2>&1 | tee "$ROOT/formal-summary.log"

echo "========== GATE LEVEL SIMULATION =========="

bash "$EXP/run-gls.sh" \
    2>&1 | tee "$ROOT/gls-summary.log"

echo "========== FINAL VALIDATION =========="

test -s "$ROOT/results.csv"
test -s "$ROOT/summary.csv"

test "$(wc -l < "$ROOT/results.csv")" -eq 25

test "$(wc -l < "$ROOT/summary.csv")" -eq 9

sha256sum -c "$ROOT/baseline.sha256" --quiet

grep -q "Total comparisons passed: 6160" \
    "$ROOT/gls-summary.log"

grep -q "Successful corner proofs: 3" \
    "$ROOT/formal-summary.log"

grep -q "BUFFER STRUCTURAL EQUIVALENCE PASSED" \
    "$ROOT/structural-verification.log"

echo "========================================"
echo "NIK-CORE BUFFER INSERTION EXPERIMENT"
echo "========================================"

echo "Configurations: 8"
echo "STA reports: 24"
echo "GLS comparisons passed: 6160"
echo "Cell SAT proofs passed: 3"

grep -E "Passing configurations|Minimum-area|Maximum-setup" \
    "$ROOT/analysis.log"

echo "Results: $ROOT/results.csv"
echo "Summary: $ROOT/summary.csv"

echo "BUFFERING EXPERIMENT COMPLETED"
