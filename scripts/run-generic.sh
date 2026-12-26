#!/usr/bin/env bash

set -euo pipefail

cd "$(dirname "$0")/.."

mkdir -p build/synthesis

LOG="build/synthesis/generic.log"

echo "Running generic synthesis"

if ! yosys -Q \
    -s synthesis/scripts/generic.ys \
    > "$LOG" 2>&1
then
    tail -40 "$LOG"
    exit 1
fi

test -s build/synthesis/nik-core-generic.v
test -s build/synthesis/nik-core-generic.json

grep -E 'Number of cells:|problems\.' \
"$LOG" | tail -6

echo "Generic synthesis completed"
