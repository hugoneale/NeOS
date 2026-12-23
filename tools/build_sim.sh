#!/bin/sh
# Build the shell as a Linux program (build/neos-sim) with the self-hosted P-Type compiler.
set -e
cd "$(dirname "$0")/.."
PTYPE=${PTYPE:-../P-Language}
PC=${PC:-$PTYPE/bootstrap/pc-x86_64}
mkdir -p build
python3 boot/gentexts.py build/texts.p
[ -f build/assets_gen.p ] || python3 tools/mkassets.py build/assets.bin build/assets_gen.p
python3 "$PTYPE/bin/p" op shell/motion.p -o build/motion.p   # oP (Motion P-Type) -> core P
<<<<<<< HEAD
for f in theme glass fluid lava liquid ux icons desk draw2; do python3 "${PTYPE:-$PL}/bin/p" op shell/$f.p -o build/$f.p; done
=======
for f in theme glass lava liquid ux icons desk draw2 welcome cursor; do python3 "${PTYPE:-$PL}/bin/p" op shell/$f.p -o build/$f.p; done
>>>>>>> 3323b11112cd9f8521c8842d3179cbd874d7edd5e0bdd3bc26e084ad94598e09
python3 "$PTYPE/bin/p" op gpu/draw.p -o build/gpu_draw.p
tools/build_apps.sh
python3 tools/genvega.py build/vegatexts.p
mkdir -p build/reflex && python3 "$PTYPE/tools/aplm/reflex_train.py" build/reflex > build/reflex/train.log
# AI_MODEL=model.nem makes MODEL as large as the file and sim_linux reads it from the file named by NEOS_MODEL; without it VEGA reports "no model"
if [ -n "$AI_MODEL" ]; then SZ=$(( ($(wc -c < "$AI_MODEL") + 4095) / 4096 * 4096 )); else SZ=4096; fi
echo "static MODEL $SZ" > build/model_static.p
<<<<<<< HEAD
cat build/model_static.p "$PTYPE/lib/fx.p" "$PTYPE/lib/uw.p" build/assets_gen.p build/reflex/reflex_weights.p "$PTYPE/lib/lm.p" "$PTYPE/lib/rx.p" build/vegatexts.p build/texts.p boot/gfx.p shell/text.p build/gpu_draw.p build/motion.p shell/wm.p shell/pstbump.p shell/agentui_stub.p build/apps.p build/theme.p build/glass.p build/fluid.p build/lava.p build/liquid.p build/ux.p shell/ui.p build/icons.p build/desk.p build/draw2.p shell/input.p ai/vega.p sim/sim_linux.p | "$PC" > build/neos-sim
=======
cat build/model_static.p "$PTYPE/lib/fx.p" "$PTYPE/lib/uw.p" build/assets_gen.p build/reflex/reflex_weights.p "$PTYPE/lib/lm.p" "$PTYPE/lib/rx.p" build/vegatexts.p build/texts.p boot/gfx.p shell/text.p build/gpu_draw.p build/motion.p shell/wm.p shell/pstbump.p shell/agentui_stub.p build/apps.p build/theme.p build/glass.p build/lava.p build/liquid.p build/ux.p shell/ui.p build/icons.p build/desk.p build/draw2.p build/welcome.p build/cursor.p shell/input.p ai/vega.p sim/sim_linux.p | "$PC" > build/neos-sim
>>>>>>> 3323b11112cd9f8521c8842d3179cbd874d7edd5e0bdd3bc26e084ad94598e09
chmod +x build/neos-sim
echo "built build/neos-sim ($(wc -c < build/neos-sim) bytes)"
