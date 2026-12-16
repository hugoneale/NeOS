#!/bin/sh
# show the source around a pc error line of the concatenated kernel build:  tools/pcerr.sh LINE
cd "$(dirname "$0")/.."
python3 kernel/gen.py > build/kgen.p
cat kernel/boot.p kernel/hw.p build/kgen.p kernel/idt.p kernel/pic.p kernel/apic.p kernel/ps2.p kernel/mbi.p kernel/sched.p kernel/main.p > /tmp/all.p
awk -v L=$1 'NR<=L && /^fn /{f=$0} NR>=L-4 && NR<=L+1{print NR": "$0} NR==L{print "IN: " f}' /tmp/all.p
