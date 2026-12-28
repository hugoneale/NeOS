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
    # which adapter a vendor and device number is: the kernel's own table (kernel/pci.p)
    awk '/^fn pci_nic_kind /{on=1} on{print} on&&/^endfn/{on=0}' kernel/pci.p
    for f in $srcs; do cat $f; echo; done
  } > $o.all.p
  python3 tools/mark_os.py $o.all.p $o.os.p
  python3 tools/shake.py $o.os.p $o.p
  "$PC" < $o.p > $o.bin
  echo "built $o.bin ($(wc -c < $o.bin) bytes)"
done
python3 svc/gen.py > build/svcgen.p
