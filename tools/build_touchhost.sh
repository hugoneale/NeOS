#!/bin/sh
# The trackpad and touch screen driver as a Linux program with made-up hardware (build/touch-host), for tests/test_touch.py.
set -e
cd "$(dirname "$0")/.."
PL=${PTYPE:-../P-Language}
PC=${PC:-$PL/bootstrap/pc-x86_64}
mkdir -p build
cat kernel/i2crow.p kernel/touch.p kernel/i2chid.p tests/touch_host.p > build/touch_host_all.p
python3 "$PL/bin/p" op build/touch_host_all.p -o build/touch_host_core.p
# the pointer events are the kernel's own
awk '/^fn (ptr_pack|clamp8|rel_move) /{on=1} on{print} on&&/^endfn/{on=0}' kernel/hid.p | sed 's/ !hw//' >> build/touch_host_core.p
python3 tools/mark_os.py build/touch_host_core.p build/touch_host_os.p
"$PC" < build/touch_host_os.p > build/touch-host
chmod +x build/touch-host
echo "built build/touch-host ($(wc -c < build/touch-host) bytes)"
