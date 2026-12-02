# Design
- **Same pattern as Waves 1 and 2:**
  - Carts, not engine modes.
  - Work is spread over frames.
  - Each game has a bot that plays it through its buttons.
  - One test file per game.
- **Story games keep their text in the cart's `strings`:**
  - The adventure and the visual novel have far more text than the action games, so it is all keyed and checked for EN/DE parity and line length.
  - Choices and endings are tested by bots taking more than one path.
