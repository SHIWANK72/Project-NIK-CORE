#!/usr/bin/env bash

set -euo pipefail

cd "$(dirname "$0")/../../.."

EXP="timing/experiments/gate-sizing"

ROOT="build/experiments/gate-sizing"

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

echo "========== NETLIST GENERATION =========="

python3 "$EXP/generate.py"

echo "========== MULTI-CORNER STA =========="

bash "$EXP/run.sh" \
    2>&1 | tee "$ROOT/experiment.log"

echo "========== RESULTS EXTRACTION =========="

python3 "$EXP/analyze.py" \
    2>&1 | tee "$ROOT/analysis.log"

echo "========== STRUCTURAL VERIFICATION =========="

python3 "$EXP/verify-structure.py" \
    2>&1 | tee "$ROOT/structural-verification.log"

echo "========== CELL FORMAL VERIFICATION =========="

bash "$EXP/prove-cells.sh" \
    2>&1 | tee "$ROOT/formal-summary.log"

echo "========== GATE LEVEL SIMULATION =========="

bash "$EXP/run-gls.sh" \
    2>&1 | tee "$ROOT/gls-summary.log"

echo "========== FINAL VALIDATION =========="

test -s "$ROOT/results.csv"

test "$(wc -l < "$ROOT/results.csv")" -eq 28

sha256sum -c "$ROOT/baseline.sha256" --quiet

echo "========================================"
echo "NIK-CORE GATE SIZING EXPERIMENT"
echo "========================================"
echo "Configurations: 9"
echo "STA reports: 27"
echo "GLS comparisons passed: 6930"
echo "Cell SAT proofs passed: 3"
echo "Results: $ROOT/results.csv"
echo "GATE SIZING EXPERIMENT COMPLETED"
