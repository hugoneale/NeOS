#!/bin/sh
# Build the Bedrock agent tests as a Linux program (build/agent-test) with the self-hosted P-Type compiler.
set -e
cd "$(dirname "$0")/.."
PTYPE=${PTYPE:-../P-Language}
PC=${PC:-$PTYPE/bootstrap/pc-x86_64}
mkdir -p build
python3 tools/genagents.py build/agenttexts.p
python3 tools/gencircuits.py build/agentdata.p
python3 tools/genbridgetest.py build/bridgetest.p
python3 boot/gentexts.py build/texts.p
python3 tools/agent_pre.py tests/agent_main.p build/agent_main.p
cat build/agenttexts.p build/texts.p boot/argon2.p boot/crypto.p ai/agent.p ai/agents_debug.p ai/agents_sys.p ai/agents_drv.p ai/agents.p build/agentdata.p ai/circuit.p build/bridgetest.p ai/bridge.p build/agent_main.p > build/agent-all.p
"$PC" < build/agent-all.p > build/agent-test
chmod +x build/agent-test
echo "built build/agent-test ($(wc -c < build/agent-test) bytes)"
