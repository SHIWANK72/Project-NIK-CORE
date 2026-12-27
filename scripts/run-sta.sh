#!/usr/bin/env bash

set -euo pipefail

cd "$(dirname "$0")/.."

MODE="${1:-constrained}"

case "$MODE" in
    baseline|constrained|interface)
        ;;
    *)
        echo "Unknown timing experiment: $MODE"
        exit 1
        ;;
esac

IMAGE="${OL_IMAGE:-ghcr.io/the-openroad-project/openlane:ff5509f65b17bfa4068d5336495ab1718987ff69-amd64}"

if [[ -z "${LIB_DIR:-}" ]]; then
    LIB_DIR="${PDK_ROOT:?Set PDK_ROOT or LIB_DIR}/${PDK:-sky130A}/libs.ref/sky130_fd_sc_hd/lib"
fi

LIB_DIR="$(realpath "$LIB_DIR")"

SDC="timing/constraints/${MODE}.sdc"

test -s "$SDC"
test -s build/synthesis/nik-core-sky130.v

for CORNER in tt ss ff
do

    case "$CORNER" in
        tt)
            LIB_FILE="sky130_fd_sc_hd__tt_025C_1v80.lib"
            ;;
        ss)
            LIB_FILE="sky130_fd_sc_hd__ss_100C_1v60.lib"
            ;;
        ff)
            LIB_FILE="sky130_fd_sc_hd__ff_n40C_1v95.lib"
            ;;
    esac

    test -s "$LIB_DIR/$LIB_FILE"

    REPORT="build/timing/$MODE/$CORNER"

    mkdir -p "$REPORT"

    LOG="$REPORT/sta.log"

    echo "========================================"
    echo "Experiment: $MODE"
    echo "Corner: $CORNER"
    echo "========================================"

    if ! docker run --rm \
        --network none \
        -v "$PWD:/work:ro" \
        -v "$LIB_DIR:/sky130_lib:ro" \
        -w /work \
        -e STA_CORNER="$CORNER" \
        -e STA_LIB="/sky130_lib/$LIB_FILE" \
        -e STA_SDC="$SDC" \
        --entrypoint /build/bin/sta \
        "$IMAGE" \
        -no_init timing/scripts/sta.tcl \
        > "$LOG" 2>&1
    then
        tail -40 "$LOG"
        exit 1
    fi

    if grep -qiE 'Error:|syntax error|No paths' "$LOG"
    then
        tail -40 "$LOG"
        exit 1
    fi

    grep -q 'STA COMPLETED' "$LOG"

    grep -iE \
        'Registers:|Warning:|worst slack|^tns|STA COMPLETED' \
        "$LOG"

done

echo "All three timing runs completed"
