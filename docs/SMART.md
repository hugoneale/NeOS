# SmartDrivers: drivers that learn, inside limits

A SmartDriver is a NeOS driver with two parts. The **core** is ordinary driver code, written and tested by us, and it never
changes while it runs. On top of it sits a small **learning part**: a short list of settings the driver names itself, which it may
try out on the machine it finds itself on, keep when they measure better, and undo when they do not work.

There are two. The network driver (`svc/smartnet.p`): its test, `tests/test_smartdrv.py`, shows it learning by itself in QEMU, and a
setting that stops the adapter being caught, undone and refused. And the sound driver (`svc/smartsnd.p`), which keeps more sound
ready where sound breaks up (`tests/test_smartsnd.py`). What they learned is kept on the sealed drive, through a power cut too
(`tests/test_os_smartdrv.py`).

**What it is not.** No driver here works out an unknown device by trial and error, and no code rewrites itself. A device expects
exact commands; a guessed one can hang a PC or destroy what is on a drive. What is learned is a choice between settings that are
all allowed, never a new command. "Learning" here means trying, measuring and remembering. There is no neural network in it.

## What a SmartDriver is made of

| Part | What it is | Where |
|---|---|---|
| The core | the driver: commands, registers, rings. Fixed code, in a process of its own outside the kernel, started again when it ends | `kernel/*.p` drivers, `svc/`, [SERVICES.md](SERVICES.md) |
| Knobs | what may be learned: up to 8 settings, each with at most 16 levels, and the level the driver was written with. **Every level of every knob is allowed by the device's own rules**, so a wrong one costs speed, not data or hardware | the driver declares them: `sm_knob` |
| The measure | a number the driver takes itself, smaller is better, and its own check that the device still does its work | the driver |
| The frame | picks the next level to try, keeps or undoes it. The same code for every driver, with no device in it | `kernel/smart.p` |
| The record | 64 words: the levels that work, the levels refused, a trial in progress, counts. Kept by the kernel, outside the driver's process, so that it is still there when the driver has ended | system call 39, `kernel/udev.p` |
| The file | the records of all drivers, `/etc/drivers` on the sealed drive, written anew beside the old one and then put in its place | `shell/smartdrv.p` |

## The limits

**Never a knob, in any driver:** what is written to a drive and in which order, flushing, formatting, trimming or erasing;
firmware; voltages, clocks, fans, temperatures and their thresholds; anything that is set once and cannot be taken back.
Those stay in the core, at the values the device's documents give. A storage driver may only learn on the reading side and in
timing (how many sectors to ask for at once, how often to look).

Four things stand between a bad level and the user:

0. **The user.** Learning can be switched off, and what was learned can be forgotten ("What you see of it" below).
1. **The limits.** A level outside a knob's list does not exist, whether it comes from a saved record, another device or a person.
   A record that is damaged, written for another device or for another list of knobs, or that holds a number outside its
   limits is not used at all.
2. **The trial.** A new level is written down as "being tried" *before* it is applied, and the network driver waits until that
   note is on the drive: a level that stops the whole PC is then found, undone and refused at the next start. What cannot be
   written down within ten seconds is not tried, and while the drive is locked nothing is. A level is kept only when the device still
   works and it measured an eighth or more better over two rounds. When the device stops working, the driver goes back to the
   last levels that worked, starts the device from the beginning (reset, rings, registers; connections stay) and checks again. Works again: the level was at fault, and it is refused for good. Still not
   working: something else is wrong (a pulled cable), and the level is not blamed. When the driver's process ends or hangs in
   the middle of a trial, the watcher starts it again ([SERVICES.md](SERVICES.md)), the new process finds the note, goes back and
   refuses the level.
3. **The start count.** Every start is counted until the device has been seen working. Three starts without that, and the
   driver returns to the levels it was written with and stops learning for a good while: what was learned may itself have
   gone bad. It may also have been three starts without a cable: so the first learned level is kept as a suggestion, and has to
   pass a trial again.

A level suggested from outside (`sm_offer`: another device, a person) is never applied. It becomes the next trial and has to
pass like any other.

## The network driver

