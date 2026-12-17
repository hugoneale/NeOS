#!/bin/sh
# Build the NeOS installer image (a multiboot kernel; the install ISO adds its payload as GRUB modules).
#   tools/build-installer.sh   -> build/installer.bin
set -e
cd "$(dirname "$0")/.."
PL=${PTYPE:-../P-Language}
PC=${PC:-$PL/bootstrap/pc-x86_64}
mkdir -p build
python3 kernel/gen.py > build/kgen.p
python3 kernel/gen_usb.py > build/usbgen.p
python3 kernel/gen_tls.py > build/tlsgen.p
python3 kernel/gen_tlstest.py > build/tlsvec.p
python3 tools/mkchime.py > build/chimegen.p
python3 kernel/gen_smp.py > build/smpgen.p
mkdir -p build/user
for f in user/*.p; do n=$(basename $f .p); "$PC" < $f > build/user/$n.bin; done
python3 kernel/gen_user.py > build/usergen.p
python3 install/gen.py > build/instgen.p
# every kernel part except the boot self-tests and the main of the self-test kernel; tools/shake.py then drops what the installer
# cannot reach (the network stack, TLS, Wi-Fi, audio ...)
KP=""
for f in $(cat kernel/PARTS); do
  case $f in
    main.p|ktest*.p|nettest.p|wifitest.p|tlstest.p|audtest.p|build/tlsvec.p) ;;
    build/*|boot/*) KP="$KP $f" ;;
    *) KP="$KP kernel/$f" ;;
  esac
done
cat $KP boot/set2.p build/instgen.p install/console.p install/inst.p install/main.p > build/installer-all.p
python3 tools/shake.py build/installer-all.p build/installer-shaken.p
"$PC" < build/installer-shaken.p > build/installer.bin
echo "built build/installer.bin ($(wc -c < build/installer.bin) bytes)"
