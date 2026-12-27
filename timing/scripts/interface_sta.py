from pathlib import Path
import re


def section(text, start, end):

    first = f"========== {start} =========="
    last = f"========== {end} =========="

    if text.count(first) != 1 or text.count(last) != 1:
        raise ValueError(f"Invalid report section: {start}")

    body = text.split(first, 1)[1]

    if last not in body:
        raise ValueError(f"Incorrect section order: {start}")

    return body.split(last, 1)[0]


def worst_slack(text, minimum=1):

    matches = re.findall(
        r"([-+]?\d+(?:\.\d+)?)\s+slack\s+\((MET|VIOLATED)\)",
        text
    )

    if len(matches) < minimum:
        raise ValueError("Incomplete timing path coverage")

    return min(float(value) for value, status in matches)


def electrical_counts(text):

    counts = {
        "max slew": 0,
        "max fanout": 0,
        "max capacitance": 0
    }

    category = None

    for line in text.splitlines():

        line = line.strip()

        if line in counts:
            category = line

        elif "(VIOLATED)" in line:

            if category is None:
                raise ValueError("Unknown electrical violation")

            counts[category] += 1

    return counts


def parse_interface(path, corner):

    path = Path(path)
    text = path.read_text()

    if re.search(
        r"Error:|Warning:|syntax error|No paths",
        text,
        re.I
    ):
        raise ValueError(f"Review STA diagnostics: {path}")

    if "========== STA COMPLETED ==========" not in text:
        raise ValueError(f"Incomplete report: {path}")

    match = re.search(
        r"^Corner:\s+(\S+)",
        text,
        re.M
    )

    if not match or match.group(1).lower() != corner.lower():
        raise ValueError(f"Corner mismatch: {path}")

    if not re.search(r"^Registers: 23$", text, re.M):
        raise ValueError(f"Unexpected register count: {path}")

    internal_setup = worst_slack(section(
        text,
        "SETUP ANALYSIS",
        "HOLD ANALYSIS"
    ))

    internal_hold = worst_slack(section(
        text,
        "HOLD ANALYSIS",
        "WORST SLACK"
    ))

    output_setup = worst_slack(section(
        text,
        "OUTPUT SETUP PATHS",
        "OUTPUT HOLD PATHS"
    ), 9)

    output_hold = worst_slack(section(
        text,
        "OUTPUT HOLD PATHS",
        "RESET RECOVERY"
    ), 9)

    recovery = worst_slack(section(
        text,
        "RESET RECOVERY",
        "RESET REMOVAL"
    ), 23)

    removal = worst_slack(section(
        text,
        "RESET REMOVAL",
        "ELECTRICAL VIOLATIONS"
    ), 23)

    violations = electrical_counts(section(
        text,
        "ELECTRICAL VIOLATIONS",
        "INTERFACE CHECKS COMPLETED"
    ))

    match = re.search(
        r"^tns\s+([-+]?\d+(?:\.\d+)?)",
        text,
        re.M
    )

    if not match:
        raise ValueError(f"Missing TNS: {path}")

    tns = float(match.group(1))

    setup = min(internal_setup, output_setup)
    hold = min(internal_hold, output_hold)

    timing_text = text.split(
        "========== ELECTRICAL VIOLATIONS =========="
    )[0]

    timing_ok = (
        min(setup, hold, recovery, removal) >= 0
        and tns == 0
        and "slack (VIOLATED)" not in timing_text
    )

    electrical_ok = sum(violations.values()) == 0

    return {
        "Corner": corner.upper(),
        "Registers": 23,
        "Internal_setup_ns": internal_setup,
        "Internal_hold_ns": internal_hold,
        "Output_setup_ns": output_setup,
        "Output_hold_ns": output_hold,
        "Worst_setup_ns": setup,
        "Worst_hold_ns": hold,
        "Recovery_ns": recovery,
        "Removal_ns": removal,
        "TNS_ns": tns,
        "Slew_entries": violations["max slew"],
        "Fanout_entries": violations["max fanout"],
        "Cap_entries": violations["max capacitance"],
        "Timing": "PASS" if timing_ok else "FAIL",
        "Electrical": "PASS" if electrical_ok else "FAIL",
        "Overall": "PASS" if timing_ok and electrical_ok else "FAIL"
    }
