# NeOS releases

The whole project split into 17 releases, built one at a time. NeOS 1.0 is release 9. Step numbers such as 4.3 or C.2 are the steps
of [ROADMAP.md](ROADMAP.md); the reasoning behind the order is in the
[NeOS and Engram timeline](https://claude.ai/artifact/HVSrhbZo9TdzUh4w52VztW). The rules every release is held to are in [RULES.md](RULES.md).

**Consolidation ends every release.** A release is finished when its work is merged into `main`, one ISO builds from it, the whole
test suite passes on that ISO, the roadmap and the notes below are updated, and its own test has passed. The next release starts
from that ISO and nothing else.

## Up to NeOS 1.0

| Release | Goes in | Needs | Test that ends it | State |
|---|---|---|---|---|
| 0.5 | The base: desktop, apps, VEGA, scripted agents, installer, sealed drive, in a virtual machine | | 14 test groups on every change | done (PR 43) |
| 1. One base | The four builds that were running, joined: real PC work so far, security from boot up, the learning memory, the 3D desktop. The eight rules as [RULES.md](RULES.md) with a test for each rule testable today | Nothing | One ISO passes every test in a virtual machine, on BIOS and UEFI | in progress: rules, real PCs, learning memory and signed start joined; the 3D desktop to come |
| 2. First real boot | USB with hubs and hot plug (4.2), boot from a stick on Hugo's PC at the screen's own resolution (4.3) | Release 1. From Hugo: a USB stick and a photo | Desktop, keyboard, mouse and disk list work on the PC, with a photo and the log | |
| 3. Model and memory | The language model answering in the booted OS (5.1), model chooses tools (5.2), free look requests (5.8), Engram contracts and memory (E.1, E.2) | Release 1 | A recorded question and answer on the booted OS. A corrected memory changes the answer and keeps its history. Forgetting leaves nothing | |
| 4. Apps apart | Remaining apps out of the kernel (3.3), drivers, files and network as services (3.4), one trace format (3.5), agents as separate processes (5.9) | Release 1 | Kill the network service: it restarts and nothing else stops. A misbehaving agent is stopped and the desktop carries on | |
| 5. Online on the PC | Ordinary HTTPS sites (4.4), wired network then Wi-Fi for the PC's chips (4.5), battery and sleep (4.8) | Releases 2 and 4 | A web page on the real machine. A wrong or expired certificate is refused | |
| 6. Trusted boot, safe change | Signed boot chain (4.6), optional TPM (4.7), two system slots with trial boot (5.10), signed packages (5.11), loadable modules (5.12) | Release 4 | A changed kernel byte is refused at start. A broken image returns to the old one by itself with files intact | |
| 7. Circuits and Coordinator | Real inputs and a saved ledger (5.3), agent manifests (5.6), circuits, usage log, rule-based router, model only where needed (C.1 to C.4), an agent-drafted driver through the whole path (5.13), cloud bridge built and off (5.7) | Releases 3, 4 and 6 | 50 fixed requests with the share routed correctly reported. No gate can be skipped. A tool outside a manifest is refused. Nothing leaves the machine with the bridge off | |
| 8. Self-repair | Signed updates (6.1), snapshots, watchdog and recovery (6.2), installer beside another system (6.3), the compiler inside NeOS (5.14) | Release 6 | Damage the system slot: NeOS recovers by itself and the files are the same | |
| 9. NeOS 1.0 | Windows 11 parity list (6.4), fixes from daily use, an outside review of the encryption and boot chain requested | Releases 1 to 8 | A week of daily use on Hugo's PC with no lost data (6.5) | |

Releases 2, 3 and 4 each need only release 1, so they can be built in any order. They are still merged one at a time.

## After 1.0

| Release | Goes in | Needs | Test that ends it | Kind |
|---|---|---|---|---|
| 10. Engram measured | Preferences and task traces (E.3), the weekly score, rungs 0 and 1, Reflex Engine on real signals (5.4, 5.5), JEPA advising the router (C.5) | Release 7 and four weeks of real usage logs | Agreement and calibration reported beside a simple baseline, on days not trained on | Buildable. 5.5 and C.5 may be reported as not helping |
| 11. Second machine | ARM64 desktop, Raspberry Pi 5, one image for both (stage 7) | Release 9. A Pi 5 | The same stick starts the PC and the Pi | Buildable |
| 12. Hive | Shared settings and files that merge, revoking a device, adoption path steps 1, 2, 5, 6 and 7 (stage 8) | Release 11 | Two real machines changed offline end up the same. A revoked device reads nothing new | Buildable |
| 13. Glasses as a screen | Glasses as display and sensor for a NeOS machine, capture off by default with a visible sign | Release 12. Glasses chosen by Hugo then | The desktop is readable through the glasses | Buildable |
| 14. Grants | Rungs 2 and 3: grants with scope and expiry, automatic demotion, one switch for all agents, JEPA taking over a choice where it won (C.6) | Releases 6, 7 and 10 | A grant expires on time. One undo by Hugo moves the agent down a rung. Zero gates skipped | Buildable |
| 15. P/Neuro simulator | P/Neuro front end and offline simulator (E.5) | Release 10 | A whole pipeline compiles and replays to the same result every time | Buildable |
| 16. One headset | One EEG headset, a personal decoder that can say "not sure", intent events for low-risk actions (E.6, E.7) | Release 15. A headset chosen by Hugo then | Held-out sessions with the false activation rate reported. A lost sensor stops all intents | Open research. May end as "not reliable enough" |
| 17. Act and report | Rung 4, with a budget and a daily summary, renewed by Hugo each time | Release 14 and a long clean record | A grant that is not renewed ends by itself | Buildable |

Worked on beside the releases, joining one only after passing their own check: agents drafting most of a port to new hardware,
native NeOS on open glasses hardware, the JEPA prototype (E.4) and one shared learned state for all agents (C.7), more sensors,
tomography and calibration (E.8). Twin kernels, the install pipeline and the Compute Chain form a later 2.0 line and are not split yet.

## Working assumptions

Hugo has not yet answered the five decisions at the end of the timeline. Until he does: the eight rules stand as written, the
Coordinator proposes changes in autonomy and Hugo grants them, a rung needs four weeks of clean logs, the cloud bridge never carries
Engram memories or brain signals, and nothing outside the four running builds starts before release 2 has passed.

## Notes by release

### Release 1 (in progress)

* **Rules.** [RULES.md](RULES.md) and `tests/test_rules.py`: 28 checks, and 8 open points printed with them. New in the system:
  one switch that stops every agent, in the gateway every agent call passes. Pausing all agents in the Agents panel turns it on.
* **Join order for the four builds**, lowest layer first: real PCs (kernel, USB, start-up log), security from boot up (signed
  start), the learning memory (VEGA and the sealed drive), the 3D desktop (window depth and adaptive drawing).
