#!/usr/bin/env python3
"""Generates build/kgen.p for the NeOS kernel: readable strings -> core P-Type (pc has no string literals yet)
and one interrupt stub per vector (the stubs call vec_dispatch with the vector and the saved-frame address)."""
import sys
STRINGS = """
BANNER|NeOS 0.17.0 (P-Type) kernel
BOOTMODE|boot: long mode, serial up
MEMMAP|memory map
PANIC|NEOS-PANIC 1
PANIC_END|END-PANIC
VEC|vec=
ERR| err=
RIP|rip=
CS| cs=
RFL| rflags=
RSP|rsp=
SS| ss=
CRS|cr0
BT|bt:
TICK|tick=
UNH|unhandled vector 
KOK|ok  
KFAIL|FAIL 
SELFTEST|selftest
ALLOK|all tests passed
SOMEFAIL|some tests failed
IDT|idt
IDTN| gates loaded
PIC|pic remapped to 0x20, all lines masked
PIT|pit 100 Hz
APIC|lapic enabled, id 
APICNO|no lapic found
APICCAL|lapic timer calibrated, counts per 10 ms 
SPACE| 
EQ|=
COLON|: 
RAX|rax
RBX|rbx
RCX|rcx
RDX|rdx
RSI|rsi
RDI|rdi
RBP|rbp
R8|r8
R9|r9
R10|r10
R11|r11
R12|r12
R13|r13
R14|r14
R15|r15
CR0|cr0
CR2|cr2
CR3|cr3
CR4|cr4
T_SCHED|preemption shares the cpu between spinning threads
T_PRIO|a real-time thread preempts the running one within a tick
T_SLEEP|sleep waits at least the requested ticks
T_IPC|call and reply between two threads, 200 round trips
T_HWRNG|the processor's random source gives fresh values, or is absent and says so: 
HWRYES|present
HWRNO|absent
T_UWIN|a ring 3 program opens a window, draws, and gets its events in order
T_UASK|its text, arguments and open files go through the shell's answers
T_UMSG|two programs talk over a link: a full mailbox waits, wrong lengths and addresses are refused, nothing is lost
T_UMSGNO|no link without permission or to a name nobody answers to, and a program that dies wakes the one waiting for it
T_UGAME|a game hands its picture over and hears its controller only in front; wrong rows, addresses and rights are refused
T_UDENY|files it was not given, a read-only page as a target and a second window right are refused
T_UKILL|a program that never ends is ended from outside, one that waits as well
T_UIMG|a program file with addresses in the kernel is not started
T_CAPDENY|empty, wrong-right and underived capabilities are refused
T_CAPXFER|a capability moves in a message with its rights intact
T_REVOKE|revoking an endpoint kills every capability to it
T_REAP|exited threads give their stacks back
T_FAIR|ratio of the busiest to the idlest spinner 
MEMFREE|pmm: usable frames 
MEMTOP|pmm: top of usable memory, MiB 
PAGING|paging: new tables loaded, identity map to MiB 
T_PMM|frame allocator accounting
GFAULT|guarded thread stopped by a fault: vec 
T_BUD|the budget keeps a reserve for the system, holds a class to its ceiling and counts what is given back
T_PMMLOW|page-table frames come from below 4 GiB
T_HIGH|frames above 4 GiB reachable through the new tables
T_VM|virtual mapping aliases its physical frame
T_VMUNMAP|unmap removes the mapping and returns the frame
T_GUARD|null page is unmapped, kernel code is mapped
T_HEAP|heap blocks keep their contents across free and reuse
T_HEAPBIG|large heap blocks map and unmap whole pages
T_HEAPLEAK|heap and frame counts return to their start
SKIPHIGH|(no RAM above 4 GiB in this VM)
REASON|reason=
R_HEAP|heap block corrupt or freed twice
R_FRAME|physical frame freed twice
R_OOM|out of memory
R_CAP|invalid capability use
R_SCHED|scheduler state corrupt
R_KLOCK|kernel lock misuse
SMPCPUS|smp: cpus online 
SMPSKIP|(one cpu: smp tests skipped)
T_SMPUP|every application processor reports in
T_SMPBAR|one worker per cpu meets the others at a barrier, each on its own cpu
T_SMPLOCK|a spin lock keeps a shared counter exact across cpus
T_SMPATOM|atomic adds from every cpu are exact
UFAULT|user process fault: pid 
SVC_UP|service started: 
SVC_END|service ended: 
SVC_HUNG|service stopped answering: 
SVC_GIVEUP|service left down, it ended five times in a minute: 
T_UHELLO|a ring 3 process runs and exits with its status
T_UWRITE|write() copies text out of the process's own memory
T_UBADPTR|a kernel address passed to write() is refused (E_FAULT)
T_UTRICKS|thirteen ways to pass memory that is not the program's own are each refused, and its own still works
T_URANGE|a length past the kernel's own buffer is refused, not followed
T_UPLACE|three starts of one program do not all get their stack and their mmap memory at the same place
T_PKGOK|a package signed by NeOS is taken, and one changed byte of its program, of its heading or of its length is refused
T_PKGKEY|a package signed with somebody else's key is refused, and so is a signed one that names a right nobody knows
T_PKGMAY|a packaged program gets the rights its signed heading names and is refused what it did not declare
T_UREAD|ring 3 reading kernel memory is a page fault that ends only that process
T_UCLI|ring 3 running cli is a protection fault that ends only that process
T_UCR3|ring 3 reading cr3 is a protection fault that ends only that process
T_UWCODE|ring 3 writing its own code page is a page fault that ends only that process
T_UISO|two processes use the same addresses with different memory
T_UMEM|mmap gives zeroed, usable pages
T_UNAP|sleep from ring 3 returns after the requested ticks
T_USMP|four processes run at once, cpus used 
T_UFREE|process memory is all returned
T_SMPMIG|unpinned threads spread over more than one cpu, cpus used 
T_BP|int3 breakpoint handled and resumed
T_PIT|pit interrupts reach the kernel
T_APIC|lapic timer ticks
T_PS2|ps2 controller initialised
T_SPACE|spare
T_PCILK|two processors read PCI registers at once and each gets the device it asked for, wrong answers 
PCIN|pci: functions found 
BLKCAP|blk0: sectors 
T_VIO|block driver writes and reads back 24 sectors across chunks
T_BLK1|single sector write and read
T_BLKEND|a read past the end of the device is refused
NODISK|(no block device attached)
AHCI|ahci: disks found 
NVME|nvme: namespace 1 attached
T_FSFORMAT|volume sealed with NeSecure and NeFS formatted
T_FSMKDIR|mkdir, and mkdir of an existing name is refused
T_FSFILE|file create, write, close, open and read back
T_FSBIG|100000-byte file written in 7001-byte chunks
T_FSBIGREAD|the same file read back in 12345-byte chunks matches
T_FSLEAK|unlink returns every block to the free count
T_FSDOTDOT|dot-dot in a path is resolved
T_FSRENAME|rename replaces an existing file atomically
T_FSERR|missing file, non-empty directory and missing parent give the right errors
T_FSDIRBIG|a directory with more than one block of entries lists all of them
T_SETPUT|settings saved (a key rewritten keeps one line)
T_ACCADD|account created, a duplicate name is refused
T_ACCAUTH|right password accepted, wrong password and unknown user refused
T_SETGET|settings read back
T_FSBADPW|a wrong volume password is refused
T_FSMOUNT|right password unlocks and mounts the volume after the reboot
T_FSPERSIST|files written before the reboot are intact
T_FSBIGPERSIST|the 100000-byte file is intact after the reboot
T_FSHUGE|a volume over the whole drive takes a 100 MiB file
T_FSHUGEREAD|the 100 MiB file is the same after the reboot
T_FULLFILE|a full volume takes no more of a file, says so, and shows no free room
T_FULLSET|a setting is still saved on a full volume
T_FULLACC|a password is still changed on a full volume
T_FULLPATH|a path that leaves /etc again gets none of the blocks kept back
T_FULLKEPT|after a restart of the full volume the setting and the password are the new ones
T_FULLFREED|deleting a file makes room, and the old setting and password go back in
T_FSNOTREACHED|stage 3 should have stopped at the journal commit
T_FSREPLAY|the journal was replayed and the interrupted file exists
T_FSAFTERREPLAY|older files are intact after the replay
CMD|cmdline: 
FRAME|frame check
N_NIC|net: adapter kind 
N_MAC| mac 
N_NONE|net: no supported adapter found
N_PCI|net: pci devices seen 
N_IP|net: ip 
N_GW| gw 
N_DNS| dns 
N_MASK| mask 
N_NODHCP|net: dhcp failed
T_NICUP|network adapter found and initialised
T_S8_START|network service started outside the kernel
T_S8_LEASE|service: adapter found, address leased
T_S8_OUTSIDE|the kernel's own stack is not running
T_S8_BADNR|service: a socket number that is none is refused
T_S8_CRASH|service crashed on purpose: restarted by itself, nothing else stopped
T_S8_KILL|service ended from outside: restarted by itself, nothing else stopped
T_S8_AFTER|service: TCP echo after the restart
T_S8_NODEV|a program without a device grant is refused every device call
T_S8_BUSY|a second driver cannot take a claimed device, and a port it was not given ends it
T_S8_STILL|service still answering
S8_BACK|  back after ticks: 
T_S13_START|smart: the network driver starts with a new record and its written setting
T_S13_LEARN|smart: it tried other settings by itself while frames came in
T_S13_LIMIT|smart: the setting in use is inside its limits
T_S13_NOLEVEL|smart: a level or a knob that does not exist is not taken
T_S13_UNDONE|smart: a setting that stops the adapter is undone
T_S13_AGAIN|smart: the undone setting is refused from then on
T_S13_DIED|smart: the driver ended in a trial, and the next start undid and refused it
T_S13_KEPT|smart: what was learned is still there after the restart
T_S13_NET|smart: the network works
T_S13_SWITCH|smart: switched off it keeps what works, forgotten it is as written
S13_GO|smarttest: send frames
S13_OFFER|smarttest: cut the link for level 
S13_KILL|smarttest: ending the driver in the trial of level 
S13_TRIALS|smarttest: trials 
S13_LEVEL|  level in use 
S8_COUNT|  counted meanwhile: 
M9_ADD|module package 
M9_SCAN|modules started for this machine: 
M9_FREE|  pages free with the module out: 
T_M9_KNOWN|module: the signed network driver is taken in
T_M9_IDLE|module: known but not loaded, nothing of it runs
T_M9_SCAN|module: loaded exactly when the machine has its device
T_M9_NODEV|module: no adapter, so the driver stays out and can be forgotten
T_M9_LEASE|module: loaded driver finds the adapter and leases an address
T_M9_ECHO|module: TCP echo through the loaded driver
T_M9_TWICE|module: a loaded one is not loaded twice nor forgotten
T_M9_CRASH|module: a fault in a loaded driver is mended like any service's
T_M9_OUT|module: taken out while running, device given back, not restarted
T_M9_IN|module: loaded again without a restart, TCP echo
T_M9_LEAK|module: nothing is left behind after four times out
T_M9_FORGET|module: forgotten, its memory is back and it cannot be loaded
T_M9_AGAIN|module: handed in again while running, started and used
M10_CARD|sound card found by the module: 
T_M10_KNOWN|sound module: the signed sound driver is taken in
T_M10_IDLE|sound module: known but not loaded, the card is not touched
T_M10_SCAN|sound module: loaded exactly when the machine has a card
T_M10_NODEV|sound module: no card, so the driver stays out and can be forgotten
T_M10_CARD|sound module: the loaded driver finds the card
T_M10_CHIME|sound module: the chime plays through the loaded driver
T_M10_CRASH|sound module: a fault in the middle of a chime is mended, and it plays again
T_M10_OUT|sound module: taken out while running, card given back, not restarted
T_M10_IN|sound module: loaded again without a restart, the chime plays
T_M10_LEAK|sound module: nothing is left behind after three times out
P12_CODE|a program that plays sound ended with 
T_P12_EXACT|sound from a program: three seconds at the card's rate, never dry
T_P12_MONO|sound from a program: one channel at half the card's rate
T_P12_PAUSE|sound from a program: paused, then on at half the volume
T_P12_TWO|sound from two programs at once
T_P12_DENY|sound from a program that was not given the right is refused
T_P12_LOW|sound from a program with little delay: never more than 62 ms ahead, never dry
T_P12_LATE|sound from a program that is late again and again: what comes late is heard late
T_P12_AFTER|sound from programs: the service is well and silent afterwards
T_P12_SQUIET|smart sound: while it plays cleanly nothing is tried
P12_SQGAPS|smart sound: gaps until it had learned: 
P12_SQLEVEL|smart sound: level in use: 
T_P12_SLEARN|smart sound: late again and again, it learned to keep more ready
T_P12_SCLEAN|smart sound: as late as before, and no gap any more
T_P12_SKEEP|smart sound: started again it still knows
T_P12_SOFF|smart sound: forgotten it is as written, switched off it tries nothing
P12_HEARD|a program that records heard on two channels: 
P12_HEARD1|a program that records heard on one channel: 
T_P12_RECTWO|recording: a second program is told that another records, the first goes on
T_P12_RECDENY|a program that may play and was not given the microphone cannot record
M11_FOUND|usb module: controllers and devices found: 
M11_TYPE|usb module: type a now
M11_HOLD|usb module: hold b now
M11_ENDS|usb module: times the driver was ended in the middle of a write: 
M11_GOOD|, blocks read back right: 
M11_ASKED|, requests asked again: 
T_M11_KNOWN|usb module: the signed USB driver is taken in
T_M11_IDLE|usb module: known but not loaded, nobody answers
T_M11_SCAN|usb module: loaded exactly when the machine has an xHCI controller
T_M11_NODEV|usb module: no controller, so the driver stays out and can be forgotten
T_M11_FOUND|usb module: the loaded driver finds the controller and what is plugged in
T_M11_DRIVE|usb module: a stick is written and read back through it
T_M11_KEYS|usb module: keys typed on the host arrive
T_M11_ENDS|usb module: ended twice in the middle of writes, every block reads back right
T_M11_HELD|usb module: a key held when the driver ends is let go
T_M11_CRASH|usb module: after the fault the drive is found again and holds what was written
T_M11_OUT|usb module: taken out while running, controller given back, not restarted
T_M11_IN|usb module: loaded again without a restart, the same drive is back and is written
T_M11_KEYS2|usb module: a key typed after all that arrives
T_M11_LEAK|usb module: nothing is left behind after three times out
T_DHCP|dhcp leases an address, mask, gateway and dns server
T_ARP|gateway hardware address resolved by arp
T_PING|icmp echo to the gateway
T_UDP|udp echo with a host-side server
T_DNS|dns resolves a name through the host-side server
T_TCP|tcp: connect, echo 4 KiB, close
T_TCPSRV|tcp: accept a connection and answer it
T_TCPRST|tcp: connection to a closed port is refused
T_IP6|ipv6: neighbour discovery and ping to the gateway
T_TLS|tls 1.3 handshake and an exchange with a host-side server
T_NETSTAT|network status word for the shell tray
T_SHA|sha-256, hmac, hkdf known answers
T_X25519|x25519 known answers (rfc 7748)
T_POLY|chacha20-poly1305 known answer (rfc 8439)
N_LISTEN|net: listening on port 8080
N_RTT| rtt ticks 
N_TXRX| frames sent/received 
""".strip().splitlines()
PATHS = {"etc": "/etc", "settings": "/etc/settings", "settings_tmp": "/etc/.settings.tmp",
         "accounts": "/etc/accounts", "accounts_tmp": "/etc/.accounts.tmp"}
