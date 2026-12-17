#!/bin/sh
# Boots the kernel in QEMU and checks it (self tests, forced faults, keyboard and mouse): see tests/test_kernel.py
cd "$(dirname "$0")/.." || exit 1
tools/build.sh >/dev/null || exit 1
exec python3 tests/test_kernel.py
