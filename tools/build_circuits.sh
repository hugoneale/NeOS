#!/bin/sh
# Build the circuit tests as Linux programs with the self-hosted P-Type compiler:
#   build/circuit-test       the manifests and circuits of the image (ai/manifests, ai/circuits), and after them the small
#                            circuits of tests/circuit_extra.txt, which use the harness's own test agent
#   build/circuit-test-bad   the same code with the faulty manifests and circuits of tests/circuit_bad.txt and nothing else
set -e
cd "$(dirname "$0")/.."
PTYPE=${PTYPE:-../P-Language}
PC=${PC:-$PTYPE/bootstrap/pc-x86_64}
mkdir -p build
python3 tools/genagents.py build/agenttexts.p
python3 boot/gentexts.py build/texts.p
python3 tools/genbridgetest.py build/bridgetest.p
python3 tools/agent_pre.py tests/circuit_main.p build/circuit_main.p
for v in "" -bad; do
  if [ -z "$v" ]; then python3 tools/gencircuits.py build/agentdata$v.p tests/circuit_extra.txt; else python3 tools/gencircuits.py build/agentdata$v.p --only tests/circuit_bad.txt; fi
  cat build/agenttexts.p build/texts.p boot/argon2.p boot/crypto.p ai/agent.p ai/agents_debug.p ai/agents_sys.p ai/agents_drv.p ai/agents.p build/agentdata$v.p ai/circuit.p build/bridgetest.p ai/bridge.p build/circuit_main.p > build/circuit-all$v.p
  "$PC" < build/circuit-all$v.p > build/circuit-test$v
  chmod +x build/circuit-test$v
done
echo "built build/circuit-test ($(wc -c < build/circuit-test) bytes) and build/circuit-test-bad"