TSTR = {"p_docs": "/docs", "p_deep": "/docs/deep", "p_hello": "/docs/hello.txt", "p_hello2": "/docs/hello2.txt",
        "p_big": "/docs/big.bin", "p_a": "/docs/a", "p_b": "/docs/b", "p_dotdot": "/docs/deep/../hello.txt",
        "p_missing": "/docs/nothing", "p_over": "/docs/deep/x/y", "t_hello": "hello neos storage", "t_aaa": "AAAA", "t_bbb": "BBBB",
        "k_theme": "theme", "v_dark": "dark", "v_light": "light", "k_accent": "accent", "v_cherry": "cherry",
        "u_hugo": "hugo", "u_guest": "guest", "w_good": "correct horse", "w_bad": "wrong horse", "w_vol": "neos-volume-pw",
        "w_volbad": "not-the-pw",
        "p_fill": "/docs/fill.bin", "p_more": "/docs/more.bin", "p_cheat": "/etc/../docs/cheat.bin", "w_new": "battery staple"}
import glob, os
for _f in sorted(glob.glob(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'strings_*.txt'))):
    STRINGS += [l for l in open(_f).read().splitlines() if '|' in l]
EXC = ["#DE divide error","#DB debug","NMI","#BP breakpoint","#OF overflow","#BR bound range","#UD invalid opcode",
 "#NM device not available","#DF double fault","coprocessor overrun","#TS invalid TSS","#NP segment not present",
 "#SS stack fault","#GP general protection","#PF page fault","reserved 15","#MF x87","#AC alignment check",
 "#MC machine check","#XM simd","#VE virtualization","#CP control protection","reserved 22","reserved 23",
 "reserved 24","reserved 25","reserved 26","reserved 27","#HV hypervisor injection","#VC vmm communication","#SX security","reserved 31"]
