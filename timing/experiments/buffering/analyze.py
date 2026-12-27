from pathlib import Path
import csv
import hashlib
import json
import sys

sys.path.insert(
    0,
    str(Path(__file__).resolve().parents[2] / "scripts")
)

from interface_sta import parse_interface

root = Path("build/experiments/buffering")

manifest = json.loads(
    (root / "manifest.json").read_text()
)

expected = [
    "b0-reference",
    "b1-output",
    "b2-internal",
    "b3-both",
    "b4-fanout",
    "b5-reset",
    "b6-strength1",
    "b7-strength4"
]

if [item["experiment"] for item in manifest] != expected:
    raise SystemExit("Unexpected experiment matrix")

rows = []
summary = []

for item in manifest:

    name = item["experiment"]
    directory = root / name

    netlist = directory / "processor-top.v"

    digest = hashlib.sha256(
        netlist.read_bytes()
    ).hexdigest()

    if digest != item["sha256"]:
        raise SystemExit(f"Checksum mismatch: {name}")

    sta_input = directory / "build/synthesis/nik-core-sky130.v"

    if sta_input.read_bytes() != netlist.read_bytes():
        raise SystemExit(f"STA input mismatch: {name}")

    current = []

    for corner in ["tt", "ss", "ff"]:

        path = (
            directory /
            "build/timing/interface" /
            corner /
            "sta.log"
        )

        result = parse_interface(path, corner)

        row = {
            "Experiment": name,
            "Buffer_strength": item["strength"],
            "Added_buffers": item["added_buffers"],
            "Cells": item["cells"],
            "Estimated_area_um2": item["estimated_area_um2"],
            "Area_overhead_pct": item["area_overhead_pct"],
            **result
        }

        rows.append(row)
        current.append(row)

    summary.append({
        "Experiment": name,
        "Cells": item["cells"],
        "Estimated_area_um2": item["estimated_area_um2"],
        "Area_overhead_pct": item["area_overhead_pct"],
        "Worst_setup_ns": min(
            r["Worst_setup_ns"] for r in current
        ),
        "Worst_hold_ns": min(
            r["Worst_hold_ns"] for r in current
        ),
        "Worst_recovery_ns": min(
            r["Recovery_ns"] for r in current
        ),
        "Worst_removal_ns": min(
            r["Removal_ns"] for r in current
        ),
        "Max_slew_entries": max(
            r["Slew_entries"] for r in current
        ),
        "Max_fanout_entries": max(
            r["Fanout_entries"] for r in current
        ),
        "Max_cap_entries": max(
            r["Cap_entries"] for r in current
        ),
        "All_corners": (
            "PASS"
            if all(r["Overall"] == "PASS" for r in current)
            else "FAIL"
        )
    })

if len(rows) != 24 or len(summary) != 8:
    raise SystemExit("Incomplete experiment results")

for filename, data in [
    ("results.csv", rows),
    ("summary.csv", summary)
]:

    output = root / filename

    with output.open("w", newline="") as f:

        writer = csv.DictWriter(
            f,
            fieldnames=data[0].keys()
        )

        writer.writeheader()
        writer.writerows(data)

    print("Saved:", output)

print("\n========== BUFFERING SUMMARY ==========")

for row in summary:

    print(
        f"{row['Experiment']:18s} "
        f"Area={row['Estimated_area_um2']:10.4f} "
        f"Setup={row['Worst_setup_ns']:9.5f} "
        f"Hold={row['Worst_hold_ns']:9.5f} "
        f"{row['All_corners']}"
    )

passing = [
    row for row in summary
    if row["All_corners"] == "PASS"
]

print("\nPassing configurations:", len(passing))

if not passing:
    raise SystemExit("No passing configuration")

best_area = min(
    passing,
    key=lambda r: r["Estimated_area_um2"]
)

best_setup = max(
    passing,
    key=lambda r: r["Worst_setup_ns"]
)

print("Minimum-area candidate:", best_area["Experiment"])
print("Maximum-setup candidate:", best_setup["Experiment"])

print("\nBUFFERING ANALYSIS COMPLETED")
