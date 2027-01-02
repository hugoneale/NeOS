#!/bin/sh
# Build NeBoot (NeSecure + boot menu) with the self-hosted P-Type compiler. No C, no assembler, no linker.
#   tools/build-boot.sh            -> build/neboot.bin, build/assets.bin, build/bedrock.img
#   tools/build-boot.sh crypto     -> build/crypto-test.bin
set -e
cd "$(dirname "$0")/.."
PL=${PTYPE:-../P-Language}
PC=${PC:-$PL/bootstrap/pc-x86_64}
mkdir -p build
python3 boot/gentexts.py build/texts.p
python3 tools/mkassets.py build/assets.bin build/assets_gen.p
# NEOS_TS: 25 is real time (boot/clock.p tsc_ms); each step more halves the speed of everything on the screen. The recorder builds a
# slow-motion copy (27, a quarter speed) so the capture gets four times the frames, then plays it back at 4x.
echo "const NEOS_TS ${NEOS_TS:-25}" > build/tune.p
echo "const NEOS_SLOW $((${NEOS_TS:-25} - 25))" >> build/tune.p
echo "const NEOS_TICK $((${NEOS_TS:-25} - 20))" >> build/tune.p
# AI: VEGA's strings, the trained Reflex model, and the language model slot. AI_MODEL=path/to/model.nem builds the
# NeOS-AI variant: the model becomes the FIRST static (so tools/mkiso_ai.py can put it there, the drive image after it).
python3 tools/genvega.py build/vegatexts.p
mkdir -p build/reflex; python3 "$PL/tools/aplm/reflex_train.py" build/reflex > build/reflex/train.log
MODEL_PRE=""; MODEL_POST=""; HW=boot/hw.p
if [ -n "$AI_MODEL" ]; then
  SZ=$(( ($(wc -c < "$AI_MODEL") + 4095) / 4096 * 4096 ))
  # hw.p starts with `target bare` and then declares DISK, its first static: slip MODEL in just before it
  sed "s/^static DISK /static MODEL $SZ\nstatic DISK /" boot/hw.p > build/hw_ai.p; HW=build/hw_ai.p
else
  echo "static MODEL 4096" > build/model_static.p; MODEL_POST=build/model_static.p
fi
AIPARTS="build/reflex/reflex_weights.p $PL/lib/lm.p $PL/lib/rx.p build/vegatexts.p"
# oP (Motion P-Type) -> core P, for the self-hosted compiler
python3 "$PL/bin/p" op shell/motion.p -o build/motion.p
for f in theme glass fluid soda scene lava liquid live ux icons desk due find smart tiles notes notelist notepop ctx lattice latmove latedit ground latui change carry draw2 flow pour welcome cursor snap switch tabs tabrow tabhand tabside session clips emoji style edit fkeys snip snipcard snipmark; do python3 "${PTYPE:-$PL}/bin/p" op shell/$f.p -o build/$f.p; done
python3 "$PL/bin/p" op gpu/draw.p -o build/gpu_draw.p
PTYPE=$PL tools/build_apps.sh   # the core apps (compact P-Type -> core P) and their strings
case "$1" in
  crypto) OUT=build/crypto-test.bin; MAIN=boot/test_crypto_main.p; PARTS="boot/standalone.p boot/hw.p boot/clock.p boot/blkstub.p boot/set2.p $PL/lib/fx.p build/texts.p boot/argon2.p boot/crypto.p" ;;
  *)      OUT=${OUT:-build/neboot.bin}; MAIN="boot/main.p boot/standalone_main.p"; PARTS="boot/standalone.p $HW ${CLOCK:-boot/clock.p} boot/fwfb.p boot/blkstub.p boot/set2.p $PL/lib/fx.p $PL/lib/uw.p build/assets_gen.p build/tune.p $AIPARTS build/texts.p shell/text.p build/gpu_draw.p build/motion.p shell/wm.p shell/pstbump.p shell/agentui_stub.p build/apps.p build/theme.p build/glass.p build/fluid.p build/soda.p build/scene.p build/lava.p build/liquid.p build/live.p build/ux.p shell/ui.p build/icons.p build/desk.p build/due.p build/smart.p build/find.p build/tiles.p build/notes.p build/notelist.p build/notepop.p build/ctx.p build/lattice.p build/latmove.p build/latedit.p build/ground.p build/latui.p build/change.p build/carry.p build/draw2.p build/flow.p build/pour.p build/welcome.p build/cursor.p build/snap.p build/switch.p build/tabs.p build/tabrow.p build/tabhand.p build/tabside.p build/session.p build/clips.p build/emoji.p build/style.p build/edit.p build/fkeys.p shell/snipmem_stub.p build/snip.p build/snipcard.p build/snipmark.p shell/input.p ai/model_sync.p ai/vega.p ai/bed.p boot/argon2.p boot/crypto.p boot/gfx.p boot/cursor.p boot/ui.p boot/term.p gpu/none.p $MODEL_POST" ;;
esac
cat $PARTS $MAIN | "$PC" > $OUT
echo "built $OUT ($(wc -c < $OUT) bytes)"
