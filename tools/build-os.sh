#!/bin/sh
# Build the NeOS image: the kernel core (interrupts, memory, scheduler, USB) with the NeBoot and desktop chain running on top.
#   tools/build-os.sh   -> build/neos-os.bin (a multiboot image; tools/build-iso.sh wraps it with the drive image)
#   ARCH=a64 tools/build-os.sh   -> build/neos-os-a64.img, the same system for AArch64 (QEMU's virt machine; docs/ARM64.md).
#     The steps are the same and so are the sources; the compiler is P-Language's pca64, and the files in kernel/a64 and
#     boot/a64 take the place of what touches the processor and the PC's chips (tools/a64cat.py). Both builds use build/:
#     build one after the other, not side by side.
set -e
cd "$(dirname "$0")/.."
PL=${PTYPE:-../P-Language}
PC=${PC:-$PL/bootstrap/pc-x86_64}
ARCH=${ARCH:-x86}
GENARG=
if [ "$ARCH" = a64 ]; then PC=$(pwd)/tools/pca64; GENARG=a64; fi
export PC ARCH
mkdir -p build
python3 kernel/gen.py $GENARG > build/kgen.p
[ "$ARCH" = a64 ] && python3 kernel/a64/gen.py > build/kgen_a64.p
python3 kernel/gen_usb.py > build/usbgen.p
python3 kernel/gen_tls.py > build/tlsgen.p
python3 kernel/gen_roots.py > build/rootsgen.p 2>/dev/null
python3 kernel/gen_tlstest.py > build/tlsvec.p
python3 tools/mkchime.py > build/chimegen.p
python3 kernel/gen_smp.py > build/smpgen.p
mkdir -p build/user
for f in user/*.p; do n=$(basename $f .p); [ "$ARCH" = a64 ] && [ -f user/a64/$n.p ] && f=user/a64/$n.p; "$PC" < $f > build/user/$n.bin; done
python3 kernel/gen_user.py > build/usergen.p
python3 tools/genupd.py pkg > build/pkgkey.p      # the key a package must be signed with (kernel/pkg.p)
python3 kernel/gen_pkgtest.py > build/pkgvec.p    # packages for the self tests
# the ACPI interpreter, the battery and the power thread are written in compact P-Type
for f in aml battery acpi; do python3 "${PTYPE:-../P-Language}/bin/p" op kernel/$f.p -o build/$f.p; done
tools/build_svcs.sh
python3 boot/gentexts.py build/texts.p
# the kernel's generated build/kgen.p already defines the SHA-256 constants: drop the copy in the NeBoot texts
awk '/^fn sha_(k|h) /{skip=1} !skip{print} skip&&/^endfn/{skip=0}' build/texts.p > build/texts_os.p
python3 tools/mkassets.py build/assets.bin build/assets_gen.p
echo "const NEOS_TS ${NEOS_TS:-25}" > build/tune.p
echo "const NEOS_MS $((${NEOS_TS:-25} - 5))" >> build/tune.p
python3 "$PL/bin/p" op shell/motion.p -o build/motion.p
for f in theme glass fluid scene lava liquid ux icons desk draw2 welcome cursor snap switch; do python3 "${PTYPE:-$PL}/bin/p" op shell/$f.p -o build/$f.p; done
for f in draw exec virgl svga; do python3 "$PL/bin/p" op gpu/$f.p -o build/gpu_$f.p; done
python3 gpu/gen.py build/gpu_shaders.p
# AI (VEGA, Reflex) and the core apps, as in tools/build-boot.sh
python3 tools/genvega.py build/vegatexts.p
mkdir -p build/reflex; python3 "$PL/tools/aplm/reflex_train.py" build/reflex > build/reflex/train.log
MODEL_POST=build/model_static.p; HW=boot/hw.p
if [ -n "$AI_MODEL" ]; then
  # NeOS-AI: MODEL becomes the first static (0x648000) and the drive image follows it (tools/mkiso_ai.py)
  SZ=$(( ($(wc -c < "$AI_MODEL") + 4095) / 4096 * 4096 ))
  sed "s/^static DISK /static MODEL $SZ\nstatic DISK /" boot/hw.p > build/hw_ai.p; HW=build/hw_ai.p
  : > build/model_static.p
else
  echo "static MODEL 4096" > build/model_static.p
fi
AIPARTS="build/reflex/reflex_weights.p $PL/lib/lm.p $PL/lib/rx.p build/vegatexts.p"
PTYPE=$PL tools/build_apps.sh
PTYPE=$PL tools/build_progs.sh
# what the programs ask of the desktop (system call 21): the checks from prog/desk.txt, and the desktop's own part
python3 tools/gendesk.py shell > build/deskgen.p
python3 "$PL/bin/p" op shell/deskcalls.p -o build/deskcalls.p
# the Bedrock agents (ai/agent*.p) and their texts; shell/agentui.p is the bridge the Task Manager's Agents tab uses
python3 tools/genagents.py build/agenttexts.p
# kernel parts without the boot self-tests; boot/hw.p must come right after kernel/boot.p (its DISK is the first static)
KP=""
for f in $(cat kernel/PARTS); do
  case $f in
    boot.p|ktest*.p|nettest.p|main.p|bdrv_stub.p) ;;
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
    build/*|boot/*) KP="$KP $f" ;;
    *) KP="$KP kernel/$f" ;;
  esac
done
KP="$KP kernel/blkcli.p kernel/volsrv.p kernel/vfscli.p"
PARTS_LIST="kernel/boot.p $HW boot/fwfb.p boot/blkglue.p build/updkey.p boot/upd.p boot/set2.p $KP $PL/lib/fx.p build/assets_gen.p build/tune.p $PL/lib/uw.p $AIPARTS build/texts_os.p shell/text.p build/gpu_draw.p build/motion.p shell/wm.p shell/pstbump.p build/apps.p build/theme.p build/glass.p build/fluid.p build/scene.p build/lava.p build/liquid.p build/ux.p shell/ui.p build/icons.p build/desk.p build/draw2.p build/welcome.p build/cursor.p build/snap.p build/switch.p shell/input.p ai/vega.p ai/bed.p build/agenttexts.p ai/agent.p ai/agents_debug.p ai/agents_sys.p ai/agents_drv.p ai/agents.p ai/agent_lm.p shell/agentui.p boot/gfx.p boot/cursor.p boot/ui.p boot/term.p build/gpu_shaders.p build/gpu_virgl.p build/gpu_svga.p build/gpu_exec.p boot/main.p build/proggen.p shell/usrwin.p shell/report.p shell/disktest.p shell/agentproc.p build/deskcalls.p build/deskgen.p shell/persist.p boot/link.p boot/tlsio.p boot/web.p build/model_static.p boot/os.p"
python3 tools/genupd.py > build/updkey.p    # this build's number and the key an update must be signed with (boot/upd.p)
: > build/os-all.p
for f in $PARTS_LIST; do echo "; ==== $f" >> build/os-all.p; cat $f >> build/os-all.p; echo >> build/os-all.p; done
python3 tools/shake.py build/os-all.p build/os-shaken.p   # drops code nothing reaches: the excluded test parts leave dangling calls (the code cap is 5 MiB now, size is no longer the reason)
if [ "$ARCH" = a64 ]; then
  # the same parts without the PC's entry code, the AArch64 ones in front. boot/hw.p stays the first with a static (DISK)
  K=kernel/a64
  REST=$(for f in $PARTS_LIST; do [ $f = kernel/boot.p ] || echo $f; done)
  python3 tools/a64cat.py $K/plat.p $REST $K/hw.p $K/smp.p $K/fdt.p $K/exc.p $K/vm.p $K/sched.p $K/proc.p $K/pci.p build/kgen_a64.p boot/a64/hw.p > build/os-all.p
  python3 tools/shake.py build/os-all.p build/os-shaken.p --keep exc_handler --keep port_in --keep port_out --keep tsc_now --keep ap_main
  "$PC" build/os-shaken.p -o build/neos-os-a64.img --map build/neos-os-a64.map
  echo "built build/neos-os-a64.img ($(wc -c < build/neos-os-a64.img) bytes)"
  exit 0
fi
"$PC" < build/os-shaken.p > build/neos-os.bin
echo "built build/neos-os.bin ($(wc -c < build/neos-os.bin) bytes)"
