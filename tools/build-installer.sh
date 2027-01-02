#!/bin/sh
# Build the NeOS installer image (a multiboot kernel; the install ISO adds its payload as GRUB modules).
#   tools/build-installer.sh   -> build/installer.bin
set -e
cd "$(dirname "$0")/.."
PL=${PTYPE:-../P-Language}
PC=${PC:-$PL/bootstrap/pc-x86_64}
mkdir -p build
python3 kernel/gen.py > build/kgen.p
python3 kernel/gen_usb.py > build/usbgen.p
python3 kernel/gen_tls.py > build/tlsgen.p
python3 kernel/gen_roots.py > build/rootsgen.p 2>/dev/null
python3 kernel/gen_tlstest.py > build/tlsvec.p
python3 tools/mkchime.py > build/chimegen.p
python3 kernel/gen_smp.py > build/smpgen.p
python3 tools/genupd.py pkg > build/pkgkey.p
python3 kernel/gen_pkgtest.py > build/pkgvec.p
mkdir -p build/user
for f in user/*.p; do n=$(basename $f .p); "$PC" < $f > build/user/$n.bin; done
PC="$PC" tools/build_box.sh
python3 kernel/gen_user.py > build/usergen.p
python3 install/gen.py > build/instgen.p
# the picture (install/pic.p, install/screen.p) is drawn with the shell's own code: these are its parts, as in tools/build-os.sh
python3 tools/mkassets.py build/assets.bin build/assets_gen.p
python3 boot/gentexts.py build/texts.p
awk '/^fn sha_(k|h) /{skip=1} !skip{print} skip&&/^endfn/{skip=0}' build/texts.p > build/texts_os.p
python3 tools/gentext.py install/pic.txt > build/insttext.p
echo "const NEOS_TS 25" > build/tune.p
echo "const NEOS_SLOW 0" >> build/tune.p
echo "const NEOS_TICK 5" >> build/tune.p
python3 "$PL/bin/p" op shell/motion.p -o build/motion.p
for f in theme glass fluid soda scene lava liquid live ux icons desk due find smart tiles notes notelist notepop ctx lattice latmove latedit ground latui change carry draw2 flow pour welcome cursor snap switch tabs tabrow tabhand tabside session clips emoji style edit fkeys snip snipcard snipmark; do python3 "$PL/bin/p" op shell/$f.p -o build/$f.p; done
python3 "$PL/bin/p" op gpu/draw.p -o build/gpu_draw.p
python3 "$PL/bin/p" op install/pic.p -o build/instpic.p
python3 "$PL/bin/p" op install/gpt.p -o build/instgpt.p
[ -f build/vegatexts.p ] || python3 tools/genvega.py build/vegatexts.p
PTYPE=$PL tools/build_apps.sh
UI="$PL/lib/fx.p build/assets_gen.p build/tune.p $PL/lib/uw.p build/vegatexts.p build/texts_os.p build/insttext.p build/gpu_draw.p build/motion.p shell/wm.p shell/pstbump.p shell/agentui_stub.p build/apps.p build/theme.p build/glass.p build/fluid.p build/soda.p build/scene.p build/lava.p build/liquid.p build/live.p build/ux.p shell/ui.p build/icons.p build/desk.p build/due.p build/smart.p build/find.p build/tiles.p build/notes.p build/notelist.p build/notepop.p build/ctx.p build/lattice.p build/latmove.p build/latedit.p build/ground.p build/latui.p build/change.p build/carry.p build/draw2.p build/flow.p build/pour.p build/welcome.p build/cursor.p build/snap.p build/switch.p build/tabs.p build/tabrow.p build/tabhand.p build/tabside.p build/session.p build/clips.p build/emoji.p build/style.p build/edit.p build/fkeys.p shell/snipmem_stub.p build/snip.p build/snipcard.p build/snipmark.p shell/input.p boot/gfx.p boot/cursor.p boot/ui.p boot/main.p gpu/none.p"
# every kernel part except the boot self-tests and the main of the self-test kernel; tools/shake.py then drops what the installer
# cannot reach (the network stack, TLS, Wi-Fi, audio, and most of the shell)
KP=""
for f in $(cat kernel/PARTS); do
  case $f in
    boot.p|main.p|ktest*.p|nettest.p|wifitest.p|tlstest.p|audtest.p|build/tlsvec.p) ;;
    # the hypervisor (docs/TWIN.md) is not in this image yet: nothing here starts a guest. kernel/hv_none.p answers its two vectors
    hv.p) KP="$KP kernel/hv_none.p kernel/hvn_none.p" ;;
    build/hvgen.p|hvdev.p|hvsrc.p|hvpci.p|hvnet.p|hvnic.p|hvlinux.p|hvcall.p) ;;
    build/*|boot/*) KP="$KP $f" ;;
    *) KP="$KP kernel/$f" ;;
  esac
done
cat kernel/boot.p boot/hw.p boot/ramfar.p boot/fwfb.p boot/set2.p $KP $UI build/instgen.p install/console.p install/inst.p build/instgpt.p build/instpic.p install/screen.p install/main.p > build/installer-all.p
python3 tools/shake.py build/installer-all.p build/installer-shaken.p
"$PC" < build/installer-shaken.p > build/installer.bin
echo "built build/installer.bin ($(wc -c < build/installer.bin) bytes)"
