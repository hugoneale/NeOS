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
case "$1" in
  crypto) OUT=build/crypto-test.bin; MAIN=boot/test_crypto_main.p; PARTS="boot/hw.p $PL/lib/fx.p build/texts.p boot/crypto.p" ;;
  *)      OUT=build/neboot.bin; MAIN=boot/main.p; PARTS="boot/hw.p $PL/lib/fx.p build/assets_gen.p build/texts.p boot/crypto.p boot/gfx.p boot/ui.p boot/term.p" ;;
esac
cat $PARTS $MAIN | "$PC" > $OUT
echo "built $OUT ($(wc -c < $OUT) bytes)"
