# Static Timing Analysis

NIK-CORE V1 uses OpenSTA to evaluate the SKY130A mapped
processor netlist across three process, voltage and
temperature corners.

The reference clock period is 10 ns, corresponding to
100 MHz.

## Environment

| Component | Configuration |
|---|---|
| Technology | SKY130A |
| Standard-cell library | sky130_fd_sc_hd |
| Timing engine | OpenSTA 2.4.0 |
| OpenLane | 1.0.2 |
| Analysis stage | Pre-layout |
| Clock frequency | 100 MHz |
| Mapped registers | 23 |

## PVT corners

| Corner | Process | Voltage | Temperature |
|---|---|---|---|
| TT | Typical | 1.80 V | 25 C |
| SS | Slow | 1.60 V | 100 C |
| FF | Fast | 1.95 V | -40 C |

## Running the analysis

Install GNU Make, Python 3, Yosys, Docker and the SKY130A PDK.

Set PDK_ROOT to the directory containing sky130A.

The timing runner uses a pinned OpenLane Docker image.
The image must be available locally for offline execution.

Run the complete analysis from the repository root.

    make sta

Run strict interface checks.

    make sta-check

The original mapped netlist contains known timing and
electrical violations. The strict check is expected to
return a nonzero exit status for this reference design.

## Constraint experiments

### Baseline

The baseline experiment evaluates internal register-to-register
timing with a 10 ns clock.

### Constrained

The constrained experiment introduces clock uncertainty,
clock transition and external output loading.

| Parameter | Value |
|---|---|
| Setup uncertainty | 100 ps |
| Hold uncertainty | 50 ps |
| Clock transition | 100 ps |
| Output capacitance | 10 fF |

### Interface

The interface experiment uses timing assumptions derived
from the original OpenLane implementation.

| Parameter | Value |
|---|---|
| Clock period | 10 ns |
| Clock transition | 150 ps |
| Clock uncertainty | 250 ps |
| Input delay | 2 ns |
| Output delay | 2 ns |
| Output capacitance | 33.4 fF |
| Early timing derate | 0.95 |
| Late timing derate | 1.05 |
| Maximum transition | 750 ps |
| Maximum fanout | 10 |

The external delay assumptions are experimental interface
budgets. Reset recovery and removal results depend on the
specified clock-related reset timing model.

## Internal timing results

All slack values are in nanoseconds.

| Experiment | Corner | Setup | Hold |
|---|---|---:|---:|
| Baseline | TT | 7.02510 | 0.42535 |
| Baseline | SS | 3.74728 | 0.85347 |
| Baseline | FF | 8.21002 | 0.26606 |
| Constrained | TT | 6.91124 | 0.39835 |
| Constrained | SS | 3.62826 | 0.83380 |
| Constrained | FF | 8.09205 | 0.24130 |

Both experiments have incomplete interface timing coverage.

## Interface timing results

| Corner | Internal setup | Output setup | Internal hold |
|---|---:|---:|---:|
| TT | 6.58731 | 3.82757 | 0.18644 |
| SS | 3.02173 | -0.05716 | 0.60709 |
| FF | 7.83904 | 5.27847 | 0.03566 |

The SS corner exposes a 57.16 ps setup violation on the
cpu_zero output.

## Electrical constraint results

| Corner | Slew entries | Fanout entries | Capacitance entries |
|---|---:|---:|---:|
| TT | 12 | 2 | 0 |
| SS | 12 | 2 | 2 |
| FF | 12 | 2 | 0 |

The twelve slew entries correspond to two distinct nets
and their connected pins.

## Critical path investigation

The failing SS path starts at flip-flop _147_ and terminates
at cpu_zero.

| Instance | Cell | Delay (ns) |
|---|---|---:|
| _147_ | dfrtp_1 | 0.88368 |
| _070_ | or4_1 | 1.26943 |
| _071_ | nor4_1 | 1.99814 |
| _080_ | mux2_1 | 1.50015 |
| _088_ | nor4_1 | 2.15576 |

| Timing quantity | Value |
|---|---:|
| Required arrival time | 7.75000 ns |
| Actual arrival time | 7.80716 ns |
| Setup slack | -0.05716 ns |

The two NOR4 cells account for approximately 53.2 percent
of the reported path delay.

Both cells exceed their SS output capacitance limits.

## Generated reports

The analysis generates reports under build/timing.

| File | Contents |
|---|---|
| sta-summary.csv | Baseline and constrained timing |
| interface/interface-summary.csv | Interface timing and electrical checks |

Individual OpenSTA logs are organized by experiment and corner.

## Limitations

- Pre-layout analysis uses an ideal clock network.
- Extracted routing parasitics are unavailable at this stage.
- Baseline and constrained modes have incomplete I/O coverage.
- Interface timing depends on assumed external timing budgets.
- Reset timing checks do not establish asynchronous reset safety.
- Estimated maximum frequency depends on the analysis assumptions.
- Structural timing paths may require functional sensitization analysis.

These results characterize the mapped netlist before physical
implementation. Post-layout timing requires separate validation
using the implemented design and extracted parasitics.
