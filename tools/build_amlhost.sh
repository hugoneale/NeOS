#!/bin/sh
# The ACPI interpreter as a Linux program (build/aml-host), for tests/test_aml.py: the same source as in the kernel.
set -e
cd "$(dirname "$0")/.."
PL=${PTYPE:-../P-Language}
PC=${PC:-$PL/bootstrap/pc-x86_64}
mkdir -p build
# hardware access is a capability in P-Type: here the "hardware" is this program's own memory
cat kernel/aml.p kernel/battery.p kernel/i2crow.p kernel/i2cdev.p kernel/hotkey.p | sed 's/ !hw/ !os/' > build/aml_os.p
cat build/aml_os.p tests/aml_host.p > build/aml_host_all.p
python3 "$PL/bin/p" op build/aml_host_all.p -o build/aml_host_core.p
"$PC" < build/aml_host_core.p > build/aml-host
chmod +x build/aml-host
echo "built build/aml-host ($(wc -c < build/aml-host) bytes)"
