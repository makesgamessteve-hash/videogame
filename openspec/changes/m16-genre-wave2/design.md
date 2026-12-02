# Design
- **Same pattern as Wave 1:**
  - Carts, not engine modes.
  - Long work is spread over frames to stay inside the KITE-32 budget.
  - Each game has a bot that plays it through button presses and reads the cart's globals.
- **One test file per game** (`tests/genres/test_<cart>.lua`), so games can be built side by side.
- **Blocks on the KITE-32:** the puzzle needs lists, drawing and button blocks. These are general blocks that compile to Python like the rest; they are not puzzle-specific.
