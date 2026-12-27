# Selective NOR4 Gate Sizing

## Objective

Evaluate the effect of selective standard-cell sizing on
pre-layout timing, capacitive loading and transition
violations in NIK-CORE V1.

## Motivation

The original SKY130A mapped netlist exhibited a setup
violation of 57.16 ps at the slow process corner.

Two NOR4 cells on the critical path collectively contributed
approximately 53.2 percent of the reported path delay.

Both cells exceeded their slow-corner capacitance limits.

## Experimental setup

| Parameter | Value |
|---|---|
| Technology | SKY130A |
| Library | sky130_fd_sc_hd |
| Clock period | 10 ns |
| Clock uncertainty | 250 ps |
| Output load | 33.4 fF |
| Maximum transition | 750 ps |
| Maximum fanout | 10 |
| Analysis stage | Pre-layout |
| Timing corners | TT, SS, FF |

## Method

The experiment modifies the drive strengths of two NOR4
instances in the reference mapped netlist.

- `_071_` drives internal control logic.
- `_088_` drives the processor zero flag.

Each instance supports X1, X2 and X4 variants.

The full factorial experiment contains nine configurations
evaluated at three process corners.

The processor RTL and interface constraints remain unchanged.

Instance identifiers refer to the reference netlist and
may differ across synthesis versions.

## Reproduction

Install Yosys, Icarus Verilog, GNU Make, Python 3, Docker
and the SKY130A PDK.

Set PDK_ROOT to the directory containing sky130A.

Use the reference synthesis environment described in the
repository. The experiment checks the generated netlist
against the preserved reference before proceeding.

Run the following command from the repository root.

    make gate-sizing

## Slow-corner results

All timing values are in nanoseconds.

| ID | Gate 071 | Gate 088 | Setup slack | Area overhead |
|---|---|---|---:|---:|
| A | X1 | X1 | -0.05716 | 0.0000% |
| B | X1 | X2 | 0.64599 | 0.6345% |
| C | X1 | X4 | 0.97486 | 1.5228% |
| D | X2 | X1 | 0.82627 | 0.6345% |
| E | X2 | X2 | 1.52940 | 1.2690% |
| F | X2 | X4 | 1.85823 | 2.1574% |
| G | X4 | X1 | 1.23442 | 1.5228% |
| H | X4 | X2 | 1.93749 | 2.1574% |
| I | X4 | X4 | 2.26624 | 3.0457% |

Area overhead is estimated from Liberty cell areas relative
to the original mapped area of 985.9456 square micrometres.

## Findings

Eight configurations achieved positive reported setup
slack across all three corners.

Configuration I improved slow-corner setup slack by
2.32340 ns relative to the reference.

Configuration E provided the smallest estimated area among
the tested configurations that eliminated all reported
capacitance violations.

The worst internal hold slack remained 35.66 ps at the
fast process corner.

All nine configurations retained electrical violations.

The maximum available NOR4 drive strength remained
insufficient to satisfy the slow-corner transition limit.
Fanout violations also persisted.

## Verification

| Check | Result |
|---|---:|
| Generated configurations | 9 |
| Structural audits passed | 9 |
| STA runs completed | 27 |
| Cell-level SAT proofs passed | 3 |
| Functional GLS comparisons passed | 6930 |

Structural verification checks that normalizing the two
targeted drive strengths restores the reference netlist.

Cell-level SAT proofs verify the NOR4 Boolean function
using the three Liberty corners.

Gate-level simulations exercise reset and natural processor
execution. The original program produces zero-valued
datapath outputs during natural execution.

These checks do not establish arbitrary-state processor
equivalence or post-layout timing closure.

## Generated artifacts

Generated files are stored under build/experiments/gate-sizing.

| File | Contents |
|---|---|
| manifest.json | Configuration metadata and checksums |
| results.csv | Timing and electrical measurements |
| experiment.log | Multi-corner STA execution |
| analysis.log | Parsed results |
| formal-summary.log | Cell-level SAT results |
| gls-summary.log | Gate-level simulation results |
| structural-verification.log | Structural audit results |

## Conclusion

Selective sizing improved setup timing and reduced
capacitive loading violations in this design.

Persistent transition and fanout violations motivated
a separate investigation into buffer insertion.
