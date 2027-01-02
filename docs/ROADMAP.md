# NeOS build plan

Rewritten 2026-12-22 against `main` (81e5476). It replaces the 16 December audit, which said memory management, interrupts, a
scheduler, drivers, a file system, networking and agents did not exist. They do now. The old audit, with its section-by-section
table against the design document, is in the git history of this file.

How to use it: work top to bottom, one step per pull request. A step is done when its **check** passes, not when the code is written.
Sizes: S is one sitting, M a few, L many.

## Where NeOS is

One P-Type image boots from the ISO through GRUB, NeSecure, the first-time guide and login to the desktop, with apps, VEGA and the
agents. Files, settings and the account survive a restart when a disk is attached. All of this has only ever run in QEMU.

The five facts that matter most for a dependable OS:

1. **It cannot show a picture on a real PC.** The display code finds the QEMU/Bochs adapter only, and boot is BIOS only.
2. **The desktop, apps and agents run inside the kernel's address space.** Ring 3 processes work; the Calculator and the network service use them.
3. **Nobody outside has looked at the drive encryption.** Every write is sealed, passwords are memory-hard and keys use the processor's random
   source where there is one, but all of it was written here and checked only against reference libraries.
4. **The apps keep `/home` in memory** and copy it to the drive, so a file has to fit there. The drive itself now takes files up to about 1 GiB.
5. **The agents follow scripts.** The real language model has answered in the simulator, never in the booted OS.

# Milestone 1: a finished desktop on a sound base

Hugo's bar, 22 December: the interface feels like real material, and everything in it responds, works and follows the rules of good
interface design. Milestone 1 is done when **every line of this list passes on one ISO, in a virtual machine**:

1. **Nothing is decoration.** Every button, menu, icon, tray item and setting does its job, or is greyed out and says why. A test walks
   every control on every screen and fails on one that changes nothing.
2. **What is shown is true.** Clock, battery, network, storage and agent states come from the system. Without a battery there is no battery icon.
3. **It answers at once.** Press and hover feedback is on the next frame, an action starts within 100 ms, and anything over a second shows progress.
   Measured with KVM or on real hardware, not under software emulation.
4. **It can be used by anyone.** Text contrast is at least 4.5:1, click targets are at least 32 px, everything works from the keyboard with a
   visible focus ring, and "reduce motion" is respected.
5. **It forgives.** Delete goes to a recycle bin, edits can be undone, closing unsaved work asks first, and errors say what to do next.
6. **It is one design.** Light, dark and system themes, one set of design tokens, one material: depth, light and motion behave the same everywhere.
7. **Agents are alive.** Their characters show each agent's real state.
8. **Files are safe.** Steps 1.5 to 1.7 below are done, and files, settings and the account survive a restart.
9. **All of it is tested on every change**, with the screenshots kept for each build.

Not part of it: starting on a real PC, Wi-Fi hardware and the real language model. Those open Milestone 2.

**Status, 23 December.** Lines 1, 2 and 4 to 9 are covered by tests that run on every change. Line 3 is **not met**: under KVM on
GitHub's shared runners, the time from a key to the first sight of the app drawer came out at 300, 105 and 484 ms in three runs, against a
target of 100 (`tests/test_latency.py`; the last two runs had the same code, so the runner itself varies that much). Every frame is still
painted whole on one processor core. The graphics work that opens Milestone 2 has to bring this down, and real hardware has to confirm it.

## Stage 1. Foundation

