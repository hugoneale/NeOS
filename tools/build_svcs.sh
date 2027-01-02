#!/bin/sh
# Build the services (svc/SVCS): programs that run outside the kernel and own one kind of device each.
#   -> build/svc/<name>.bin, and build/svcgen.p, which carries them in the kernel image (kernel/svc.p starts them from there).
set -e
cd "$(dirname "$0")/.."
PL=${PTYPE:-../P-Language}
PC=${PC:-$PL/bootstrap/pc-x86_64}
mkdir -p build/svc
# what the USB service says on the console when a device comes or goes: the kernel's own words (kernel/strings_usb.txt)
python3 svc/gen_text.py USBX USBKBD USBMOUSE USBTAB USBPAD USBGAME USBMS USBHUB USBGONE USBFAIL > build/usbtext.p
# what a driver that learns says (kernel/strings_smart.txt)
python3 svc/gen_text.py --words SM_HEAD SQ_HEAD SM_NEW SM_TRY SM_KEPT SM_WORSE SM_BACK SM_UNDONE SM_UNSURE SM_DIED SM_FACTORY SM_NODATA SM_RESTART SM_NOTE SM_FORGOT SM_ADOPT SM_KNOB SM_LEVEL SM_COST SM_WAS > build/smarttext.p
# trackpads and touch screens: what they say, and their sources, which are in compact P-Type
python3 svc/gen_text.py --words I2C_HEAD I2C_PAD I2C_MOUSE I2C_SCREEN I2C_PEN I2C_NO I2C_STEP I2C_ERR I2C_LOST > build/touchtext.p
for f in kernel/i2crow kernel/touch kernel/i2chid; do python3 "$PL/bin/p" op $f.p -o build/${f#kernel/}.p; done
python3 "$PL/bin/p" op svc/touch.p -o build/svctouch.p
# the room the sound service keeps for the sounds the desktop hands it (svc/cues.p)
python3 tools/mksndsize.py > build/sndsize.p
grep -v '^#' svc/SVCS | while read name class srcs; do
  o=build/svc/$name
  {
    echo "target user"
    cat svc/rt.p
    # the kernel's own lookups in the device table (kernel/pci.p) and its way to tell that time is up (kernel/hw.p)
    awk '/^fn (pci_nic_kind|pci_find_cs|pci_find_id|pci_find) /{on=1} on{print} on&&/^endfn/{on=0}' kernel/pci.p
    awk '/^fn waited /{on=1} on{print} on&&/^endfn/{on=0}' kernel/hw.p
    for f in $srcs; do cat $f; echo; done
  } > $o.all.p
  python3 tools/mark_os.py $o.all.p $o.os.p
  python3 tools/shake.py $o.os.p $o.p
  rc=0; sh tools/pcmap.sh "$PC" $o.p $o.bin $o.map || rc=$?
  [ $rc -lt 2 ] || { echo "build_svcs: $name failed" >&2; exit 1; }
  echo "built $o.bin ($(wc -c < $o.bin) bytes)"
done
python3 svc/gen.py > build/svcgen.p
# every service that drives a device also as a module: a signed package the kernel can take in and load while it runs (kernel/mod.p)
mkdir -p build/mod
grep -v '^#' svc/SVCS | while read name class srcs; do
  match=${class#*/}; class=${class%%/*}
  [ "$class" -ge 0 ] || continue
  # what is not a PCI device comes with the system only
  [ "$class" -lt 256 ] || continue
  [ "$match" != "$class" ] || match=$((class * 65536))
  python3 tools/mkpkg.py --kind driver --name $name --a $match --b 1 build/svc/$name.bin build/mod/$name.mod
done
