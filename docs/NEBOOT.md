# NeBoot and NeSecure

NeBoot is the first thing NeOS shows. NeSecure runs in front of it and unlocks the drive. Both are written in
P-Type and its sisters and compiled by the self-hosted `pc` (no C, no assembler, no linker): shapes, shadows and the
morph animation are `lib/fx.p` plus `boot/gfx.p` (dP, the design sister), the sound belongs to mP, the crypto is plain
P-Type. It runs at 1920x1080 with Inter and JetBrains Mono, styled on the NeoGlass Light tokens in the design document
(accent #C8102E, background #FDF6F6, ink #300F12, hairline #EBD5DA, 60 degree facet texture).

```sh
tools/build-boot.sh                 # build/neboot.bin, build/assets.bin (fonts, marks, morph path), build/bedrock.img
python3 tools/mkdisk.py build/disk.img
qemu-system-x86_64 -kernel build/neboot.bin -m 256 -vga std -drive file=build/disk.img,format=raw,if=ide
tests/test_neboot.py                # boots QEMU, sets a password by keyboard, checks the drive from outside in Python
tests/record_demo.py out.mp4        # the full-screen capture
```

## Drive layout

| LBA | What | Checked by |
|---|---|---|
| 0 | NeSecure header | verifier hash of the password key |
| 16 .. | asset pack: font atlases rasterised from Inter / JetBrains Mono, the flat and glass marks, the morph path | SHA-256 compiled into NeBoot; mismatch shows *ASSET FAILED* |
| 8208 .. 8335 | Bedrock partition (64 KiB): responder manifest and recovery shell descriptor | SHA-256 compiled into NeBoot; mounted read-only, the ATA driver refuses writes while Bedrock runs |
| 8336 .. | the NeOS volume (4096 sectors), encrypted in place | ChaCha20, per-sector signature |

## Brand

`assets/src/neos-mark-flat.svg` is the flat vector mark, traced from the brand sheet and smoothed with a Fourier fit.
NeSecure and the NeBoot menu use it. `assets/glass_mark.py` renders the realistic glass version from that SVG (a 2.5D
tube with refraction, Fresnel rim, speculars, contact shadow) into `assets/src/neos-mark-glass.png`. The NeOS start-up
uses that one. `tools/mkassets.py` packs both, at the exact sizes used, into the asset pack.

## Flow

1. **NeSecure.** No header on the drive: *Set a Secure Password* ("can be changed from inside NeOS but not from outside"),
   confirm, then the whole volume is encrypted with a progress bar. Header present: *Type Password to Access*. A wrong
   password shakes the field and the drive stays sealed.
2. **NeBoot menu**, laid out as in the boot-menu reference: **NeOS** (default, auto-boots after 5 s by the CMOS clock;
   any key stops the countdown), **NeOS Bedrock**, **NeOS Terminal**, **Exit / Shutdown**. F8 jumps to Bedrock.
3. **NeOS start-up**, morph-drawn: the mark's outline is drawn by a pen along its own contours, the cherry body pours
   in, then it turns into the glass mark from the centre out, and the wordmark and progress fade in.
4. **Bedrock**: a graphical recovery shell (window, dock, taskbar, clock) on its own read-only partition. The four
   cold-stored responders from the design document wake one at a time and do real checks: **Quack · DEBUGGER** reads the
   NeSecure header, **Gremlin · TESTER** decrypts 64 sample sectors and checks their signatures, **Wrench · DEVOPS**
   tries a write and shows the read-only partition refusing it, **Town Crier · HERALD** summarises and asks once:
   *Load into Normal OS* or *Stay in Bedrock*. Every step is logged in the Smart Trace window.
5. **Terminal**: dark FORGE console, `help ver drive lock clear menu reboot poweroff`.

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
- **Bedrock responders are deterministic programs, not LLM agents.** They do the checks described above and nothing
  else. Running real AI agents needs the NeOS kernel, its model runtime and the agent framework; the partition, the
  read-only mount, the shell and the "load or stay" hand-off are in place for them. Bedrock is still drawn by the
  loader's code; the partition holds the manifest, not a separate shell binary yet. A/B slots are not done.
- **The unlock design in the document** (Argon2id plus ML-KEM) is not implemented; this build uses the iterated
  SHA-256 KDF and ChaCha20 described above.
- **Terminal** is a built-in console with `help ver drive lock clear menu reboot poweroff`; the real terminal comes with
  the kernel.
- **NeOS** shows the start-up splash; handing over to the kernel from the other thread (PR 1) is the next step.
- Keyboard only (PS/2 / QEMU). USB keyboards and real-hardware GOP framebuffer are not done (dP effects doc: the boot demo
  finds the QEMU/Bochs display adapter).