| # | Step | Check | Size |
|---|---|---|---|
| 1.1 | The compiler's self-build check passes again | P-Language `tests/test_selfhost.py` | done |
| 1.2 | One ISO goes from the disc to the desktop, VEGA and the agents | `tests/test_iso.py` | done |
| 1.3 | The Reflex Engine runs on a real clock and reads the desktop correctly | the Reflex checks in `tests/test_iso.py` | done |
| 1.4 | Every push builds the ISO and runs the tests (`tools/setup.sh` installs what they need) | a green GitHub Actions run; it has also gone red on real faults | done |
| 1.5 | Sealed drive fixed: a fresh nonce for every write and a tag for every block; a damaged drive is reported, never formatted over | `tests/test_storage.py`, and Bedrock's check in `tests/test_os.py` | done |
| 1.6 | The volume uses the whole disk or partition | `tests/test_storage.py huge` (100 MiB file on a 4 GiB drive across a restart), `tests/test_install.py` | done |
| 1.7 | Memory-hard password hashing (Argon2id), and keys from the processor's random number source where it has one | `tests/test_argon2.py` against the reference library, the random source in `tests/test_kernel.py`, a password check under 5 s in `tests/test_neboot.py` (about 1 s, emulated) | done |
| 1.8 | Measured facts for the desktop to show: load, memory, drive size and free space, CPUs, network traffic, uptime (`sys_get` in `shell/pstbump.p`). The battery value comes from the ACPI interpreter of 4.8 | `tests/test_os.py` | done |
| 1.9 | PNG and JPEG decoding, whole numbers only (`apps/pic.p`) | `tests/test_pic.py`: Pillow gives the same picture, and 600 damaged files cause no fault | done |

## Stage 2. Look, feel and function

The interface belongs to the "Modernize NeOS login and desktop shell" work, in `shell/`. It can run beside stage 1.

| # | Step | Check | Size |
|---|---|---|---|
| 2.1 | New login, one bottom bar, window buttons on the right, agent characters (PR 20) | `tests/test_iso.py` screenshots | done |
| 2.2 | Material: one light source, depth, press and hover response, spring motion, in light and dark | side-by-side screenshots approved by Hugo | done, awaiting Hugo's sign-off |
| 2.3 | The control walk: list every control, make each one real or greyed out. Known today: one clock text is fixed at 9:41 | the new test finds no dead control | done |
| 2.4 | Keyboard, focus, contrast and target sizes | measured from the drawn frames | done |
| 2.5 | App features people expect: clipboard, selection and undo, search, recycle bin, tabs (PNG and JPEG are done, step 1.9) | one test per feature in `tests/test_apps.py` | done |
| 2.6 | Redraw only what changed, with a frame time budget at 1080p | frame time in the test log | done (changed areas only are copied to the screen; painting is still whole) |
| 2.7 | Flat NeBoot and the flat-to-lava transition | `tests/test_neboot.py`, `tests/test_boot_motion.py`, screenshots against the mock-ups | done |

# Milestone 2: the full NeOS of the design document

What the *Master Design Document v0.3.0* still asks for, compared with the code on 22 December. Stages 3 to 6 finish its phases A to F and
end in **NeOS 1.0**. Stages 7 to 10 are its phases G to L.

