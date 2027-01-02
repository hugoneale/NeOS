#!/bin/sh
# Build the shell as a Linux program (build/neos-sim) with the self-hosted P-Type compiler.
set -e
cd "$(dirname "$0")/.."
PTYPE=${PTYPE:-../P-Language}
PC=${PC:-$PTYPE/bootstrap/pc-x86_64}
mkdir -p build
python3 boot/gentexts.py build/texts.p
[ -f build/assets_gen.p ] && [ build/assets_gen.p -nt tools/mkassets.py ] && [ build/assets_gen.p -nt tools/lineicons.py ] && [ build/assets_gen.p -nt tools/cursors.py ] && [ -z "$(find assets -type f -newer build/assets_gen.p -print -quit)" ] || python3 tools/mkassets.py build/assets.bin build/assets_gen.p
python3 "$PTYPE/bin/p" op shell/motion.p -o build/motion.p   # oP (Motion P-Type) -> core P
for f in theme glass fluid soda scene part lava liquid live ux icons desk due find smart tiles notes perfbar ctx lattice latmove latedit ground latui change carry draw2 flow pour welcome cursor snap switch tabs tabrow tabhand tabside session clips emoji fkeys snip snipcard snipmark; do python3 "${PTYPE:-$PL}/bin/p" op shell/$f.p -o build/$f.p; done
python3 "$PTYPE/bin/p" op gpu/draw.p -o build/gpu_draw.p
cat shell/backupc.p shell/backup.p shell/backupd.p sim/backup_sim.p > build/backup_sim_src.p
python3 "$PTYPE/bin/p" op build/backup_sim_src.p -o build/backup_sim.p   # Backup: its engine, and a file as its drive
PKG_INLINE=1 tools/build_apps.sh   # with the apps in folders (pkg/) inside the desktop
python3 tools/genvega.py build/vegatexts.p
mkdir -p build/reflex && python3 "$PTYPE/tools/aplm/reflex_train.py" build/reflex > build/reflex/train.log
# AI_MODEL=model.nem makes MODEL as large as the file and sim_linux reads it from the file named by NEOS_MODEL; without it VEGA reports "no model"
if [ -n "$AI_MODEL" ]; then SZ=$(( ($(wc -c < "$AI_MODEL") + 4095) / 4096 * 4096 )); else SZ=4096; fi
echo "static MODEL $SZ" > build/model_static.p
cat build/model_static.p build/sha_sim.p "$PTYPE/lib/fx.p" "$PTYPE/lib/uw.p" build/assets_gen.p build/reflex/reflex_weights.p "$PTYPE/lib/lm.p" "$PTYPE/lib/rx.p" build/vegatexts.p build/texts.p boot/gfx.p shell/text.p build/gpu_draw.p build/motion.p shell/wm.p shell/pstbump.p shell/agentui_stub.p build/apps.p build/theme.p build/glass.p build/fluid.p build/soda.p build/scene.p build/part.p build/lava.p build/liquid.p build/live.p build/ux.p shell/ui.p build/icons.p build/desk.p build/due.p build/smart.p build/find.p build/tiles.p build/notes.p build/perfbar.p build/ctx.p build/lattice.p build/latmove.p build/latedit.p build/ground.p build/latui.p build/change.p build/carry.p build/draw2.p build/flow.p build/pour.p build/welcome.p build/cursor.p build/snap.p build/switch.p build/tabs.p build/tabrow.p build/tabhand.p build/tabside.p build/session.p build/clips.p build/emoji.p build/fkeys.p sim/snipmem_sim.p build/snip.p build/snipcard.p build/snipmark.p shell/input.p ai/model_sync.p ai/vega.p build/backup_sim.p sim/sim_linux.p > build/sim_all.p
# TEXTLOG=1: a second simulator that also writes down where every line of words stands, and in which colour (tests/test_ground.py)
if [ -n "$TEXTLOG" ]; then { sed 's/^fn tbuf fnt:/fn tbuf_ fnt:/; s/^fn sheet_depth x:/fn sheet_depth_ x:/' build/sim_all.p; cat sim/textlog.p; } | "$PC" > build/neos-sim-words; chmod +x build/neos-sim-words; fi
# PRF: another performance monitor (tests/perffake.p), SIM: another name for the program
SIM=${SIM:-build/neos-sim}
"$PC" < build/sim_all.p > "$SIM"
chmod +x "$SIM"
echo "built $SIM ($(wc -c < "$SIM") bytes)"
