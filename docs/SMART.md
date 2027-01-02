# SmartDrivers: drivers that learn, inside limits

A SmartDriver is a NeOS driver with two parts. The **core** is ordinary driver code, written and tested by us, and it never
changes while it runs. On top of it sits a small **learning part**: a short list of settings the driver names itself, which it may
try out on the machine it finds itself on, keep when they measure better, and undo when they do not work.

The first one is the network driver (`svc/smartnet.p`). Its test, `tests/test_smartdrv.py`, shows it learning by itself in QEMU, and a
setting that stops the adapter being caught, undone and refused.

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

## The limits

**Never a knob, in any driver:** what is written to a drive and in which order, flushing, formatting, trimming or erasing;
firmware; voltages, clocks, fans, temperatures and their thresholds; anything that is set once and cannot be taken back.
Those stay in the core, at the values the device's documents give. A storage driver may only learn on the reading side and in
timing (how many sectors to ask for at once, how often to look).

Three things stand between a bad level and the user:

1. **The limits.** A level outside a knob's list does not exist, whether it comes from a saved record, another device or a person.
   A record that is damaged, written for another device or for another list of knobs, or that holds a number outside its
   limits is not used at all.
2. **The trial.** A new level is written down as "being tried" *before* it is applied. It is kept only when the device still
   works and it measured an eighth or more better over two rounds. When the device stops working, the driver goes back to the
   last levels that worked and checks again. Works again: the level was at fault, and it is refused for good. Still not
   working: something else is wrong (a pulled cable), and the level is not blamed. When the driver's process ends or hangs in
   the middle of a trial, the watcher starts it again ([SERVICES.md](SERVICES.md)), the new process finds the note, goes back and
   refuses the level.
3. **The start count.** Every start is counted until the device has been seen working. Three starts without that, and the
   driver returns to the levels it was written with and stops learning for a good while: what was learned may itself have
   gone bad.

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
write place while frames are held back). It is the reason for step 2 below: going back has to include starting the device anew.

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

**Every driver has only ever run in a virtual machine.** NeOS has not been started on a real PC yet ([REAL-PC.md](REAL-PC.md)).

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
2. **The record on the drive, and something to see.** Today the kernel keeps the record in memory: it survives the driver
   ending, not a restart of the PC. Next: saved on the sealed drive, a list in Settings and the Terminal of what each driver
   learned and refused, with "forget" and "stop learning"; and going back starts the device anew.
3. **The first start on the real PC**, from a USB stick, writing to no drive. Hugo's decision when. It needs USB on AMD's
   controllers and the RTL8125 against the real chip; each fault found there is fixed in the core first.
4. **Sound and USB as SmartDrivers.** Sound: buffer sizes against dropouts. USB: how often to ask the controllers.
5. **Drives, reading side only.** How many sectors at once, how often to look. Nothing about writing.
6. **The Hive.** Two paired devices with the same adapter pass each other what worked, as suggestions that are tried, not
   applied ([DEVICES.md](DEVICES.md)). Needs two machines that run NeOS.
7. **Wi-Fi (RTL8852BE).** A large driver, and it needs the chip's firmware file, whose licence has to be read first.
8. **New drivers written with AI's help.** Written and tested away from the PC, against QEMU or a stand-in, delivered as a
   signed module ([MODULES.md](MODULES.md)). The first run of any of them on the real PC is Hugo's decision.
9. **The RTX 5060 Ti, last.** It needs NVIDIA's signed firmware and a protocol that is not documented; the estimate from the
   thread that looked into it is many months, about the size of the NeOS kernel. Until then the firmware's picture is used.

## Files and tests

| File | What |
|---|---|
| `kernel/smart.p` | the frame |
| `svc/smartnet.p` | the network driver's knob, measure and check |
| `kernel/nic.p`, `virtio.p`, `e1000.p`, `rtl8139.p` | buffers handed back every few frames (`nic_giveback`, `nic_owed`) |
| `kernel/udev.p` | system call 39: the record, kept for each class of device |
| `kernel/ktest13.p`, `tests/test_smartdrv.py`, `tests/smart_host.p` | the test |

`python3 tests/test_smartdrv.py host` runs the frame alone as a Linux program in a second: 58 checks. Without `host` it boots the
kernel in QEMU on each adapter, sends frames, takes the link away during a trial, and ends the driver in the middle of another.

## What is not done

* The record does not survive a restart of the PC (step 2).
* Nothing in the desktop shows it yet; the console lines and request 22 are all there is.
* A trial that the user ends by pulling the cable and putting it back within a few seconds is taken for the level's fault, and
  the level is refused. That costs speed only. There is no "forget" yet to take a refusal back.
* `services crash` during a trial refuses that trial's level, for the same reason.
* The check is a ping to the gateway. A machine with no gateway learns nothing.
* One knob, one driver. The gain was measured in a virtual machine only.
