#!/bin/sh
# Run the AArch64 kernel (build/neos-a64.img) in QEMU: the serial line on the terminal, the debug channel discarded.
#   tools/run_a64.sh [kernel command line]
cd "$(dirname "$0")/.."
exec qemu-system-aarch64 -M virt -cpu cortex-a72 -m 256M -display none -serial stdio -monitor none \
  -chardev null,id=dbg -semihosting-config enable=on,target=native,chardev=dbg \
  -kernel build/neos-a64.img ${1:+-append "$1"}