One knob: after how many frames the adapter is told that its receive buffers are free again. Level 0 is each frame, as the
drivers were written; levels 1 to 3 are every 2, 4 and 8 frames, always at the latest when nothing more is waiting. Telling
costs a register write, the dearest thing these drivers do in a virtual machine and in a service. The measure is processor
cycles spent asking the adapter, for each frame it handed over, in rounds of 256 frames. The check is a ping to the gateway.

Measured in QEMU without hardware acceleration, under a stream of frames from the host (cycles for each frame, lower is better):

| Adapter | as written | what it learned | |
|---|---|---|---|
| virtio-net | about 75,000 | about 36,000 at level 2 | |
| e1000 | about 40,000 | about 18,000 at level 2 | |
| e1000e | about 42,000 | about 25,000 at level 1 | level 2 measured no better and was dropped |
| RTL8139 | about 130,000 | about 70,000 at level 2 | the chip's ring is small: never more than 3 KiB is held back |
| RTL8125 | | | told by no register: one level, nothing to learn |

These are a virtual machine's numbers. On a real adapter a register write is cheap and the gain will be smaller or nothing, in
which case the driver stays as written: that is the point of measuring on the machine itself.

On the console the driver says what it does, for example `smart net: trying knob 0 level 1` and
`smart net: works again without it: undone and refused knob 0 level 0`. The service's request 22 (`nc_smart` in
`kernel/netcli.p`) reads the record and takes a suggestion.

**Found by the test.** The first version of the RTL8139 change asked the chip's "buffer empty" bit, which compares with the
place the chip was last told. With frames held back that bit lies, the driver read past the last frame, and the adapter was
dead until a restart. The trial caught it as "stopped working" and went back, but going back to a level does not repair a
driver that has lost its place. The fault was in the core and was fixed there (the driver now compares with the chip's own
write place while frames are held back). It is the reason why going back now starts the device anew.

## The sound driver

One knob: how much sound is kept ready for the card. More is heard that much later; less runs dry when the driver's process gets the
processor too late, which is a click or a gap.

| Level | as usual | for a game (little delay) |
|---|---|---|
| 0, as written | 139 ms | 32 ms |
| 1 | 186 ms | 48 ms |
| 2 | 232 ms | 64 ms |
| 3 | 279 ms | 93 ms |

(at 44,100 a second; a card at 48,000 has a little less). The measure is how often the card caught up with the mixer while something
played, in rounds of three seconds of sound. **Where that never happens nothing is tried**, so on a machine that plays cleanly
nobody ever hears an experiment. Four rounds with gaps, less than a minute of clean sound between them, and one level more is tried. It never goes back to less by itself when the gaps stop;
"forget" does that. The check is that the card moves on through its ring.

This one does not wait for the drive before each trial, only for the drive to be open: how much is kept ready cannot stop a PC.

In QEMU, with the processor taken away for 150 ms once a second, it went from 16 to 18 gaps while it learned to none, on both kinds of card.
What it does on a real card has not been seen.

## What you see of it

* **Settings, Network, the cable's page, "What the drivers learned"**: the switch, the network setting in use, how many were tried,
  kept and undone, how much sound is kept ready, and "Forget".
* **The Terminal**: `modules learned` says the same; `modules learned off`, `on` and `forget`.

Both speak for all drivers together. Switched off, a driver keeps the levels it has and tries nothing. Forgotten, it is back on the
written levels and its refusals are gone too.

## Making a driver a SmartDriver

```
call sm_begin key            ; vendor, device, revision and the driver's own number
k = call sm_knob 4 0         ; four levels, written with level 0
r = call sm_load kept        ; what the store gave back, or zeros; then store SMR
l = call sm_level k          ; apply this
...
r = call sm_round works cost ; at the end of each round: bit 0 store SMR first, bit 1 then apply sm_level again
```

`works` is 1 the device does its work, 0 it does not, 2 the driver cannot tell. `cost` is 0 when there was nothing to measure.

## The drivers NeOS has, and what they have run on

Nearly everything here has only run in a virtual machine. Hugo's HP laptop is the one real machine NeOS has run on: keys, trackpad, touch and
sound worked there. The PC of [REAL-PC.md](REAL-PC.md), whose parts are in the last column, has not been started with NeOS yet.
**No learning has been seen on a real machine.**

