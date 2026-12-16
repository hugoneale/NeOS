#!/bin/sh
# Build the shell as a Linux program (build/neos-sim) with the self-hosted P-Type compiler.
set -e
cd "$(dirname "$0")/.."
PTYPE=${PTYPE:-../pl}   # needs P-Language with the fx buffer fix (hugoneale/P-Language, claude/project-thread-qjgxdl) until it is merged
PC=${PC:-$PTYPE/bootstrap/pc-x86_64}
mkdir -p build
python3 boot/gentexts.py build/texts.p
[ -f build/assets_gen.p ] || python3 tools/mkassets.py build/assets.bin build/assets_gen.p
python3 "$PTYPE/bin/p" op shell/motion.p -o build/motion.p   # oP (Motion P-Type) -> core P
tools/build_apps.sh
cat "$PTYPE/lib/fx.p" "$PTYPE/lib/uw.p" build/assets_gen.p build/texts.p boot/gfx.p shell/text.p build/motion.p shell/wm.p build/apps.p shell/ui.p shell/input.p sim/sim_linux.p > build/all.p
"$PC" < build/all.p > build/neos-sim
chmod +x build/neos-sim
echo "built build/neos-sim ($(wc -c < build/neos-sim) bytes)"
