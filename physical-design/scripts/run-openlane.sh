#!/usr/bin/env bash

set -euo pipefail

cd "$(dirname "$0")/../.."

ROOT="$PWD"

MODE="${1:-baseline}"

case "$MODE" in
    baseline|eco4|eco8|eco16)
        ;;
    *)
        echo "Usage: bash run-openlane.sh baseline|eco4|eco8|eco16"
        exit 1
        ;;
esac

: "${OPENLANE_ROOT:?Set OPENLANE_ROOT}"
: "${PDK_ROOT:?Set PDK_ROOT}"

OL_IMAGE="${OL_IMAGE:-ghcr.io/the-openroad-project/openlane:ff5509f65b17bfa4068d5336495ab1718987ff69-amd64}"

OPENLANE="$(readlink -f "$OPENLANE_ROOT")"

PDK_PATH="$(readlink -f "$PDK_ROOT/sky130A")"

PDK_PARENT="$(dirname "$PDK_PATH")"

test -x "$OPENLANE/flow.tcl"
test -s "$PDK_PATH/libs.tech/openlane/config.tcl"

TAG="nik-core-${MODE}-$(date +%Y%m%d-%H%M%S)"

DESIGN="$ROOT/build/physical-design/$TAG"

mkdir -p "$ROOT/build/physical-design"

mkdir "$DESIGN"

mkdir -p "$DESIGN/src" "$DESIGN/runs"

cp rtl/alu.v "$DESIGN/src/ALU.v"
cp rtl/control-unit.v "$DESIGN/src/control_unit.v"
cp rtl/instruction-mem.v "$DESIGN/src/instruction_mem.v"
cp rtl/pc.v "$DESIGN/src/pc.v"
cp rtl/processor-top.v "$DESIGN/src/processor_top.v"
cp rtl/reg-file.v "$DESIGN/src/reg_file.v"

cat > "$DESIGN/config.json" <<'JSON'
{
    "DESIGN_NAME": "processor_top",
    "VERILOG_FILES": "dir::src/*.v",
    "CLOCK_PORT": "clk",
    "CLOCK_PERIOD": 10.0,
    "PDK": "sky130A"
}
JSON

EXTRA=()

if [[ "$MODE" != "baseline" ]]; then

    CTS="$ROOT/physical-design/scripts/cts-${MODE}.tcl"

    test -s "$CTS"

    grep -q NIK_CORE_ECO_START "$CTS"

    EXTRA+=(
        -v "$CTS:/openlane/scripts/openroad/cts.tcl:ro"
    )

fi

echo "NIK-CORE physical design"
echo "Configuration: $MODE"
echo "Run tag: $TAG"

docker run --rm \
--network none \
--user "$(id -u):$(id -g)" \
-v "$OPENLANE:/openlane:ro" \
"${EXTRA[@]}" \
-v "$PDK_PARENT:/pdk:ro" \
-v "$DESIGN:/design:ro" \
-v "$DESIGN/runs:/design/runs:rw" \
-e HOME=/tmp \
-e PDK_ROOT=/pdk \
-e PDK=sky130A \
-e STD_CELL_LIBRARY=sky130_fd_sc_hd \
-e OPENLANE_ROOT=/openlane \
-w /openlane \
--entrypoint /bin/bash \
"$OL_IMAGE" \
-c './flow.tcl -design /design -tag "$1"' \
bash "$TAG" 2>&1 | tee "$DESIGN/flow.log"

RUN="$DESIGN/runs/$TAG"

grep -Fq '[SUCCESS]: Flow complete.' "$DESIGN/flow.log"

test -s "$RUN/results/final/gds/processor_top.gds"
test -s "$RUN/reports/metrics.csv"

if [[ "$MODE" != "baseline" ]]; then

    grep -q NIK_CORE_ECO_CONNECTIVITY_OK \
    "$RUN"/logs/cts/*-cts.log

    grep -q NIK_CORE_ECO_LEGALIZED \
    "$RUN"/logs/cts/*-cts.log

fi

echo "Physical design flow completed"
echo "Results: $RUN"
