#!/bin/sh
# Build the test of the bridge to an online AI service (ai/bridge.p) as a Linux program: build/bridge-test
set -e
cd "$(dirname "$0")/.."
PTYPE=${PTYPE:-../P-Language}
PC=${PC:-$PTYPE/bootstrap/pc-x86_64}
D=build/bridgetest.d
mkdir -p $D
python3 tools/genagents.py $D/agenttexts.p
python3 boot/gentexts.py $D/texts.p
python3 tools/gencircuits.py $D/agentdata.p
BRIDGE_TEST= python3 tools/genbridgetest.py $D/bridgetest.p
sed '/^; the world the circuits work on/,$d' tests/circuit_main.p > $D/help.p
cat $D/agenttexts.p $D/texts.p boot/argon2.p boot/crypto.p ai/agent.p ai/agents_debug.p ai/agents_sys.p ai/agents_drv.p ai/agents.p $D/agentdata.p ai/circuit.p $D/bridgetest.p ai/bridge.p $D/help.p tests/bridge_main.p > $D/all.p
"$PC" < $D/all.p > build/bridge-test
chmod +x build/bridge-test
