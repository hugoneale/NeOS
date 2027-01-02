#!/bin/sh
# The Terminal's command language and its commands (apps/cmds.txt, apps/neosh.p, apps/cm_*.p) -> build/neosh.p, core P-Type. Lowered as one
# file: the same words in two of them are then one text. For the Terminal's program (tools/build_progs.sh) and the simulators (tools/build_apps.sh)
set -e
cd "$(dirname "$0")/.."
PL=${PTYPE:-../P-Language}
python3 tools/gencmds.py > build/cmdtab.p
cat apps/neosh.p apps/cm_files.p apps/cm_text.p apps/cm_num.p apps/cm_sys.p > build/neosh_src.p
python3 "$PL/bin/p" op build/neosh_src.p > build/neosh_low.p || { cat build/neosh_low.p >&2; echo "build_neosh: failed" >&2; exit 1; }
{ cat build/cmdtab.p; python3 tools/slices.py < build/neosh_low.p; } > build/neosh.p
