#!/bin/sh
# Lower the app sources (compact P-Type, apps/PARTS lists them in order) to core P with `p op`, and generate the app strings.
#   tools/build_apps.sh   -> build/apps.p (strings first, then every app)
set -e
cd "$(dirname "$0")/.."
PTYPE=${PTYPE:-../P-Language}
mkdir -p build
python3 tools/genlook.py
# the texts that name the processor and its registers (a report's first 15 saved words) say AArch64 in that build (ARCH=a64 tools/build-os.sh)
STR=apps/strings.txt
if [ "$ARCH" = a64 ]; then
  sed -e '/^TERM_UNAME|/s/x86_64/aarch64/' -e 's/^ST_CPU_V|.*/ST_CPU_V|AArch64/' \
      -e 's/^RP_REGS|.*/RP_REGS|x0  x1  x2  x3  x4  x5  x6  x7  x8  x9  x10 x11 x12 x13 x14/' apps/strings.txt > build/strings_a64.txt; STR=build/strings_a64.txt
fi
{ cat $STR build/looktexts.txt; grep '^SD_' prog/studio.txt; } > build/appstrings.txt
python3 apps/gentexts.py build/appstrings.txt build/apptexts.p
python3 tools/genstudio.py build/studiodata.p   # what P-Type Studio shows (apps/studio.txt)
python3 prog/gen.py tab > build/progtab.p   # which app each program outside the kernel fills (apps/prog.p)
cat build/apptexts.p build/lookgen.p build/progtab.p build/studiodata.p > build/apps.p
for f in $(cat apps/PARTS); do
  python3 "$PTYPE/bin/p" op apps/$f > build/_part.p || { cat build/_part.p >&2; echo "build_apps: apps/$f failed" >&2; exit 1; }
  cat build/_part.p >> build/apps.p
done
