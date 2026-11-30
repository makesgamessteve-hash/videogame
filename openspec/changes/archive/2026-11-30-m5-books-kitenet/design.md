# Design

## Context
M3/M4 gave carts, the KITE OS and creative tools. Everything stays offline (kids audience, no data collection).

## Goals / Non-Goals
**Goals:** books + search + doc-tests, KITE-Net loop, shop, sleeping. **Non-Goals:** story beats (M6/M7), real online sharing (M12), more books (M8/M9).

## Decisions
- **Books are Markdown** (headings, paragraphs, bullets, fenced code) so writers and translators can edit them; pages are laid out for the 8×8 font (27 columns, 21 lines).
- **Search folds case and German umlauts** with a tiny UTF-8-aware fold; ranking by match count.
- **The audience plays the real cart** in a separate KITE-16 with bot input (no fake statistics): crashes become bug reports, the kit's counters (score, level, deaths) become ratings. Time-sliced (60 frames per rendered frame) while sleeping.
- **Progress is one JSON save** with defaults merged on load, so new fields never break old saves.

## Testing
Doc-tests run every example in both languages; Lua unit tests for book parsing/search/reader, progress, shop, audience (including crash carts), night and the Net app; scenarios `scenario_books.lua` and `scenario_kitenet.lua` play the features end to end.

## Risks / Trade-offs
- Five bots × 900 frames per cart keeps a night under a few seconds; reviews are templates — fine for kids, varied enough with five personalities.
