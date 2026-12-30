#!/usr/bin/env python3
"""Generates build/kgen_a64.p: the strings only the AArch64 kernel prints, in the form kernel/gen.py gives the others
(one `pr_NAME` function each). A name that kernel/gen.py also has is replaced by this one (tools/a64cat.py)."""
import sys
STRINGS = """
BANNER|NeOS 0.11.0 (P-Type) kernel, AArch64
BOOTMODE|boot: EL1, serial up
SPSR| spsr=
FAR|far=
LR|lr=
A_MEM|memory map from the device tree, ranges: 
A_GIC|gic: distributor and cpu interface enabled, timer 100 Hz, counter frequency 
A_PCI|pci: configuration space at 
A_PCIN|, devices given addresses: 
A_MMU|mmu: tables loaded, identity map to MiB 
T_A_EL|the kernel runs at EL1
T_A_FDT|the device tree gives memory and the command line
T_A_TICK|timer interrupts reach the kernel through the gic
T_A_SVC|a yield enters the kernel and returns
T_A_CLOCK|the nanosecond clock moves with the timer
T_A_ABSENT|a call to something outside the kernel that is not there returns
""".strip().splitlines()
def pack(s):
    b = s.encode()
    return b, [int.from_bytes(b[i:i + 8].ljust(8, b'\0'), 'little') for i in range(0, len(b), 8)]
o = []
for line in STRINGS:
    name, s = line.split("|", 1)
    b, ws = pack(s)
    o.append("fn pr_%s !hw" % name)
    o.append("  t = static KTXT")
    for i, w in enumerate(ws):
        o.append("  st64 t %d 0x%x" % (i, w))
    o.append("  call kputs t %d" % len(b))
    o.append("endfn\n")
sys.stdout.write("\n".join(o) + "\n")
