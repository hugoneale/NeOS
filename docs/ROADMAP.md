# NeOS roadmap: from today's build to the full operating system

Source: NeOS Master Design Document v0.3.0 (Ultimate Glass edition). Audited against `NeOS` (PR 1 branch, which already contains PR 3: motion, QXL framebuffer, ISO) and `P-Language` (P-Type 1.0.0) on 2026-12-16.

## 1. Where we are, in one paragraph

NeOS today is a **boot-and-shell prototype with a first kernel**, not yet an operating system. What exists: a 158-line P-Type kernel (K0) that boots to long mode and prints to serial/VGA; NeSecure and NeBoot (password-sealed drive, glass boot menu, Lava Lamp Liquid start-up, Bedrock recovery shell, tiled terminal); a NeoGlass desktop shell (window manager, setup, login, Start/Spotlight, taskbar, motion) that runs on a Linux simulator and inside the bootable ISO; and a P-Type 1.0 toolchain good enough to compile all of it. What does not exist: memory management, interrupts, a scheduler, processes, IPC, capabilities, drivers beyond PS/2 and ATA PIO, a file system, networking, any AI agent, the Hive, the Twin Kernels, the install pipeline and the Compute Chain.

**Estimated total built: about 11% of the design document by effort (weights in section 3). Kernel proper (Layer 0 plus HAL): about 7%. Boot, security UI and shell: about 40%.** These are judgement estimates from reading the code, not measurements; the method is below so they can be argued with.

**Decided (Hugo, 2026-12-16): NeOS is written entirely in P-Type, not Rust.** The design document says Rust, so the document is amended to say P-Type (and its sisters); "unsafe block" rules become the equivalent P-Type rule: every `!hw` function and `mmio` region carries a justification comment and is counted by CI. **Target hardware: 64-bit common desktop and laptop computers (x86-64) and ARM computers first, then as many other platforms as possible.** That moves aarch64 (WS9) from a late phase to a first-wave target, developed in parallel with x86-64 from the kernel core onward.

## 2. Audit, section by section

Status: **Built** (works, tested), **Partial** (some of it works), **Mock** (looks right, not backed by the real mechanism), **Not started**.

