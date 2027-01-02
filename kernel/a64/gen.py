#!/usr/bin/env python3
"""Generates build/kgen_a64.p for the AArch64 kernel: readable strings -> core P-Type, one `pr_NAME` function each
(core P-Type has no string literals), and the exception-class names for the panic bundle."""
import sys
STRINGS = """
BANNER|NeOS 0.17.0 (P-Type) kernel, AArch64
BOOTMODE|boot: EL1, serial up
PANIC|NEOS-PANIC 1
PANIC_END|END-PANIC
VEC|vec=
EC| ec=
ESR| esr=
FAR| far=
ELR|pc=
SPSR| spsr=
TICK|tick=
LR| lr=
SP| sp=
UNH|unhandled exception
KOK|ok  
KFAIL|FAIL 
ALLOK|all tests passed
SOMEFAIL|some tests failed
REASON|reason=
R_HEAP|heap block corrupt or freed twice
R_FRAME|physical frame freed twice
R_OOM|out of memory
R_CAP|invalid capability use
R_SCHED|scheduler state corrupt
R_KLOCK|kernel lock misuse
CMD|cmdline: 
EQ|=
X|x
MEMBASE|ram: base 
MEMSIZE| size MiB 
FDT|devicetree: 
MMU|mmu: tables loaded, identity map of devices and RAM, null page and kernel code guarded
GIC|gic: distributor and cpu interface enabled
TIMER|timer: virtual counter 100 Hz, frequency 
MEMFREE|pmm: usable frames 
T_EL|kernel runs at EL1
T_FDT|device tree gives the RAM base and size
T_SVC|svc enters the synchronous handler and returns
T_TICK|generic timer interrupts reach the kernel through the gic
T_PMM|frame allocator accounting
T_VM|virtual mapping aliases its physical frame
T_VMUNMAP|unmap removes the mapping and returns the frame
T_GUARD|null page is unmapped, kernel code is mapped read-only
T_HEAP|heap blocks keep their contents across free and reuse
T_HEAPBIG|large heap blocks map and unmap whole pages
T_HEAPLEAK|heap and frame counts return to their start
T_ATOMIC|atomic add and compare-and-swap work (normal memory, mmu on)
T_SCHED|preemption shares the cpu between spinning threads
T_PRIO|a real-time thread preempts the running one within a tick
T_SLEEP|sleep waits at least the requested ticks
T_IPC|call and reply between two threads, 200 round trips
T_CAPDENY|empty, wrong-right and underived capabilities are refused
T_CAPXFER|a capability moves in a message with its rights intact
T_REVOKE|revoking an endpoint kills every capability to it
T_REAP|exited threads give their stacks back
T_FAIR|ratio of the busiest to the idlest spinner 
""".strip().splitlines()
EC = {0x00: "unknown reason", 0x01: "wfi/wfe trapped", 0x0e: "illegal execution state", 0x15: "svc",
      0x18: "system register trapped", 0x20: "instruction abort, lower el", 0x21: "instruction abort (kernel code)",
      0x22: "pc alignment", 0x24: "data abort, lower el", 0x25: "data abort (kernel)", 0x26: "sp alignment",
      0x2f: "serror", 0x30: "breakpoint, lower el", 0x31: "breakpoint", 0x3c: "brk (trap)"}
KIND = ["sync sp0", "irq sp0", "fiq sp0", "serror sp0", "sync", "irq", "fiq", "serror", "sync el0", "irq el0",
        "fiq el0", "serror el0", "sync el0 a32", "irq el0 a32", "fiq el0 a32", "serror el0 a32"]
def pack(s):
    b = s.encode()
    return b, [int.from_bytes(b[i:i + 8].ljust(8, b'\0'), 'little') for i in range(0, len(b), 8)]
def emit_string(name, s, o):
    b, ws = pack(s)
    o.append("fn pr_%s !hw" % name)
    o.append("  t = static KTXT")
    for i, w in enumerate(ws):
        o.append("  st64 t %d 0x%x" % (i, w))
    o.append("  call kputs t %d" % len(b))
    o.append("endfn\n")
o = []
for line in STRINGS:
    name, s = line.split("|", 1)
    emit_string(name, s, o)
for k, s in EC.items():
    emit_string("EC%02x" % k, s, o)
for i, s in enumerate(KIND):
    emit_string("KIND%d" % i, s, o)
o.append("fn pr_ecname v:i64 !hw")
for k in EC:
    o.append("  if eq v %d\n    call pr_EC%02x\n  end" % (k, k))
o.append("endfn\n")
o.append("fn pr_kindname v:i64 !hw")
for i in range(16):
    o.append("  if eq v %d\n    call pr_KIND%d\n  end" % (i, i))
o.append("endfn")
sys.stdout.write("\n".join(o) + "\n")
