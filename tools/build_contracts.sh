#!/bin/sh
# Build the Engram contract tests as a Linux program (build/contract-test): apps/contracts.p with the real eg_line of apps/engram.p
# and the date functions of apps/calendar.p, checked and lowered by `p op`, compiled by the self-hosted P-Type compiler.
set -e
cd "$(dirname "$0")/.."
PTYPE=${PTYPE:-../P-Language}
PC=${PC:-$PTYPE/bootstrap/pc-x86_64}
mkdir -p build
python3 - > build/contract-src.p <<'PY'
import re
def fns(path, names):
    s = open(path).read()
    return ''.join(re.search(r'^fn %s\b.*?^endfn\n' % n, s, re.M | re.S).group(0) for n in names)
print(fns('apps/calendar.p', ['cal_from_ymd', 'cal_to_ymd', 'cal_stamp']) + fns('apps/engram.p', ['eg_line']) + open('apps/contracts.p').read() + open('tests/contract_main.p').read())
PY
python3 "$PTYPE/bin/p" op build/contract-src.p -o build/contract-all.p || { python3 "$PTYPE/bin/p" op build/contract-src.p >&2; exit 1; }
"$PC" < build/contract-all.p > build/contract-test.new && mv build/contract-test.new build/contract-test
chmod +x build/contract-test
echo "built build/contract-test ($(wc -c < build/contract-test) bytes)"
