from pathlib import Path
import hashlib
import json
import re

root = Path("build/experiments/buffering")

source = Path("build/synthesis/nik-core-sky130.v")
reference = Path("synthesis/netlist/nik-core-sky130.v")

if source.read_bytes() != reference.read_bytes():
    raise SystemExit("Reference netlist mismatch")

original = source.read_text()

root.mkdir(parents=True, exist_ok=True)

if "eco_" in original:
    raise SystemExit("Unexpected existing ECO identifiers")

experiments = [
    ("b0-reference", 0, 2),
    ("b1-output", 1, 2),
    ("b2-internal", 2, 2),
    ("b3-both", 3, 2),
    ("b4-fanout", 4, 2),
    ("b5-reset", 5, 2),
    ("b6-strength1", 5, 1),
    ("b7-strength4", 5, 4)
]

areas = {
    1: 3.7536,
    2: 5.0048,
    4: 7.5072
}

base_area = 985.9456
manifest = []

def replace_once(text, old, new):

    if text.count(old) != 1:
        raise ValueError(f"Expected one occurrence of {old}")

    return text.replace(old, new)

def split_loads(text, net, pattern, groups):

    matches = list(re.finditer(pattern, text))

    if len(matches) != sum(groups):
        raise ValueError(
            f"{net}: expected {sum(groups)} loads, "
            f"found {len(matches)}"
        )

    replacements = []

    for i, count in enumerate(groups):
        replacements.extend(
            [f"eco_{net}_{i}"] * count
        )

    iterator = iter(replacements)

    def update(match):
        return match.group(1) + next(iterator) + ")"

    return re.sub(pattern, update, text)

for name, stage, strength in experiments:

    text = original

    wires = []
    buffers = []

    def add_buffer(label, inp, out):

        buffers.append(
            f"  sky130_fd_sc_hd__buf_{strength} "
            f"eco_buf_{label} (\n"
            f"    .A({inp}),\n"
            f"    .X({out})\n"
            f"  );"
        )

    if stage == 1 or stage >= 3:

        wires.append("eco_zero_raw")

        text = replace_once(
            text,
            ".Y(cpu_zero)",
            ".Y(eco_zero_raw)"
        )

        add_buffer(
            "zero",
            "eco_zero_raw",
            "cpu_zero"
        )

    if stage >= 2:

        wires.append("eco_select_raw")

        text = replace_once(
            text,
            ".Y(_040_)",
            ".Y(eco_select_raw)"
        )

        add_buffer(
            "select",
            "eco_select_raw",
            "_040_"
        )

    if stage >= 4:

        text = split_loads(
            text,
            "nand",
            r"(\.(?:B1|B|A2|S)\()_027_\)",
            [6, 5]
        )

        for i in range(2):

            wire = f"eco_nand_{i}"

            wires.append(wire)

            add_buffer(
                f"nand_{i}",
                "_027_",
                wire
            )

    if stage >= 5:

        text = split_loads(
            text,
            "reset",
            r"(\.A\()rst\)",
            [8, 8, 7]
        )

        for i in range(3):

            wire = f"eco_reset_{i}"

            wires.append(wire)

            add_buffer(
                f"reset_{i}",
                "rst",
                wire
            )

    if wires:

        declarations = "\n".join(
            f"  wire {wire};" for wire in wires
        )

        header = (
            "module processor_top"
            "(clk, rst, cpu_result, cpu_zero);"
        )

        text = replace_once(
            text,
            header,
            header + "\n" + declarations
        )

        text = replace_once(
            text,
            "endmodule",
            "\n".join(buffers) + "\nendmodule"
        )

    expected = [0, 1, 1, 2, 4, 7][stage]

    if len(buffers) != expected:
        raise ValueError("Unexpected buffer count")

    count = len(re.findall(
        r"(?m)^\s*sky130_fd_sc_hd__\w+\s+\w+\s*\(",
        text
    ))

    if count != 100 + expected:
        raise ValueError(f"{name}: unexpected cell count")

    directory = root / name

    directory.mkdir(parents=True, exist_ok=True)

    target = directory / "processor-top.v"

    target.write_text(text)

    area = base_area + len(buffers) * areas[strength]

    overhead = (area - base_area) / base_area * 100

    digest = hashlib.sha256(
        target.read_bytes()
    ).hexdigest()

    manifest.append({
        "experiment": name,
        "strength": strength if buffers else 0,
        "added_buffers": len(buffers),
        "cells": count,
        "estimated_area_um2": round(area, 4),
        "area_overhead_pct": round(overhead, 4),
        "sha256": digest
    })

    print(
        f"{name:18s} "
        f"Buffers={len(buffers):2d} "
        f"Cells={count:3d} "
        f"Area={area:10.4f} "
        f"Overhead={overhead:.4f}%"
    )

if len({item["sha256"] for item in manifest}) != 8:
    raise ValueError("Expected eight unique netlists")

(root / "manifest.json").write_text(
    json.dumps(manifest, indent=4) + "\n"
)

print()
print("Configurations:", len(manifest))
print("BUFFER GENERATION PASSED")
