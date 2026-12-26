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
