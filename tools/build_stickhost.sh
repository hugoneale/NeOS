#!/bin/sh
# The reader of FAT and exFAT volumes as a Linux program (build/stick-host), for tests/test_stick.py: the same source as in the app.
set -e
cd "$(dirname "$0")/.."
PL=${PTYPE:-../P-Language}
PC=${PC:-$PL/bootstrap/pc-x86_64}
mkdir -p build/stick
cat pkg/usbdrive/a_fat.p tests/stick_host.p > build/stick/all.p
python3 "$PL/bin/p" op build/stick/all.p -o build/stick/core.p
python3 tools/mark_os.py build/stick/core.p build/stick/os.p
"$PC" < build/stick/os.p > build/stick-host || { echo "build_stickhost: pc failed:" >&2; head -c 300 build/stick-host >&2; exit 1; }
chmod +x build/stick-host
echo "built build/stick-host ($(wc -c < build/stick-host) bytes)"
