#!/usr/bin/env python3
"""Writes build/hvgen.p: the world-switch stub of the hypervisor and the small guests of its self tests, as bytes.
`pc` has no form for the AMD-V instructions, so they live in one stub (kernel/hv.p explains how it is entered and left).

The stub, entered with rax = the guest's control block. Three more things follow that block: at +0x1000 the host save page,
at +0x2000 the guest's floating-point and vector registers (512 bytes), at +0x2200 a clean set a new guest starts with,
at +0x2400 those of the thread that runs the guest, kept while the guest has the processor.
   0  0F 01 DD                  clgi                  no interrupt of any kind from here on
   3  48 05 00 10 00 00         add rax, 0x1000
   9  0F 01 DB                  vmsave                the host's FS, GS, TR, LDTR and system-call registers into the host page
  12  48 2D 00 10 00 00         sub rax, 0x1000
  18  0F 01 DA                  vmload                the guest's
  21  48 0F AE 80 00 24 00 00   fxsave64 [rax+0x2400]    the floating-point and vector registers of the thread that runs the guest
  29  48 0F AE 88 00 20 00 00   fxrstor64 [rax+0x2000]   the guest's
  37  FB                        sti                   so that a device interrupt ends the guest's turn (it is not taken here: clgi)
  38  0F 01 D8                  vmrun                 the guest runs until something it does, or an interrupt, hands control back
  41  FA                        cli
  42  48 0F AE 80 00 20 00 00   fxsave64 [rax+0x2000]    kept for the guest's next turn
  50  48 0F AE 88 00 24 00 00   fxrstor64 [rax+0x2400]   the thread's own back: it finds what it left, and nothing of the guest's stays
  58  0F 01 DB                  vmsave                the guest's
  61  48 05 00 10 00 00         add rax, 0x1000
  67  0F 01 DA                  vmload                the host's
  70  0F 01 DC                  stgi
  73  CD 84                     int 0x84              back into P-Type, with the guest's registers still in the processor
  75  0F 0B                     ud2
"""
STUB = bytes.fromhex("0f01dd" "480500100000" "0f01db" "482d00100000" "0f01da" "480fae8000240000" "480fae8800200000" "fb" "0f01d8" "fa"
                     "480fae8000200000" "480fae8800240000" "0f01db" "480500100000" "0f01da" "0f01dc" "cd84" "0f0b")
assert len(STUB) == 77

# ---- guests. 32-bit protected mode with paging, flat segments, loaded at 0x1000 and started there with ESP = 0x8000
# (hv_guest_prot in kernel/hv.p builds the tables). One guest is in 16-bit real mode, for the check on nested paging.
MSG = b"hello from the guest"
hello = bytearray()
hello += bytes.fromhex("be00000000")        # 1000 mov esi, msg (patched below)
hello += bytes.fromhex("ac")                # 1005 lodsb
hello += bytes.fromhex("84c0")              # 1006 test al, al
hello += bytes.fromhex("7404")              # 1008 jz 100e
hello += bytes.fromhex("e6e9")              # 100a out 0xe9, al
hello += bytes.fromhex("ebf7")              # 100c jmp 1005
hello += bytes.fromhex("890d10200000")      # 100e mov [0x2010], ecx    what NeOS put in the registers
hello += bytes.fromhex("891514200000")      # 1014 mov [0x2014], edx
hello += bytes.fromhex("893d18200000")      # 101a mov [0x2018], edi
hello += bytes.fromhex("b800000040")        # 1020 mov eax, 0x40000000
hello += bytes.fromhex("0fa2")              # 1025 cpuid                who is my hypervisor?
hello += bytes.fromhex("891d00200000")      # 1027 mov [0x2000], ebx
hello += bytes.fromhex("890d04200000")      # 102d mov [0x2004], ecx
hello += bytes.fromhex("891508200000")      # 1033 mov [0x2008], edx
hello += bytes.fromhex("31c0")              # 1039 xor eax, eax
hello += bytes.fromhex("b964000000")        # 103b mov ecx, 100
hello += bytes.fromhex("01c8")              # 1040 add eax, ecx
hello += bytes.fromhex("e2fc")              # 1042 loop 1040
hello += bytes.fromhex("a30c200000")        # 1044 mov [0x200c], eax    1 + 2 + ... + 100
hello += bytes.fromhex("bb544e4f53")        # 1049 mov ebx, 0x534f4e54
hello += bytes.fromhex("f4")                # 104e hlt
assert len(hello) == 0x4f
hello[1:5] = (0x1000 + len(hello)).to_bytes(4, 'little')
hello += MSG + b"\0"