| Design document | Built | Still needed | Stage |
|---|---|---|---|
| 2.2 Kernel | memory, scheduler, capabilities, IPC, several CPUs, ring 3 | drivers, files, network and shell outside the kernel; one trace format; kernel under 15,000 lines | 3 |
| 2.6 Boot and security | password, sealed drive, boot menu, Bedrock and Terminal | UEFI, signed boot chain, ML-KEM and ML-DSA, optional TPM, recovery key, the wipe choice carried out | 4 |
| 2.3 Reflex (JEPA) | small model that only proposes | real signals, the Policy Gate, power, prefetch and anomaly reflexes | 5 |
| 2.4 VEGA and 21 specialists | VEGA's window, 5 scripted agents | real model, manifests, the other 16, the "look like Windows XP" request | 5 |
| 2.10 Design system | tokens in code | `tokens.json` as the only source, live theme change with undo | 2 and 5 |
| 2.11 Self-repair | panic report, Quack reads it | saved crash reports, snapshots, watchdog, trial boot, Bedrock's own agents | 5 and 6 |
| 2.5 Many CPUs | ARM64 kernel in QEMU | ARM64 desktop, Raspberry Pi 5, one image for both | 7 |
| 2.9 Hive OS | pairing, shared settings and files, revoking a lost device ([DEVICES.md](DEVICES.md)) | a device of another kind in the hive (stage 7), reaching beyond the local network | 8 |
| 2.7 Twin kernels | a hypervisor for AMD processors that holds its guests in, with a small virtual PC; an unchanged Ubuntu Linux kernel starts in it, uses a drive NeOS gave it, and runs a web server that NeOS reaches, in QEMU ([TWIN.md](TWIN.md)) | the guest's drive kept on the sealed drive, the switch that lets a guest out to the network, Linux programs in NeOS windows, then Windows; Intel processors; a run on a real processor | 9 |
| 2.8 Install pipeline | hash check; a reader that takes a Windows program apart without running it; Program Check with its report and Quarantine; Run in a sealed box: small 64-bit Windows programs for the Terminal, in a window with a Stop button, with files in a folder of their own when the user switches that on ([WINAPPS.md](WINAPPS.md), `tests/test_pe.py`, `kernel/ktestbox.p`, `tests/test_box.py`) | network permission, blocked call-home, more of Windows | 9 |
| 4.2 Compute Chain | nothing | its open questions first | 10 |

Two points where this plan follows Hugo's later decisions and not the document: the language is P-Type, not Rust, and a drive is never wiped by default.

## The interface of Milestone 2

Hugo's five pictures of 23 December are the target. `docs/DESIGN.md` holds the rules drawn from them.

| Wanted | Where | Check |
|---|---|---|
| Panels that slide in from either side, become windows and go back, and stay on top | `shell/wm.p`, `apps/panels.p` | `tests/test_motion.py`, `tests/test_controls.py` |
| Hive (agents, VEGA and their conversations in one panel), System Resources and Tasks, Jepa and kernel, Devices, Personalise, Quick settings | `apps/panels.p` | every control pressed in `tests/test_controls.py` |
| Menu bar, bottom bar and app drawer with file previews | `shell/desk.p` | the same test, and `tests/test_contrast.py` for the text |
| A slow lava lamp in clear glass, on the processor and on a graphics card: real refraction, and lava that is a worked-out liquid | `shell/fluid.p`, `shell/lava.p`, `gpu/logo.py`, `tools/bake_knot.py` | `tests/test_fluid.py`, `tests/test_gpu.py` |
| A right-click menu on everything: desktop, dock, top bar, windows, text and every app | `shell/ctx.p` | `tests/test_menus.py` |
| Files as pictured, Notes, Calendar, Audio Mixer, Disk Utility | `apps/` | `tests/test_apps.py` |
| Agents change the look from inside Hive, on trial, with undo | `apps/look.p`, `docs/LOOK.md` | `tests/test_apps.py` |

Drawn differently from the pictures, because nothing invented is shown: the agents are the real ones, the battery is a mains sign on
a PC that has none, the account shows a letter until it has a photo, and apps that do not exist yet have no icon.

## Stage 3. Apps apart from the kernel

