#!/bin/sh
# Build the shell as a Linux program with the real Bedrock agents linked in (build/neos-sim-agents), for tests/test_hive.py:
# the Hive panel, the harness, its ledger and the approval path are the code of the OS image. Two things differ from it:
#   * the kernel's console calls are empty (there is no kernel here), so Quack's log is empty
#   * Wrench's fixed steps get one more, "remove app 1", a tool that always asks. Without a language model nothing else an agent
#     does from the panel asks, and the test needs a question to answer. The step exists in this test build only.
set -e
cd "$(dirname "$0")/.."
PTYPE=${PTYPE:-../P-Language}
PC=${PC:-$PTYPE/bootstrap/pc-x86_64}
tools/build_sim.sh > /dev/null
python3 tools/genagents.py build/agenttexts.p
python3 tools/gencircuits.py build/agentdata.p
BRIDGE_TEST= python3 tools/genbridgetest.py build/bridgetest.p
# boot/crypto.p brings its own HDR and AMEM
sed 's/\bHDR\b/SHDR/g; /^static AMEM /d' sim/sim_linux.p > build/sim_linux_a.p
python3 - <<'PY'
s = open('shell/agentui.p').read()
a = '    call ag_script_add TL_SVCSTAT -1 0\n'
assert a in s, 'shell/agentui.p: the fixed step of Wrench moved'
open('build/agentui_ask.p', 'w').write(s.replace(a, a + '    call ag_script_add TL_PKGREMOVE 1 0\n'))
# what the simulator has in place of the compiler as a program and the transfer drive: the end of its own stand-ins
t = open('shell/agentui_stub.p').read()
k = '; the compiler as a program and the transfer drive'
assert k in t, 'shell/agentui_stub.p: the stand-ins for the compiler and the transfer drive moved'
open('build/sim_agent_stubs.p', 'w').write('fn putc c:i64\nendfn\nfn kdec v:i64\nendfn\nfn klog_total -> i64\n  ret 0\nendfn\nfn klog_byte i:i64 -> i64\n  ret 0\nendfn\n' + t[t.index(k):])
PY
# Backup's engine with a file as its drive, as in tools/build_sim.sh
cat shell/backupc.p shell/backup.p shell/backupd.p sim/backup_sim.p > build/backup_sim_src.p
python3 "$PTYPE/bin/p" op build/backup_sim_src.p -o build/backup_sim.p
cat build/model_static.p "$PTYPE/lib/fx.p" "$PTYPE/lib/uw.p" build/assets_gen.p build/reflex/reflex_weights.p "$PTYPE/lib/lm.p" "$PTYPE/lib/rx.p" build/vegatexts.p build/texts.p boot/gfx.p shell/text.p build/gpu_draw.p build/motion.p shell/wm.p shell/pstbump.p build/sim_agent_stubs.p build/agenttexts.p boot/argon2.p boot/crypto.p ai/agent.p ai/agents_debug.p ai/agents_sys.p ai/agents_drv.p ai/agents.p build/agentdata.p ai/circuit.p build/bridgetest.p ai/bridge.p ai/agent_lm.p build/agentui_ask.p build/apps.p build/theme.p build/glass.p build/fluid.p build/soda.p build/scene.p build/lava.p build/liquid.p build/live.p build/ux.p shell/ui.p build/icons.p build/desk.p build/due.p build/smart.p build/find.p build/tiles.p build/notes.p build/notelist.p build/notepop.p build/ctx.p build/lattice.p build/latmove.p build/latedit.p build/ground.p build/latui.p build/change.p build/carry.p build/draw2.p build/flow.p build/pour.p build/welcome.p build/cursor.p build/snap.p build/switch.p build/tabs.p build/tabrow.p build/tabhand.p build/tabside.p build/session.p build/clips.p build/emoji.p build/style.p build/edit.p build/fkeys.p shell/snipmem_stub.p build/snip.p build/snipcard.p build/snipmark.p shell/input.p ai/model_sync.p ai/vega.p build/backup_sim.p build/sim_linux_a.p | "$PC" > build/neos-sim-agents
chmod +x build/neos-sim-agents
echo "built build/neos-sim-agents ($(wc -c < build/neos-sim-agents) bytes)"
