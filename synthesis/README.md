# Logic Synthesis and Technology Mapping

NIK-CORE V1 uses Yosys and ABC for generic logic synthesis
and SKY130 standard-cell technology mapping.

## Toolchain

| Tool | Reference configuration |
|---|---|
| Yosys | 0.9 |
| Icarus Verilog | 11.0 |
| Technology | SKY130A |
| Standard-cell library | sky130_fd_sc_hd |
| Process corner | Typical |
| Temperature | 25 C |
| Supply voltage | 1.80 V |

## Running synthesis

Install GNU Make, Bash, Python 3, Yosys, ABC and Icarus Verilog.

Set PDK_ROOT to the directory containing sky130A.
Alternatively, provide LIB and CELL_MODELS directly.

Run these commands from the repository root.

    make synth-generic
    make synth
    make gls
    make regression

## Synthesis methodology

The generic synthesis flow performs hierarchy validation,
process conversion, optimization, flattening and logic mapping.

The technology-specific flow uses Liberty-based flip-flop
mapping followed by ABC combinational technology mapping.

Generated netlists and JSON representations are stored in
build/synthesis/.

## Reference results

| Metric | Value |
|---|---:|
| Generic logic cells | 159 |
| Generic flip-flops | 24 |
| Mapped standard cells | 100 |
| Unique standard-cell types | 17 |
| Mapped flip-flops | 23 |
| Unmapped cell types | 0 |
| Standard-cell area | 985.9456 um² |

The reported area represents the synthesized standard cells.
Physical implementation introduces additional cells and routing.

## Gate-level simulation

The verification environment compares the RTL processor
against a freshly synthesized technology-mapped netlist.

Both implementations receive common clock and reset inputs.

| Metric | Result |
|---|---:|
| Output comparisons | 770 |
| Passed | 770 |
| Failed | 0 |

The testbench checks output equality, unknown values,
initial reset and reset during execution.

Functional SKY130 simulation models are used without
back-annotated interconnect delays.

## Reproducibility

The reference mapped netlist is preserved in the netlist
directory. Fresh synthesis generates a separate build artifact.

The original and regenerated Verilog netlists were byte-identical
using the reference toolchain and library.

The combined regression requires an exact netlist match.
Different Yosys or ABC versions may generate structurally
different implementations requiring separate equivalence checks.

## Known limitations

- Some Liberty expressions are unsupported by Yosys 0.9.
- The register file is converted into individual registers.
- Natural execution maintains zero-valued datapath results.
- Gate-level simulation does not include extracted delays.
- The formal regression uses the preserved reference netlist.

## Reference netlist

SHA256

    b32346c6e7cc8b09abe4a5c6fdbdb6f5d9bcdaee8a193f2990106cd807e1db41
