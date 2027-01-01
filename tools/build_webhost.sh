#!/bin/sh
# The page engine and its JavaScript as a Linux program (build/web-host), for tests/test_web.py and tests/test_js.py: the same sources as in
# the browser, with tests/web_jshost.p in the place of its window and its network.
set -e
cd "$(dirname "$0")/.."
PL=${PTYPE:-../P-Language}
PC=${PC:-$PL/bootstrap/pc-x86_64}
mkdir -p build/web
[ -f build/assets_gen.p ] && [ build/assets_gen.p -nt tools/mkassets.py ] && [ build/assets_gen.p -nt assets/emoji.bin ] || python3 tools/mkassets.py build/assets.bin build/assets_gen.p
{ python3 tools/prog_consts.py 'build/assets_gen.p:F_\w+_(ASC|LH)' prog/fonts.p
  python3 tools/webadv.py build/assets.bin build/assets_gen.p
  cat apps/pic.p apps/svg.p apps/webgen.p apps/webdom.p apps/webfld.p apps/webfx.p apps/webcss.p apps/webmore.p apps/weblay.p apps/webbox.p apps/webdraw.p apps/webpics.p apps/webjar.p tests/web_host.p
  JSMORE=../tests/web_jshost python3 tools/genjs.py
  for f in jsnum jsheap jsread jsmake jsrun jsbig jslib jstext jsre jsdate jsdom webjs; do cat apps/$f.p; done; cat tests/web_jshost.p; } > build/web/all.p
python3 "$PL/bin/p" op build/web/all.p -o build/web/core.p
python3 tools/mark_os.py build/web/core.p build/web/os.p
python3 tools/shake.py build/web/os.p build/web/sh.p > /dev/null
"$PC" < build/web/sh.p > build/web-host || { echo "build_webhost: pc failed:" >&2; head -c 300 build/web-host >&2; exit 1; }
chmod +x build/web-host
echo "built build/web-host ($(wc -c < build/web-host) bytes)"