| Kind | Drivers | Run on | On the first PC |
|---|---|---|---|
| Network | virtio-net, e1000 and e1000e, RTL8139, RTL8125 | QEMU; the RTL8125 only against a stand-in written for the test | RTL8125B: the driver exists, never met the chip |
| Wi-Fi | a virtual radio for the tests | QEMU | RTL8852BE: no driver |
| Drives | virtio-blk, AHCI, NVMe, legacy IDE | QEMU | two NVMe, one SATA on AHCI |
| USB | xHCI, hubs, keyboards, mice, tablets, touchpads, pads, USB drives | QEMU's two controller models | four AMD xHCI controllers |
| Trackpads, touch screens | HID over I2C on AMD's and Intel's controllers ([TOUCH.md](TOUCH.md)) | stand-ins written for the test; an HP Pavilion 15-eh1 | none |
| Sound | HD Audio, AC'97 | QEMU | AMD HD Audio |
| Graphics | virtio-gpu (virgl), VMware SVGA; otherwise the firmware's picture, drawn by the processor | QEMU | RTX 5060 Ti: no driver; the firmware's picture |
| The rest | ACPI and power, battery, TPM, PS/2 | QEMU | |

Network, drives, USB and sound already run outside the kernel as services that are started again when they end. That is what
makes undoing possible, and it is why they come first.

## The order to build them in

1. **The frame and the network driver.** Done here, in QEMU.
2. **The record on the drive, and something to see.** Done, in QEMU.
3. **The first start on the real PC**, from a USB stick, writing to no drive. Hugo's decision when. It needs USB on AMD's
   controllers and the RTL8125 against the real chip; each fault found there is fixed in the core first.
4. **Sound and USB as SmartDrivers.** Sound is done, in QEMU. USB is next: how often to ask the controllers.
5. **Drives, reading side only.** How many sectors at once, how often to look. Nothing about writing.
6. **The Hive.** Two paired devices with the same adapter pass each other what worked, as suggestions that are tried, not
   applied ([DEVICES.md](DEVICES.md)). Needs two machines that run NeOS.
7. **Wi-Fi (RTL8852BE).** A large driver, and it needs the chip's firmware file, whose licence has to be read first.
8. **New drivers written with AI's help.** Written and tested away from the PC, against QEMU or a stand-in, delivered as a
   signed module ([MODULES.md](MODULES.md)). The first run of any of them on the real PC is Hugo's decision.
9. **The RTX 5060 Ti, last.** Many months; see "The RTX 5060 Ti" below. Until then the firmware's picture is used.

## The RTX 5060 Ti

Read on 2 January 2027; nothing was built, and nothing of NVIDIA's was taken apart. The card is a GB206, of the Blackwell family.

