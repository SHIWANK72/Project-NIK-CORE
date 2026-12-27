.RECIPEPREFIX := >
.DEFAULT_GOAL := help

SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c

RTL := $(sort $(wildcard rtl/*.v))
TB := verification/simulation/tb-processor-top.sv

TOP := processor_top
TB_TOP := tb_processor_top

BUILD := build
WAVES := waveforms

IVERILOG := iverilog
VVP := vvp
VERILATOR := verilator

.PHONY: help compile test lint wave clean

help:
>@echo "NIK-CORE V1"
>@echo "make compile  - Compile processor RTL"
>@echo "make test     - Run self-checking simulation"
>@echo "make lint     - Run Verilator lint"
>@echo "make formal   - Run bounded and invariant proofs"
>@echo "make wave     - Open GTKWave"
>@echo "make synth-generic - Generic logic synthesis"
>@echo "make synth         - SKY130 technology mapping"
>@echo "make gls           - Gate-level simulation"
>@echo "make regression    - Combined verification flow"
>@echo "make sta           - Run multi-corner timing analysis"
>@echo "make sta-check     - Enforce interface timing and electrical limits"
>@echo "make gate-sizing   - Evaluate nine NOR4 drive-strength configurations"
>@echo "make buffering     - Evaluate eight buffer insertion configurations"
>@echo "make optimization  - Run both optimization experiments"
>@echo "make power         - Run vectorless power analysis"
>@echo "make physical      - Run baseline OpenLane flow"
>@echo "make eco4          - Run X4 clock buffer ECO"
>@echo "make eco8          - Run X8 clock buffer ECO"
>@echo "make eco16         - Run X16 clock buffer ECO"
>@echo "make clean    - Remove generated outputs"

$(BUILD) $(WAVES):
>mkdir -p $@

compile: | $(BUILD)
>$(IVERILOG) -g2012 -Wall -s $(TOP) -o $(BUILD)/processor.vvp $(RTL)

test: | $(BUILD) $(WAVES)
>$(IVERILOG) -g2012 -Wall -s $(TB_TOP) -o $(BUILD)/test.vvp $(TB) $(RTL)
>$(VVP) $(BUILD)/test.vvp 2>&1 | tee $(BUILD)/simulation.log
>grep -Eq 'FINAL STATUS[[:space:]]*:[[:space:]]*PASS' $(BUILD)/simulation.log
>grep -Eq 'Failed[[:space:]]*:[[:space:]]*0[[:space:]]*$$' $(BUILD)/simulation.log
>test -s $(WAVES)/nik_core.vcd
>@echo "Processor verification passed."

lint: | $(BUILD)
>$(VERILATOR) --lint-only -Wall -Wno-fatal --top-module $(TOP) $(RTL) 2>&1 | tee $(BUILD)/lint.log

wave:
>gtkwave $(WAVES)/nik_core.vcd

clean:
>rm -f build/synthesis/*.log
>rm -f build/synthesis/*.json
>rm -f build/synthesis/*.v
>rm -f build/synthesis/sky130.lib
>rm -f build/gls/*.log
>rm -f build/gls/*.vvp
>rm -f build/gls/processor-top-gate.v
>rm -f waveforms/gls/*.vcd
>rm -f build/formal/*.log
>rm -f build/formal/*.json
>rm -f build/formal/processor-top-gate.v
>rm -f build/formal/sky130.lib
>rm -f waveforms/formal/*.vcd
>rm -f $(BUILD)/processor.vvp $(BUILD)/test.vvp
>rm -f $(BUILD)/simulation.log $(BUILD)/lint.log
>rm -f $(WAVES)/nik_core.vcd

.PHONY: formal

formal:
>bash scripts/run-formal.sh

.PHONY: synth-generic synth gls regression

synth-generic:
>bash scripts/run-generic.sh

synth:
>bash scripts/run-synthesis.sh

gls: synth
>bash scripts/run-gls.sh

regression: test formal synth-generic gls
>cmp synthesis/netlist/nik-core-sky130.v build/synthesis/nik-core-sky130.v
>grep -Eq 'Passed[[:space:]]*:[[:space:]]*296$$' build/simulation.log
>@echo "NIK-CORE regression passed"

.PHONY: sta sta-check

sta: synth
>bash scripts/run-sta.sh baseline
>bash scripts/run-sta.sh constrained
>bash scripts/run-sta.sh interface
>python3 timing/scripts/parse-sta.py
>python3 timing/scripts/parse-interface.py
>@echo "Multi-corner STA analysis completed"

sta-check: sta
>python3 timing/scripts/parse-interface.py --check

.PHONY: gate-sizing

gate-sizing: synth
>bash timing/experiments/gate-sizing/experiment.sh

.PHONY: buffering optimization

buffering: synth
>bash timing/experiments/buffering/experiment.sh

optimization: gate-sizing buffering
>@echo "NIK-CORE optimization experiments completed"

.PHONY: power

power:
>bash power/scripts/run-vectorless.sh

.PHONY: physical eco4 eco8 eco16

physical:
>bash physical-design/scripts/run-openlane.sh baseline

eco4 eco8 eco16:
>bash physical-design/scripts/run-openlane.sh $@
