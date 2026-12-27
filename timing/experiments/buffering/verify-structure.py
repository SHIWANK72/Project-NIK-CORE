from pathlib import Path
import hashlib
import json
import re

root = Path("build/experiments/buffering")

reference = Path(
    "synthesis/netlist/nik-core-sky130.v"
).read_text()

manifest = json.loads(
    (root / "manifest.json").read_text()
)

expected = {
    "b0-reference": (0, 0),
    "b1-output": (1, 2),
    "b2-internal": (1, 2),
    "b3-both": (2, 2),
    "b4-fanout": (4, 2),
    "b5-reset": (7, 2),
    "b6-strength1": (7, 1),
    "b7-strength4": (7, 4)
}

if [item["experiment"] for item in manifest] != list(expected):
    raise SystemExit("Unexpected experiment matrix")

connections = {
    "zero": ("eco_zero_raw", "cpu_zero", 1),
    "select": ("eco_select_raw", "_040_", 1),
    "nand_0": ("_027_", "eco_nand_0", 6),
    "nand_1": ("_027_", "eco_nand_1", 5),
    "reset_0": ("rst", "eco_reset_0", 8),
    "reset_1": ("rst", "eco_reset_1", 8),
    "reset_2": ("rst", "eco_reset_2", 7)
}

pattern = re.compile(
    r"^  sky130_fd_sc_hd__buf_(1|2|4) "
    r"eco_buf_(\w+) \(\n"
    r"    \.A\((\w+)\),\n"
    r"    \.X\((\w+)\)\n"
    r"  \);\n",
    re.MULTILINE
)

passed = 0

for item in manifest:

    name = item["experiment"]
    directory = root / name
    path = directory / "processor-top.v"

    digest = hashlib.sha256(
        path.read_bytes()
    ).hexdigest()

    if digest != item["sha256"]:
        raise SystemExit(f"{name}: checksum mismatch")

    sta_input = directory / "build/synthesis/nik-core-sky130.v"

    if path.read_bytes() != sta_input.read_bytes():
        raise SystemExit(f"{name}: STA input mismatch")

    text = path.read_text()

    count, strength = expected[name]

    matches = pattern.findall(text)

    if len(matches) != count:
        raise SystemExit(f"{name}: buffer count mismatch")

    labels = [m[1] for m in matches]

    if name == "b2-internal":
        required = ["select"]
    else:
        required = list(connections)[:count]

    if sorted(labels) != sorted(required):
        raise SystemExit(f"{name}: unexpected buffer topology")

    normalized = pattern.sub("", text)

    for drive, label, inp, out in matches:

        if int(drive) != strength:
            raise SystemExit(f"{name}: wrong drive strength")

        expected_in, expected_out, loads = connections[label]

        if (inp, out) != (expected_in, expected_out):
            raise SystemExit(f"{name}: incorrect buffer wiring")

        if label in ("zero", "select"):
            wire = inp
            original = out
        else:
            wire = out
            original = inp

        declaration = f"  wire {wire};\n"

        if normalized.count(declaration) != 1:
            raise SystemExit(f"{name}: wire declaration mismatch")

        normalized = normalized.replace(declaration, "")

        wire_pattern = r"\b" + re.escape(wire) + r"\b"

        normalized, replacements = re.subn(
            wire_pattern,
            original,
            normalized
        )

        if replacements != loads:
            raise SystemExit(
                f"{name}: unexpected connections on {wire}"
            )

    if "eco_" in normalized:
        raise SystemExit(f"{name}: residual ECO identifier")

    if normalized != reference:
        raise SystemExit(f"{name}: connectivity mismatch")

    print(
        f"{name:18s} "
        f"Buffers={count} "
        f"CONNECTIVITY PASS"
    )

    passed += 1

print()
print("Configurations checked:", len(manifest))
print("Passed:", passed)
print("Failed:", len(manifest) - passed)

print("BUFFER STRUCTURAL EQUIVALENCE PASSED")