| # | Step | Check | Size |
|---|---|---|---|
| 3.1 | Program loader: run a user program from a NeFS file **Done.** | save a program, run it from the Terminal | M |
| 3.2 | Blocking system calls and IPC from ring 3, with file, window and input calls behind capabilities **Done.** | a ring 3 program opens a window, takes keys and is refused a file it was not given | L |
| 3.3 | Move the apps out one at a time, Calculator first **Eighteen windows are out: the twelve apps (Calculator, Audio Mixer, Disk Utility, P-Type Studio, Calendar, Notes, Text Editor, Files, Task Manager, Image Viewer, Settings and the Terminal) and, since NeOS 0.13.0, the six system panels: Quick settings, Jepa and kernel, Personalise, System Resources & Tasks, Devices, and the Hive with VEGA's chat ([PROGRAMS.md](PROGRAMS.md)). Still inside: the old browser; the new one is being written as a program from the start.** | crash the Calculator on purpose: its window closes and the desktop carries on | L |
| 3.4 | Move the drivers, file system and network stack out as services **Network, disk controllers, file system, USB and sound done: the network adapter's driver and the stack are one process, the virtio-blk, AHCI and NVMe drivers another, NeFS a third, all of USB (controllers, keyboards, mice, drives) a fourth and sound a fifth, each restarted when it ends ([SERVICES.md](SERVICES.md)). The sealed volume and the drive's key stay in the kernel by choice. IDE, PS/2 and graphics are still in the kernel.** | kill the network service: it restarts, and nothing else stops: `tests/test_services.py`, `tests/test_os_services.py`; end the disk service or the files service while a file is written, nothing is lost: `tests/test_os_disk.py`; end the USB service while NeOS writes to the USB stick it runs from: `tests/test_os_usb.py`; sound: `tests/test_os_sound.py` | L |
| 3.5 | One trace format for kernel, services and agents, saved on the drive with each crash report **Done for programs, services and a kernel that stops ([REPORTS.md](REPORTS.md)). The agents have a function to call and do not call it yet.** | force a crash, restart, read the report in the OS: `tests/test_reports.py` | M |

## Stage 4. Real hardware

Display and boot come before Wi-Fi: without them a real PC shows nothing.

| # | Step | Check | Size |
|---|---|---|---|
| 4.1 | UEFI boot and the firmware's own framebuffer, at the screen's own resolution **Done in QEMU, for the disc and for installed drives. The size is the one the firmware left on, and the frame is stretched to it.** | the ISO test passes under OVMF with no Bochs adapter | L |
| 4.2 | USB with hubs, hot plug and error recovery **Done, polled: hubs of any depth, four controllers on any PCI bus, devices with several functions, plugging in and out. Interrupts are still to come. Also: a start-up log on the screen, and a timer that does not need the old PC timer.** | keyboard behind a hub, unplugged and plugged back in: `tests/test_usb.py`, `tests/test_realpc.py` | M |
| 4.3 | First boot on Hugo's PC from a USB stick, with a photo and the log. **Its hardware is known and the steps are written: [REAL-PC.md](REAL-PC.md)** | desktop, keyboard, mouse and disk list work | M, needs Hugo |
| 4.4 | Ordinary HTTPS sites: ECDSA P-256 and RSA certificate chains and a root store **Built: RSA and ECDSA (P-256, P-384) chains up to Mozilla's 117 roots, RSA-PSS and ECDSA in the handshake, AES-128-GCM beside ChaCha20, `fetch` in the Terminal ([NETWORK.md](NETWORK.md), `tests/test_https.py`, `tests/test_os_fetch.py`). The check on real sites is `tests/test_https_live.py`, which runs in CI. Still to come: TLS 1.2, revocation, a browser.** | fetch five well-known sites; a wrong or expired certificate is refused | L |
| 4.5 | Wired network for the PC's own chip (Realtek RTL8125), then Wi-Fi for its own chip (Realtek RTL8852BE) | an address and a web page on the real machine | L |
| 4.6 | Signed boot chain (ML-DSA) and hybrid key wrapping (ML-KEM-1024 with X25519) **Signed start done with what GRUB and PC firmware can check (RSA): `tests/test_signed.py`, [SECURITY.md](SECURITY.md), which also orders the security work still open. ML-DSA comes with the update format; key wrapping is still to come.** | published test vectors; a changed kernel byte is refused at start | L |
| 4.7 | Recovery key, wipe choices carried out, optional TPM. **Wipe choices, erasing on purpose, a new drive password (tests/test_wipe.py) and the recovery key done (tests/test_recovery.py), and the TPM: `tpm on` in Terminal ties the drive to this PC and its unchanged start (tests/test_tpm.py, an emulated TPM; not on a real one yet).** | a test drive set to "wipe after 5" is unreadable after 5 wrong passwords; the default never wipes | M |
| 4.8 | Power: shut down, restart, battery, sleep **Shut down and restart through the PC's own ACPI tables done in QEMU, on BIOS and UEFI; Battery, mains, lid and power button read through NeOS's own interpreter for the firmware's byte code, checked against 26 real laptops' tables; sleep that darkens and locks. Not run on a real laptop yet, and no deep sleep (S3): `docs/POWER.md`.** | ACPI power-off in QEMU, then on the PC | M |
| 4.9 | SmartDrivers: drivers that learn settings inside fixed limits and undo a bad one ([SMART.md](SMART.md)). **Done in QEMU: the frame, the network and sound drivers, the record on the drive, Settings and the Terminal. Next: USB, then drives on the reading side** | `tests/test_smartdrv.py`, `tests/test_smartsnd.py`, `tests/test_os_smartdrv.py`: it learns by itself, and a setting that stops the adapter is undone and refused | L |

