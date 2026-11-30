#!/usr/bin/env python3
"""'Real subset' check: every KITE Python file in data/ must also be valid CPython 3 syntax,
so what kids learn in the game works outside it too. Extra directories (e.g. the Python that the
Blocks samples compile to, from `--tool blocks2py`) can be passed as arguments."""
import pathlib, sys

root = pathlib.Path(__file__).resolve().parent.parent / "data"
bad = 0
files = sorted(root.rglob("*.py")) + [f for d in sys.argv[1:] for f in sorted(pathlib.Path(d).rglob("*.py"))]
for f in files:
    try:
        compile(f.read_text(encoding="utf-8"), str(f), "exec")
    except SyntaxError as e:
        bad += 1
        print(f"{f}:{e.lineno}: not valid Python: {e.msg}")
print(f"fidelity: {len(files) - bad}/{len(files)} Python files are real Python")
sys.exit(1 if bad else 0)
