# NeBoot and NeSecure

NeBoot is the first thing NeOS shows. NeSecure runs in front of it and unlocks the drive. Both are written in
P-Type and its sisters and compiled by the self-hosted `pc` (no C, no assembler, no linker): shapes, shadows and the
morph animation are `lib/fx.p` plus `boot/gfx.p` (dP, the design sister), the sound belongs to mP, the crypto is plain
P-Type. It runs at 1920x1080 with Outfit (the UI and wordmark face) and JetBrains Mono, styled on the NeoGlass Light
tokens in the design document (accent #C8102E, background #FDF6F6, ink #300F12, hairline #EBD5DA, 60 degree facets).
Outfit is under the SIL Open Font License 1.1 (assets/fonts); Inter only fills in the few symbols Outfit lacks.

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
| 16 .. | asset pack: font atlases rasterised from Inter / JetBrains Mono, the flat and glass marks, the morph path. Packed in 32-bit words (`squeeze` in `tools/mkassets.py`, `unpack_assets` in `boot/main.p`); it has room up to sector 32256, and the build stops when it is larger | SHA-256 compiled into NeBoot; mismatch shows *ASSET FAILED* |
| 32256 .. 32511 | the kernel's function names, for reports | not secret, used for naming only |
| 32784 .. 32911 | Bedrock partition (64 KiB): responder manifest and recovery shell descriptor | SHA-256 compiled into NeBoot; mounted read-only, the ATA driver refuses writes while Bedrock runs |
| 32912 .. | the NeOS volume (4096 sectors), encrypted in place | ChaCha20, per-sector signature |

## Brand: Lava Lamp Liquid

Lava Lamp Liquid is the name of the full-NeOS look: a thick, clear glass tube in the shape of the mark, with cherry
liquid flowing inside it. NeSecure, the NeBoot menu, Bedrock and the Terminal keep the flat, abstract mark
(`assets/src/neos-mark-flat.svg`, traced from the brand sheet and smoothed with a Fourier fit).

The finished glass logo is Hugo's own reference render (`assets/src/lava-reference.jpg`): thick clear glass with
cherry liquid pooled in the curves and the centre cross, on warm white. `assets/lava_ref.py` cuts it into the layers
NeBoot animates: the glass with the liquid taken out (an empty, clear tube), the liquid itself (the reference pixels,
weighted by how red they are), the flat mark fitted over the glass (its strands line up with the tube), and a flow map:
for every pixel, how far along the mark it is from the pour point, going the long way round. Glass plus liquid at full
strength gives back the reference exactly, so the start-up settles on that image. (`assets/lava_mark.py`, the earlier
procedural renderer, is kept for reference.) `tools/mkassets.py` packs those layers, the flat layer, the Outfit lockup
("NeOS" / "OPERATING SYSTEM") and the comet's sweep path into the asset pack.

### The start-up (only when full NeOS loads)

Timed by the TSC, so it plays at the same speed however fast the frames draw:

1. A cherry comet sweeps in from the lower left, circles the screen and lands on the pour point.
2. The abstract logo is inked from there, along the tube.
3. It morphs into the clear glass. The glass arrives along the same path with a bright leading edge.
4. The cherry liquid is pumped in and round the logo in beats. How far it has travelled is the loading progress, and it
   keeps flowing in lava-lamp blobs afterwards.
5. The NeOS / OPERATING SYSTEM lockup rises in.

## Flow

1. **NeSecure.** No header on the drive: *Set a Secure Password* ("can be changed from inside NeOS but not from outside"),
   confirm, then the whole volume is encrypted with a progress bar. Header present: *Type Password to Access*. A wrong
   password shakes the field and the drive stays sealed. If the owner chose so, the header also counts them, before each is looked at,
   so that cutting the power gives no extra try; there is a warning before the last one, and then the wrapped key is overwritten with
   random bytes and with zeros. From then on nobody can read the volume, whatever they know. Two limits: somebody who copied the whole
   drive before can go on guessing at the copy, and an SSD may keep an old copy of a sector where only its maker can reach it.
   *Settings, Accounts* changes the drive's password: the same key is wrapped again, so nothing on the drive has to be rewritten.
2. **NeBoot menu**, laid out as in the boot-menu reference: **NeOS** (default, auto-boots after 5 s by the CMOS clock;
   any key stops the countdown), **NeOS Bedrock**, **NeOS Terminal**, **Exit / Shutdown**. F8 jumps to Bedrock.
3. **NeOS start-up** in Lava Lamp Liquid (see Brand above): comet sweep, abstract logo, glass, pumped liquid as the
   loader, lockup.
4. **Bedrock**: a graphical recovery shell (window, dock, taskbar, clock) on its own read-only partition. The four
   cold-stored responders from the design document wake one at a time and do real checks: **Quack · DEBUGGER** reads the
   NeSecure header, **Gremlin · TESTER** decrypts 64 sample sectors and checks their signatures, **Wrench · DEVOPS**
   tries a write and shows the read-only partition refusing it, **Town Crier · HERALD** summarises and asks once:
   *Load into Normal OS* or *Stay in Bedrock*. Every step is logged in the Smart Trace window.
5. **Terminal**: a tiled, keyboard-first environment. Up to four tiles are laid out the way a tiling Wayland compositor
   does it: full, side by side, master and stack, or 2x2. **F2** opens a shell tile (`neosh`), **F3** a file manager
   tile, **F4** closes the focused tile, **Tab** moves focus, **Esc** goes back to the menu. The shell knows `help ver
   drive files split close clear lock menu reboot poweroff`. The file manager browses the real areas of the NeOS disk
   (boot image, asset pack, NeSecure header, Bedrock's manifest and responders, the encrypted volume) with icons, sizes
   and kinds. The top bar shows the workspaces, then the network (offline: QEMU gives NeBoot no network device), power
   (on mains) and the clock from the CMOS RTC.

## Cryptography

| | |
|---|---|
| Cipher | ChaCha20, 256-bit key, nonce = (sector number, 0), 8 blocks per 512-byte sector |
| Password key | `h = Argon2id(password, salt16)`, 3 passes over 64 MiB, one lane; `KEK = SHA256(h ‖ "KEK")`, verifier `SHA256(h ‖ "VFY")` |
| Master key | 32 random bytes, stored XOR-wrapped by the KEK; the password never touches the disk |
| Recovery key | optional, made in *Settings, Accounts*: 25 random letters of 5 bits and 5 that check them (Crockford's base 32). Its own salt, cost, verifier and wrapping of the same master key are words 20 to 31 of the header, mark `NERECV01`. Typed at the start-up lock instead of the password, it leads to a new password; a slip in copying it is recognised by the check letters and not counted as a wrong password |
| Older drives | the cost word of the header is 20000 instead of `passes << 32 \| KiB`: `h` is then 20000 rounds of SHA-256, and the drive still opens |
| Header (sector 0) | magic `NESECV01`, cost of the password check, sectors, sectors done, salt, verifier, wrapped key |
| Why "post-quantum" | nothing relies on factoring or discrete logs. 256-bit symmetric keys and hash functions lose at most half their bits to Grover (128-bit security remains). |

`tests/nesecure_ref.py` is an independent Python implementation; the tests check the P-Type code against it byte for byte.

## What is real and what is not yet (read this)

- **Drive size.** NeBoot seals the first 4096 sectors (2 MiB) of the volume; NeOS extends it to the whole partition when it puts its file
  system there (see [STORAGE.md](STORAGE.md)).
- **The first encryption is not authenticated.** NeBoot seals each sector once with ChaCha20 and a per-sector nonce. The file system NeOS then
  puts on the volume uses its own sealed format with fresh nonces and tags, see [STORAGE.md](STORAGE.md).
- **Password check.** Argon2id (`boot/argon2.p`) needs 64 MiB of memory and about a second. A drive sealed before it keeps its SHA-256 cost until it is sealed again.
- **Entropy** is the processor's RDRAND where it has one (`kernel/hwrng.p`), mixed with rdtsc jitter, the CMOS clock and key timing. Without RDRAND, and in
  the stand-alone NeBoot, only the timing is left, which is weak.
- **Crash safety.** A power cut during the first encryption pass can leave up to 64 sectors in an unknown state.
  Encryption resumes from the recorded count; a journal is needed to make it exact.
- **"Can be changed from inside NeOS but not from outside"**: *Settings, Accounts* wraps the master key again under a new password. From outside
  only the recovery key does that, when the owner made one; without password and recovery key nothing opens the drive.
- **Bedrock responders are deterministic programs, not LLM agents.** They do the checks described above and nothing
  else. Running real AI agents needs the NeOS kernel, its model runtime and the agent framework; the partition, the
  read-only mount, the shell and the "load or stay" hand-off are in place for them. Bedrock is still drawn by the
  loader's code; the partition holds the manifest, not a separate shell binary yet. A/B slots are not done.
- **The unlock design in the document** (Argon2id plus ML-KEM) is not implemented; this build uses the iterated
  SHA-256 KDF and ChaCha20 described above.
- **Terminal** tiles and the file manager are drawn by the loader. The file manager shows the disk's areas, not a
  filesystem: NeOS has no filesystem yet. Workspaces 2 and 3 are shown but not switchable. The network and battery
  icons are honest about QEMU (no network device, mains power); there are no network or battery drivers yet.
- **NeOS** shows the start-up splash; handing over to the kernel from the other thread (PR 1) is the next step.
- Keyboard only (PS/2 / QEMU). USB keyboards and real-hardware GOP framebuffer are not done (dP effects doc: the boot demo
  finds the QEMU/Bochs display adapter).