## Stage 5. AI that is real, and an OS that can change itself safely

### 5A. Agents and the Reflex Engine

| # | Step | Check | Size |
|---|---|---|---|
| 5.1 | The NeOS-AI ISO boots and VEGA answers with the real model. **Done in a VM:** started from the ISO through GRUB, VEGA answered a question with the model, 109 steps in 644 s, 5.9 s a step emulated ([AI.md](AI.md), `tests/test_iso_model.py`). Still to do: the same on a real processor, where a step should take about a second | a recorded boot with a question and an answer, and the time per token | M, needs the model file |
| 5.2 | The Agents tab uses the model to choose tools, with the script as fallback. **Built and measured:** right tool for 16 of 20 fixed requests (12 before one rewording of the prompt), about 2 minutes a request on the build machine. A simple word match gets 18, so by rule 8 the model only proposes and every tool it names waits for Allow ([AGENTS.md](AGENTS.md)). Next: requests it has not seen, and the word match as first chooser (C.3) | 20 fixed requests, share answered with the right tool reported | M |
| 5.3 | Real inputs for the agents: kernel symbols, services, drivers. Ledger kept on the sealed drive **Done ([CIRCUITS.md](CIRCUITS.md), `tests/test_os_quack.py`). The installer does not copy the symbol list yet.** | a forced crash in a named function is named by Quack after a restart | M |
| 5.4 | Reflex Engine reads the scheduler and memory manager in place of its shell estimates | a CPU-heavy program is read as batch | M |
| 5.5 | Reflex Engine's proposals applied, inside fixed limits, with an off switch | measured gain in response time over the fixed policy, or it stays off | M |
| 5.6 | Agent manifests, and the other specialists added when each has a real job **Manifests done for the six agents there are ([CIRCUITS.md](CIRCUITS.md)); no specialist was added.** | an agent cannot call a tool its manifest does not list | L |
| 5.7 | Bridge to cloud models, off until Hugo turns it on **Built: Claude, OpenAI or Google Gemini with the user's own key, every message shown and allowed first. Checked against a stand-in service; a first request to a real one needs Hugo's key.** | one request answered over it; nothing leaves the machine while it is off | M |
| 5.8 | **Works for looks known by name and for free requests in about 200 known words ("make it calmer and blue"), without a model: the look is grown from eight numbers ([LOOK.md](LOOK.md)). Words outside the list need 5.1.** "Make it look like Windows XP": VEGA edits a theme settings file (built with the interface work), checks contrast, previews, applies, undoes | the whole request in the OS, with undo; no code is changed | L |
| 5.9 | Agents run as ring 3 processes (after 3.2) **Done for the task: each agent's task is a process that can only ask the harness for a tool; one that fails, runs on or keeps asking is stopped (`tests/test_programs.py`, [AGENTS.md](AGENTS.md)). The tools and the language model still run on the desktop's side.** | an agent that misbehaves is stopped and the desktop carries on | L |

