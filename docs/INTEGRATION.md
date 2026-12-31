# One image: kernel, NeBoot, desktop, apps, VEGA, storage and network

`tools/build-iso.sh` builds `build/neos.iso` from `tools/build-os.sh`, which compiles one P-Type program:

```
kernel core (IDT, PIC/APIC, memory, scheduler, USB, PCI, block drivers, NeSecure volume, NeFS, VFS, settings, TCP/IP)
  + NeBoot (unlock, boot menu, Lava Lamp start-up, Bedrock)
  + shell (window manager, setup, login, Start/Spotlight) + the seven core apps
  + VEGA (chat window, Reflex Engine, Bedrock agents; a language model only when AI_MODEL is given)
  + shell/persist.p (the glue below)
```

`boot/os.p` is the entry: it brings the kernel up, starts a network thread and a USB poll thread, and runs NeBoot as the
boot thread. The kernel and the desktop share one copy of the crypto (`boot/crypto.p`), so the volume NeBoot unlocks is
the volume the kernel mounts.

## Storage

After the start-up animation `pst_boot` (shell/persist.p) calls `os_store_mount`: the drive NeBoot booted from (the RAM
disk inside the ISO, or the IDE disk) becomes block device kind 4 (`bdrv_rw` in boot/os.p), the kernel **adopts** the
volume NeBoot already unlocked (`vol_adopt`, the master key is in memory, no second password prompt) and mounts NeFS on
it, formatting a fresh NeFS the first time.

| what | where | how |
|---|---|---|
| files under `/home` | NeFS `/home` | The apps' RAM tree (`apps/vfs.p`) stays the live structure. Every make, write, truncate, rename and remove takes a version number (`pst_bump`). 1.5 seconds after the last change (or 10 seconds after the first, when something always changes) `pst_sync` writes new and changed files, about 12 ms of it between two pictures, and then removes from the drive what was deleted or moved; a moved file is at its new place before the old one goes. What could not be read into the tree at start-up is never removed (`tests/test_files.py`). At start-up `pst_pull` reads `/home` back. `/system` and `/etc` are rebuilt every boot. |
| Settings app cells | `/etc/settings`, key `ss` | kernel settings store (atomic temp file + rename); changed values only |
| account and preferences | `/etc/shell.state` | name, password hash (the shell's), wipe policy, guide choices; temp file + rename. A reboot shows the login screen, not the first-time guide |

On the ISO's RAM disk the NeFS volume grows to 32 MiB: its first 3 MiB lie in the image (`DISK`), the rest is taken from free memory as it is
written (`boot/ramfar.p`). On an installed disk it
fills the partition.
On the ISO the drive is RAM, so everything lasts until the VM stops; attach an IDE disk (`tools/mkdisk.py`, `-drive file=disk.img,if=ide`)
and NeBoot then uses that drive and the data survives power cycles.

## VEGA

VEGA (chat window, Reflex Engine, Bedrock agents) is part of the same image. Without a model file she answers that no model is
installed, and the Reflex Engine still runs (the window shows its idle slice and prefetch). `AI_MODEL=model.nem tools/build-iso.sh`
packs a language model into the ISO as well (VM with at least 2 GB of RAM); see [AI.md](AI.md). Not tested here: a real model
file was not available, only that the packaging step builds.

![VEGA in the combined ISO](img/os-vega.png)

## The Bedrock agents

Quack, Gremlin, Wrench, Town Crier and Sparkplug (`ai/agent*.p`, see [AGENTS.md](AGENTS.md)) are linked into the image. `shell/agentui.p`
connects them to the system:

* **Kernel feed.** `putc` in `kernel/hw.p` keeps every console byte in an 8 KiB log ring; each shell tick `agx_tick` copies the new bytes
  into Quack's ring (`ag_klog_put`), so a `NEOS-PANIC` bundle the kernel prints is what Quack's `repro` reads.
* **Agents tab.** Task Manager has a third tab (click it, or press Tab twice): one row per agent with its level, state and tasks done,
  a Run button (keys 1 to 5), the question of a tool that needs the user (Allow / Deny, keys A and D), the last report, and the ledger
  count with its hash-chain check. Running an agent wakes it, runs its canned script (the scripted brain) and puts it back to sleep after idling.
* The simulator and stand-alone NeBoot builds use `shell/agentui_stub.p`; the tab then says the agents are not part of that build.

`tests/test_os_agents.py` runs three agents from the keyboard in the real image.

## Network

`net_thread` (boot/os.p) owns the stack: `net_init` finds a NIC (virtio-net, e1000, e1000e, RTL8139), `dhcp_run`
leases an address, then it publishes `net_status` every 3 s. `pst_tick` pushes that into the tray with `shell_net_set`,
so the bars show 0 (no adapter), 1 (no address), 3 (connected) or 4 (gateway answers).

## Build facts worth knowing

* **Memory at start.** GRUB loads the image with all its statics in one free piece. On a UEFI PC with 512 MB that piece ends somewhere
  between 388.5 and 389.5 MB, and a larger image does not start ("out of memory"). `tools/imgend.py` prints where the image ends
  (140 MB) and stops the build above 384 MB. A large buffer goes into `kernel/LATE` ([KERNEL.md](KERNEL.md)), and something that only
  some starts need into free memory when it is needed (`boot/ramfar.p`).
* **Size limits.** The bare-metal compiler used to stop at 1 MiB of code (`pc` error 94), then at 5 MiB, with the boot tables,
  stack and statics from 6 MiB (`0x600000`; the RAM disk, the first static, at `0x648000`). The next P-Type allows 15 MiB of code
  and puts them at 16 MiB (`0x1000000`, first static `0x1048000`). NeOS does not rely on either place: the kernel reads where its
  statics begin from its own entry code (`kimg_data` in `kernel/vm.p`) and maps everything below as code, read-only and executable,
  and `tools/mkiso_image.py` and `tools/mkiso_ai.py` read it the same way, so the image builds with both compilers. The compiler's
  own tables hold 8000 functions, 16000 constants, 2000 statics and 64000 call sites. `tools/shake.py` still drops functions nothing reaches, but only because the
  excluded test parts leave dangling calls, not for size. Current image: about 1.2 MB.
* Names are global in P-Type. The apps' own file system and settings calls were renamed (`afs_*`, `ss_get`, `ss_put`) so they do
  not collide with the kernel's `vfs_*` and `set_*`.
* Constants are global too: a constant defined twice silently takes the later value (the apps' `TSTRIDE` once overrode the scheduler's).
* NeBoot's keyboard reports Enter as 10, the apps expect 13: the shell converts it for every app except VEGA.

## Tests

`python3 tests/test_os.py`: boots the combined image, seals a drive, runs the guide, saves a file from the Terminal, reboots on
the same drive and checks that the account and the file are back. `tests/test_boot_motion.py` covers NeBoot's cross-fade.