ERRVEC = {8,10,11,12,13,14,17,21,29,30}
def pack(s):
    b = s.encode()
    out = []
    for i in range(0, len(b), 8):
        out.append(int.from_bytes(b[i:i+8].ljust(8, b'\0'), 'little'))
    return b, out
def emit_string(name, s, o):
    b, ws = pack(s)
    o.append("fn pr_%s !hw" % name)
    o.append("  t = static KTXT")
    for i, w in enumerate(ws):
        o.append("  st64 t %d 0x%x" % (i, w))
    o.append("  call kputs t %d" % len(b))
    o.append("endfn\n")
def iroot(x, n):
    lo, hi = 0, 1 << ((x.bit_length() // n) + 2)
    while lo < hi:
        m = (lo + hi + 1) // 2
        if m ** n <= x: lo = m
        else: hi = m - 1
    return lo
def primes(k):
    r, c = [], 2
    while len(r) < k:
        if all(c % p for p in r): r.append(c)
        c += 1
    return r
def sha_consts(o):
    # SHA-256: H0 = frac(sqrt(p)), K = frac(cbrt(p)), first 32 bits (computed exactly with integer roots)
    h0 = [iroot(p << 64, 2) & 0xffffffff for p in primes(8)]
    k = [iroot(p << 96, 3) & 0xffffffff for p in primes(64)]
    o.append("fn sha_k c:buf")
    for i, v in enumerate(k): o.append("  st32 c %d 0x%08x" % (72 + i, v))
    o.append("endfn")
    o.append("fn sha_h c:buf")
    for i, v in enumerate(h0): o.append("  st32 c %d 0x%08x" % (i, v))
    o.append("endfn")
def main():
    o = []
    sha_consts(o)
    for line in STRINGS:
        name, s = line.split("|", 1)
        emit_string(name, s, o)
    for i, s in enumerate(EXC):
        emit_string("EXC%d" % i, s, o)
    for name, s in PATHS.items():
        b, ws = pack(s)
        o.append("fn path_%s b:buf -> i64 !hw" % name)
        for i, w in enumerate(ws):
            o.append("  st64 b %d 0x%x" % (i, w))
        o.append("  ret %d\nendfn\n" % len(b))
    for name, s in TSTR.items():
        b, ws = pack(s)
        o.append("fn str_%s b:buf -> i64 !hw" % name)
        for i, w in enumerate(ws):
            o.append("  st64 b %d 0x%x" % (i, w))
        o.append("  ret %d\nendfn\n" % len(b))
    o.append("fn pr_excname v:i64 !hw")
    for i in range(32):
        o.append("  if eq v %d\n    call pr_EXC%d\n  end" % (i, i))
    o.append("endfn\n")
    for v in range(256):
        kind = "esr" if v in ERRVEC else "isr"
        o.append("fn isr_v%d %s !hw\n  fa = iframe\n  call vec_dispatch %d fa\nendfn\n" % (v, kind, v))
    o.append("fn idt_fill !hw")
    for v in range(256):
        o.append("  h = fnaddr isr_v%d\n  call idt_gate %d h" % (v, v))
    # hardware interrupts and the yield vector run on the per-CPU IST2 stack; vector 0x80 is the system call gate
    for v in list(range(0x20, 0x50)) + [0x81, 0xff]:
        o.append("  call idt_ist %d 2" % v)
    o.append("  call idt_ist 0x80 2")
    o.append("  call idt_user_gate 0x80")
    o.append("endfn")
    sys.stdout.write("\n".join(o) + "\n")
main()
