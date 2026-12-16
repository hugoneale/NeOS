#!/bin/sh
# Build the NeOS kernel with the self-hosted P-Type compiler (no C, no assembler, no linker).
set -e
cd "$(dirname "$0")/.."
PC=${PC:-../pl/bootstrap/pc-x86_64}
[ -x "$PC" ] || PC=${PTYPE:-$HOME/p-type}/bootstrap/pc-x86_64
mkdir -p build
"$PC" < kernel/kernel.p > build/neos.bin
echo "built build/neos.bin ($(wc -c < build/neos.bin) bytes)"
