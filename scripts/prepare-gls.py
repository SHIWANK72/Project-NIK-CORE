from pathlib import Path
import re

source = Path("build/synthesis/nik-core-sky130.v")
target = Path("build/gls/processor-top-gate.v")

if not source.is_file():
    raise SystemExit("Run SKY130 synthesis first")

target.parent.mkdir(parents=True, exist_ok=True)

text = source.read_text()

text, count = re.subn(
    r'\bmodule\s+processor_top\b',
    'module processor_top_gate',
    text
)

if count != 1:
    raise SystemExit("Unexpected top module count")

target.write_text(text)

print("Fresh gate model generated")
print("Source:", source)
print("Output:", target)
