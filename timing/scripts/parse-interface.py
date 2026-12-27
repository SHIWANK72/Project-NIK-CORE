from pathlib import Path
import argparse
import csv

from interface_sta import parse_interface

parser = argparse.ArgumentParser(
    description="Analyze NIK-CORE interface timing"
)

parser.add_argument(
    "--check",
    action="store_true",
    help="Return failure when timing or electrical checks fail"
)

args = parser.parse_args()

root = Path("build/timing/interface")

rows = []

for corner in ["tt", "ss", "ff"]:

    path = root / corner / "sta.log"

    row = parse_interface(path, corner)

    rows.append(row)

    print(f"\n========== {corner.upper()} ==========")

    for key, value in row.items():
        print(f"{key:25s} {value}")

output = root / "interface-summary.csv"

with output.open("w", newline="") as f:

    writer = csv.DictWriter(
        f,
        fieldnames=rows[0].keys()
    )

    writer.writeheader()
    writer.writerows(rows)

passed = sum(
    row["Overall"] == "PASS"
    for row in rows
)

print("\n========== INTERFACE SUMMARY ==========")

print("Reports processed:", len(rows))
print("Overall passed:", passed)
print("Overall failed:", len(rows) - passed)
print("CSV saved:", output)

if args.check and passed != len(rows):
    raise SystemExit("Interface constraint violations detected")
