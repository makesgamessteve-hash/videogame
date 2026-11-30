@AGENTS.md

## Commands

- Build + run: `cmake --preset debug && cmake --build --preset debug && ./build/debug/bytestorm`
- All gates (run before every push): `./tools/check.sh`
- Lua tests only: `./build/debug/bytestorm --headless --data data --test tests/lua`
- Web: `cmake --preset web && cmake --build --preset web && ./tools/stage_web.sh build/web build/site && node tests/web/smoke.mjs build/site`
- Specs: `openspec validate --all --strict`
