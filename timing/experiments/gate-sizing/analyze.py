from pathlib import Path
import csv
import json
import re

root = Path("build/experiments/gate-sizing")

manifest = json.loads(
    (root / "manifest.json").read_text()
)

areas = {
    1: 6.2560,
    2: 12.5120,
    4: 21.2704
}

base_area = 985.9456

rows = []

def section(text, start, end):
    return text.split(
        f"========== {start} =========="
    )[1].split(
        f"========== {end} =========="
    )[0]

def worst(text, minimum=1):
    values = re.findall(
        r"([-+]?\d+(?:\.\d+)?)\s+slack\s+\((?:MET|VIOLATED)\)",
        text
    )

    if len(values) < minimum:
        raise ValueError("Incomplete timing paths")

    return min(map(float, values))

def electrical(text):

    counts = {
        "slew": 0,
        "fanout": 0,
        "capacitance": 0
    }

    category = None

    for line in text.splitlines():

        line = line.strip()

        if line == "max slew":
            category = "slew"

        elif line == "max fanout":
            category = "fanout"

        elif line == "max capacitance":
            category = "capacitance"

        elif "(VIOLATED)" in line:

            if category is None:
                raise ValueError("Unknown violation category")

            counts[category] += 1

    return counts

for item in manifest:

    exp = item["experiment"]
    a = item["gate_071"]
    b = item["gate_088"]

    area = base_area - 2 * areas[1] + areas[a] + areas[b]

    overhead = 100 * (area - base_area) / base_area

    for corner in ["tt", "ss", "ff"]:

        path = root / exp / "build/timing/interface" / corner / "sta.log"

        text = path.read_text()

        if "STA COMPLETED" not in text:
            raise ValueError(f"Incomplete report: {path}")

        if re.search(r"Error:|Warning:|No paths", text, re.I):
            raise ValueError(f"Review report: {path}")

        if not re.search(r"^Registers: 23$", text, re.M):
            raise ValueError(f"Register count mismatch: {path}")

        setup = worst(section(
            text, "SETUP ANALYSIS", "HOLD ANALYSIS"
        ))

        hold = worst(section(
            text, "HOLD ANALYSIS", "WORST SLACK"
        ))

        output_setup = worst(section(
            text, "OUTPUT SETUP PATHS", "OUTPUT HOLD PATHS"
        ), 9)

        output_hold = worst(section(
            text, "OUTPUT HOLD PATHS", "RESET RECOVERY"
        ), 9)

        recovery = worst(section(
            text, "RESET RECOVERY", "RESET REMOVAL"
        ), 23)

        removal = worst(section(
            text, "RESET REMOVAL", "ELECTRICAL VIOLATIONS"
        ), 23)

        violations = electrical(section(
            text,
            "ELECTRICAL VIOLATIONS",
            "INTERFACE CHECKS COMPLETED"
        ))

        tns = float(re.search(
            r"^tns\s+([-+]?\d+(?:\.\d+)?)",
            text,
            re.M
        ).group(1))

        timing_ok = min(
            setup, hold, output_setup,
            output_hold, recovery, removal
        ) >= 0 and tns >= 0

        electrical_ok = sum(violations.values()) == 0

        rows.append({
            "Experiment": exp,
            "Corner": corner.upper(),
            "Gate071": a,
            "Gate088": b,
            "Estimated_area_um2": round(area, 4),
            "Area_overhead_pct": round(overhead, 4),
            "Internal_setup_ns": setup,
            "Internal_hold_ns": hold,
            "Output_setup_ns": output_setup,
            "Output_hold_ns": output_hold,
            "Recovery_ns": recovery,
            "Removal_ns": removal,
            "TNS_ns": tns,
            "Slew_entries": violations["slew"],
            "Fanout_entries": violations["fanout"],
            "Cap_entries": violations["capacitance"],
            "Timing": "PASS" if timing_ok else "FAIL",
            "Electrical": "PASS" if electrical_ok else "FAIL",
            "Overall": "PASS" if timing_ok and electrical_ok else "FAIL"
        })

if len(rows) != 27:
    raise ValueError("Expected 27 results")

if len({(r["Experiment"], r["Corner"]) for r in rows}) != 27:
    raise ValueError("Duplicate experiment results")

output = root / "results.csv"

with output.open("w", newline="") as f:
    writer = csv.DictWriter(f, fieldnames=rows[0].keys())
    writer.writeheader()
    writer.writerows(rows)

print("========== GATE SIZING RESULTS ==========")

print(
    f"{'Experiment':12s} {'PVT':4s} "
    f"{'Setup':>9s} {'Hold':>9s} "
    f"{'Slew':>5s} {'Fan':>4s} {'Cap':>4s} "
    f"{'Timing':>7s} {'Overall':>8s}"
)

for r in rows:

    setup = min(
        r["Internal_setup_ns"],
        r["Output_setup_ns"]
    )

    hold = min(
        r["Internal_hold_ns"],
        r["Output_hold_ns"]
    )

    print(
        f"{r['Experiment']:12s} {r['Corner']:4s} "
        f"{setup:9.5f} {hold:9.5f} "
        f"{r['Slew_entries']:5d} "
        f"{r['Fanout_entries']:4d} "
        f"{r['Cap_entries']:4d} "
        f"{r['Timing']:>7s} {r['Overall']:>8s}"
    )

print()
print("Reports processed:", len(rows))
print("Timing passed:", sum(r["Timing"] == "PASS" for r in rows))
print("Electrical passed:", sum(r["Electrical"] == "PASS" for r in rows))
print("Overall passed:", sum(r["Overall"] == "PASS" for r in rows))
print("CSV saved:", output)
