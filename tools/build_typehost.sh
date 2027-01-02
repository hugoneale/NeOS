#!/bin/sh
# The typeface engine as a Linux program (build/type-host), for tests/test_type.py: the same source as in the office apps.
set -e
cd "$(dirname "$0")/.."
PL=${PTYPE:-../P-Language}
PC=${PC:-$PL/bootstrap/pc-x86_64}
mkdir -p build/type
# the little of apps/line.p that the engine uses, and the engine
{ sed -n "/^fn u8_in /,/^fn u8_on /p" apps/line.p | sed "\$d"; cat type/tt.p tests/type_host.p; } > build/type/all.p
python3 "$PL/bin/p" op build/type/all.p -o build/type/core.p
python3 tools/mark_os.py build/type/core.p build/type/os.p
"$PC" < build/type/os.p > build/type-host || { echo "build_typehost: pc failed:" >&2; head -c 300 build/type-host >&2; exit 1; }
chmod +x build/type-host
echo "built build/type-host ($(wc -c < build/type-host) bytes)"
