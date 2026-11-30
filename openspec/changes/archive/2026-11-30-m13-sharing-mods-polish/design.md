# Design

## Sharing without a network
Byte Storm never talks to the internet. Sharing therefore uses files that people pass on themselves, and the gallery is a static page published from this repository. A maintainer reviews every pull request, so a human moderates every shared cart.

`share.unpack` is the trust boundary:
- **id:** `[a-z0-9_]{1,32}`.
- **Paths:** `[a-z0-9_][a-z0-9_./-]*`, with no `..` or `//`. `bs_userfs` checks the same rules again in C.
- **Limits:** at most 64 files and 4 MB.
- **Contents:** valid base64, and a `cart.json` with a known language.

A broken import stays in `imports/` and the player sees why it failed. A successful import removes the file.

`tools/gallery.py` repeats the checks in CI. It also requires `author` to be a short nickname without e-mail addresses, links or long numbers, so no personal data reaches the gallery.

## Mods
Mods are folders mounted over `data/core`; listings are merged.
- **Strings:** `i18n/<lang>-<mod>.lua` is loaded in an empty environment and only string keys and values are taken. A broken file is skipped.
- **Code:** replacing scripts stays possible for mods that need it. The guide recommends adding over replacing.

## Settings
`settings.lua` stores the options in the `settings` save, apart from progress, so New Game+ and teacher mode never touch them.
- Unknown or broken values fall back to the first choice.
- **Snap turning:** a flick of the right stick past 0.6 turns 30°, once per flick.
- **Vignette:** the post shader darkens the edges by `comfort` while the player moves in VR.

## VR keyboard
The KITE's 2D screen already shows in both eyes. The gamepad cursor and the existing touch keyboard make it usable with controllers, which WebXR reports as a gamepad, without a separate VR keyboard.

shortcut: the KITE screen is head-locked in VR rather than a panel in the world; move it onto the bedroom monitor if players find it uncomfortable.
