#!/bin/sh
# Build the programs that run outside the kernel (prog/PROGS, and every app in a folder of its own, pkg/<name>): sources in compact
# P-Type -> build/prog/<name>.bin, build/proggen.p, which lists them for the NeOS image, and build/progs.pak, which carries them behind
# it; the shell writes them to /apps on the drive (shell/usrwin.p).
# A program is the desktop's own SDK and app source (apps/sdk.p, apps/<name>.p) on top of prog/sdk.p, which replaces what the desktop
# does itself by drawing-list entries and calls to the desktop. Needs the generated texts of the image (tools/build-os.sh runs this).
set -e
cd "$(dirname "$0")/.."
PL=${PTYPE:-../P-Language}
PC=${PC:-$PL/bootstrap/pc-x86_64}
mkdir -p build/prog
python3 tools/gendesk.py prog > build/prog/desk.p
# the desktop's numbers the apps are written with; the fonts have numbers of their own here (docs/PROGRAMS.md), their heights are the image's
python3 tools/prog_consts.py shell/wm.p shell/pstbump.p shell/cursor.p shell/ux.p build/lookgen.p shell/text.p \
  $(sed 's#^#apps/#' apps/PARTS) 'build/assets_gen.p:F_\w+_(ASC|LH)' prog/fonts.p > build/prog/consts.p
python3 tools/genapps.py reg   # build/appreg.p: the apps' numbers, and what the apps in folders are called and look like
{ grep -v '^#' prog/PROGS; python3 tools/genapps.py progs; } | while read name app rights folder tick srcs; do
  [ -n "$name" ] || continue
  o=build/prog/$name
  main=prog/$name.p; txt=prog/$name.txt
  if [ ! -f $main ]; then
    # an app in a folder: its handlers are found by their names, and its title is its name (tools/genapps.py)
    python3 tools/genapps.py prog $name build/prog
    main=$o.main.p; txt=$o.txt
  fi
  if [ "$srcs" = "-" ]; then
    # a program without a window, in core P-Type: only the calls to the desktop and its own file (prog/agent.p)
    { echo "target user"; python3 tools/prog_consts.py 'ai/agent.p:(TL|AGR|AG)_[A-Z0-9]+'; cat build/prog/desk.p prog/$name.p; } > $o.all.p
  else
    # raw:path among the sources is core P-Type already (an app's generated tables): taken as it is
    python3 prog/gentexts.py $txt apps/strings.txt $o.texts.p apps/sdk.p apps/vfs.p prog/sdk.p prog/rt.p $(echo $srcs | sed -e 's/raw://g' -e 's/prog://g') $main
    { echo "target user"; cat $o.texts.p "$PL/lib/uw.p" build/prog/consts.p build/appreg.p
      # prog:path is a source only the program has: it comes after prog/sdk.p, and what it defines again wins
      late=; early=
      for f in $srcs; do case $f in prog:*) late="$late ${f#prog:}" ;; *) early="$early $f" ;; esac; done
      for f in apps/sdk.p apps/vfs.p $early prog/sdk.p $late; do case $f in raw:*) cat ${f#raw:} ;; *) python3 "$PL/bin/p" op $f ;; esac; done
      cat build/prog/desk.p prog/rt.p; python3 "$PL/bin/p" op $main; } > $o.all.p
  fi
  python3 tools/prog_pick.py $o.all.p $o.one.p
  # the calls that ask the kernel something carry !os, and so does everything above them: the build marks them (tools/mark_os.py)
  python3 tools/mark_os.py $o.one.p $o.os.p
  python3 tools/shake.py $o.os.p $o.p > /dev/null
  if ! "$PC" < $o.p > $o.bin 2> $o.err; then
    # a P-Type before 1.3 allows a program 16 MiB: the Image Viewer is then built with less room (photos up to about two megapixels)
    sed -e 's/^static AMEM 67111936$/static AMEM 6291456/' -e 's/^static VD 16777216$/static VD 3145728/' $o.p > $o.small.p
    "$PC" < $o.small.p > $o.bin || { echo "build_progs: $name failed" >&2; cat $o.err >&2; head -c 600 $o.bin >&2; exit 1; }
    echo "build_progs: $name built small (old P-Type)" >&2
  fi
done
python3 prog/gen.py > build/proggen.p
