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
python3 install/gen.py > build/instgen.p
# kernel parts without the boot self-tests, the network stack and the main of the self-test kernel
KP=""
for f in $(cat kernel/PARTS); do
  case $f in
    main.p|ktest2.p|ktest3.p|ktest4.p|ktest5.p|ktestblk.p|nettest.p|nic.p|virtio.p|e1000.p|rtl8139.p|stubs_net.p|net.p|dhcp.p|tcp.p|ip6.p|netinit.p) ;;
    build/*|boot/*) KP="$KP $f" ;;
    *) KP="$KP kernel/$f" ;;
  esac
done
cat $KP boot/set2.p build/instgen.p install/console.p install/inst.p install/main.p > build/installer-all.p
"$PC" < build/installer-all.p > build/installer.bin
echo "built build/installer.bin ($(wc -c < build/installer.bin) bytes)"
