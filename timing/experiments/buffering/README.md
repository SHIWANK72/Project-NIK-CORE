# Buffer Insertion and Electrical Constraint Repair

## Objective

Investigate whether selective buffer insertion can resolve
timing and electrical constraint violations in the SKY130A
mapped NIK-CORE V1 processor.

## Background

The original mapped design exhibited a setup violation
of 57.16 ps at the slow process corner.

The electrical analysis also identified excessive output
transition, capacitive loading and fanout.

An earlier gate-sizing experiment improved setup timing
and eliminated capacitance violations. Transition and
fanout violations remained.

This experiment evaluates buffering as an alternative
optimization strategy.

## Reference design

| Parameter | Value |
|---|---|
| Technology | SKY130A |
| Standard-cell library | sky130_fd_sc_hd |
| Reference cell count | 100 |
| Estimated cell area | 985.9456 um² |
| Clock frequency | 100 MHz |
| Maximum transition | 750 ps |
| Maximum fanout | 10 |
| Output capacitance | 33.4 fF |
| Timing corners | TT, SS, FF |
| Analysis stage | Pre-layout |

## Identified electrical problems

| Driver | Observation |
|---|---|
| `_071_/Y` | Internal capacitive loading and slow transition |
| `_088_/Y` | External output loading and slow transition |
| `_089_/Y` | Fanout of 11 |
| `rst` | Fanout of 23 |

Instance identifiers correspond to the preserved reference
netlist.

## Buffer insertion methodology

Four modifications were investigated incrementally.

1. Isolate the zero flag output load using a buffer.
2. Buffer the internal control net driving nine inputs.
3. Split the NAND output into branches with six and five loads.
4. Distribute reset through three branches with eight,
   eight and seven loads.

The original processor RTL and timing constraints remain
unchanged across the experiment.

## Experiment matrix

| ID | Modification | Strength | Added buffers |
|---|---|---|---:|
| B0 | Original reference | None | 0 |
| B1 | Output buffering | X2 | 1 |
| B2 | Internal buffering | X2 | 1 |
| B3 | Internal and output buffering | X2 | 2 |
| B4 | B3 with NAND load splitting | X2 | 4 |
| B5 | B4 with reset distribution | X2 | 7 |
| B6 | Complete buffering topology | X1 | 7 |
| B7 | Complete buffering topology | X4 | 7 |

## Reproduction

Install GNU Make, Python 3, Yosys, Icarus Verilog,
Docker and the SKY130A PDK.

Set PDK_ROOT to the directory containing sky130A.

Use the reference synthesis environment and the pinned
OpenLane Docker image required by the timing flow.

Run the buffering experiment from the repository root.

    make buffering

Run both gate sizing and buffering experiments.

    make optimization

The buffering experiment can run independently of the
gate-sizing experiment.

## Results

The following values represent the worst reported margins
across the three evaluated timing corners.

| ID | Cells | Area overhead | Setup (ns) | Hold (ns) | Overall |
|---|---:|---:|---:|---:|---|
| B0 | 100 | 0.0000% | -0.05716 | 0.03566 | FAIL |
| B1 | 101 | 0.5076% | 1.06657 | 0.03566 | FAIL |
| B2 | 101 | 0.5076% | 1.52186 | 0.03566 | FAIL |
| B3 | 102 | 1.0152% | 2.64559 | 0.03566 | FAIL |
| B4 | 104 | 2.0305% | 2.64559 | 0.03566 | FAIL |
| B5 | 107 | 3.5533% | 2.64559 | 0.03566 | PASS |
| B6 | 107 | 2.6650% | 2.07415 | 0.03566 | PASS |
| B7 | 107 | 5.3299% | 2.69738 | 0.03566 | PASS |

Overall status includes the reported setup, hold, recovery,
removal, slew, fanout and capacitance checks.

## Electrical constraint progression

Maximum reported violation entries across the evaluated corners.

| ID | Slew | Fanout | Capacitance |
|---|---:|---:|---:|
| B0 | 12 | 2 | 2 |
| B1 | 10 | 2 | 1 |
| B2 | 2 | 2 | 1 |
| B3 | 0 | 2 | 0 |
| B4 | 0 | 1 | 0 |
| B5 | 0 | 0 | 0 |
| B6 | 0 | 0 | 0 |
| B7 | 0 | 0 | 0 |

## Minimum-area passing configuration

Configuration B6 achieved the lowest estimated cell area
among the tested configurations satisfying all reported
constraints across the three corners.

| Metric | Original | B6 |
|---|---:|---:|
| Standard cells | 100 | 107 |
| Estimated area (um²) | 985.9456 | 1012.2208 |
| Worst setup slack (ns) | -0.05716 | 2.07415 |
| Worst hold slack (ns) | 0.03566 | 0.03566 |
| Worst recovery slack (ns) | 7.77930 | 7.73787 |
| Worst removal slack (ns) | 1.39171 | 1.48121 |
| Maximum slew violation entries | 12 | 0 |
| Maximum fanout violation entries | 2 | 0 |
| Maximum capacitance violation entries | 2 | 0 |

The setup slack improvement was 2.13131 ns at an estimated
cell area overhead of 2.665 percent.

Configuration B7 achieved the largest setup margin.

## Functional verification

| Verification | Result |
|---|---:|
| Structural connectivity checks | 8/8 |
| Gate-level simulation comparisons | 6160/6160 |
| Buffer cell SAT proofs | 3/3 |
| Completed STA analyses | 24/24 |

The structural audit removes the inserted buffer connections
logically and checks whether the reference netlist is recovered.

Cell-level SAT proofs verify the Boolean identity function
of the X1, X2 and X4 buffer variants across three Liberty
corners.

Functional gate-level simulations compare the processor
outputs during reset and natural execution.

## Generated artifacts

Generated files are stored under build/experiments/buffering.

| File | Contents |
|---|---|
| manifest.json | Configuration metadata and checksums |
| results.csv | All 24 timing analyses |
| summary.csv | Comparison of eight configurations |
| experiment.log | STA execution |
| analysis.log | Parsed result summary |
| formal-summary.log | Buffer cell proofs |
| gls-summary.log | Gate-level verification |
| structural-verification.log | Connectivity verification |

## Limitations

- Standard-cell area is estimated from Liberty data.
- Physical placement and routing effects are excluded.
- The clock network is ideal.
- Extracted interconnect parasitics are unavailable.
- Reset timing depends on the modeled external timing budget.
- Functional simulation covers reset and natural execution.
- Buffer placement and branch grouping have not been
  optimized using physical coordinates.
- Dynamic power changes have not been established.
- Post-layout signoff remains a separate validation stage.

## Conclusion

Seven minimum-strength buffers eliminated the reported
electrical violations and achieved positive timing margins
across the three evaluated corners under the specified
pre-layout assumptions.

The experiment demonstrates the importance of evaluating
load distribution, timing margins and cell area together.
