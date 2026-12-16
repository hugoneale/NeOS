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
# NEOS_TS: the start-up's time base is 2^NEOS_TS TSC cycles per tick. 25 is real time; the recorder builds a
# slow-motion copy (27, a quarter speed) so the capture gets four times the frames, then plays it back at 4x.
echo "const NEOS_TS ${NEOS_TS:-25}" > build/tune.p
echo "const NEOS_MS $((${NEOS_TS:-25} - 5))" >> build/tune.p
# oP (Motion P-Type) -> core P, for the self-hosted compiler
python3 "$PL/bin/p" op shell/motion.p -o build/motion.p
PTYPE=$PL tools/build_apps.sh   # the core apps (compact P-Type -> core P) and their strings
case "$1" in
  crypto) OUT=build/crypto-test.bin; MAIN=boot/test_crypto_main.p; PARTS="boot/hw.p $PL/lib/fx.p build/texts.p boot/crypto.p" ;;
  *)      OUT=${OUT:-build/neboot.bin}; MAIN=boot/main.p; PARTS="boot/hw.p $PL/lib/fx.p $PL/lib/uw.p build/assets_gen.p build/tune.p build/texts.p shell/text.p build/motion.p shell/wm.p build/apps.p shell/ui.p shell/input.p boot/crypto.p boot/gfx.p boot/ui.p boot/term.p" ;;
esac
cat $PARTS $MAIN | "$PC" > $OUT
echo "built $OUT ($(wc -c < $OUT) bytes)"
