# KITE-Net Gallery

Games made by Byte Storm players, shown at `<pages>/gallery/`. Players download a cart there and press **Import cart** under the game. Inside the KITE, it appears in **KITE-Net → Share**.

## Sending your game

1. In the KITE: **KITE-Net → Share → Export this cart**. In the browser the `.kitecart` file downloads. On a computer it is in the `exports` folder shown there.
2. Ask a grown-up to open a pull request that adds the file as `gallery/<id>.kitecart`. The file name must match the `id` inside it.
3. A maintainer plays the game before merging it. CI also checks the file (`tools/gallery.py check`) and installs and runs it in the real game (`ctest -R gallery`).

## Rules

- Kid-friendly content only: no gore, no mean words.
- `author` is a nickname. Never use a real full name, e-mail address, phone number, school or link.
- The cart's code is MIT and its pictures, sounds and levels are CC BY 4.0, like Byte Storm itself. By sending it, you agree to that.
- At most 64 files and 4 MB.

`firefly_dash.kitecart` is an example entry, made by remixing the sample *Forest Time Trial*.
