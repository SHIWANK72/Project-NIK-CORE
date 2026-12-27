from pathlib import Path
import hashlib
import json
import re
from itertools import product

root = Path("build/experiments/gate-sizing")

reference = Path(
    "synthesis/netlist/nik-core-sky130.v"
).read_bytes()

manifest = json.loads(
    (root / "manifest.json").read_text()
)

expected = list(zip(
    "abcdefghi",
    product((1, 2, 4), repeat=2)
))

if len(manifest) != 9:
    raise SystemExit("Expected nine configurations")

passed = 0

print("========== STRUCTURAL VERIFICATION ==========")

for item, (label, (a, b)) in zip(manifest, expected):

    name = item["experiment"]

    if name != f"{label}-x{a}-x{b}":
        raise SystemExit("Unexpected experiment name")

    if (item["gate_071"], item["gate_088"]) != (a, b):
        raise SystemExit("Unexpected drive strengths")

    path = root / name / "processor-top.v"

    data = path.read_bytes()

    digest = hashlib.sha256(data).hexdigest()

    if digest != item["sha256"]:
        raise SystemExit(f"Checksum mismatch: {name}")

    analyzed = (
        root / name / "build/synthesis/nik-core-sky130.v"
    ).read_bytes()

    if analyzed != data:
        raise SystemExit(f"STA input mismatch: {name}")

    normalized = data

    for instance, strength in [
        ("_071_", a),
        ("_088_", b)
    ]:

        pattern = (
            rb"\bsky130_fd_sc_hd__nor4_"
            + str(strength).encode()
            + rb"(?=\s+"
            + instance.encode()
            + rb"\s*\()"
        )

        normalized, count = re.subn(
            pattern,
            b"sky130_fd_sc_hd__nor4_1",
            normalized
        )

        if count != 1:
            raise SystemExit(
                f"Unexpected instance: {name} {instance}"
            )

    if normalized != reference:
        raise SystemExit(
            f"Unexpected structural change: {name}"
        )

    passed += 1

    print(f"{name:12s} STRUCTURE PASS")

print()
print("Total configurations:", len(manifest))
print("Passed:", passed)
print("Failed:", len(manifest) - passed)

print("STRUCTURAL VERIFICATION PASSED")
