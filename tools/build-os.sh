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
python3 boot/gentexts.py build/texts.p
python3 tools/mkassets.py build/assets.bin build/assets_gen.p
echo "const NEOS_TS ${NEOS_TS:-25}" > build/tune.p
echo "const NEOS_MS $((${NEOS_TS:-25} - 5))" >> build/tune.p
python3 "$PL/bin/p" op shell/motion.p -o build/motion.p
# kernel parts without the boot self-tests; boot/hw.p must come right after kernel/boot.p (its DISK is the first static)
KP=""
for f in $(cat kernel/PARTS); do
  case $f in
    boot.p|ktest2.p|ktest3.p|ktest4.p|main.p) ;;
    build/*) KP="$KP $f" ;;
    *) KP="$KP kernel/$f" ;;
  esac
done
cat kernel/boot.p boot/hw.p boot/set2.p $KP $PL/lib/fx.p build/assets_gen.p build/tune.p build/texts.p shell/text.p build/motion.p shell/wm.p shell/ui.p shell/input.p boot/crypto.p boot/gfx.p boot/ui.p boot/term.p boot/main.p boot/os.p | "$PC" > build/neos-os.bin
echo "built build/neos-os.bin ($(wc -c < build/neos-os.bin) bytes)"