**How such a card is started.** The card has a processor of its own (GSP) that runs NVIDIA's signed firmware, and a driver is mostly a
partner for it. On Blackwell the start is simpler than on older cards: the card's security processor (FSP) is running
already; the driver puts the firmware in memory and sends it one message with the addresses, a hash, a key and a
signature; FSP checks them and starts a small first stage (FMC), which starts the rest. The Linux documentation describes this
([docs.kernel.org](https://docs.kernel.org/gpu/nova/core/fsp.html)). After that everything, the screen included, is asked for in messages
whose layout changes with each firmware version.

**Do the open drivers change the estimate?** They make it possible, not short.

| Source | What it gives | What it does not |
|---|---|---|
| NVIDIA's open kernel modules ([about them](https://download.nvidia.com/XFree86/Linux-x86_64/550.67/README/kernel_open.html)) | the real message layouts and the order of steps. MIT or GPLv2, so they may be read and, under MIT, used with the notice kept | only the kernel's half: what turns a game's drawing into the card's commands stays closed |
| Linux's nouveau | a complete smaller driver. Adding Hopper and Blackwell took 60 patches: 14,671 lines added and 7,654 removed, on top of a driver that already existed ([the series](https://lists.freedesktop.org/archives/nouveau/2025-May/047360.html)) | |
| Linux's nova-core | the shortest way to read the start alone: its last Blackwell series adds 862 lines, on top of earlier ones ([the series](https://lkml.rescloud.iu.edu/hypermail/linux/kernel/2606.0/05450.html)) | no picture yet from what was read |
| nvdriver | nothing for us | Phoronix could not use it on an RTX 5080 and got no picture on an RTX 4080 ([test](https://phoronix.com/review/nvdriver-benchmarks)). Its own page says it was tested on a V100 only and cites a disassembly of NVIDIA's driver ([README](https://raw.githubusercontent.com/QuixiAI/nvdriver/master/README.md)), which is the thing we do not do. **Not to be used as a source** |

So: still many months for a picture with the card's own drawing, as the first look said.

**What the firmware's licence allows.** The files for this card are in linux-firmware (version 570.144, 64 MB), under NVIDIA's licence there
([the text](https://gitlab.com/kernel-firmware/linux-firmware/-/raw/main/LICENSES/LICENCE.nvidia)). In its words they "may be copied and redistributed solely for use on operating systems distributed
under the terms of an OSI-approved open source license", unmodified and with the licence beside them. They may not be taken apart.

* **NeOS may not carry this firmware until its own licence is in place.** Hugo has chosen MIT, which is on that list. The LICENSE file is
  not in the repository yet: it waited for the RTL8125 driver, which followed Linux's GPL code and has been written again from
  OpenBSD's for 0.18.0 ([NETWORK.md](NETWORK.md)). Once the file is in, NeOS could carry the firmware. It stays under NVIDIA's terms there, not under MIT.
* The same licence lets a person install the files for their own use. A NeOS that carries nothing and takes the file from a
  stick its owner filled looks possible under it. This is our reading, not a lawyer's.

**The smallest first steps**, in this order:

1. **The screen's real resolution, without NVIDIA.** The PC's screen is 2560 x 1440, and the start menu asks the firmware for 1920 x 1080 first
   (`SIZES` in `tools/mkgrub.py`, and `tools/build-iso.sh`), which is then stretched. If the card's firmware offers 2560 x 1440, asking
   for that first gives a sharp picture with no driver at all. The processor then draws 78% more pixels, so it should be a choice in
   the menu and measured. Whether the firmware offers it can only be seen on the PC. Days, not months.
2. **Talk to the card without starting anything**: find it, read its chip number and whether FSP says it is ready. Reading only.
3. **Start the firmware** and have it answer one question (its name and memory). Shipping it needs NeOS's LICENSE file in place first, and
   it cannot be tested in QEMU: each try is on the real PC, so each is Hugo's decision. Then the screen, then drawing.

## Files and tests

| File | What |
|---|---|
| `kernel/smart.p` | the frame |
| `svc/smartnet.p` | the network driver's knob, measure and check |
| `svc/smartsnd.p` | the sound driver's knob, measure and check |
| `svc/say.p` | a line on the console from a service that learns |
| `shell/smartdrv.p` | the file on the drive, the switch and "forget" |
| `kernel/nic.p`, `virtio.p`, `e1000.p`, `rtl8139.p` | buffers handed back every few frames (`nic_giveback`, `nic_owed`) |
| `kernel/udev.p` | system call 39: the record, kept for each class of device; 0 read, 1 store, 2 is it on the drive, 3 what the drive had (once) |
| `kernel/ktest13.p`, `tests/test_smartdrv.py`, `tests/smart_host.p` | the test |

`python3 tests/test_smartdrv.py host` runs the frame alone as a Linux program in a second: 85 checks. Without `host` it boots the
kernel in QEMU on each adapter, sends frames, takes the link away during a trial, and ends the driver in the middle of another.

`python3 tests/test_smartsnd.py` is the sound driver's (half a minute), and `python3 tests/test_os_smartdrv.py` starts the whole system three times
from one drive and cuts the power in the middle of a trial.

## What is not done

* The switch is one for all drivers, and the list shows counts, not which levels were refused.
* A trial that the user ends by pulling the cable and putting it back within a few seconds is taken for the level's fault, and
  the level is refused. That costs speed only, and "forget" takes it back.
* `services crash` during a trial refuses that trial's level, for the same reason.
* The check is a ping to the gateway. A machine with no gateway learns nothing.
* One knob in each of two drivers. The gains were measured in a virtual machine only.
