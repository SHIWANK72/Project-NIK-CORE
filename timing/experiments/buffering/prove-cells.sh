#!/usr/bin/env bash

set -euo pipefail

cd "$(dirname "$0")/../../.."

ROOT="build/experiments/buffering"

mkdir -p "$ROOT/formal"

COUNT=0

for CORNER in TT SS FF
do

    case "$CORNER" in
        TT) LIBRARY="${LIB_TT:?}" ;;
        SS) LIBRARY="${LIB_SS:?}" ;;
        FF) LIBRARY="${LIB_FF:?}" ;;
    esac

    test -s "$LIBRARY"

    LOG="$ROOT/formal/buffer-$CORNER.log"

    echo "========== BUFFER PROOF $CORNER =========="

    if ! yosys -Q -p "
        read_liberty -ignore_miss_func \"$LIBRARY\"
        read_verilog timing/experiments/buffering/buffer-miter.v
        hierarchy -check -top buffer_miter
        proc
        flatten
        opt
        check
        stat
        sat -prove mismatch 0 -verify -show-inputs -show-outputs
    " > "$LOG" 2>&1
    then
        tail -40 "$LOG"
        exit 1
    fi

    grep -q 'SAT proof finished - no model found: SUCCESS!' "$LOG"

    grep -E 'SAT proof finished|problems\.' "$LOG"

    COUNT=$((COUNT + 1))

done

echo "Successful corner proofs: $COUNT"

test "$COUNT" -eq 3

echo "BUFFER FUNCTIONAL EQUIVALENCE PASSED"
