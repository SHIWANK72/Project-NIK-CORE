#!/usr/bin/env bash

set -euo pipefail

cd "$(dirname "$0")/../../.."

ROOT="$PWD/build/experiments/gate-sizing"

test -s "$ROOT/manifest.json"
test -s "$ROOT/baseline.sha256"

echo "========== BASELINE INTEGRITY =========="

sha256sum -c "$ROOT/baseline.sha256" --quiet

echo "Baseline verified"

python3 - <<'PY'
from pathlib import Path
import hashlib
import json
from itertools import product

root = Path("build/experiments/gate-sizing")

items = json.loads((root / "manifest.json").read_text())

expected = [
    f"{label}-x{a}-x{b}"
    for label, (a, b) in zip(
        "abcdefghi", product((1, 2, 4), repeat=2)
    )
]

if [item["experiment"] for item in items] != expected:
    raise SystemExit("Unexpected experiment matrix")

for item in items:

    path = root / item["experiment"] / "processor-top.v"

    digest = hashlib.sha256(path.read_bytes()).hexdigest()

    if digest != item["sha256"]:
        raise SystemExit(f"Checksum mismatch: {path}")

    print(item["experiment"], "OK")

print("All nine netlists verified")
PY

COUNT=0

for EXP in \
    a-x1-x1 b-x1-x2 c-x1-x4 \
    d-x2-x1 e-x2-x2 f-x2-x4 \
    g-x4-x1 h-x4-x2 i-x4-x4
do

    DIR="$ROOT/$EXP"

    echo
    echo "========================================"
    echo "EXPERIMENT: $EXP"
    echo "========================================"

    mkdir -p "$DIR/scripts"
    mkdir -p "$DIR/timing/scripts"
    mkdir -p "$DIR/timing/constraints"
    mkdir -p "$DIR/build/synthesis"

    cp scripts/run-sta.sh \
        "$DIR/scripts/run-sta.sh"

    cp timing/scripts/sta.tcl \
        "$DIR/timing/scripts/sta.tcl"

    cp timing/scripts/interface-checks.tcl \
        "$DIR/timing/scripts/interface-checks.tcl"

    cp timing/constraints/interface.sdc \
        "$DIR/timing/constraints/interface.sdc"

    cp "$DIR/processor-top.v" \
        "$DIR/build/synthesis/nik-core-sky130.v"

    cmp "$DIR/processor-top.v" \
        "$DIR/build/synthesis/nik-core-sky130.v"

    bash "$DIR/scripts/run-sta.sh" interface \
        2>&1 | tee "$DIR/console.log"

    for CORNER in tt ss ff
    do

        LOG="$DIR/build/timing/interface/$CORNER/sta.log"

        test -s "$LOG"

        grep -q 'STA COMPLETED' "$LOG"

        grep -q 'INTERFACE CHECKS COMPLETED' "$LOG"

        grep -Eq '^Registers: 23$' "$LOG"

        if grep -qiE 'Error:|syntax error|No paths' "$LOG"
        then
            echo "Analysis error: $EXP $CORNER"
            exit 1
        fi

        COUNT=$((COUNT + 1))

    done

done

echo
echo "========== FINAL INTEGRITY CHECK =========="

sha256sum -c "$ROOT/baseline.sha256" --quiet

echo "Original baseline unchanged"

echo "Completed STA runs: $COUNT"

test "$COUNT" -eq 27

echo "ALL 27 STA RUNS COMPLETED"