GUESTS = {
    "hello": bytes(hello),
    # mov al, [0x80000] / hlt : reads an address the guest was not given
    "escape": bytes.fromhex("a000000800" "f4"),
    # cli / jmp $ : never stops, and never lets an interrupt in
    "spin": bytes.fromhex("fa" "ebfe"),
    # sets its own handler for a refused instruction (vector 13 of its table at 0xe100 -> 0x1020), then reads the register
    # that says where the host keeps its own state (rdmsr 0xc0010117). Refused: the handler writes '!'. Allowed: the next lines write '?'.
    "msr": bytes.fromhex("c70568e1000020100800" "c7056ce10000008e0000" "b9170101c0" "0f32" "b03fe6e9f4" "b021e6e9f4"),
    # vmrun / hlt : tries to start a guest of its own
    "nest": bytes.fromhex("0f01d8" "f4"),
    # mov ebx, 0x1234 / xor eax, eax / vmmcall / hlt : hands NeOS a result
    "call": bytes.fromhex("bb34120000" "31c0" "0f01d9" "f4"),
    # mov dword [0x3000], 0xbeef / hlt
    "writer": bytes.fromhex("c70500300000efbe0000" "f4"),
    # mov eax, [0x3000] / mov [0x2000], eax / hlt
    "reader": bytes.fromhex("a100300000" "a300200000" "f4"),
    # ---- 64-bit guests (hv_guest_long)
    # mov rax, 0x1122334455667788 / mov [0x2000], rax / mov r15, 0x0123456789abcdef / hlt
    "long": bytes.fromhex("48b88877665544332211" "4889042500200000" "49bfefcdab8967452301" "f4"),
    # its own special registers: mov ecx, 0xc0000101 / mov eax, 0x5678 / xor edx, edx / wrmsr   (GS base := 0x5678)
    #   mov ecx, 0xc0000080 / rdmsr / mov [0x2008], eax   (what EFER looks like from inside) / hlt
    "regs": bytes.fromhex("b9010100c0" "b878560000" "31d2" "0f30" "b9800000c0" "0f32" "89042508200000" "f4"),
    # a vector register across a pause: movq xmm0, rbx / mov eax, 1 / vmmcall (pause) / movq [0x2000], xmm0 / hlt
    "fx": bytes.fromhex("66480f6ec3" "b801000000" "0f01d9" "660fd6042500200000" "f4"),
    # 16-bit real mode: mov ax, 0x8000 / mov ds, ax / mov al, [0] / hlt : reads address 0x80000 with no paging of its own
    "real": bytes.fromhex("b80080" "8ed8" "a00000" "f4"),
}
assert GUESTS["msr"].index(bytes.fromhex("b021e6e9f4")) == 0x20