**What the JEPA test shows today.** The Reflex Engine is a small JEPA-style model (3,731 weights) trained on made-up workloads.
On fresh made-up data its predictor's error is 0.029, against 0.057 for "nothing changes". Plain linear regression reaches 0.028, so the
predictor is not yet better than a simple method. Its anomaly signal catches about 49 % of injected anomalies with 0.9 % false alarms.
Each new version must report these baselines, and must beat them before it controls anything.

### 5B. Build, adapt, evolve

NeOS changes itself only along one path: **draft, test gate, Hugo's approval, inactive slot, trial boot, keep or roll back.** The first
four steps exist for drivers, with the inactive slot only a buffer in memory. Real slots, the trial boot and the way back do not exist.

| # | Step | Check | Size |
|---|---|---|---|
| 5.10 | Two system slots and a trial boot that rolls back by itself **Boot loader's half done (`tests/test_slots.py`, [SECURITY.md](SECURITY.md)); NeOS confirms a good start, and checks and writes a signed update into the other slot by itself (`tests/test_update.py`).** | install a broken image: the next start returns to the old one with files intact | L |
| 5.11 | One signed package format for apps, drivers, models and agents, with a manifest of permissions **Format, check and start with the declared rights done (`kernel/pkg.p`, `tools/mkpkg.py`, [SECURITY.md](SECURITY.md)); installing a package from files or the network is still to come.** | a changed byte, a wrong signature and an undeclared permission are each refused | L |
| 5.12 | Modules loaded and removed while running, through one versioned interface **Done for the network's, the sound and the USB driver (`kernel/mod.p`, `tests/test_modules.py`, `tests/test_os_modules.py`, `tests/test_sound.py`, `tests/test_os_sound.py`, `tests/test_usbmod.py`, `tests/test_os_usb.py`, [MODULES.md](MODULES.md)). Graphics, IDE and PS/2 follow when they leave the kernel.** | load, use and remove a driver without a restart | L |
| 5.13 | An agent-drafted driver goes the whole path in the OS | Sparkplug drafts, Gremlin gates, Hugo approves, it runs from the trial slot, and rolls back on failure | M |
| 5.14 | `pc` runs inside NeOS **Done: `pc source result` in the Terminal runs P-Type's own compiler as a process that was given those two files and nothing else; NeOS compiles a small program and then its own kernel to the same bytes as the build machine (`tests/test_pc_inside.py`, [PROGRAMS.md](PROGRAMS.md)). Files come in and go out on a transfer drive (`import`, `export`)** | NeOS compiles a program, then its own kernel, to the same bytes as the build machine | L |

### 5C. Agent circuits

Agreed with Hugo on 22 December. An agent job is a **circuit**: a fixed, visible path that says which agents run, which tools they may use and where
it stops for approval. JEPA does not connect the language models to each other. It predicts, a small router decides, and rules stay in charge until the
prediction proves better. The steps go in this order, because nothing can be compared before there are logs.

| # | Step | Check | Size |
|---|---|---|---|
| C.1 | Circuits as data: steps, agents, tools, limits and approval gates in one file each, shown as a diagram in the Agents tab with the current step lit. First two: repair after a crash, and draft a driver **Done for the list, the refusals, the gate and the diagram ([CIRCUITS.md](CIRCUITS.md), `tests/test_os_circuits.py`). The driver circuit stops at its first check in the OS: no device is described to it there.** | both run from start to finish in the OS; a tool the circuit does not list is refused; an approval gate cannot be skipped | M |
| C.2 | Usage log on the sealed drive: the request, the circuit chosen, each step, the result, Hugo's approval or undo, time taken. Kept on the machine, readable and deletable in Settings **Done, read and deleted in the Terminal (`circuit log`, `circuit forget`); Settings has no page for it yet.** | a week of use can be replayed from the log; after deleting it nothing is left | M |
| C.3 | Router with simple rules: picks a circuit, or asks when it is not sure **Done: 46 of 50, the unseen half 21 of 25, every miss a question, none a wrong job.** | 50 fixed requests, share sent to the right circuit reported; the unclear ones are asked, not guessed | S |
| C.4 | Language models called only for steps that need words or code. Everything else runs as plain code **Done for the log and the one kind of step that calls a model; run with a fixed text only, no model was at hand.** | the log shows model calls and time per job; a job with no such step makes none | M |
| C.5 | JEPA advises the router: likely next request, circuit and chance of success. Its advice is logged beside the rule's choice and changes nothing | both scored on the same real log, on days the model was not trained on | M |
| C.6 | JEPA takes over a choice only where it beat the rules in C.5, one circuit at a time. The rules stay as fallback, with an off switch | better than the rules on new days, never skips an approval gate, and goes back to the rules by itself when it falls behind | M |
| C.7 | Research: one JEPA that learns a shared state of the machine for all agents to read | agents that read it do measurably better than with the log alone, or it is reported as not helping | L |