| Doc § | What the document asks for | Status | Est. | Evidence / what is missing |
|---|---|---|---|---|
| 1.1-1.4 Overview, principles | Four pillars, measurable goals | n/a | | Goals unmeasured: no size budget check (core under 15k lines), no unsafe audit equivalent, no pairing/sync metrics |
| 2.1 Architecture | Microkernel, three layers, own hypervisor | Not started | 3% | Single-address-space loader+shell today; no user/kernel split |
| 2.2 Layer 0 Absolute Kernel: boot | NeoBoot hand-off (memory map, framebuffer, ACPI, CPU features) | Partial | 25% | `kernel/kernel.p`: multiboot, long mode, serial, VGA text, self test. No hand-off struct, no ACPI, no memory map use |
| 2.2 mm | Frame allocator, page tables, address spaces | Not started | 0% | Identity-mapped first 4 GiB only (PTYPE-NEEDS 4) |
| 2.2 sched / irq / time | Preemptive scheduler, IDT, timers | Not started | 0% | No IDT (needs `iret` function form in P-Type, PTYPE-NEEDS 2); TSC and CMOS RTC are polled by the loader |
| 2.2 ipc / cap | Channels, capability tables | Not started | 0% | P-Type has capability *syntax* (`!hw`, `!io`) at compile time, not a kernel table |
| 2.2 policy / trace | Policy Gate, lock-free trace ring, panic dump | Not started | 0% | Bedrock shows a "Smart Trace" window with checks logged, but there is no kernel ring or crash bundle |
| 2.3 Layer 1 Adaptive Reflex (JEPA) | Reflex Engine, six reflexes, signed models | Not started | 0% | Needs scheduler, trace and Policy Gate first |
| 2.4 Layer 2 Hive: VEGA + 21 specialists | Manifests, tool sets, model router, Hive Bridge | Not started | 3% | Only the four Bedrock responders (Quack, Gremlin, Wrench, Town Crier) exist, as deterministic checks, not agents. No manifest format, no VEGA |
| 2.5 Multi-architecture | HAL, aarch64, RISC-V, Apple, phones | Not started | 5% | P-Type has aarch64 and RISC-V back ends and runtimes; NeOS has no HAL and no second-arch boot |
| 2.6 Boot chain, unlock, PQ security | Argon2id + ML-KEM-1024 + X25519, AES-256-GCM, ML-DSA-signed chain, 5-attempt crypto-erase | Partial | 30% | NeSecure: SHA-256 iterated KDF (20000 rounds), ChaCha20, key wrapping, per-sector signature, header on drive, tested against an independent Python reference. Kernel side now unlocks and seals the same volume and puts NeFS on it (docs/STORAGE.md). Missing: Argon2id, ML-KEM, ML-DSA, AES-GCM, hardware RNG, signed boot chain, wipe policy, A/B slots, GPT |
| 2.6 Boot modes and menu | Full OS / Bedrock / Terminal, 5 s countdown | Built | 90% | NeBoot menu with 5 s CMOS countdown, F8, all three modes reachable. Real-hardware GOP and USB keyboard missing |
| 2.7 Twin Kernel Fleet | Hypervisor, NT/Linux/macOS twins, Twin Channels, Guest and Hand-off | Not started | 0% | Needs VT-x/SVM, mm, ipc. The largest single block of work |
| 2.8 Sandboxed install pipeline | Quarantine, static and dynamic scan, reports, permission manifests | Not started | 0% | `ppm` in P-Language does capability review for P-Type packages only |
| 2.9 Hive OS multi-node | Pairing, CRDT store, object store, Smart Call | Not started | 0% | Needs networking and storage |
| 2.10 NeoGlass design system | One token source from bootloader to shell, live theme swap | Partial | 55% | Tokens (#C8102E / #FDF6F6 / #300F12, glass, 60 degree facets) are used consistently; `lib/fx.p` renders glass, frost, caustics; Outfit and JetBrains Mono packed. Missing: `tokens.json` plus codegen (task A4), Theme Service, live swap and undo, lint for hard-coded colours |
| 2.11 Smart Trace and self-repair | Trace format, crash bundles, Quack, two-tier healing, watchdog | Partial | 15% | Bedrock partition (64 KiB, hash-checked, read-only) and the load-or-stay hand-off exist; responders are fixed checks. Missing: trace format, crash bundle, watchdog, one-shot trial boot, snapshots |
| 2.11 Logo system | Mark in five styles and sizes | Partial | 80% | Flat mark, glass Lava Lamp Liquid logo, wordmark, asset pack. Full style/size matrix not exported |
| 2.12 Sub-agent sprites | 22 glass chips | Not started | 5% | Shell has initial-letter app icons only. Icon overhaul is in progress in the "Build NeOS in P-Type" thread |
| 2.13 GUI stage renders | Unlock, Boot Menu, Full OS, Terminal, Bedrock | Built (UI) | 70% | All five screens exist in 1080p with motion. Terminal has `neosh` with 12 built-ins but no process model; Full OS apps are drawn, not running programs |
| 2.14 Pattern and graphics language | Facet pattern everywhere | Partial | 40% | Facets in tokens and boot UI |
| 3 Execution (repo, toolchain, VM pipeline, USB release, quality bars) | xtask, CI matrix, golden images, USB writer | Partial | 35% | Build scripts, QEMU driver, boot/shell/motion/crypto tests, ISO build, RUN-IN-VM. Missing: CI, golden-image diffs, unsafe/justification lint equivalent, token lint, docs gate, USB release writer |
| 5 Building loop, handover | STATE.md, WORKLOG, DECISIONS, RISKS | Partial | 30% | README and docs/*.md exist; no STATE/WORKLOG/DECISIONS/RISKS files |
| 6 Release gate G1-G8 | Eight-layer gate | Not started | 0% | |

### Phases A to L

| Phase | Version | Est. built | Notes |
|---|---|---|---|
| A Foundations and identity | 0.1 | 70% | Missing: tokens codegen (A4), xtask/CI (A2), Smart Trace v1 (A7), golden images (A8), USB release (A9). Unlock screen, boot menu, kernel boot are done |
| B Kernel core | 0.2 | 5% | Only K0 |
| C Storage and real unlock | 0.3 | 25% | Crypto and Bedrock partition prototyped; no AHCI/NVMe/USB-MS, GPT, NeoFS, snapshots |
| D Graphics and shell | 0.4 | 35% | Shell and compositor-like effects work, but in the loader / simulator, not as services; no input drivers beyond PS/2, no real GPU service |
| E Hive v1, agents move in | 0.5 | 0% | |
| F Self-healing, ABI freeze | 1.0 | 5% | |
| G aarch64 (now first-wave, started in B) | 1.1 | 0% | Pulled earlier by the platform decision |
| H Hive multi-node | 1.2 | 0% | |
| I Twin Kernel Fleet | 1.3 | 0% | |
| J Install pipeline | 1.4 | 0% | |
| K More platforms, macOS-Twin | 1.5+ | 0% | |
| L Global Compute Chain | 1.6+ | 0% | Proposed, open design questions in §7.3 |

## 3. How the percentage was computed

Each phase gets an effort weight (A 5, B 12, C 10, D 12, E 12, F 8, G 6, H 8, I 14, J 6, K 5, L 5; total 103) and is multiplied by its built estimate: 3.5 + 0.6 + 2.5 + 4.2 + 0 + 0.4 = 11.2 of 103, about **11%**. Layer 0 plus HAL alone (§2.2 modules and §2.5 equal weight) comes to about 7%. Treat the numbers as plus or minus five points.

## 4. Roadmap: parallel workstreams

The order of phases A to L stays as the document defines it, because each phase must leave a bootable system. The new element is that work inside a phase and across phases is split into workstreams that run in parallel once their interfaces are fixed. Interfaces are written first (WS0), so teams (or agents) do not block each other.

| WS | Name | Owner agents (doc roster) | Phases |
|---|---|---|---|
| WS0 | Contracts and process: ABI draft, IPC schemas, STATE/WORKLOG/DECISIONS/RISKS, CI, golden images | Quill, Wrench, Gremlin | A, continuous |
| WS1 | Kernel core (Layer 0): mm, IDT/irq, timers, scheduler, caps, IPC, trace ring, policy tables, panic bundle | Rusty (CODER), Sparky | B, F |
| WS2 | Drivers and HAL: PCI, AHCI/NVMe, USB (xHCI, HID, mass storage), virtio, GOP/GPU, NIC, Wi-Fi, input, audio | Sparkplug | B to E |
| WS3 | Storage and security: GPT, NeoFS with snapshots, Argon2id/ML-KEM/ML-DSA/AES-GCM, signed boot chain, crypto-erase | Bouncer, Dewey | C |
| WS4 | Shell and desktop: compositor service, NeoGlass components, window manager as a user-space service, settings, theme service, file manager, notifications | Pixel, Sparky | D |
| WS5 | Apps: terminal with a real process model and `neosh`, files, settings, text editor, system monitor, app store, browser | Sparky, Pixel | D to J |
| WS6 | Bedrock and self-healing: Smart Trace, real responders, watchdog, A/B slots, trial boot | Quack, Gremlin, Town Crier | C, F |
| WS7 | Networking and Hive Bridge: TCP/IP, TLS, model router, cloud and local models | Sparkplug, Pit Boss | E |
| WS8 | Hive Intelligence: manifests, VEGA, specialists, tool sandboxes, Reflex Engine (JEPA) | Geppetto, Loom, Abacus | E, F |
| WS9 | Multi-arch: aarch64 HAL and image from Phase B (first wave with x86-64), then RISC-V, Apple Silicon, phones, everything else | Sparkplug | B to K |
| WS10 | Hive OS: pairing, CRDT store, content-addressed store, Smart Call | Pigeon, Dewey | H |
| WS11 | Twin Kernel Fleet and install pipeline: hypervisor, NT/Linux/macOS twins, Compatibility Router, quarantine, analysis | Corkscrew, Dennis, Bjorn, Sharpie | I, J, K |
| WS12 | Compute Chain (design now, build later) | Rusty, Bouncer | L |
| WS13 | **Windows 11 parity and Getting Started**: feature matrix against Windows 11 (shell, Settings, Files, Store, Edge-class browser, Office-class apps, accessibility, printing, Bluetooth, Wi-Fi, sleep and power, multi-monitor, snap layouts, widgets, search, notifications, updates, accounts, backup), and the first-time setup guide | Pixel, Sparky, Town Crier | D to J |
| WS-P | **P-Type track**: language, compiler, library upgrades driven by NeOS needs, released in lock-step | see section 5 | continuous |

### Milestones per workstream (each leaves a bootable image)

**Now to v0.2 (Phase B, with Phase A leftovers)**
- WS0: tokens.json plus codegen (A4); xtask equivalent (`tools/` script with one entry point); CI running build, boot, crypto, shell and motion tests; golden-image diff for the five screens; STATE/WORKLOG/DECISIONS/RISKS files. Decide Rust vs P-Type and the wipe policy.
- WS1: K1 IDT and exceptions with panic bundle; K2 physical page allocator and 4-level paging above 4 GiB; K3 PIT/APIC timer, preemptive scheduler with policy tables; kernel threads; capability table; synchronous IPC; first user-mode process (ring 3) talking to the kernel by syscall. Exit: several user processes over IPC, forced panic gives a readable bundle.
- WS2: PCI enumeration; PS/2 and USB HID input as services; virtio-blk/net and the existing framebuffer path as a driver service.
- WS4/5: move the shell from the loader into a user-space service that draws through a framebuffer capability; terminal gets a real pty-like channel.

**v0.3 (Phase C)**: AHCI/NVMe, GPT, NeoFS v1 (log-structured, snapshots), Argon2id then ML-KEM hybrid unlock, key slots, crypto-erase in a VM, Bedrock as a separate signed partition with A/B slots, mode switching by the kernel not the loader.

**v0.4 (Phase D)**: compositor service with glass material and damage tracking; GPU service (virtio-gpu first, then one real GPU family); component kit; Settings, Files, Terminal, Editor, Monitor as real processes; Theme Service with live swap and undo; touchpad and mouse support in setup, NeBoot and Terminal; golden images match.

**v0.5 (Phase E)**: Ethernet then Wi-Fi, TCP/IP, TLS; Hive Bridge; agent manifest format; VEGA plus Sparky, Pixel, Rusty, Gremlin, Wrench, Quill; in-OS agent console; the "make it look like Windows XP" demo end to end.

**v1.0 (Phase F)**: Quack on Smart Trace, real Bedrock responders, watchdog, one-shot trial boot, Reflex Engine v1 (scheduling, memory), syscall ABI and IPC schemas frozen, unsafe-equivalent audit clean, G1-G8 gate passed.

**v1.1 to v1.6 (Phases G to L)**: aarch64 (QEMU virt, then Raspberry Pi 5); Hive pairing and CRDT sync; hypervisor, Linux-Twin, NT-Twin Guest with Hand-off fallback; install pipeline; Apple Silicon and phone thin shell; Compute Chain once its open questions are answered.

### Parallelism and critical path

```
WS0 contracts ──────────────────────────────────────────────────────────►
WS1 kernel: K1 IDT → K2 mm → K3 sched → caps+IPC → ring3 ──► ABI freeze (F)
WS2 drivers:        PCI → input/virtio → AHCI/NVMe → USB → NIC/Wi-Fi → GPU
WS3 storage/crypto:            GPT → NeoFS → Argon2id/ML-KEM → signed chain
WS4/5 shell+apps:  (loader today) ──► user-space compositor ──► apps ──► settings/theme
WS6 Bedrock:          trace format → crash bundle → A/B → watchdog → responders
WS7/8 net + Hive:                               TCP/TLS → Bridge → VEGA → Reflex
WS9 arch:                                                    aarch64 → RISC-V
WS10/11 Hive OS, Twins, installs:                                       (after v1.0)
WS-P P-Type:  iret/IDT → >4 GiB → struct/modules in pc → optimiser in pc → strings → ...
```

Critical path: K1 → K2 → K3 → capabilities and IPC → user-space services. Everything that is visible (shell as service, apps, agents) waits on it, so WS1 and the P-Type items it needs (below) go first. Everything that can proceed independently now: WS0, WS3 crypto (pure code, tested against Python references), WS4 design work on the current loader-hosted shell, WS5 app UIs, WS6 trace format, WS-P.

## 5. P-Type track: continuous upgrade and revisioning

P-Type is the product NeOS is built with, so it is versioned and released in lock-step: **every NeOS minor version pins a P-Type minor version**, and each NeOS phase has a P-Type "pull list" of what NeOS needs. NeOS files `docs/PTYPE-NEEDS.md` items; P-Language closes them with tests; the NeOS CI runs against the pinned release and a nightly P-Type main to catch breakage early.

Cadence: a P-Type point release per NeOS phase gate (1.1 for B, 1.2 for C, and so on), a patch release whenever a NeOS blocker is fixed. Every release keeps the 15 suites green plus the self-host byte-for-byte rebuild, and updates `CHANGELOG.md`, benchmarks and the gap analysis.

| Pinned for | P-Type work (from PTYPE-NEEDS and the P-Language "Not yet" list) |
|---|---|
| NeOS B | `iret`/interrupt function form and IDT helper (needs 2); memory above 4 GiB and page-table helpers (4); `static` larger than stack buffers and structs in `pc` (3); readable `pc` error messages (12); function-level scope (7); more than 6 argument slots (6, 15); `sext/zext` in `pc` (11); string literals in `pc` (1, 8) |
| NeOS C | Port the optimiser into `pc` (5, 9) so pixel loops are fast without caching tricks; `embed "file"` (14); constant-time crypto primitives and checked big-number helpers in std; ML-KEM, ML-DSA, Argon2id reference implementations as std modules with test vectors |
| NeOS D | Compact syntax, modules and sister syntax in the self-hosted compiler (so the shell can use dP/mP/oP directly); SIMD for blur and blend; `fx_rect_get`-style safe accessors (13); a struct/record argument form |
| NeOS E | Heap allocator in std with arenas per capability; async or event-loop form for services; TLS and TCP/IP helper libs; language-level message/IPC types matching the frozen schemas |
| NeOS F | ABI freeze support: versioned module interfaces; verifier proof work (formal model of the verifier); source-level debugger over serial and trace |
| NeOS G to K | aarch64 and RISC-V back ends inside `pc`; GPU back end; the eight planned specialist extensions as they become needed (crypto, embedded, hardware description first) |
| Research, always on | Measure how often a model writes correct P-Type first time (AI playbook), keep the compact form shrinking token counts, keep the gap to gcc -O2 under 1.4x |

### Goal: rival Windows 11, with a full first-time guide

Hugo's bar is that NeOS should rival Windows 11. WS13 owns a living parity matrix (`docs/PARITY.md`, to be added in WS0) with each Windows 11 feature marked built, partial or missing and tied to a milestone. Parity is measured at each release alongside the percentage built.

**First-Time Getting Started guide** (extends today's setup sequence, built as a shell service from v0.4, mouse, touchpad and keyboard driven): language, region and keyboard; Wi-Fi and network; account and **drive password with a policy choice** (never wipe is the default; options: never, wipe after N wrong attempts, owner-armed); theme, accent and light/dark; privacy and telemetry choices (off by default); Hive pairing (later phases); agent assistant (VEGA) opt-in and model choice; default apps and import from another computer; accessibility; a short interactive tour (Start, snapping, Spotlight, Terminal, Bedrock, how to undo). Every choice is also in Settings and can be changed later; the guide can be re-run from Settings.

## 6. Release and GitHub page rule (every milestone)

Hugo's standing ask: keep shipping, and keep NeOS and P-Type moving together until the whole document is built.

- **Every milestone ships a tagged release** (`vX.Y.Z-alpha.N` before 1.0, matching the document's SemVer), with the ISO, release notes written by Town Crier, screenshots or video from the VM pipeline, and the gate result (section 6 of the design document).
- **Every release updates the NeOS GitHub page** (status table, screenshots, download and RUN-IN-VM steps, this roadmap's progress percentage) and rebrands it in the current NeoGlass look and Lava Lamp Liquid logo.
- **When the language changes, P-Type ships a matching release and its GitHub page is updated too** (CHANGELOG, benchmarks, gap analysis, family page). A NeOS release names the P-Type version it was built with.
- **Order of a release:** P-Type release first if needed, then NeOS pins it, then NeOS tag, then both pages. One checklist per release lives in `docs/RELEASING.md` (to be added in WS0).
- **Progress is re-measured at every release**: the section 2 table and the overall percentage in this file are updated in the same PR as the tag.

## 7. Next 30 days (proposed order)

1. WS0: decide Rust vs P-Type, wipe policy and hardware list; add STATE, WORKLOG, DECISIONS, RISKS; tokens.json plus codegen; CI.
2. WS-P: P-Type 1.1 with `iret`/IDT, >4 GiB paging helpers and structs in `pc`.
3. WS1: K1 IDT and panic bundle, K2 page allocator, K3 timer and scheduler, as three small PRs each with a boot test.
4. WS2: PCI enumeration and a USB-HID or at least a clean PS/2 and touchpad input service.
5. WS4/5: keep building the shell and apps on the current host (the UI fixes Hugo asked for are in the "Build NeOS in P-Type" thread), but behind a draw-and-input interface so it can move out of the loader unchanged.
6. WS3: Argon2id and ML-KEM in P-Type with test vectors, independent of the kernel.

## 8. Decisions

Decided:
1. Language: all of NeOS in P-Type and its sisters.
2. Platforms: 64-bit x86 and ARM computers first, then everything else as far as possible. aarch64 boots on QEMU virt alongside x86-64 from Phase B, Raspberry Pi 5 and an ARM laptop-class target as the first real ARM hardware.

Open:
3. **Wipe policy (decided by Hugo):** the default is **never wipe**; after repeated wrong passwords NeSecure only slows attempts down. The user can choose a different policy (off, wipe after N attempts, owner-armed) in Settings and in the First-Time Getting Started guide. Needed in WS3 by Phase C.
4. Hardware list (CPU/GPU of the desktop, the laptop and any ARM board, USB size) for the first real-hardware targets.
5. Release cadence: tag every milestone as an alpha, 1.0.0 only at the Phase F gate.
6. Compute Chain open questions can wait until after v1.0.
