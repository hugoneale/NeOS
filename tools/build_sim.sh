#!/bin/sh
# Build the shell as a Linux program (build/neos-sim) with the self-hosted P-Type compiler.
set -e
cd "$(dirname "$0")/.."
PTYPE=${PTYPE:-../pl}   # needs P-Language with the fx buffer fix (hugoneale/P-Language, claude/project-thread-qjgxdl) until it is merged
PC=${PC:-$PTYPE/bootstrap/pc-x86_64}
mkdir -p build
cat "$PTYPE/lib/fx.p" shell/text.p shell/wm.p shell/ui.p shell/input.p sim/sim_linux.p | "$PC" > build/neos-sim
chmod +x build/neos-sim
echo "built build/neos-sim ($(wc -c < build/neos-sim) bytes)"
