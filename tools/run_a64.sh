#!/bin/sh
# Boot the AArch64 kernel in QEMU's virt machine; serial goes to stdout. Exit status = the kernel's (0 = all tests passed).
#   tools/run_a64.sh [-append "panic=ud"] ...      MEM=512M picks the guest RAM size (default 256M)
cd "$(dirname "$0")/.."
exec qemu-system-aarch64 -M virt,gic-version=2 -cpu max -m ${MEM:-256M} -nographic -no-reboot \
  -semihosting-config enable=on,target=native -kernel build/neos-a64.img "$@"