C.1 and C.3 work with today's scripted agents. C.4 needs the real model (5.1). C.7 leads into the JEPA prototype of Milestone 3 (E.4).

## Stage 6. Self-repair and NeOS 1.0

| # | Step | Check | Size |
|---|---|---|---|
| 6.1 | Signed updates over the network through the slots of 5.10 | update from one release to the next, and back | M |
| 6.2 | Snapshots, a watchdog, and recovery in Bedrock: repair, restore, reinstall while keeping files **Done: reinstall from the disc while keeping files (`tests/test_repair.py`); Bedrock starts by itself and repairs a damaged slot before sign-in; a watchdog passes over a system that does not start twice (`tests/test_slots.py`, `tests/test_update.py`); one snapshot of the home folder, put back from Bedrock or the Terminal (`tests/test_os_snap.py`). Open: more than one snapshot, snapshots of settings.** | damage the system slot: it starts Bedrock by itself, recovers, and the files are the same | L |
| 6.3 | Installer: UEFI, choose a partition, keep another OS **Installing into free space beside another system done (`tests/test_beside.py`, [INSTALL.md](INSTALL.md)): the other partitions, sector 0 and the rest of the disk stay byte for byte the same. Open: shrinking a partition, an entry in the firmware's boot list, a real Fedora or Windows beside it.** | install beside an existing partition and leave it untouched | L |
| 6.4 | `docs/PARITY.md`: each everyday Windows 11 feature marked built, partial or missing | reviewed by Hugo, gaps for 1.0 agreed | S |
| 6.5 | 1.0: a week of daily use on Hugo's PC with no lost data | a dated log of every fault | M |

## Stages 7 to 10, after 1.0

| Stage | What | First check | Size |
|---|---|---|---|
| 7. More machines | ARM64 desktop, Raspberry Pi 5, one image for both, later RISC-V and others | the same USB stick starts an x86-64 PC and a Pi | L |
| 8. Hive OS **Built: pairing by six digits, status, text, a look, asking the other's agents; a folder and the settings shared and merged after working apart, with both versions kept of a file changed on both; revoking a device, which every sharing device takes over ([DEVICES.md](DEVICES.md), `tests/test_sharing.py`). Only run in virtual machines.** | pairing by code, settings and files shared and merged after working offline, revoking a lost device | change a setting on each of two machines while apart: both end up the same | L |
| 9. Other systems' programs (hypervisor built and Linux starts in it: [TWIN.md](TWIN.md), `tests/test_hv.py`, `tests/test_twin_linux.py`) | hypervisor, Linux programs, Windows programs with the user's own licensed copy, restart into Windows for games that refuse, and the install pipeline | a Linux server program runs; an installer's call-home is blocked and explained | L |
| 10. Compute Chain | settle its open questions in writing, then decide | a decision by Hugo | S |

# Milestone 3: Engram and P/Neuro

From the two specifications Hugo added on 22 December: *NeOS Engram* (section 17) and *NeOS Neural Intelligence, P/Neuro* (section 15). They
share types, the Neural Intent Bus and the permission broker, so this is one track. Everything up to E.5 works with no sensor.

