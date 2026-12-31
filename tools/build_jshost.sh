#!/bin/sh
# The browser's JavaScript without a page, as a Linux program that runs the script on its input (build/js-host), for tests/test_js.py.
set -e
cd "$(dirname "$0")/.."
PL=${PTYPE:-../P-Language}
PC=${PC:-$PL/bootstrap/pc-x86_64}
mkdir -p build/js
{ JSMORE=../tests/js_host JSLIBS=tests/js_host.txt python3 tools/genjs.py
  for f in jsnum jsheap jsread jsmake jsrun jsbig jslib jstext jsre jsdate; do cat apps/$f.p; done; cat tests/js_host.p; } > build/js/all.p
python3 "$PL/bin/p" op build/js/all.p -o build/js/core.p
python3 tools/mark_os.py build/js/core.p build/js/os.p
python3 tools/shake.py build/js/os.p build/js/sh.p > /dev/null
"$PC" < build/js/sh.p > build/js-host || { echo "build_jshost: pc failed:" >&2; head -c 300 build/js-host >&2; exit 1; }
chmod +x build/js-host
echo "built build/js-host ($(wc -c < build/js-host) bytes)"
