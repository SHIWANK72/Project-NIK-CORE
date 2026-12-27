from pathlib import Path
from itertools import product
import hashlib
import json
import re

source = Path("build/synthesis/nik-core-sky130.v")
reference = Path("synthesis/netlist/nik-core-sky130.v")
root = Path("build/experiments/gate-sizing")

if not source.is_file():
    raise SystemExit("Mapped netlist missing")

if source.read_bytes() != reference.read_bytes():
    raise SystemExit("Reference netlist mismatch")

original = source.read_text()

strengths = (1, 2, 4)

manifest = []

def replace_gate(text, instance, strength):

    pattern = (
        r"\bsky130_fd_sc_hd__nor4_1"
        r"(?=\s+" + re.escape(instance) + r"\s*\()"
    )

    updated, count = re.subn(
        pattern,
        f"sky130_fd_sc_hd__nor4_{strength}",
        text
    )

    if count != 1:
        raise ValueError(
            f"{instance}: expected one NOR4_1, found {count}"
        )

    return updated

print("========== NIK-CORE GATE SIZING ==========")

for label, (a, b) in zip(
    "ABCDEFGHI",
    product(strengths, repeat=2)
):

    name = f"{label.lower()}-x{a}-x{b}"

    directory = root / name

    directory.mkdir(parents=True, exist_ok=True)

    modified = replace_gate(original, "_071_", a)
    modified = replace_gate(modified, "_088_", b)

    before = original.splitlines()
    after = modified.splitlines()

    if len(before) != len(after):
        raise ValueError("Unexpected line count change")

    changes = sum(
        x != y for x, y in zip(before, after)
    )

    expected = int(a != 1) + int(b != 1)

    if changes != expected:
        raise ValueError(f"Unexpected changes in {name}")

    target = directory / "processor-top.v"

    target.write_text(modified)

    digest = hashlib.sha256(
        target.read_bytes()
    ).hexdigest()

    manifest.append({
        "experiment": name,
        "gate_071": a,
        "gate_088": b,
        "changed_lines": changes,
        "sha256": digest
    })

    print(
        f"{name:12s} "
        f"_071_=X{a} "
        f"_088_=X{b} "
        f"Changes={changes}"
    )

if len({item["sha256"] for item in manifest}) != 9:
    raise ValueError("Expected nine unique netlists")

(root / "manifest.json").write_text(
    json.dumps(manifest, indent=4) + "\n"
)

print()
print("Total configurations:", len(manifest))
print("Unique netlists: 9")
print("NETLIST GENERATION PASSED")
