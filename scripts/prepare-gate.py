from pathlib import Path
import re

source = Path("synthesis/netlist/nik-core-sky130.v")
target = Path("build/formal/processor-top-gate.v")

target.parent.mkdir(parents=True, exist_ok=True)

text = source.read_text()

text, count = re.subn(
    r'\bmodule\s+processor_top\b',
    'module processor_top_gate',
    text
)

if count != 1:
    raise SystemExit("Unexpected module declaration count")

target.write_text(text)

print("Gate model generated successfully")