# ---- guests that use the virtual PC (T3). 32-bit, as above; their interrupt table is at 0xe100, so vector 0x20 is at 0xe200.
def timer_guest(body):
    setup = bytes.fromhex(
        "c70500e2000000000800"   # mov dword [0xe200], 0x0008hhhh   handler (patched below)
        "c70504e20000008e0000"   # mov dword [0xe204], 0x00008e00
        "b011e620" "b020e621" "b004e621" "b001e621"   # the interrupt controller's set-up: vectors from 0x20
        "b0fee621"               # only line 0 (the timer) is let through
        "b034e643" "b09ce640" "b02ee640")             # timer channel 0, periodic, every 11932 chip ticks = 10 ms
    handler = bytes.fromhex("ff0500200000" "50" "b020e620" "58" "cf")   # inc dword [0x2000] / push eax / end of interrupt / pop eax / iretd
    code = bytearray(setup + body)
    code[6:8] = (0x1000 + len(code)).to_bytes(2, 'little')
    return bytes(code + handler)
# sti / l: hlt / cmp dword [0x2000], 5 / jb l / cli / mov dx, 0x3f8 / mov al, 'T' / out dx, al / hlt
GUESTS["ticks"] = timer_guest(bytes.fromhex("fb" "f4" "833d0020000005" "72f6" "fa" "66baf803" "b054" "ee" "f4"))
# interrupts stay off until the controller shows the timer's request waiting (mov al, 0x0a / out 0x20, al /
# l: in al, 0x20 / test al, 1 / jz l), then: sti / nop / cli / mov eax, [0x2000] / mov [0x2004], eax / hlt
GUESTS["window"] = timer_guest(bytes.fromhex("b00a" "e620" "e420" "a801" "74fa" "fb" "90" "fa" "a100200000" "a304200000" "f4"))
# the serial port: line settings as a system makes them (divisor, 8 bits), then "ok\n" a byte at a time when the port says it is ready
ser = bytearray(bytes.fromhex("66bafb03" "b080" "ee"      # mov dx, 0x3fb / mov al, 0x80 / out dx, al   divisor access on
                              "66baf803" "b001" "ee"      # divisor low = 1
                              "66bafb03" "b003" "ee"))    # 8 bits, no parity, divisor access off
for ch in b"ok\n":
    ser += bytes.fromhex("66bafd03" "ec" "a820" "74fb")   # l: mov dx, 0x3fd / in al, dx / test al, 0x20 / jz l-ish (waits for ready)
    ser += bytes.fromhex("66baf803" "b0%02x" % ch + "ee") # mov dx, 0x3f8 / mov al, ch / out dx, al
ser += bytes.fromhex("f4")
GUESTS["serial"] = bytes(ser)

def emit(name, b, o):
    pad = b + b'\0' * (-len(b) % 8)
    o.append("fn %s w:buf -> i64 !hw" % name)
    for i in range(0, len(pad), 8):
        o.append("  st64 w %d 0x%x" % (i // 8, int.from_bytes(pad[i:i+8], 'little')))
    o.append("  ret %d\nendfn" % len(b))

o = []
emit("hv_stub_copy", STUB, o)
o.append("const HV_STUB_RET 75")
for n, b in GUESTS.items():
    emit("hv_img_%s" % n, b, o)
emit("hv_txt_hello", MSG, o)
# what NeOS tells Linux at its start: console on the serial port, no parts of a PC that the guest does not have
emit("hv_txt_linux", b"console=ttyS0,115200 earlyprintk=serial,ttyS0,115200 nolapic noapic acpi=off nokaslr tsc=reliable "
     b"8250.nr_uarts=1 i8042.noaux i8042.nokbd i8042.nopnp rdinit=/init panic=1\0", o)
emit("hv_txt_typed", b"echo typed-$((40+2)) | /bin/busybox tr a-z A-Z\n", o)
emit("hv_txt_fk", b"/home/neo/Linux/vmlinuz", o)
emit("hv_txt_fr", b"/home/neo/Linux/initrd", o)
emit("hv_txt_fd", b"/home/neo/Linux/disk.img", o)
emit("hv_txt_dirs", b"/home/neo/Linux", o)
emit("hv_txt_get", b"GET /hello.txt HTTP/1.0\r\n\r\n", o)
emit("hv_txt_bye", b"goodbye from NeOS\n", o)
print("\n".join(o))
