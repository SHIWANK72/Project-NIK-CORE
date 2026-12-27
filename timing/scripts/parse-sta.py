from pathlib import Path
import csv
import re
import sys

MODES = ("baseline", "constrained")
CORNERS = ("tt", "ss", "ff")

root = Path("build/timing")

number = r"([-+]?\d+(?:\.\d+)?)"

rows = []

def extract(text, pattern):
    match = re.search(pattern, text, re.I | re.M)
    if not match:
        raise ValueError(f"Missing timing field: {pattern}")
    return match.group(1)

def warning_count(text, pattern):
    match = re.search(pattern, text, re.I)
    return int(match.group(1)) if match else 0

def worst_slack(section):
    values = re.findall(
        number + r"\s+slack\s+\((?:MET|VIOLATED)\)",
        section,
        re.I
    )

    if not values:
        raise ValueError("No timing paths found")

    return min(float(value) for value in values)

for mode in MODES:

    sdc = Path(f"timing/constraints/{mode}.sdc").read_text()

    period = float(extract(sdc, r"-period\s+" + number))

    if period <= 0:
        raise ValueError("Invalid clock period")

    for corner in CORNERS:

        path = root / mode / corner / "sta.log"

        if not path.is_file():
            sys.exit(f"Missing report: {path}")

        text = path.read_text()

        if re.search(r"Error:|syntax error|No paths", text, re.I):
            sys.exit(f"Invalid report: {path}")

        if "STA COMPLETED" not in text:
            sys.exit(f"Incomplete report: {path}")

        actual_corner = extract(text, r"^Corner:\s+(\S+)")

        if actual_corner.lower() != corner:
            sys.exit(f"Corner mismatch: {path}")

        setup_section = text.split(
            "SETUP ANALYSIS", 1
        )[1].split("HOLD ANALYSIS", 1)[0]

        hold_section = text.split(
            "HOLD ANALYSIS", 1
        )[1].split("WORST SLACK", 1)[0]

        setup = worst_slack(setup_section)
        hold = worst_slack(hold_section)

        tns = float(extract(text, r"^tns\s+" + number))

        registers = int(extract(text, r"Registers:\s+(\d+)"))

        blocks = re.split(
            r"(?=^Startpoint:)",
            setup_section,
            flags=re.M
        )

        paths = [
            b for b in blocks
            if re.search(r"slack\s+\((MET|VIOLATED)\)", b)
        ]

        critical = min(paths, key=worst_slack)

        start = extract(critical, r"Startpoint:\s+(\S+)")
        end = extract(critical, r"Endpoint:\s+(\S+)")

        minimum_period = period - setup

        if minimum_period <= 0:
            sys.exit(f"Invalid minimum period: {path}")

        fmax = 1000.0 / minimum_period

        inputs = warning_count(
            text, r"(\d+) input ports? missing set_input_delay"
        )

        outputs = warning_count(
            text, r"(\d+) output ports? missing set_output_delay"
        )

        unconstrained = warning_count(
            text, r"(\d+) unconstrained endpoints?"
        )

        status = (
            "PASS"
            if setup >= 0 and hold >= 0 and tns == 0
            and "(VIOLATED)" not in setup_section
            and "(VIOLATED)" not in hold_section
            else "FAIL"
        )

        coverage = (
            "INCOMPLETE"
            if inputs or outputs or unconstrained
            else "REVIEW"
        )

        rows.append({
            "Mode": mode,
            "Corner": corner.upper(),
            "Registers": registers,
            "Period_ns": period,
            "Setup_ns": setup,
            "Hold_ns": hold,
            "TNS_ns": tns,
            "Minimum_Period_ns": round(minimum_period, 5),
            "Estimated_Fmax_MHz": round(fmax, 2),
            "Startpoint": start,
            "Endpoint": end,
            "Missing_inputs": inputs,
            "Missing_outputs": outputs,
            "Unconstrained": unconstrained,
            "Internal_timing": status,
            "Coverage": coverage
        })

        print(
            f"{mode:12} {corner.upper()} "
            f"Setup={setup:.5f} ns "
            f"Hold={hold:.5f} ns "
            f"Fmax={fmax:.2f} MHz "
            f"{status} Coverage={coverage}"
        )

if len(rows) != len(MODES) * len(CORNERS):
    sys.exit("Incomplete corner set")

output = root / "sta-summary.csv"

with output.open("w", newline="") as f:
    writer = csv.DictWriter(
        f,
        fieldnames=list(rows[0].keys())
    )
    writer.writeheader()
    writer.writerows(rows)

print("\nReports processed:", len(rows))
print("CSV saved:", output)

if any(row["Internal_timing"] != "PASS" for row in rows):
    sys.exit("Internal timing violations detected")

print("ALL INTERNAL TIMING CHECKS PASSED")
