#!/usr/bin/env python3
"""Writes build/hvgen.p: the world-switch stub of the hypervisor and the small guests of its self tests, as bytes.
`pc` has no form for the AMD-V instructions, so they live in one stub (kernel/hv.p explains how it is entered and left).

The stub, entered with rax = the guest's control block, whose host save page follows it:
   0  0F 01 DD            clgi                  no interrupt of any kind from here on
   3  48 05 00 10 00 00   add rax, 0x1000
   9  0F 01 DB            vmsave                the host's FS, GS, TR, LDTR and system-call registers into the host page
  12  48 2D 00 10 00 00   sub rax, 0x1000
  18  0F 01 DA            vmload                the guest's
  21  FB                  sti                   so that a device interrupt ends the guest's turn (it is not taken here: clgi)
  22  0F 01 D8            vmrun                 the guest runs until something it does, or an interrupt, hands control back
  25  FA                  cli
  26  0F 01 DB            vmsave                the guest's
  29  48 05 00 10 00 00   add rax, 0x1000
  35  0F 01 DA            vmload                the host's
  38  0F 01 DC            stgi
  41  CD 84               int 0x84              back into P-Type, with the guest's registers still in the processor
  43  0F 0B               ud2
"""
STUB = bytes.fromhex("0f01dd" "480500100000" "0f01db" "482d00100000" "0f01da" "fb" "0f01d8" "fa"
                     "0f01db" "480500100000" "0f01da" "0f01dc" "cd84" "0f0b")
assert len(STUB) == 45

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
    # that holds the host's processor number (rdmsr 0xc0000101). Refused: the handler writes '!'. Allowed: the next lines write '?'.
    "msr": bytes.fromhex("c70568e1000020100800" "c7056ce10000008e0000" "b9010100c0" "0f32" "b03fe6e9f4" "b021e6e9f4"),
    # vmrun / hlt : tries to start a guest of its own
    "nest": bytes.fromhex("0f01d8" "f4"),
    # mov ebx, 0x1234 / xor eax, eax / vmmcall / hlt : hands NeOS a result
    "call": bytes.fromhex("bb34120000" "31c0" "0f01d9" "f4"),
    # mov dword [0x3000], 0xbeef / hlt
    "writer": bytes.fromhex("c70500300000efbe0000" "f4"),
    # mov eax, [0x3000] / mov [0x2000], eax / hlt
    "reader": bytes.fromhex("a100300000" "a300200000" "f4"),
    # 16-bit real mode: mov ax, 0x8000 / mov ds, ax / mov al, [0] / hlt : reads address 0x80000 with no paging of its own
    "real": bytes.fromhex("b80080" "8ed8" "a00000" "f4"),
}
assert GUESTS["msr"].index(bytes.fromhex("b021e6e9f4")) == 0x20

def emit(name, b, o):
    pad = b + b'\0' * (-len(b) % 8)
    o.append("fn %s w:buf -> i64 !hw" % name)
    for i in range(0, len(pad), 8):
        o.append("  st64 w %d 0x%x" % (i // 8, int.from_bytes(pad[i:i+8], 'little')))
    o.append("  ret %d\nendfn" % len(b))

o = []
emit("hv_stub_copy", STUB, o)
o.append("const HV_STUB_RET 43")
for n, b in GUESTS.items():
    emit("hv_img_%s" % n, b, o)
emit("hv_txt_hello", MSG, o)
print("\n".join(o))
