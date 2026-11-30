#!/usr/bin/env python3
"""'Real subset' check: what kids write on the KITE-16 must also work outside the game.
- every KITE Python file in data/ (and extra directories given as arguments, e.g. the Python the
  Blocks samples compile to) must be valid CPython 3 syntax;
- every KITE C file and C example in the books must compile with gcc against kite.h;
- every KITE Scheme file and Scheme example in the books must load in chibi-scheme;
- every KITE Haskell file and Haskell example in the books must type-check with GHC.
A missing gcc/chibi-scheme/ghc skips that part locally; CI sets FIDELITY_REQUIRE=1."""
import os, pathlib, re, shutil, subprocess, sys, tempfile

root = pathlib.Path(__file__).resolve().parent.parent
data = root / "data"
bad = 0


def report(ok, what, msg=""):
    global bad
    if not ok:
        bad += 1
        print(f"{what}: {msg.strip()}")


def book_examples(lang):
    for book in sorted((data / "core" / "books").rglob("*.md")):
        for i, m in enumerate(re.finditer(r"```" + lang + r"\n(.*?)```", book.read_text(encoding="utf-8"), re.S)):
            yield f"{book.relative_to(data)}#{lang}{i + 1}", m.group(1)


def need(tool):
    if shutil.which(tool):
        return True
    if os.environ.get("FIDELITY_REQUIRE"):
        report(False, tool, "not installed")
    else:
        print(f"fidelity: {tool} not found, skipping that check")
    return False


# Python
py = sorted(data.rglob("*.py")) + [f for d in sys.argv[1:] for f in sorted(pathlib.Path(d).rglob("*.py"))]
for f in py:
    try:
        compile(f.read_text(encoding="utf-8"), str(f), "exec")
    except SyntaxError as e:
        report(False, f"{f}:{e.lineno}", f"not valid Python: {e.msg}")
count = len(py)

with tempfile.TemporaryDirectory() as tmp:
    tmp = pathlib.Path(tmp)
    # C
    c_files = [(str(f), f.read_text(encoding="utf-8")) for f in sorted(data.rglob("*.c"))] + list(book_examples("c"))
    if need("gcc"):
        for i, (name, src) in enumerate(c_files):
            f = tmp / f"c{i}.c"
            f.write_text(src, encoding="utf-8")
            r = subprocess.run(["gcc", "-std=c99", "-fsyntax-only", "-fno-builtin", "-Wall", "-Wno-unused", "-Werror",
                                "-I", str(data / "core" / "kite"), str(f)], capture_output=True, text=True)
            report(r.returncode == 0, name, "not real C:\n" + r.stderr)
        count += len(c_files)
    # Scheme
    scm_files = [(str(f), f.read_text(encoding="utf-8")) for f in sorted(data.rglob("*.scm"))] + list(book_examples("scheme"))
    if need("chibi-scheme"):
        for i, (name, src) in enumerate(scm_files):
            f = tmp / f"s{i}.scm"
            f.write_text(src, encoding="utf-8")
            driver = tmp / f"d{i}.scm"
            driver.write_text("(import (scheme small))\n"
                              f'(load "{root / "tools" / "kite_stub.scm"}")\n'
                              f'(load "{data / "core" / "kite" / "prelude.scm"}")\n(load "{f}")\n', encoding="utf-8")
            r = subprocess.run(["chibi-scheme", str(driver)], capture_output=True, text=True, timeout=30)
            ok = r.returncode == 0 and "ERROR" not in r.stderr and "ERROR" not in r.stdout
            report(ok, name, "not real Scheme:\n" + r.stderr + r.stdout)
        count += len(scm_files)
    # Haskell
    hs_files = [(str(f), f.read_text(encoding="utf-8")) for f in sorted(data.rglob("main.hs"))] + list(book_examples("haskell"))
    if need("ghc"):
        for i, (name, src) in enumerate(hs_files):
            d = tmp / f"h{i}"
            d.mkdir()
            (d / "Cart.hs").write_text("module Cart where\n" + src, encoding="utf-8")
            r = subprocess.run(["ghc", "-fno-code", "-v0", "-i" + str(root / "tools"), "-outputdir", str(d), str(d / "Cart.hs")],
                               capture_output=True, text=True, timeout=120)
            report(r.returncode == 0, name, "not real Haskell:\n" + r.stderr)
        count += len(hs_files)

print(f"fidelity: {count - bad}/{count} programs are real Python, C, Scheme and Haskell")
sys.exit(1 if bad else 0)
