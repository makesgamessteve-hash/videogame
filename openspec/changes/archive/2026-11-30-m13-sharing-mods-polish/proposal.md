# Proposal

## Why
v1.0 should let kids share what they make, let the community extend the game, and work well for more players: gamepads, VR headsets, slower machines, and players who are sensitive to flashes or find the storms too hard.

## What Changes
- **`.kitecart` files**: one JSON file holds a whole cart (base64 files). KITE-Net gets a **Share** tab.
  - **Export** writes the file to `exports/`. In the browser, it also downloads.
  - **Import** installs files waiting in `imports/` under a free name. In the browser, the page's **Import cart** button puts them there.
  - Imported files are checked at the trust boundary: id and paths, file count, size, and a known language.
- **Gallery on Pages**: `gallery/*.kitecart` arrive by pull request (moderated by people).
  - `tools/gallery.py` checks them and builds `gallery/index.html`.
  - A ctest installs and runs every gallery cart in the real game.
- **Mods**:
  - `--mods <folder>`.
  - Per-mod string files `i18n/<lang>-<mod>.lua`, which hold strings only.
  - An example mod with a cart, a book in EN/DE, and strings, tested by ctest.
  - `docs/modding.md` and `docs/lua-api.md`. `tools/check_api_docs.py` makes sure every engine function is documented.
- **Settings app** (KITE OS):
  - Language.
  - Graphics (Beautiful/Fast, which maps to the high and mobile render tiers).
  - Softer flashes.
  - Look speed and invert.
  - Relaxed storms: +3 hearts, slower glitchlings.
  - VR snap turning and a VR comfort vignette.
- **Gamepad and VR cursor** for all of KITE OS: the stick moves an arrow, A clicks, B goes back, and the on-screen keyboard appears in the code editor. This is the VR keyboard.
- **Long messages wrap** on the HUD, in the storm and in the dream texts.
- **Translations**: every key exists in both languages and uses the same `{placeholders}`, which a test enforces.

## Impact
- New: `kite/share.lua`, `lib/base64.lua`, `settings.lua`, `kite/apps/settings.lua`, `tools/import_check.lua`, `tools/gallery.py`, `tools/check_api_docs.py`, `web/share.js`, `gallery/`, `docs/example-mods/`.
- C:
  - `bs.offer_file`, `bs.user_root`, `bs.xr_active`.
  - The `comfort` render setting.
  - `--mods`.
