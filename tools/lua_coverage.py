#!/usr/bin/env python3
"""Merge Lua lcov files written by `bytestorm --lua-coverage` and enforce a threshold.
Only files under data/ count (game scripts); test helpers are not measured."""
import sys
from collections import defaultdict

def main():
    if len(sys.argv) < 3:
        print("usage: lua_coverage.py MIN_PERCENT FILE.info...")
        return 2
    minimum = float(sys.argv[1])
    lines = defaultdict(dict)
    for path in sys.argv[2:]:
        current = None
        for raw in open(path, encoding="utf-8"):
            raw = raw.strip()
            if raw.startswith("SF:"):
                current = raw[3:] if ("/data/" in raw or raw[3:].startswith("data/")) else None
            elif raw.startswith("DA:") and current:
                line, hits = raw[3:].split(",")
                lines[current][int(line)] = lines[current].get(int(line), 0) + int(hits)
    total = sum(len(v) for v in lines.values())
    hit = sum(1 for v in lines.values() for h in v.values() if h)
    for f in sorted(lines):
        missed = sorted(l for l, h in lines[f].items() if not h)
        pct = 100.0 * (len(lines[f]) - len(missed)) / max(1, len(lines[f]))
        print(f"{pct:6.1f}%  {f}" + (f"  missed: {missed[:20]}" if missed else ""))
    pct = 100.0 * hit / max(1, total)
    print(f"Lua line coverage: {pct:.1f}% ({hit}/{total}), required {minimum}%")
    return 0 if total and pct >= minimum else 1

if __name__ == "__main__":
    sys.exit(main())
