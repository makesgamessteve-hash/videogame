#!/usr/bin/env python3
"""Every Lua function the engine registers must be named in docs/lua-api.md."""
import glob, re, sys

doc = open("docs/lua-api.md", encoding="utf-8").read()
missing = []
for f in sorted(glob.glob("src/script/*.c")):
    src = open(f, encoding="utf-8").read()
    for table in re.finditer(r"luaL_Reg\s+(\w+)\[\]\s*=\s*\{(.*?)\{NULL", src, re.S):
        for name in re.findall(r'\{"(\w+)",', table.group(2)):
            pattern = r"bs\.%s\b" % name if table.group(1) in ("api", "fns") else r"(m|tex):%s\b" % name
            if not re.search(pattern, doc):
                missing.append(f"{table.group(1)}.{name}")
if missing:
    sys.exit("lua-api.md is missing: " + ", ".join(missing))
print("api docs: complete")
