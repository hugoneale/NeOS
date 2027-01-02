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
PTYPE=$PL tools/build_neosh.sh     # the Terminal's commands
python3 tools/genseed.py sample > build/boxsample.p
python3 tools/genwin.py > build/wintab.p      # the Windows functions the sealed box answers (box/win_api.txt)
# the desktop's numbers the apps are written with; the fonts have numbers of their own here (docs/PROGRAMS.md), their heights are the image's
python3 tools/prog_consts.py shell/wm.p shell/pstbump.p shell/cursor.p shell/ux.p build/lookgen.p shell/text.p \
  $(sed 's#^#apps/#' apps/PARTS) 'build/assets_gen.p:F_\w+_(ASC|LH)' 'build/setmap.p:S[CP]_\w+' prog/fonts.p > build/prog/consts.p
# the texts a program may carry: the apps' and the names of the looks (build/looktexts.txt, for the Personalise panel)
cat apps/strings.txt build/looktexts.txt > build/prog/strings.txt
# the browser's JavaScript: its names, its built-in objects and what pages call, from tools/js_lib.txt and apps/page1.js to page5.js
python3 tools/genjs.py > build/jsgen.p
python3 tools/genapps.py reg   # build/appreg.p: the apps' numbers, and what the apps in folders are called and look like
{ grep -v '^#' prog/PROGS; python3 tools/genapps.py progs; } | while read name app rights folder tick srcs; do
  [ -n "$name" ] || continue
  o=build/prog/$name
  if [ "$name" = "pc" ]; then
    # P-Type's own compiler: its source as it is in the P-Type repository, with reading and writing done NeOS's way (tools/genpc.py)
    python3 tools/genpc.py "$PL/selfhost/pc.p" > $o.p
    rc=0; sh tools/pcmap.sh "$PC" $o.p $o.bin $o.map || rc=$?
    [ $rc -lt 2 ] || { echo "build_progs: pc failed" >&2; exit 1; }
    continue
  fi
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
    python3 prog/gentexts.py $txt build/prog/strings.txt $o.texts.p apps/sdk.p apps/vfs.p prog/sdk.p prog/rt.p $(echo $srcs | sed -e 's/raw://g' -e 's/prog://g') $main
    { cat "$PL/lib/uw.p" build/prog/consts.p build/appreg.p
      # raw:path among the sources is core P-Type already (an app's generated tables): taken as it is
      # prog:path is a source only the program has: it comes after prog/sdk.p, and what it defines again wins
      late=; early=
      for f in $srcs; do case $f in prog:*) late="$late ${f#prog:}" ;; *) early="$early $f" ;; esac; done
      for f in apps/sdk.p apps/line.p apps/vfs.p apps/seek_none.p apps/sorting_none.p shell/lattice.p shell/latedit.p apps/frame.p $early prog/sdk.p prog/lay.p $late; do case $f in raw:*) cat ${f#raw:} ;; *) python3 "$PL/bin/p" op $f ;; esac; done
      cat build/prog/desk.p prog/rt.p; python3 "$PL/bin/p" op $main; } > $o.code.p
    { echo "target user"; cat $o.texts.p $o.code.p; } > $o.all.p
    # A program is built from whole source files and uses a part of them (the Quick settings panel is 180 lines of apps/panels.p), so
    # the first choice of texts, by what the files name, brings far too many. Put together once to see which functions stay, then
    # choose the texts again by what those name
    python3 tools/prog_pick.py $o.all.p $o.one.p
    python3 tools/mark_os.py $o.one.p $o.os.p
    python3 tools/shake.py $o.os.p $o.first.p > /dev/null
    sed -e '/^fn atext /,/^endfn/d' -e '/^const AT_/d' $o.first.p > $o.named.p
    python3 prog/gentexts.py $txt build/prog/strings.txt $o.texts.p $o.named.p
    { echo "target user"; cat $o.texts.p $o.code.p; } > $o.all.p
  fi
  python3 tools/prog_pick.py $o.all.p $o.one.p
  # the calls that ask the kernel something carry !os, and so does everything above them: the build marks them (tools/mark_os.py)
  python3 tools/mark_os.py $o.one.p $o.os.p
  python3 tools/shake.py $o.os.p $o.p > /dev/null
  # with the JavaScript engine in it: more code than P-Type gives a program, and memory that is only taken when a page has scripts
  if grep -q '^static JROOM ' $o.p; then python3 tools/bigprog.py $o.p $o.bin "$PL"; continue; fi
  # large buffers that have no memory until the app asks for it (the `later` line of its app.txt)
  if [ -f $o.later ]; then python3 tools/laterprog.py $o.p $o.bin "$PC" $(cat $o.later); continue; fi
  # the Terminal's commands ask for their large rooms when they need them (nsh_need, apps/neosh.p)
  if grep -q '^static NSHIO ' $o.p; then python3 tools/lateprog.py $o.p $o.bin "$PL" NSHIO CMW CML CMLX NSHSK; continue; fi
  rc=0; sh tools/pcmap.sh "$PC" $o.p $o.bin $o.map 2> $o.err || rc=$?
  if [ $rc -ge 2 ]; then
    # a P-Type before 1.3 allows a program 16 MiB: the Image Viewer is then built with less room (photos up to about two megapixels)
    sed -e 's/^static AMEM 67111936$/static AMEM 6291456/' -e 's/^static VD 16777216$/static VD 3145728/' $o.p > $o.small.p
    "$PC" < $o.small.p > $o.bin || { echo "build_progs: $name failed" >&2; cat $o.err >&2; head -c 600 $o.bin >&2; exit 1; }
    cp $o.small.p $o.p; : > $o.map
    echo "build_progs: $name built small (old P-Type)" >&2
  fi
done
python3 prog/gen.py > build/proggen.p
