# NeOS build plan

Rewritten 2026-12-22 against `main` (81e5476). It replaces the 16 December audit, which said memory management, interrupts, a
scheduler, drivers, a file system, networking and agents did not exist. They do now. The old audit, with its section-by-section
table against the design document, is in the git history of this file.

How to use it: work top to bottom, one milestone per pull request. A milestone is done when its **check** passes, not when the code is written.
Sizes: S is one sitting, M a few, L many.

## Where NeOS is

One P-Type image boots from the ISO through GRUB, NeSecure, the first-time guide and login to the desktop, with apps, VEGA and the
agents. Files, settings and the account survive a restart when a disk is attached. All of this has only ever run in QEMU.

The five facts that matter most for a dependable OS:

1. **It cannot show a picture on a real PC.** The display code finds the QEMU/Bochs adapter only, and boot is BIOS only.
2. **The desktop, apps and agents run inside the kernel's address space.** Ring 3 processes work, but only test programs use them.
3. **The sealed drive has a real weakness.** Each sector always uses the same ChaCha20 nonce, so rewriting a sector reuses its keystream,
   and nothing detects tampering. It was harmless when the drive was written once. NeFS now writes to it all the time.
4. **The sealed volume is 2 MiB**, about 1.5 MiB of it for `/home`.
5. **The agents follow scripts.** The real language model has answered in the simulator, never in the booted OS.

## Stage 1. Foundation

| # | Milestone | Check | Size |
|---|---|---|---|
| 1.1 | The compiler's self-build check passes again | P-Language `tests/test_selfhost.py` | done |
| 1.2 | One ISO goes from the disc to the desktop, VEGA and the agents | `tests/test_iso.py` | done |
| 1.3 | The Reflex Engine runs on a real clock and reads the desktop correctly | the Reflex checks in `tests/test_iso.py` | done |
| 1.4 | Every push builds the ISO and runs the tests (`tools/setup.sh` installs what they need) | a green GitHub Actions run, and a red one when a test is broken on purpose | S |
| 1.5 | Sealed drive fixed: a fresh nonce for every write and an authentication tag per sector, with old drives migrated | rewriting a sector never repeats a keystream; one flipped bit on disk is reported, not decrypted | M |
| 1.6 | The volume uses the whole disk or partition | install to a 4 GiB disk, save a 100 MiB file, restart, compare its hash | M |
| 1.7 | Memory-hard password hashing (Argon2id) | published test vectors, and unlock time inside a set budget | M |

## Stage 2. Look

Owned by the "Modernize NeOS login and desktop shell" work, in `shell/`. It can run beside stage 1.

| # | Milestone | Check | Size |
|---|---|---|---|
| 2.1 | Flat NeBoot and the flat-to-lava transition | `tests/test_neboot.py`, `tests/test_boot_motion.py`, screenshots against the approved mock-ups | M |
| 2.2 | New login (clock left, panel right), one bottom bar, window buttons on the right in modern colour | `tests/test_iso.py` screenshots | M |
| 2.3 | The animated agent characters in the OS: idle, working, talking, asleep, following each agent's real state | running Quack changes its character from asleep to working and back | M |
| 2.4 | Frame rate budget, redrawing only what changed | a measured frame time at 1080p in the test log | M |

## Stage 3. Apps apart from the kernel

| # | Milestone | Check | Size |
|---|---|---|---|
| 3.1 | Program loader: run a user program from a NeFS file | save a program, run it from the Terminal | M |
| 3.2 | Blocking system calls and IPC from ring 3, with file, window and input calls behind capabilities | a ring 3 program opens a window, takes keys and is refused a file it was not given | L |
| 3.3 | Move the apps out one at a time, Calculator first | crash the Calculator on purpose: its window closes and the desktop carries on | L |
| 3.4 | The app features people miss first: clipboard, selection and undo, search, recycle bin, PNG and JPEG, pipes | one test per feature in `tests/test_apps.py` | L |

## Stage 4. Real hardware

Display and boot come before Wi-Fi: without them a real PC shows nothing.

| # | Milestone | Check | Size |
|---|---|---|---|
| 4.1 | UEFI boot and the firmware's own framebuffer, at the screen's own resolution | the ISO test passes under OVMF with no Bochs adapter | L |
| 4.2 | Interrupt-driven USB with hubs, hot plug and error recovery | keyboard behind a hub, unplugged and plugged back in | M |
| 4.3 | First boot on Hugo's PC from a USB stick, with a photo and the log | desktop, keyboard, mouse and disk list work | M, needs Hugo |
| 4.4 | Ordinary HTTPS sites: ECDSA P-256 and RSA certificate chains and a root store | fetch five well-known sites; a wrong or expired certificate is refused | L |
| 4.5 | Wired network for the PC's own chip, then Wi-Fi for its own chip | an address and a web page on the real machine | L, needs the chip names |
| 4.6 | Power: shut down, restart, battery, sleep | ACPI power-off in QEMU, then on the PC | M |

## Stage 5. AI that is real, and an OS that can change itself safely

### 5A. Agents and the Reflex Engine

| # | Milestone | Check | Size |
|---|---|---|---|
| 5.1 | The NeOS-AI ISO boots and VEGA answers with the real model | a recorded boot with a question and an answer, and the time per token | M, needs the model file |
| 5.2 | The Agents tab uses the model to choose tools, with the script as fallback | 20 fixed requests, share answered with the right tool reported | M |
| 5.3 | Real inputs for the agents: kernel symbols, services, drivers. Ledger kept on the sealed drive | a forced crash in a named function is named by Quack after a restart | M |
| 5.4 | Reflex Engine reads the scheduler and memory manager in place of its shell estimates | a CPU-heavy program is read as batch | M |
| 5.5 | Reflex Engine's proposals applied, inside fixed limits, with an off switch | measured gain in response time over the fixed policy, or it stays off | M |
| 5.6 | Agents run as ring 3 processes (after 3.2) | an agent that misbehaves is stopped and the desktop carries on | L |

