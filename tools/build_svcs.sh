#!/bin/sh
# Build the services (svc/SVCS): programs that run outside the kernel and own one kind of device each.
#   -> build/svc/<name>.bin, and build/svcgen.p, which carries them in the kernel image (kernel/svc.p starts them from there).
set -e
cd "$(dirname "$0")/.."
PL=${PTYPE:-../P-Language}
PC=${PC:-$PL/bootstrap/pc-x86_64}
mkdir -p build/svc
grep -v '^#' svc/SVCS | while read name class srcs; do
  o=build/svc/$name
  {
    echo "target user"
    cat svc/rt.p
    if [ "$ARCH" = a64 ]; then cat svc/a64/rt.p; fi
    # the kernel's own lookups in the device table (kernel/pci.p) and its way to tell that time is up (kernel/hw.p)
    awk '/^fn (pci_nic_kind|pci_find_cs|pci_find_id) /{on=1} on{print} on&&/^endfn/{on=0}' kernel/pci.p
    awk '/^fn waited /{on=1} on{print} on&&/^endfn/{on=0}' kernel/hw.p
    for f in $srcs; do cat $f; echo; done
  } > $o.all.p
  python3 tools/mark_os.py $o.all.p $o.os.p
  # --keep: on AArch64 the compiler calls these for the port and clock forms (they exist only in svc/a64/rt.p)
  python3 tools/shake.py $o.os.p $o.p --keep port_in --keep port_out --keep tsc_now
  "$PC" < $o.p > $o.bin
  echo "built $o.bin ($(wc -c < $o.bin) bytes)"
done
python3 svc/gen.py > build/svcgen.p
# every service that drives a device also as a module: a signed package the kernel can take in and load while it runs (kernel/mod.p)
mkdir -p build/mod
grep -v '^#' svc/SVCS | while read name class srcs; do
  [ "$class" -ge 0 ] || continue
  python3 tools/mkpkg.py --kind driver --name $name --a $((class * 65536)) --b 1 build/svc/$name.bin build/mod/$name.mod
done
