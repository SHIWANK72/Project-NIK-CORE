# Closing clock fanout on SKY130

Shiwank Gupta   /   Nikcoronics Labs   /   26 December 2026

My December baseline layout passed routing DRC and met the 100 MHz target. Two clock buffers still drove 12 flip-flops each against a limit of 10. I kept that limit fixed through six OpenLane runs to find out what it would cost to fix both branches.

![01    KLayout view of Experiment C, the first routed run with both fanout violations cleared.](images/eco16-layout.webp)

### The decision

I would keep ECO8 as my working reference. Its worst reported setup slack was 0.76 ns and its worst hold slack was 0.12 ns. ECO4 saved another 9 µW of estimated power and 13 µm² of cell area, but gave up 80 ps of setup margin and added 31 µm of routed wire.

### What I measured

I used the same six RTL files, a 10 ns clock and the SKY130 high-density library. Each run produced a routed design. I compared the final DEF, extracted timing summaries, electrical checks, router logs and the typical-corner power report. The layout above documents ECO16. The selected ECO8 result comes from its own reports.

## What the testbench actually proved

NIK-CORE is an 8-bit processor with four registers. Its only external inputs are clock and reset. The program counter advances through a fixed instruction ROM, and the ALU result feeds the register file on write-back.

| Block | Function |
| --- | --- |
| 8-bit PC → ROM | Fetch 0x18, then 0x59, then default 0x00 until wraparound. |
| Decoder → registers | Select two sources and one destination from four registers. |
| ALU → write-back | ADD, SUB, AND or pass-through. The zero flag follows the result. |

Reset clears every register. The first instruction adds R1 and R2 into R0. The next subtracts R2 from R1. The default instruction doubles R0. With no independent data source, all three operations preserve zero. A changing PC can therefore coexist with a completely quiet result bus.

![02    Controlled RTL test. With operands 0x0A and 0x05, ADD yields 0x0F and SUB yields 0x05.](images/rtl-waveform.webp)

### Why I added controlled stimulus

The RTL bench passed 296 checks, including injected operands and instructions. The standalone gate-level comparison passed 770 checks during natural execution. The second count alone says little about nonzero arithmetic.

For the standalone Yosys mapping, I compared outputs over 16 and 258 steps. A reset base case and a one-transition induction step established the zero-data invariant under the modeled reset semantics. I used async2sync and a behavioral resettable flip-flop model. That proof does not cover the final routed ECO netlists.

## Two knobs changed. The DEF stayed identical.

The first clock tree had three buffers. One root fed two branches, each driving 12 of the 24 clock sinks. OpenROAD logged a stopping criterion of 15 sinks. The electrical report allowed 10. I tested the clustering settings separately before changing connectivity.

| Run | Clustering size / diameter | Result |
| --- | --- | --- |
| Baseline | 25 / 50 µm | Two fanout violations |
| A | 10 / 50 µm | Same DEF as baseline |
| B | 10 / 15 µm | Same DEF as baseline |

The three final DEF files shared a SHA-256 checksum. That established identical DEF output for these settings on this design. It left open why the clustering controls had no effect on the final tree.

### A balanced split using placement coordinates

I kept both original branch buffers and added two non-inverting clones. For each branch I evaluated 924 ways to move six sinks. I minimized the sum of Manhattan distances to the existing buffer and the candidate clone at the moved group’s coordinate medians. This was a placement heuristic. It did not model routed RC or electrical load balance.

Clock tree before and after cloning

- Baseline — one root, two branches of 12 sinks.
- ECO — one root, four branches of six sinks.

### Integrating the edit

I used OpenDB to move clock pins, connect power and well pins and mark the new nets as CLOCK. Legalization moved six instances in the standalone test. I then mounted a custom CTS script into a fresh OpenLane run so timing repair, routing, extraction and layout checks could run again.

C used two CLKBUF16 clones. D and E changed just those clones to CLKBUF8 and CLKBUF4. All three original clock buffers remained CLKBUF16. I checked the clone types in the final DEF.

## The cost of fixing two clock branches

| Run | µW | µm² | Setup ns | Hold ns | Skew ps | Wire µm | Vias | FO fails |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Base | 293 | 1590 | 0.74 | 0.11 | 20 | 2310 | 824 | 2 |
| A | 293 | — | 0.74 | 0.11 | 20 | 2310 | 824 | 2 |
| B | 293 | — | 0.74 | 0.11 | 20 | 2310 | 824 | 2 |
| C / 16 | 334 | 1650 | 0.71 | 0.12 | 10 | 2372 | 846 | 0 |
| D / 8 | 313 | 1628 | 0.76 | 0.12 | 20 | 2321 | 840 | 0 |
| E / 4 | 304 | 1615 | 0.68 | 0.12 | 40 | 2352 | 842 | 0 |

Setup and hold are the worst reported margins across the three RC summaries. Power and skew are rounded typical-corner reports. Area is routing-stage design area. A dash means I did not independently extract that value. FO counts fanout violations.

### Estimated power above the 293 µW baseline

ECO8 recovered about 51% of ECO16’s extra estimated power. ECO4 recovered about 73%. If power and area take priority at 100 MHz, I would choose ECO4. ECO8 gives me more setup margin and lower reported skew, with the shortest routing of the three repaired designs.

### What remains open

C, D and E cleared the reported fanout, slew and capacitance checks. Detailed routing and Magic reported zero DRC violations. LEF-based LVS was clean and antenna checks reported zero violations. The Magic and KLayout GDS exports agreed within each run.

Normal and reset-held VCDs had 102 and 3 active identifiers, yet OpenSTA gave identical standalone power estimates. I therefore treat power as a model estimate. Voltage-source locations were also unspecified. I would verify activity, power integrity and the final gate netlist before making a silicon claim.

### Reproduction notes

OpenLane 1.0.2  /  ff5509f6   •   OpenROAD 41a51eaf4c   •   SKY130A 0fe599b2
Reports used: rcx_sta.power, skew and checks, RC min/max/nom summaries, routing logs and manufacturability reports. All six runs used a fanout limit of 10.

## Running the physical design flow

The repository includes a Docker runner for the baseline
and three clock-buffer cloning configurations.

Install Docker and configure OPENLANE_ROOT and PDK_ROOT
for the documented OpenLane and SKY130A versions.

Run from the repository root.

    make physical
    make eco4
    make eco8
    make eco16

Each invocation creates a separate workspace under
build/physical-design/.

The runner reconstructs the original RTL filenames and
mounts the selected CTS implementation inside Docker.

The ECO scripts depend on the original mapped instance
names and clock-tree topology. Changes to synthesis,
placement or tool versions may require adapting them.

## Results and implementation files

| File | Description |
|---|---|
| [runs.csv](runs.csv) | Six-run physical design comparison |
| [verification.csv](verification.csv) | Physical checks and GDS checksums |
| [CTS ECO4](scripts/cts-eco4.tcl) | X4 clock-buffer cloning |
| [CTS ECO8](scripts/cts-eco8.tcl) | X8 clock-buffer cloning |
| [CTS ECO16](scripts/cts-eco16.tcl) | X16 clock-buffer cloning |
| [OpenLane runner](scripts/run-openlane.sh) | Docker execution interface |

The reported results originate from the completed research
runs. The packaged runner is provided for reproduction
and requires independent end-to-end validation.

The layouts are educational ASIC implementations.
Fabrication readiness has not been established.
