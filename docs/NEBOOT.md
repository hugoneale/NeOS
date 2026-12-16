# NeBoot and NeSecure

NeBoot is the first thing NeOS shows. NeSecure runs in front of it and unlocks the drive. Both are written in
P-Type and its sisters and compiled by the self-hosted `pc` (no C, no assembler, no linker): the glass is `lib/fx.p`
(dP, the design sister), the sound belongs to mP, the crypto is plain P-Type.

```sh
tools/build-boot.sh                 # build/neboot.bin
python3 tools/mkdisk.py build/disk.img
qemu-system-x86_64 -kernel build/neboot.bin -m 256 -vga std -drive file=build/disk.img,format=raw,if=ide
tests/test_neboot.py                # boots QEMU, sets a password by keyboard, checks the drive from outside in Python
tests/record_demo.py out.mp4        # the full-screen capture
```

## Flow

1. **NeSecure.** No header on the drive: *Set a Secure Password* ("can be changed from inside NeOS but not from outside"),
   confirm, then the whole volume is encrypted with a progress bar. Header present: *Type Password to Access*. A wrong
   password shakes the field and the drive stays sealed.
2. **NeBoot menu** (liquid glass on cherry red with a white texture): **NeOS** (normal shell start), **Bedrock** (safe
   mode, read-only), **Terminal** (direct terminal, no shell), **Exit** (power off).

## Cryptography

| | |
|---|---|
| Cipher | ChaCha20, 256-bit key, nonce = (sector number, 0), 8 blocks per 512-byte sector |
| Password key | `h = SHA256(salt16 ‖ password ‖ 01)`, then 20000 × `h = SHA256(h ‖ salt16)`; `KEK = SHA256(h ‖ "KEK")`, verifier `SHA256(h ‖ "VFY")` |
| Master key | 32 random bytes, stored XOR-wrapped by the KEK; the password never touches the disk |
| Header (sector 0) | magic `NESECV01`, rounds, sectors, sectors done, salt, verifier, wrapped key |
| Why "post-quantum" | nothing relies on factoring or discrete logs. 256-bit symmetric keys and hash functions lose at most half their bits to Grover (128-bit security remains). |

`tests/nesecure_ref.py` is an independent Python implementation; the tests check the P-Type code against it byte for byte.

## What is real and what is not yet (read this)

- **Drive size.** The demo volume is 4096 sectors (2 MiB) of the attached ATA drive. The code path is the same for a
  bigger drive; the constant is `NSEC` in `boot/crypto.p`. Whole-disk and partition-table handling are not done.
- **Not authenticated, and fixed per-sector nonce.** ChaCha20 here gives confidentiality only. Rewriting a sector with
  the same key and nonce reuses keystream, which leaks the XOR of old and new data. Before NeOS writes to this volume at
  runtime the volume layer needs a tweakable mode (XTS-style or per-write counters) plus authentication tags.
- **KDF is iterated SHA-256, not memory-hard.** Fine for a loader demo; use Argon2id (or similar) for real use.
- **Entropy** is rdtsc jitter, the CMOS clock and key timing. Add RDRAND or a TPM on real hardware.
- **Crash safety.** A power cut during the first encryption pass can leave up to 64 sectors in an unknown state.
  Encryption resumes from the recorded count; a journal is needed to make it exact.
- **"Can be changed from inside NeOS but not from outside"**: there is no recovery or reset path in NeBoot at all, which
  is the "not from outside" half. The "from inside" half (a NeOS settings action that re-wraps the master key) is not
  written yet.
- **Bedrock** is a read-only check screen inside the loader (header, counts, key, volume signature). The separate
  read-only Bedrock partition and A/B slots are the 0.16 work in the prompt pack.
- **Terminal** is a built-in console with `help ver drive lock clear menu reboot poweroff`; the real terminal comes with
  the kernel.
- **NeOS** shows the start-up splash; handing over to the kernel from the other thread (PR 1) is the next step.
- Keyboard only (PS/2 / QEMU). USB keyboards and real-hardware GOP framebuffer are not done (dP effects doc: the boot demo
  finds the QEMU/Bochs display adapter).
