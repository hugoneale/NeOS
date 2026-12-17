#!/usr/bin/env python3
"""Writes build/smpgen.p: the application-processor start-up code as bytes (the one hand-assembled blob in NeOS).
Source of the blob, assembled once with nasm (listing in docs/KERNEL.md); it is copied to physical 0x8000 and entered by
a start-up IPI in real mode:
  real mode: cli, lgdt [gdtr], set CR0.PE, far jump to the 32-bit code segment (selector 0x18)
  protected: data segments, CR4 (copied from the boot CPU, + PAE), CR3 (the kernel's tables, below 4 GiB),
             EFER.LME|NXE, CR0.PG|WP|PE, far jump to the 64-bit code segment (selector 0x08)
  long mode: APIC id from cpuid 1, rsp = [0x9000 + apic_id * 8], call [0x8f08] (the AP entry point)
Data the boot CPU fills in: 0x8f00 CR3 (u32), 0x8f04 CR4 (u32), 0x8f08 entry (u64), 0x9000.. stack tops by APIC id."""
BLOB = bytes.fromhex(
 "fafc31c08ed80f0116a0800f20c06683c8010f22c066ea1d800000180066b810008ed88ec08ed0a1048f000083c8200f22e0a1008f00000f22d8"
 "b9800000c00f320d000900000f300f20c00d010001800f22c0ea5a8000000800b8010000000fa2c1eb18488b24dd00900000488b0425088f0000"
 "ffd0faf4ebfc9090909090900000000000000000ffff0000009aaf00ffff00000092cf00ffff0000009acf001f0080800000")
pad = BLOB + b'\0' * (-len(BLOB) % 8)
o = ["fn ap_tramp_copy w:buf !hw"]
for i in range(0, len(pad), 8):
    o.append("  st64 w %d 0x%x" % (i // 8, int.from_bytes(pad[i:i+8], 'little')))
o.append("endfn")
o.append("const AP_TRAMP_LEN %d" % len(BLOB))
print("\n".join(o))