| # | Step | Spec phases | Check |
|---|---|---|---|
| E.1 | Contracts: P-Type types for time, confidence, provenance and epistemic status; schemas for the personal graph, intent events and the audit log | Engram 0, Neuro 0 | a value without a source or a confidence does not compile. **Done** ([ENGRAM.md](ENGRAM.md), `apps/contracts.p`, `tests/test_contracts.py`): the four types and `claim` records are in P-Type, every line of the memory file is read as a claim with nothing lost, and the forms for the graph, intent events and the audit log exist with one writer each. Nothing fills a graph, sends an intent or keeps an audit log yet |
| E.2 | Memory: episodes and facts from text Hugo gives it, each linked to its source, correctable, versioned | Engram 1 | correct a memory: the new answer is used and the old one stays in the history. **First part done** ([ENGRAM.md](ENGRAM.md), `tests/test_engram.py`): what VEGA is told to remember, in a file on the sealed drive, corrected with its history kept, forgotten, switched off; given to the language model with each question. Not yet: memories from documents, a confidence, an audit log |
| E.3 | Preferences and task traces with simple baselines | Engram 2 | retrieval usefulness measured against plain search. **First part done** ([ENGRAM.md](ENGRAM.md)): with its switch on, NeOS counts which app follows which and at what time of day, guesses the next one, and scores its guesses against "the most used app". **Second part done** (`apps/traces.p`, `tests/test_traces.py`, `tests/test_os_work.py`): with its own switch on, the apps and files opened and saved are kept in order as tasks, the next step is guessed from the last two and scored against two simple guesses, and what the work shows (first step, most opened file, time of day) can be kept as `noticed` memories with a confidence. Not yet: any measurement on real use (scripts only so far; it needs weeks on a real PC), anything prepared from a guess, the browser and other apps' saves, search by meaning measured against plain search |
| E.4 | JEPA prototype on one prediction task, built on the Reflex Engine's runtime | Engram 3 | beats supervised and contrastive baselines on held-out data, or is reported as not doing so |
| E.5 | P/Neuro front end and an offline simulator with known answers | Engram 4, Neuro 1 and 2 | a whole pipeline compiles and replays to the same result every time |
| E.6 | One supported EEG headset, then a personal decoder that can say "not sure" | Engram 5 to 7, Neuro 3 and 4 | held-out sessions with false activations reported; a lost sensor stops all intents |
| E.7 | Context map, Intent Bus and broker in NeOS, low-risk actions only | Engram 8 to 10, Neuro 5 and 6 | no path to an action skips the permission check |
| E.8 | More sensors, tomography and calibration research | Neuro 7 to 10 | only with ground-truth simulation and specialist review |

**Places kept ready for it in the earlier stages,** so nothing has to be torn out later:

- 3.2: events between programs carry a time, a source and an expiry. An intent event is then one more kind of event.
- 5.3: the ledger format has room for a source and a confidence on each entry.
- 5.11: models are packages, with version, origin and permissions, and can be rolled back.
- One permission broker for agents, apps and later intents. A decoded intent never counts as approval for a consequential action.

## Standing decisions

- The eight rules of [RULES.md](RULES.md) hold for every step, and the steps are built in the releases of [RELEASES.md](RELEASES.md).
- All of NeOS is written in P-Type and its sister languages. x86-64 and ARM64 come first.
- A drive is never wiped by default. Wrong passwords only slow down further attempts.
- Each release pins a P-Type version, ships its ISO with notes and screenshots, and updates both GitHub pages.
- P-Type gaps go in [PTYPE-NEEDS.md](PTYPE-NEEDS.md). A driver or feature nobody has run is marked as such.

## Needed from Hugo, by stage

- **4.3:** a USB stick, Secure Boot off for the try, and a photo of the start-up log ([REAL-PC.md](REAL-PC.md)).
- **5.1:** a way to get the Qwen model file into the build.
- **E.6:** which headset, when that stage comes.
