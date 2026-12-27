# Power Analysis

## Objective

Estimate the pre-layout power consumption of NIK-CORE V1
and evaluate its sensitivity to switching activity across
three SKY130A process, voltage and temperature corners.

## Analysis Environment

| Parameter | Configuration |
|---|---|
| Technology | SKY130A |
| Standard-cell library | sky130_fd_sc_hd |
| Analysis tool | OpenSTA 2.4.0 |
| Clock frequency | 100 MHz |
| Clock period | 10 ns |
| Output load | 10 fF |
| Duty probability | 0.50 |
| Switching activity | 0.05, 0.10, 0.20 |
| Mapped registers | 23 |
| Analysis stage | Pre-layout |

## Process Corners

| Corner | Temperature | Supply voltage |
|---|---:|---:|
| TT | 25 C | 1.80 V |
| SS | 100 C | 1.60 V |
| FF | -40 C | 1.95 V |

## Running the Analysis

Install Docker and configure PDK_ROOT for SKY130A.

Run the following command from the repository root.

    make power

The analysis uses the reference mapped netlist and
generates nine power reports under build/power/.

## Results

Estimated total power in microwatts.

| Activity | TT | SS | FF |
|---|---:|---:|---:|
| 0.05 | 100.987 | 78.203 | 117.989 |
| 0.10 | 108.860 | 84.452 | 127.171 |
| 0.20 | 124.607 | 96.949 | 145.534 |

Detailed results are available in
[vectorless.csv](results/vectorless.csv).

## Nominal Corner Breakdown

At TT, 100 MHz and 0.10 global switching activity.

| Component | Estimated power |
|---|---:|
| Internal | 101.327 uW |
| Switching | 7.533 uW |
| Leakage | 0.425 nW |
| Total | 108.860 uW |
| Energy per cycle | 1.089 pJ |

## Observations

Increasing the assumed switching activity increased
estimated total power across all three corners.

Internal power accounted for approximately 93.1 percent
of the nominal estimate at 0.10 activity.

The FF corner produced the highest total power estimate
under the selected operating conditions.

## Activity Annotation Investigation

A separate gate-level simulation captured 1024 clock
cycles under normal operation and reset-held conditions.

| Measurement | Normal | Reset held |
|---|---:|---:|
| Unique VCD identifiers | 332 | 332 |
| Identifiers with transitions | 102 | 3 |
| Clock transitions | 2048 | 2048 |
| Program counter bit transitions | 2040 | 0 |

OpenSTA reported 322 annotated pin activities in both
cases. However, both activity traces produced identical
power estimates matching the vectorless 0.10 result.

The activity-dependent power estimates could not be
validated. They are excluded from the reported results.

## Limitations

- Global activity factors approximate switching behaviour.
- Extracted routing parasitics are unavailable at this stage.
- Clock-tree implementation is excluded.
- The estimates apply to the reference mapped netlist.
- Workload-dependent power remains unverified.
- Silicon measurements are unavailable.

These results support comparative pre-layout analysis.
