#!/usr/bin/env bash

set -euo pipefail

cd "$(dirname "$0")/../../.."

ROOT="$PWD/build/experiments/buffering"

BASELINE="$ROOT/baseline.sha256"

test -s "$ROOT/manifest.json"

echo "========== ORIGINAL INTEGRITY =========="

sha256sum -c "$BASELINE" --quiet


echo "Buffering baseline verified"

python3 - <<'PY'
from pathlib import Path
import hashlib
import json

root = Path("build/experiments/buffering")

items = json.loads(
    (root / "manifest.json").read_text()
)

expected = [
    "b0-reference",
    "b1-output",
    "b2-internal",
    "b3-both",
    "b4-fanout",
    "b5-reset",
    "b6-strength1",
    "b7-strength4"
]

if [i["experiment"] for i in items] != expected:
    raise SystemExit("Unexpected experiment matrix")

for item in items:

    name = item["experiment"]

    path = root / name / "processor-top.v"

    digest = hashlib.sha256(
        path.read_bytes()
    ).hexdigest()

    if digest != item["sha256"]:
        raise SystemExit(f"Checksum mismatch: {name}")

    print(name, "OK")

print("All eight netlists verified")
PY

COUNT=0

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

    echo
    echo "========================================"
    echo "BUFFER EXPERIMENT: $EXP"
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
            echo "STA error: $EXP $CORNER"
            exit 1
        fi

        COUNT=$((COUNT + 1))

    done

done

echo
echo "========== FINAL INTEGRITY CHECK =========="

sha256sum -c "$BASELINE" --quiet


echo "Original baseline unchanged"

echo "Completed STA runs: $COUNT"

test "$COUNT" -eq 24

echo "ALL 24 BUFFER STA RUNS COMPLETED"
