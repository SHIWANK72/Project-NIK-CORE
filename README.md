# NIK-CORE V1

**An 8-bit processor on SKY130A · Verilog to routed GDSII**

[Run the RTL](#run-the-rtl) · [Timing experiments](timing/README.md) · [Clock ECO study](physical-design/README.md) · [V2 roadmap](docs/roadmap.md)

NIK-CORE is a custom 8-bit processor written in Verilog and implemented using the SkyWater SKY130A 130 nm process.

I originally built this processor to understand how a digital design progresses from RTL to a physical layout. I later revisited the design to investigate functional verification, timing closure and clock-tree optimization using open-source EDA tools.

This repository includes the processor RTL, verification environment, synthesis scripts, multi-corner timing analysis, power estimates and physical implementation experiments.

![Routed ECO16 processor layout in KLayout](physical-design/images/eco16-layout.webp)

*ECO16 in KLayout. I selected ECO8 as the working reference after comparing all three repaired clock trees.*

## Run the RTL

With Git, GNU Make and Icarus Verilog installed, run these commands from a terminal.

    git clone https://github.com/SHIWANK72/Project-NIK-CORE.git
    cd Project-NIK-CORE
    make test

The self-checking testbench reports 296 checks. Use `make wave` with GTKWave to inspect the waveform, or `make help` to list the available targets.

## What the processor executes

The [program counter](rtl/pc.v) advances through a [fixed ROM](rtl/instruction-mem.v). The [decoder](rtl/control-unit.v) splits each byte into four two-bit fields, from most to least significant — opcode, source A, source B and destination. The [ALU](rtl/alu.v) supports addition, subtraction, bitwise AND and pass-through of A. The result feeds the [four-register file](rtl/reg-file.v) and the [top-level outputs](rtl/processor-top.v).

| PC | Instruction | Write-back |
|---|---|---|
| 0 | 0x18 | R0 ← R1 + R2 |
| 1 | 0x59 | R1 ← R1 − R2 |
| 2–255 | 0x00 | R0 ← R0 + R0 |

**Why does the output stay at zero?** Reset clears all four registers. The only inputs are clock and reset, and every ROM instruction preserves zero. The PC keeps advancing, but `cpu_result` stays at 0 and `cpu_zero` stays high. Controlled RTL tests supply nonzero operands to exercise arithmetic.

![Controlled RTL stimulus with nonzero operands](physical-design/images/rtl-waveform.webp)

| Verification | Recorded result | Scope |
|---|---|---|
| [RTL simulation](verification/simulation/tb-processor-top.sv) | 296/296 | Includes controlled stimulus |
| [Gate-level comparison](verification/gls/tb-rtl-vs-gate.sv) | 770/770 | Natural execution after reset |
| [Yosys SAT](verification/formal/README.md) | Four checks passed | 16 and 258 steps of output equality, reset base case and invariant preservation |

Direct temporal induction was inconclusive. The invariant proof uses a resettable flip-flop model and `async2sync`. The formal checks cover the standalone mapping under those assumptions. Routed ECO netlist equivalence remains open.

## Pre-layout timing

The [Yosys reference netlist](synthesis/netlist/nik-core-sky130.v) has 100 cells, including 23 resettable flip-flops. With a 10 ns clock, 0.25 ns setup uncertainty and 2 ns external output delay, the slow-corner path to `cpu_zero` arrived at 7.80716 ns against a 7.75 ns budget.

[Nine NOR4 sizing configurations](timing/experiments/gate-sizing/README.md) improved timing in the resized variants, but every configuration retained electrical violations. I then compared [eight buffering configurations](timing/experiments/buffering/README.md) across TT, SS and FF.

| Configuration | Estimated cell area overhead | Worst setup | Worst hold | Timing and electrical checks |
|---|---:|---:|---:|---|
| Reference | 0% | −0.05716 ns | 0.03566 ns | Fail |
| B5 | 3.5533% | 2.64559 ns | 0.03566 ns | Pass |
| B6 | 2.6650% | 2.07415 ns | 0.03566 ns | Pass |
| B7 | 5.3299% | 2.69738 ns | 0.03566 ns | Pass |

B6 had the smallest estimated area increase among passing variants. Its worst setup slack improved by 2.13131 ns. The 35.66 ps hold margin deserves attention after routing. The OpenLane runs below used a separate synthesis flow and do not validate B6 after routing.

## Routed clock-tree study

The baseline root drove two buffers, each serving 12 sinks against a limit of 10. Two clustering changes left the final DEF unchanged. I cloned each leaf buffer and reassigned six sinks per branch, producing four branches of six sinks.

| Run | Fanout violations | Worst setup | Worst hold | TT skew | TT power estimate | Wire length |
|---|---:|---:|---:|---:|---:|---:|
| Baseline | 2 | 0.74 ns | 0.11 ns | 20 ps | 293 µW | 2310 µm |
| ECO16 | 0 | 0.71 ns | 0.12 ns | 10 ps | 334 µW | 2372 µm |
| ECO8 | 0 | 0.76 ns | 0.12 ns | 20 ps | 313 µW | 2321 µm |
| ECO4 | 0 | 0.68 ns | 0.12 ns | 40 ps | 304 µW | 2352 µm |

ECO8 had the most setup margin and shortest routing among the repaired designs. ECO4 reduced estimated power by 9 µW relative to ECO8 at the cost of 80 ps of setup margin. Slacks summarize the three reported RC corners.

[All six runs](physical-design/runs.csv) recorded zero detailed-routing and Magic DRC violations, LVS errors and antenna violations in the [OpenLane metrics](physical-design/verification.csv). The [case study](physical-design/README.md) describes the placement heuristic and its limitations. Fabrication readiness remains unverified.

## Power estimates

At 100 MHz, TT and 0.10 global activity, the standalone pre-layout estimate was **108.86 µW**, or **1.089 pJ per cycle**. Normal and reset-held traces produced identical estimates despite different switching activity. Workload-dependent power remains unverified. The routed estimates above use a different implementation and analysis stage.

[Power methodology](power/README.md) · [Nine operating points](power/results/vectorless.csv)

## Reproduce individual stages

Set `PDK_ROOT` to the directory containing `sky130A` and set `PDK=sky130A`. The advanced flows use Python 3, Yosys, Icarus Verilog and Docker. For physical design, set `OPENLANE_ROOT` to the OpenLane 1.0.2 checkout.

| Task | Make targets |
|---|---|
| Technology mapping and simulation | `make synth`, `make gls` |
| Bounded and invariant checks | `make formal` |
| Timing reports | `make sta` |
| Strict reference checks | `make sta-check` exposes the known reference violations |
| Pre-layout experiments | `make gate-sizing`, `make buffering`, `make power` |
| OpenLane baseline and clock ECOs | `make physical`, `make eco4`, `make eco8`, `make eco16` |

The packaged OpenLane runner passed shell syntax and Makefile dry-run checks. A fresh end-to-end run of that wrapper is pending. The six reported runs predate packaging.

[Original Colab work](docs/history/colab/README.md) · [V2 and research plans](docs/roadmap.md)

**Shiwank Gupta** · M.Tech VLSI Design · [GitHub](https://github.com/SHIWANK72)
