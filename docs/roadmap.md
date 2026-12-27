# NIK-CORE V2 and research roadmap

[Back to V1](../README.md)

These are proposed milestones. V1 remains the reference for comparison.

## First milestone — useful execution after reset

The first V2 program should create nonzero data without testbench writes to internal registers. Define an immediate-load encoding, then load 10 and 5, add them to produce 15 and subtract them to produce 5. Verify the instruction trace and register writes against a small software model.

## Architecture and verification

1. Document instruction encoding, register semantics, overflow behaviour and reset state before changing the decoder.
2. Add a replaceable program image, conditional branches and data memory. Test taken and untaken branches, address boundaries and PC wraparound.
3. Compare each architectural write against the reference model. Track opcode, operand and branch coverage. Preserve failing programs and seeds.
4. Check reset, write-back and control-flow properties. Repeat gate-level comparisons with nonzero programs and document formal proof bounds.

## Research questions

| Question | Controlled comparison | Evidence to collect |
|---|---|---|
| Does the B6 area advantage survive routing? | Route the reference and passing buffer variants under matched constraints and placement seeds | Extracted setup and hold, slew, fanout, capacitance, area and wire length |
| When does clock cloning help? | Compare clustering and clone strengths with the same fanout limit across several designs | Skew, insertion delay, clock power, routing overhead and variability |
| Does the power flow respond to workload changes? | Compare reset-held, arithmetic-heavy and branch-heavy traces over equal windows | Pin activity coverage, toggle counts, power breakdown and energy per completed instruction |

## Evidence required before reporting results

Record tool and PDK revisions, RTL hashes, constraints, workloads and seeds. Publish failed configurations alongside successful ones. Verify final netlist behaviour, document voltage-source placement for power integrity analysis and distinguish estimates from silicon measurements.
