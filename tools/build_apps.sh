#!/bin/sh
# Lower the app sources (compact P-Type, apps/PARTS lists them in order) to core P with `p op`, and generate the app strings.
#   tools/build_apps.sh   -> build/apps.p (strings first, then every app)
set -e
cd "$(dirname "$0")/.."
PTYPE=${PTYPE:-../P-Language}
mkdir -p build
python3 tools/genlook.py
{ cat apps/strings.txt build/looktexts.txt; grep '^SD_' prog/studio.txt; } > build/appstrings.txt
python3 apps/gentexts.py build/appstrings.txt build/apptexts.p
python3 tools/genstudio.py build/studiodata.p   # what P-Type Studio shows (apps/studio.txt)
python3 apps/gensettings.py apps/settings.map build/setmap.p   # every page and setting of Settings (apps/setpages.p)
python3 prog/gen.py tab > build/progtab.p   # which app each program outside the kernel fills (apps/prog.p)
cat build/apptexts.p build/lookgen.p build/progtab.p build/studiodata.p build/setmap.p > build/apps.p
for f in $(cat apps/PARTS); do
  python3 "$PTYPE/bin/p" op apps/$f > build/_part.p || { cat build/_part.p >&2; echo "build_apps: apps/$f failed" >&2; exit 1; }
  cat build/_part.p >> build/apps.p
done
