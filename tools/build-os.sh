#!/bin/sh
# Build the NeOS image: the kernel core (interrupts, memory, scheduler, USB) with the NeBoot and desktop chain running on top.
#   tools/build-os.sh   -> build/neos-os.bin (a multiboot image; tools/build-iso.sh wraps it with the drive image)
set -e
cd "$(dirname "$0")/.."
PL=${PTYPE:-../P-Language}
PC=${PC:-$PL/bootstrap/pc-x86_64}
mkdir -p build
python3 kernel/gen.py > build/kgen.p
python3 kernel/gen_usb.py > build/usbgen.p
NEOS_NOSHA=1 python3 boot/gentexts.py build/texts.p
python3 tools/mkassets.py build/assets.bin build/assets_gen.p
echo "const NEOS_TS ${NEOS_TS:-25}" > build/tune.p
echo "const NEOS_MS $((${NEOS_TS:-25} - 5))" >> build/tune.p
python3 "$PL/bin/p" op shell/motion.p -o build/motion.p
python3 tools/genvega.py build/vegatexts.p
mkdir -p build/reflex; python3 "$PL/tools/aplm/reflex_train.py" build/reflex > build/reflex/train.log
MODEL_POST=""; HW=boot/hw.p
if [ -n "$AI_MODEL" ]; then
  SZ=$(( ($(wc -c < "$AI_MODEL") + 4095) / 4096 * 4096 ))
  sed "s/^static DISK /static MODEL $SZ\nstatic DISK /" boot/hw.p > build/hw_ai.p; HW=build/hw_ai.p
else
  echo "static MODEL 4096" > build/model_static.p; MODEL_POST=build/model_static.p
fi
AIPARTS="build/reflex/reflex_weights.p $PL/lib/lm.p $PL/lib/rx.p build/vegatexts.p"
PTYPE=$PL tools/build_apps.sh
# kernel parts without the boot self-tests; boot/hw.p must come right after kernel/boot.p (its DISK is the first static)
KP=""
for f in $(cat kernel/PARTS); do
  case $f in
    boot.p|ktest*.p|nettest.p|bdrv_stub.p|main.p) ;;
    build/*|boot/*) KP="$KP $f" ;;
    *) KP="$KP kernel/$f" ;;
  esac
done
PARTS_LIST="kernel/boot.p $HW boot/set2.p $KP $PL/lib/fx.p $PL/lib/uw.p build/assets_gen.p build/tune.p $AIPARTS build/texts.p shell/text.p build/motion.p shell/wm.p shell/pstbump.p build/apps.p shell/ui.p shell/input.p ai/vega.p ai/bed.p boot/gfx.p boot/ui.p boot/term.p boot/main.p shell/persist.p $MODEL_POST boot/os.p"
: > build/os-all.p
for f in $PARTS_LIST; do echo "; ==== $f" >> build/os-all.p; cat $f >> build/os-all.p; echo >> build/os-all.p; done
python3 tools/shake.py build/os-all.p build/os-shaken.p   # the image has a 1 MiB code cap (pc error 94)
"$PC" < build/os-shaken.p > build/neos-os.bin
echo "built build/neos-os.bin ($(wc -c < build/neos-os.bin) bytes)"
