# Formal Verification

NIK-CORE V1 formal verification uses Yosys and its built-in SAT solver.

## Objective

Verify observable output equivalence between the RTL processor
and its SKY130 mapped netlist under the specified reset model.

## Verification Environment

| Component | Configuration |
|---|---|
| Formal engine | Yosys 0.9 SAT |
| Technology | SKY130A |
| Standard-cell library | sky130_fd_sc_hd |
| Library corner | TT, 25 C, 1.80 V |
| RTL top | processor_top |
| Gate-level top | processor_top_gate |
| Comparison module | nik_core_miter |

## Running the Proofs

Install Yosys, Python 3, GNU Make and the SKY130A PDK.

Set PDK_ROOT or provide the Liberty file through LIB.

Run the following command from the repository root.

    make formal

## Verification Results

| Property | Method | Result |
|---|---|---|
| 16-step output equality | Bounded SAT | PASS |
| 258-step output equality | Bounded SAT | PASS |
| Reset invariant | Base case | PASS |
| State preservation | Inductive step | PASS |

## Temporal Induction

Direct temporal induction reached the configured limit of
16 steps without completing the proof.

A stronger register-state invariant was introduced.
Both the base case and inductive preservation checks passed.

## Design Observations

The register file initializes to zero after reset.
The fixed instruction memory provides no nonzero data source.

Consequently, normal execution maintains a zero processor
result and an asserted zero flag.

Directed simulation separately exercises nonzero operands.

## Verification Scope

The proofs use functional cell models and asynchronous
reset conversion through async2sync.

The following remain outside the demonstrated scope.

- Arbitrary nonzero initial register states
- Programmable instruction streams
- Physical reset timing
- Post-route ECO equivalence
- Delay-annotated gate-level verification

## Files

| File | Purpose |
|---|---|
| miter.v | Output comparison |
| dfrtp-formal.v | Resettable flip-flop model |
| bounded-equivalence.ys | Bounded proofs |
| state-invariant.ys | State invariant proofs |
| temporal-induction.ys | Unsuccessful induction experiment |

The temporal induction experiment is retained separately
and excluded from the default passing regression.
