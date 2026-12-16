#!/bin/sh
# Boot the kernel in QEMU; serial goes to stdout. Exit code 0 means the kernel reported success.
#   tools/run.sh [-append "panic=ud"] ...      MEM=6G picks the guest RAM size (default 256M)
cd "$(dirname "$0")/.."
qemu-system-x86_64 -kernel build/neos.bin -m ${MEM:-256M} -display none -serial stdio \
  -device isa-debug-exit,iobase=0xf4,iosize=4 -no-reboot "$@"
rc=$?
# isa-debug-exit returns (code<<1)|1
[ $rc -eq 1 ] && exit 0
[ $rc -gt 1 ] && exit $(( (rc - 1) / 2 ))
exit $rc
