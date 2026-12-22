#!/bin/sh
# Lower the app sources (compact P-Type, apps/PARTS lists them in order) to core P with `p op`, and generate the app strings.
#   tools/build_apps.sh   -> build/apps.p (strings first, then every app)
set -e
cd "$(dirname "$0")/.."
PTYPE=${PTYPE:-../P-Language}
mkdir -p build
python3 apps/gentexts.py apps/strings.txt build/apptexts.p
cp build/apptexts.p build/apps.p
for f in $(cat apps/PARTS); do
  python3 "$PTYPE/bin/p" op apps/$f > build/_part.p || { cat build/_part.p >&2; echo "build_apps: apps/$f failed" >&2; exit 1; }
  cat build/_part.p >> build/apps.p
done
