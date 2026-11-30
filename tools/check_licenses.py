#!/usr/bin/env python3
"""Every asset under data/ must be listed in a CREDITS*.md manifest (code is MIT and exempt)."""
import pathlib, sys

root = pathlib.Path(__file__).resolve().parent.parent / "data"
code = {".lua", ".glsl", ".md", ".py", ".asm", ".blocks", ".c", ".h", ".scm", ".hs"}  # source code: MIT
manifests = "".join(p.read_text(encoding="utf-8") for p in root.rglob("CREDITS*.md"))
missing = [str(p.relative_to(root)) for p in sorted(root.rglob("*"))
           if p.is_file() and p.suffix not in code and p.name not in manifests]
for m in missing:
    print("not in any CREDITS manifest:", m)
print(f"license check: {'FAILED' if missing else 'ok'}")
sys.exit(1 if missing else 0)
