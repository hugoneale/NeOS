#!/bin/sh
# Build the installer's and NeBoot's screens as a Linux program (build/inst-sim), to look at them without a virtual machine: tests/test_contrast.py
set -e
cd "$(dirname "$0")/.."
PTYPE=${PTYPE:-../P-Language}
PC=${PC:-$PTYPE/bootstrap/pc-x86_64}
[ -f build/neos-sim ] || tools/build_sim.sh
python3 boot/gentexts.py build/texts.p
python3 tools/gentext.py install/pic.txt > build/insttext.p
python3 "$PTYPE/bin/p" op install/pic.p -o build/instpic.p
sed 's/^fn main /fn sim_main /' sim/sim_linux.p > build/inst_sim_linux.p
# Backup's engine with a file as its drive, as in tools/build_sim.sh: the apps of the desktop are part of this program too
cat shell/backupc.p shell/backup.p shell/backupd.p sim/backup_sim.p > build/backup_sim_src.p
python3 "$PTYPE/bin/p" op build/backup_sim_src.p -o build/backup_sim.p
# the drawing half of the start-up terminal; the rest of it needs the drive and the clock chip
{ grep -hE '^const NSEC ' boot/crypto.p; sed -n '/^fn tl_cnt_slot /,/^fn term_enter/p' boot/main.p | sed '$d'; sed '/^fn term_clock /,$d' boot/term.p; } > build/inst_term.p
cat build/model_static.p build/sha_sim.p "$PTYPE/lib/fx.p" "$PTYPE/lib/uw.p" build/assets_gen.p build/reflex/reflex_weights.p "$PTYPE/lib/lm.p" "$PTYPE/lib/rx.p" build/vegatexts.p build/texts.p boot/gfx.p build/insttext.p build/gpu_draw.p build/motion.p shell/wm.p shell/pstbump.p shell/agentui_stub.p build/apps.p build/theme.p build/glass.p build/fluid.p build/soda.p build/scene.p build/lava.p build/liquid.p build/live.p build/ux.p shell/ui.p build/icons.p build/desk.p build/due.p build/smart.p build/find.p build/tiles.p build/notes.p build/notelist.p build/notepop.p build/ctx.p build/lattice.p build/latmove.p build/latedit.p build/ground.p build/latui.p build/change.p build/carry.p build/draw2.p build/flow.p build/pour.p build/welcome.p build/cursor.p build/snap.p build/switch.p build/tabs.p build/tabrow.p build/tabhand.p build/tabside.p build/session.p build/clips.p build/emoji.p build/style.p build/edit.p build/fkeys.p shell/snipmem_stub.p build/snip.p build/snipcard.p build/snipmark.p shell/input.p ai/model_sync.p ai/vega.p build/backup_sim.p build/instpic.p boot/ui.p build/inst_term.p build/inst_sim_linux.p sim/inst_sim.p | "$PC" > build/inst-sim
chmod +x build/inst-sim
echo "built build/inst-sim ($(wc -c < build/inst-sim) bytes)"
