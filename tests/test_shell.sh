#!/bin/sh
# Runs the shell scripts against the Linux simulator; any failed check exits non-zero.
cd "$(dirname "$0")/.."
tools/build_sim.sh >/dev/null || exit 1
cat build/assets.bin tests/script_wm.txt | ./build/neos-sim > build/wm.ppm || { echo "FAIL shell wm"; exit 1; }
[ "$(wc -c < build/wm.ppm)" -gt 2000000 ] || { echo "FAIL no frame"; exit 1; }
echo "PASS shell (setup, login, Start/Spotlight launch, snap, Super+arrows, frame render)"
