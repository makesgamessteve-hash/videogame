#!/usr/bin/env bash
# Local gate before every push to main: build, all tests, both coverage gates, spec validation.
set -euo pipefail
cd "$(dirname "$0")/.."
export BS_REQUIRE_GL=${BS_REQUIRE_GL:-1}
cmake --preset coverage >/dev/null
cmake --build --preset coverage
find build/coverage -name '*.gcda' -delete
rm -f build/coverage/*.info
ctest --preset coverage
gcovr --config gcovr.cfg --object-directory build/coverage
python3 tools/lua_coverage.py 95 build/coverage/*.info
python3 tools/check_licenses.py
python3 tools/gallery.py check gallery
python3 tools/check_api_docs.py
./build/coverage/bytestorm --headless --data data --tool blocks2py --out build/coverage/blocks_py
python3 tools/fidelity.py build/coverage/blocks_py
if command -v openspec >/dev/null; then openspec validate --all --strict; fi
echo "check.sh: all gates passed"
