#!/usr/bin/env bash

set -u

cd "$(dirname "$0")/../.." || exit 1

PROJECT_ROOT="$PWD"

LIB_DIR="${LIB_DIR:-${PDK_ROOT:?Set PDK_ROOT}/${PDK:-sky130A}/libs.ref/sky130_fd_sc_hd/lib}"

REAL_LIB_DIR="$(readlink -f "${LIB_DIR:?LIB_DIR missing}")"

OL_IMAGE="ghcr.io/the-openroad-project/openlane:ff5509f65b17bfa4068d5336495ab1718987ff69-amd64"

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

    for ACTIVITY in 0.05 0.10 0.20
    do

        REPORT="build/power/$CORNER"

        mkdir -p "$REPORT"

        LOG="$REPORT/vectorless_${ACTIVITY}.log"

        echo "=================================="
        echo "Corner: $CORNER"
        echo "Activity: $ACTIVITY"
        echo "=================================="

        docker run --rm \
        --network none \
        -v "$PROJECT_ROOT:/work:ro" \
        -v "$REAL_LIB_DIR:/sky130_lib:ro" \
        -w /work \
        -e STA_CORNER="$CORNER" \
        -e STA_LIB="/sky130_lib/$LIB_FILE" \
        -e SWITCH_ACTIVITY="$ACTIVITY" \
        --entrypoint /build/bin/sta \
        "$OL_IMAGE" \
        -no_init power/scripts/vectorless-power.tcl \
        > "$LOG" 2>&1

        STATUS=$?

        echo "$STATUS" > "$REPORT/status_${ACTIVITY}.txt"

        if [[ "$STATUS" != "0" ]] ||
           grep -qiE 'error:|syntax error' "$LOG" ||
           ! grep -q 'POWER ANALYSIS COMPLETED' "$LOG"
        then
            echo "POWER ANALYSIS FAILED"
            tail -15 "$LOG"
            exit 1
        else
            grep -iE \
            'Registers:|Warning:|Sequential|Combinational|Clock |Total |POWER ANALYSIS COMPLETED' \
            "$LOG"
        fi

    done

done
