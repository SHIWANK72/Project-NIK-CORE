#!/usr/bin/env bash

set -euo pipefail

cd "$(dirname "$0")/.."

mkdir -p build/synthesis

if [[ -z "${LIB:-}" ]]; then
    LIB="${PDK_ROOT:?Set PDK_ROOT or LIB}/${PDK:-sky130A}/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib"
fi

if [[ ! -s "$LIB" ]]; then
    echo "SKY130 Liberty file unavailable"
    exit 1
fi

ln -sfn "$(realpath "$LIB")" \
build/synthesis/sky130.lib

LOG="build/synthesis/sky130.log"

echo "Running SKY130 technology mapping"

if ! yosys -Q \
    -s synthesis/scripts/sky130.ys \
    > "$LOG" 2>&1
then
    tail -40 "$LOG"
    exit 1
fi

test -s build/synthesis/nik-core-sky130.v
test -s build/synthesis/nik-core-sky130.json

grep -E 'Number of cells:|Chip area|problems\.' \
"$LOG" | tail -8

echo "SKY130 synthesis completed"

if cmp -s \
    synthesis/netlist/nik-core-sky130.v \
    build/synthesis/nik-core-sky130.v
then
    echo "Reference netlist match: IDENTICAL"
else
    echo "Reference netlist differs. Review required."
fi
