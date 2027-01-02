#!/bin/sh
# Lower the app sources (compact P-Type, apps/PARTS lists them in order) to core P with `p op`, and generate the app strings.
#   tools/build_apps.sh   -> build/apps.p (strings first, then every app)
# The apps in folders of their own (pkg/<name>, tools/genapps.py) are named in every build; their code is inside the desktop only
# when PKG_INLINE=1 (the simulator). Elsewhere they are programs alone (tools/build_progs.sh).
set -e
cd "$(dirname "$0")/.."
PTYPE=${PTYPE:-../P-Language}
mkdir -p build
python3 tools/genlook.py
python3 tools/genapps.py reg ${PKG_INLINE:+inline}
{ cat apps/strings.txt build/looktexts.txt; grep '^SD_' prog/studio.txt; } > build/appstrings.txt
[ -z "$PKG_INLINE" ] || python3 tools/genapps.py strings >> build/appstrings.txt
python3 apps/gentexts.py build/appstrings.txt build/apptexts.p
python3 tools/genstudio.py build/studiodata.p   # what P-Type Studio shows (apps/studio.txt)
python3 apps/gensettings.py apps/settings.map build/setmap.p   # every page and setting of Settings (apps/setpages.p)
python3 prog/gen.py tab > build/progtab.p   # which app each program outside the kernel fills (apps/prog.p)
# the hash the permissions go by (apps/perm.p): the two functions of boot/crypto.p, for the simulators, which have no other use for that file
sed -n '/^fn sha256 /,/^endfn/p; /^fn sha_h /,/^endfn/p' boot/crypto.p > build/sha_sim.p
# what every control does, shown after two seconds: the texts of tips/ and pkg/*/tips.txt (shell/tip.p is at the end of build/apps.p)
python3 tools/gentips.py build
python3 tools/genseed.py seed $NEOS_SEED > build/seed.p   # more files for a new home folder: only a test names any
cat build/apptexts.p build/lookgen.p build/progtab.p build/appreg.p build/studiodata.p build/setmap.p build/tipgen.p build/seed.p > build/apps.p
PARTS=$(sed 's#^#apps/#' apps/PARTS | grep -v '^apps/apps.p$')
[ -z "$PKG_INLINE" ] || PARTS="$PARTS $(python3 tools/genapps.py parts)"
# organising files, and the search inside files, are in Files alone. The search needs Zip's unpacking: it is where that is (here, and in Files as a program)
if [ -n "$PKG_INLINE" ]; then PARTS="$PARTS apps/seek.p apps/organise.p apps/sorting.p"; else PARTS="$PARTS apps/seek_none.p apps/sorting_none.p"; fi
# the Terminal's command language and its commands (apps/cmds.txt): in the Terminal alone, which is a program in the NeOS image
if [ -n "$PKG_INLINE" ]; then
  PTYPE=$PTYPE tools/build_neosh.sh
  PARTS="$PARTS raw:build/neosh.p sim/machine_sim.p"
else PARTS="$PARTS apps/neosh_none.p"; fi
# the calls into the apps in folders (build/pkgapps.p) come before apps/apps.p, which makes them
for f in $PARTS build/pkgapps.p shell/tip.p apps/apps.p; do
  # raw:path is core P-Type already (an app's generated tables)
  case $f in raw:*) cat ${f#raw:} >> build/apps.p; continue ;; esac
  # the NeOS image never reads a stranger's program inside the desktop: there Program Check is only the program of its own
  # (prog/check.p), and the desktop holds a window that says so (apps/check_os.p)
  if [ -n "$APPS_OS" ]; then case $f in apps/pe_tab.p|apps/pe.p) continue ;; apps/check.p) f=apps/check_os.p ;; esac; fi
  python3 "$PTYPE/bin/p" op $f > build/_part.p || { cat build/_part.p >&2; echo "build_apps: $f failed" >&2; exit 1; }
  cat build/_part.p >> build/apps.p
done
