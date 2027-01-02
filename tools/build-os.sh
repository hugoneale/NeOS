#!/bin/sh
# Build the NeOS image: the kernel core (interrupts, memory, scheduler) with the NeBoot and desktop chain running on top.
#   tools/build-os.sh   -> build/neos-os.bin (a multiboot image; tools/build-iso.sh wraps it with the drive image)
set -e
cd "$(dirname "$0")/.."
PL=${PTYPE:-../P-Language}
PC=${PC:-$PL/bootstrap/pc-x86_64}
mkdir -p build
# what `p op` notes about the files it lowers, for naming the line of a crash (tools/mklines.py)
rm -rf build/lines; export P_LINES=build/lines
OUT=build/neos-os.bin
MAP=build/neos-os.map
# an image for the bridge's own test (tools/genbridgetest.py) trusts a certificate made for that test: it never takes the real one's name
if [ -n "$BRIDGE_TEST" ]; then OUT=build/neos-os-bridgetest.bin; MAP=build/neos-os-bridgetest.map; fi
python3 kernel/gen.py > build/kgen.p
python3 kernel/gen_usb.py > build/usbgen.p
python3 kernel/gen_tls.py > build/tlsgen.p
python3 kernel/gen_roots.py > build/rootsgen.p 2>/dev/null
python3 kernel/gen_tlstest.py > build/tlsvec.p
python3 tools/mkchime.py > build/chimegen.p
python3 kernel/gen_smp.py > build/smpgen.p
python3 kernel/gen_hv.py > build/hvgen.p          # the hypervisor's world-switch stub (docs/TWIN.md)
mkdir -p build/user
for f in user/*.p; do n=$(basename $f .p); "$PC" < $f > build/user/$n.bin; done
PC="$PC" tools/build_box.sh
python3 kernel/gen_user.py > build/usergen.p
python3 tools/genupd.py pkg > build/pkgkey.p      # the key a package must be signed with (kernel/pkg.p)
python3 kernel/gen_pkgtest.py > build/pkgvec.p    # packages for the self tests
# the ACPI interpreter, the battery and the power thread are written in compact P-Type
for f in aml battery i2crow i2cdev hotkey acpi; do python3 "${PTYPE:-../P-Language}/bin/p" op kernel/$f.p -o build/$f.p; done
tools/build_svcs.sh
python3 boot/gentexts.py build/texts.p
# the kernel's generated build/kgen.p already defines the SHA-256 constants: drop the copy in the NeBoot texts
awk '/^fn sha_(k|h) /{skip=1} !skip{print} skip&&/^endfn/{skip=0}' build/texts.p > build/texts_os.p
python3 tools/mkassets.py build/assets.bin build/assets_gen.p
echo "const NEOS_TS ${NEOS_TS:-25}" > build/tune.p
echo "const NEOS_SLOW $((${NEOS_TS:-25} - 25))" >> build/tune.p
echo "const NEOS_TICK $((${NEOS_TS:-25} - 20))" >> build/tune.p
python3 "$PL/bin/p" op shell/motion.p -o build/motion.p
for f in theme glass fluid soda scene lava liquid live ux icons desk find smart tiles notes notelist notepop ctx lattice latmove latedit ground latui change carry due draw2 flow pour welcome cursor snap switch tabs tabrow tabhand tabside session clips emoji style edit fkeys snip snipcard snipmark clipkeep sesskeep notekeep hive unlz; do python3 "${PTYPE:-$PL}/bin/p" op shell/$f.p -o build/$f.p; done
for f in draw exec virgl svga intel amd; do python3 "$PL/bin/p" op gpu/$f.p -o build/gpu_$f.p; done
python3 gpu/gen.py build/gpu_shaders.p
python3 gpu/intel/data.py build/gpu_intel_data.p
# AI (VEGA, Reflex) and the core apps, as in tools/build-boot.sh
python3 tools/genvega.py build/vegatexts.p
mkdir -p build/reflex; python3 "$PL/tools/aplm/reflex_train.py" build/reflex > build/reflex/train.log
MODEL_POST=build/model_static.p; HW=boot/hw.p
if [ -n "$AI_MODEL" ]; then
  # NeOS-AI: MODEL becomes the first static and the drive image follows it (tools/mkiso_ai.py)
  SZ=$(( ($(wc -c < "$AI_MODEL") + 4095) / 4096 * 4096 ))
  sed "s/^static DISK /static MODEL $SZ\nstatic DISK /" boot/hw.p > build/hw_ai.p; HW=build/hw_ai.p
  : > build/model_static.p
else
  echo "static MODEL 4096" > build/model_static.p
fi
# the model's memory of a conversation (64 MiB) is only there with a model: without one lm_init says so and nothing touches it. A PC with
# 512 MB has to load the whole image in one piece (tools/imgend.py)
LM=$PL/lib/lm.p
if [ -z "$AI_MODEL" ]; then sed 's/^static LM_\([KV]C\) .*/static LM_\1 4096/' $PL/lib/lm.p > build/lm.p; LM=build/lm.p; fi
AIPARTS="build/reflex/reflex_weights.p $LM $PL/lib/rx.p build/vegatexts.p"
APPS_OS=1 PTYPE=$PL tools/build_apps.sh
PTYPE=$PL tools/build_progs.sh
# what the programs ask of the desktop (system call 21): the checks from prog/desk.txt, and the desktop's own part
python3 tools/gendesk.py shell > build/deskgen.p
python3 "$PL/bin/p" op shell/deskcalls.p -o build/deskcalls.p
python3 "$PL/bin/p" op shell/picmem.p -o build/picmem.p
python3 "$PL/bin/p" op shell/stick.p -o build/stick.p
python3 "$PL/bin/p" op shell/bigread.p -o build/bigread.p
python3 "$PL/bin/p" op shell/lines.p -o build/lines.p
# the Bedrock agents (ai/agent*.p) and their texts; shell/agentui.p is the bridge the Task Manager's Agents tab uses
python3 tools/genagents.py build/agenttexts.p
python3 tools/gencircuits.py build/agentdata.p
# the bridge to an online AI service goes to the real services only; tests/test_os_bridge.py builds an image of its own that
# goes to a stand-in on this machine instead (BRIDGE_TEST names its certificate), and no other build has that in it
python3 tools/genbridgetest.py build/bridgetest.p
# kernel parts without the boot self-tests; boot/hw.p must come right after kernel/boot.p (its DISK is the first static)
KP=""
for f in $(cat kernel/PARTS); do
  case $f in
    boot.p|ktest*.p|nettest.p|main.p|bdrv_stub.p) ;;
    # what gives memory back when it runs short is the language model here (ai/model.p)
    bud_none.p) ;;
    # the hypervisor (docs/TWIN.md) is in this image: a program with the right `tw` starts a guest through kernel/hvcall.p.
    # The adapter layer is not in this image, so its hooks into a guest's network card are the stand-in
    hvnic.p) KP="$KP kernel/hvn_none.p" ;;
    # the network is a service (svc/net.p): its driver and stack are not in this image, only the client (netcli.p)
    # so are the disk controllers (svc/disk.p); the kernel keeps the block table, IDE, and the client (blkcli.p). The three
    # drivers stay in the image for a kernel that has stopped and has one sector to write (blk_emergency), and run only then
    blkdrv.p) ;;
    # and so is the file system (svc/files.p): NeFS, its journal and the calls on paths. The sealed volume and its key stay
    # (vol.p); volsrv.p unseals blocks for the service and vfscli.p asks it
    nefs_blk.p|nefs.p|vfs.p) ;;
    nic.p|virtio.p|e1000.p|rtl8139.p|rtl8125.p|net.p|dhcp.p|tcp.p|ip6.p|netinit.p|wifi.p|wifitest.p) ;;
    # TLS reaches the network through the service here (boot/tlsio.p)
    tlsio.p) ;;
    # sound is a service too, and a module (svc/sound.p): the card's drivers, the mixer and the chime are not in this image, only
    # the client (sndcli.p)
    auwait.p|hda.p|ac97.p|mixer.p|build/chimegen.p|chime.p|audtest.p) ;;
    # and so is USB (svc/usb.p): the controllers, hubs, keyboards, pointers and the drives' commands. The kernel keeps the rings
    # the keys go into (input.p) and the table of USB drives (usbcli.p), so a drive outlives the driver
    xhci.p|hid.p|pad.p|usb.p|usbms.p|build/usbgen.p) ;;
    build/*|boot/*) KP="$KP $f" ;;
    *) KP="$KP kernel/$f" ;;
  esac
done
# the TPM works on the header of the sealed drive (boot/crypto.p), which only this image has
KP="$KP kernel/blkcli.p kernel/volsrv.p kernel/vfscli.p kernel/usbcli_os.p kernel/tpm.p kernel/late.p"
PARTS_LIST="kernel/boot.p $HW boot/ramfar.p boot/fwfb.p boot/blkglue.p build/updkey.p boot/upd.p boot/set2.p $KP $PL/lib/fx.p build/assets_gen.p build/tune.p $PL/lib/uw.p $AIPARTS build/texts_os.p shell/text.p build/gpu_draw.p build/motion.p shell/wm.p shell/pstbump.p build/apps.p build/theme.p build/glass.p build/fluid.p build/soda.p build/scene.p build/lava.p build/liquid.p build/live.p build/ux.p shell/ui.p build/icons.p build/desk.p build/smart.p build/find.p build/tiles.p build/notes.p build/notelist.p build/notepop.p build/ctx.p build/lattice.p build/latmove.p build/latedit.p build/ground.p build/latui.p build/change.p build/carry.p build/due.p build/draw2.p build/flow.p build/pour.p build/welcome.p build/cursor.p build/snap.p build/switch.p build/tabs.p build/tabrow.p build/tabhand.p build/tabside.p build/session.p build/clips.p build/emoji.p build/style.p build/edit.p build/fkeys.p shell/snipmem_os.p build/snip.p build/snipcard.p build/snipmark.p shell/input.p ai/model.p ai/vega.p ai/bed.p build/agenttexts.p ai/agent.p ai/agents_debug.p ai/agents_sys.p ai/agents_drv.p ai/agents.p build/agentdata.p ai/circuit.p build/bridgetest.p ai/bridge.p ai/agent_lm.p shell/agentui.p boot/gfx.p boot/cursor.p boot/ui.p boot/term.p build/gpu_shaders.p build/gpu_virgl.p build/gpu_svga.p build/gpu_intel_data.p build/gpu_intel.p build/gpu_amd.p build/gpu_exec.p boot/main.p build/proggen.p build/unlz.p build/picmem.p shell/reclaim.p shell/usrwin.p build/lines.p shell/ksym.p shell/report.p shell/disktest.p shell/agentproc.p shell/pcrun.p shell/xfer.p shell/machine.p build/deskcalls.p build/deskgen.p shell/sound.p shell/smartdrv.p shell/persist.p shell/bigfile.p build/stick.p build/bigread.p build/hive.p build/clipkeep.p build/sesskeep.p build/notekeep.p boot/link.p boot/tlsio.p boot/web.p boot/netask.p boot/bridge.p build/model_static.p boot/os.p"
python3 tools/genupd.py > build/updkey.p    # this build's number and the key an update must be signed with (boot/upd.p)
# Backup: the engine is one source for the simulator and this image; here what it asks for reaches the hardware, and is marked so
cat shell/backupc.p shell/backup.p shell/backupd.p shell/backup_os.p > build/backup_os_src.p
python3 "$PL/bin/p" op build/backup_os_src.p -o build/backup_os0.p
python3 tools/mark_hw.py build/backup_os0.p build/backup_os.p $PARTS_LIST
PARTS_LIST="$PARTS_LIST build/backup_os.p"
: > build/os-all.p
for f in $PARTS_LIST; do echo "; ==== $f" >> build/os-all.p; cat $f >> build/os-all.p; echo >> build/os-all.p; done
# the large buffers named in kernel/LATE are not part of the image: NeOS takes their memory when it starts (kernel/late.p)
python3 tools/latemem.py build/os-all.p
python3 tools/picmem.py build/os-all.p   # the sheet of pictures is not part of the image's own memory
python3 tools/shake.py build/os-all.p build/os-shaken.p   # drops code nothing reaches: the excluded test parts leave dangling calls (the code cap is 5 MiB now, size is no longer the reason)
# the kernel's functions by address and the source line of each place in it, for naming where a stop happened (shell/ksym.p,
# shell/lines.p, docs/REPORTS.md). A P-Type that does not know `map` or its word `lines` yet builds the same image without them
rm -f "$MAP" build/ksyms.bin build/lines.pak
rc=0; sh tools/pcmap.sh "$PC" build/os-shaken.p "$OUT" "$MAP" || rc=$?
[ $rc -lt 2 ] || exit 1
if [ $rc = 0 ]; then
  python3 tools/mkksyms.py "$MAP" build/ksyms.bin
  if grep -q ' :' "$MAP"; then
    L="k:kernel:build/os-shaken.p:$MAP names:build/ksyms.bin"
    for n in $(grep -v '^#' svc/SVCS | awk '{print $1}'); do L="$L s:$n:build/svc/$n.p:build/svc/$n.map"; done
    for n in $(grep -v '^#' prog/PROGS | awk 'NF{print $1}') $(python3 tools/genapps.py progs | awk 'NF{print $1}'); do L="$L p:$n:build/prog/$n.p:build/prog/$n.map"; done
    python3 tools/mklines.py build/lines.pak $L
  fi
fi
# the packed programs go behind the code, into the room the image leaves below its statics (tools/addprogs.py)
python3 tools/addprogs.py "$OUT" build/progs.pak build/lines.pak
echo "built $OUT ($(wc -c < "$OUT") bytes)"
python3 tools/imgend.py "$OUT" 384