**What the JEPA test shows today.** The Reflex Engine is a small JEPA-style model (3,731 weights) trained on made-up workloads.
On fresh made-up data its predictor's error is 0.029, against 0.057 for "nothing changes". Plain linear regression reaches 0.028, so the
predictor is not yet better than a simple method. Its anomaly signal catches about 49 % of injected anomalies with 0.9 % false alarms.
Each new version must report these baselines, and must beat them before it controls anything.

### 5B. Build, adapt, evolve

NeOS changes itself only along one path: **draft, test gate, Hugo's approval, inactive slot, trial boot, keep or roll back.** The first
four steps exist for drivers, with the inactive slot only a buffer in memory. Real slots, the trial boot and the way back do not exist.

| # | Milestone | Check | Size |
|---|---|---|---|
| 5.7 | Two system slots and a trial boot that rolls back by itself | install a broken image: the next start returns to the old one with files intact | L |
| 5.8 | One signed package format for apps, drivers, models and agents, with a manifest of permissions | a changed byte, a wrong signature and an undeclared permission are each refused | L |
| 5.9 | Modules loaded and removed while running, through one versioned interface | load, use and remove a driver without a restart | L |
| 5.10 | An agent-drafted driver goes the whole path in the OS | Sparkplug drafts, Gremlin gates, Hugo approves, it runs from the trial slot, and rolls back on failure | M |
| 5.11 | `pc` runs inside NeOS | NeOS compiles a program, then its own kernel, to the same bytes as the build machine | L |

## Stage 6. NeOS 1.0

| # | Milestone | Check | Size |
|---|---|---|---|
| 6.1 | Signed updates over the network through the slots of 5.7 | update from one release to the next, and back | M |
| 6.2 | Recovery in Bedrock: repair, restore, reinstall while keeping files | damage the system slot, recover, compare the files | M |
| 6.3 | Installer: UEFI, choose a partition, keep another OS | install beside an existing partition and leave it untouched | L |
| 6.4 | `docs/PARITY.md`: each everyday Windows 11 feature marked built, partial or missing | reviewed by Hugo, gaps for 1.0 agreed | S |
| 6.5 | 1.0: a week of daily use on Hugo's PC with no lost data | a dated log of every fault | M |

## Stage 7. After 1.0: Engram and P/Neuro

From the two specifications Hugo added on 22 December: *NeOS Engram* (section 17) and *NeOS Neural Intelligence, P/Neuro* (section 15). They
share types, the Neural Intent Bus and the permission broker, so this is one track. Everything up to 7.5 works with no sensor.

| # | Milestone | Spec phases | Check |
|---|---|---|---|
| 7.1 | Contracts: P-Type types for time, confidence, provenance and epistemic status; schemas for the personal graph, intent events and the audit log | Engram 0, Neuro 0 | a value without a source or a confidence does not compile |
| 7.2 | Memory: episodes and facts from text Hugo gives it, each linked to its source, correctable, versioned | Engram 1 | correct a memory: the new answer is used and the old one stays in the history |
| 7.3 | Preferences and task traces with simple baselines | Engram 2 | retrieval usefulness measured against plain search |
| 7.4 | JEPA prototype on one prediction task, built on the Reflex Engine's runtime | Engram 3 | beats supervised and contrastive baselines on held-out data, or is reported as not doing so |
| 7.5 | P/Neuro front end and an offline simulator with known answers | Engram 4, Neuro 1 and 2 | a whole pipeline compiles and replays to the same result every time |
| 7.6 | One supported EEG headset, then a personal decoder that can say "not sure" | Engram 5 to 7, Neuro 3 and 4 | held-out sessions with false activations reported; a lost sensor stops all intents |
| 7.7 | Context map, Intent Bus and broker in NeOS, low-risk actions only | Engram 8 to 10, Neuro 5 and 6 | no path to an action skips the permission check |
| 7.8 | More sensors, tomography and calibration research | Neuro 7 to 10 | only with ground-truth simulation and specialist review |

**Places kept ready for it in the earlier stages,** so nothing has to be torn out later:

- 3.2: events between programs carry a time, a source and an expiry. An intent event is then one more kind of event.
- 5.3: the ledger format has room for a source and a confidence on each entry.
- 5.8: models are packages, with version, origin and permissions, and can be rolled back.
- One permission broker for agents, apps and later intents. A decoded intent never counts as approval for a consequential action.

## Later, from the design document

Several devices as one, the Twin Kernels for Windows, Linux and macOS programs, more ARM and RISC-V hardware, and the Compute Chain. They come
after 1.0 and are not planned in detail here.

## Standing decisions

- All of NeOS is written in P-Type and its sister languages. x86-64 and ARM64 come first.
- A drive is never wiped by default. Wrong passwords only slow down further attempts.
- Each release pins a P-Type version, ships its ISO with notes and screenshots, and updates both GitHub pages.
- P-Type gaps go in [PTYPE-NEEDS.md](PTYPE-NEEDS.md). A driver or feature nobody has run is marked as such.

## Needed from Hugo, by stage

- **4.3 and 4.5:** the PC's model, graphics card, network and Wi-Fi chips, and a USB stick.
- **5.1:** a way to get the Qwen model file into the build.
- **7.6:** which headset, when that stage comes.
