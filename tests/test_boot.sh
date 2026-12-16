#!/bin/sh
# Boots the kernel in QEMU and checks the serial output and exit status.
cd "$(dirname "$0")/.."
tools/build.sh >/dev/null || exit 1
out=$(timeout 30 tools/run.sh) || { echo "FAIL: kernel exit status"; exit 1; }
for want in "NeOS 0.1" "long mode" "selftest ok"; do
  echo "$out" | grep -q "$want" || { echo "FAIL: missing '$want'"; echo "$out"; exit 1; }
done
echo "PASS boot"
