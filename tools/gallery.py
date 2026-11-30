#!/usr/bin/env python3
"""The KITE-Net gallery: carts that players shared through pull requests.

  gallery.py check DIR         validate every DIR/*.kitecart (same rules as the game's importer)
  gallery.py page DIR OUT      write the static gallery page (OUT/index.html + OUT/carts/)
  gallery.py pack CART_DIR ID  print a .kitecart for a cart folder (to seed or update an entry)
"""
import base64, html, json, os, re, shutil, sys

LANGS = {"python", "asm", "blocks", "c", "scheme", "haskell"}
MAX_FILES, MAX_BYTES = 64, 4 * 1024 * 1024
PATH = re.compile(r"^[a-z0-9_][a-z0-9_./-]*$")


def load(path):
    """Return (pack, info) or raise ValueError with the reason."""
    with open(path, encoding="utf-8") as f:
        t = json.load(f)
    if t.get("kitecart") != 1 or not isinstance(t.get("files"), dict):
        raise ValueError("not a kitecart")
    cid = t.get("id")
    if not isinstance(cid, str) or not re.fullmatch(r"[a-z0-9_]{1,32}", cid):
        raise ValueError("bad id")
    if os.path.basename(path) != cid + ".kitecart":
        raise ValueError("file name must be <id>.kitecart")
    total = 0
    for p, data in t["files"].items():
        if len(p) > 96 or not PATH.match(p) or ".." in p or "//" in p:
            raise ValueError("bad file name " + p)
        total += len(base64.b64decode(data, validate=True))
    if len(t["files"]) > MAX_FILES or total > MAX_BYTES:
        raise ValueError("too big")
    info = json.loads(base64.b64decode(t["files"].get("cart.json", "")) or b"{}")
    if info.get("language") not in LANGS:
        raise ValueError("cart.json needs a known language")
    author = info.get("author", "")
    if not isinstance(author, str) or not author or len(author) > 24 or re.search(r"@|https?:|www\.|\d{5,}", author):
        raise ValueError("author must be a short nickname (no e-mail, links or numbers)")
    return t, info


def check(d):
    files = sorted(f for f in os.listdir(d) if f.endswith(".kitecart"))
    bad = 0
    for f in files:
        try:
            load(os.path.join(d, f))
        except (ValueError, json.JSONDecodeError, UnicodeDecodeError) as e:
            print(f"gallery: {f}: {e}")
            bad += 1
    print(f"gallery: {len(files) - bad} of {len(files)} carts ok")
    return 1 if bad else 0


def page(d, out):
    os.makedirs(os.path.join(out, "carts"), exist_ok=True)
    rows = []
    for f in sorted(x for x in os.listdir(d) if x.endswith(".kitecart")):
        t, info = load(os.path.join(d, f))
        shutil.copy(os.path.join(d, f), os.path.join(out, "carts", f))
        rows.append(f'<li><a download href="carts/{html.escape(f)}">{html.escape(info.get("title", t["id"]))}</a>'
                    f' <span>{html.escape(info["language"])} · {html.escape(info["author"])}</span></li>')
    with open(os.path.join(out, "index.html"), "w", encoding="utf-8") as fh:
        fh.write(f"""<!doctype html><html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1"><title>KITE-Net Gallery</title>
<style>body{{background:#101828;color:#e8e8e8;font:16px monospace;margin:2em auto;max-width:44em;padding:0 1em}}
a{{color:#ffa300}}span{{color:#7e8c99}}li{{margin:.6em 0}}</style></head><body>
<h1>KITE-Net Gallery</h1>
<p>Games made by Byte Storm players. Download one, then press <b>Import cart</b> under the game.<br>
Spiele von Byte-Storm-Spielern. Lade eins herunter und drücke dann <b>Import cart</b> unter dem Spiel.</p>
<ul>{''.join(rows)}</ul>
<p><a href="../">Play Byte Storm</a></p></body></html>
""")
    return 0


def pack(cart_dir, cid):
    files = {}
    for root, _, names in os.walk(cart_dir):
        for n in names:
            full = os.path.join(root, n)
            with open(full, "rb") as fh:
                files[os.path.relpath(full, cart_dir).replace(os.sep, "/")] = base64.b64encode(fh.read()).decode()
    title = json.load(open(os.path.join(cart_dir, "cart.json"), encoding="utf-8")).get("title", cid)
    print(json.dumps({"kitecart": 1, "id": cid, "title": title, "files": files}, sort_keys=True))
    return 0


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "check" and len(sys.argv) == 3: sys.exit(check(sys.argv[2]))
    if cmd == "page" and len(sys.argv) == 4: sys.exit(page(sys.argv[2], sys.argv[3]))
    if cmd == "pack" and len(sys.argv) == 4: sys.exit(pack(sys.argv[2], sys.argv[3]))
    sys.exit(__doc__)
