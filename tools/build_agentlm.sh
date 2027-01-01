#!/bin/sh
# Build the agents with their language-model brain as a Linux program (build/agentlm-test): tests/agentlm_main.p on top of the
# same files the desktop image uses (ai/model_sync.p ai/vega.p, ai/agent*.p, shell/agentui.p). The model is read from /tmp/neos.nem at start.
#   AI_MODEL=model.nem tools/build_agentlm.sh       without AI_MODEL the program has no model and only the fixed steps run
set -e
cd "$(dirname "$0")/.."
PTYPE=${PTYPE:-../P-Language}
PC=${PC:-$PTYPE/bootstrap/pc-x86_64}
mkdir -p build
python3 tools/genagents.py build/agenttexts.p
python3 tools/gencircuits.py build/agentdata.p
python3 tools/genbridgetest.py build/bridgetest.p
python3 boot/gentexts.py build/texts.p
python3 tools/genvega.py build/vegatexts.p
if [ -n "$AI_MODEL" ]; then SZ=$(( ($(wc -c < "$AI_MODEL") + 4095) / 4096 * 4096 )); else SZ=4096; fi
echo "static MODEL $SZ" > build/agentlm-all.p
cat "$PTYPE/lib/lm.p" build/vegatexts.p build/agenttexts.p build/texts.p boot/argon2.p boot/crypto.p ai/model_sync.p ai/vega.p ai/agent.p ai/agents_debug.p ai/agents_sys.p ai/agents_drv.p ai/agents.p build/agentdata.p ai/circuit.p build/bridgetest.p ai/bridge.p ai/agent_lm.p shell/agentui.p tests/agentlm_main.p >> build/agentlm-all.p
python3 tools/shake.py build/agentlm-all.p build/agentlm-shaken.p > /dev/null     # ai/model_sync.p ai/vega.p also holds the window's and the Reflex Engine's code, which need the desktop
"$PC" < build/agentlm-shaken.p > build/agentlm-test
chmod +x build/agentlm-test
echo "built build/agentlm-test ($(wc -c < build/agentlm-test) bytes)"
