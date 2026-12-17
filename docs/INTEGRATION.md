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
| files under `/home` | NeFS `/home` | The apps' RAM tree (`apps/vfs.p`) stays the live structure. Every make, write, truncate, rename and remove takes a version number (`pst_bump`). 30 ticks after the last change `pst_sync` prunes what the tree no longer has, then pushes new and changed files. At start-up `pst_pull` reads `/home` back. `/system` and `/etc` are rebuilt every boot. |
| Settings app cells | `/etc/settings`, key `ss` | kernel settings store (atomic temp file + rename); changed values only |
| account and preferences | `/etc/shell.state` | name, password hash (the shell's), wipe policy, guide choices; temp file + rename. A reboot shows the login screen, not the first-time guide |

The NeFS volume NeBoot seals is 4096 sectors (2 MiB), so `/home` holds about 1.5 MiB (the seeded wallpapers use part of it).
On the ISO the drive is RAM, so everything lasts until the VM stops; attach an IDE disk (`tools/mkdisk.py`, `-drive file=disk.img,if=ide`)
and NeBoot then uses that drive and the data survives power cycles.

## VEGA

VEGA (chat window, Reflex Engine, Bedrock agents) is part of the same image. Without a model file she answers that no model is
installed, and the Reflex Engine still runs (the window shows its idle slice and prefetch). `AI_MODEL=model.nem tools/build-iso.sh`
packs a language model into the ISO as well (VM with at least 2 GB of RAM); see [AI.md](AI.md). Not tested here: a real model
file was not available, only that the packaging step builds.

![VEGA in the combined ISO](img/os-vega.png)

## Network

`net_thread` (boot/os.p) owns the stack: `net_init` finds a NIC (virtio-net, e1000, e1000e, RTL8139), `dhcp_run`
leases an address, then it publishes `net_status` every 3 s. `pst_tick` pushes that into the tray with `shell_net_set`,
so the bars show 0 (no adapter), 1 (no address), 3 (connected) or 4 (gateway answers).

## Build facts worth knowing

* The bare image is capped at 1 MiB of code (`pc` error 94). The combined program is bigger, so `tools/shake.py` drops
  functions that `main` and the interrupt handlers cannot reach (test code, unused helpers). Current size: see the build output.
* Names are global in P-Type. The apps' own file system and settings calls were renamed (`afs_*`, `ss_get`, `ss_put`) so they do
  not collide with the kernel's `vfs_*` and `set_*`.
* Constants are global too: a constant defined twice silently takes the later value (the apps' `TSTRIDE` once overrode the scheduler's).
* NeBoot's keyboard reports Enter as 10, the apps expect 13: the shell converts it for every app except VEGA.

## Tests

`python3 tests/test_os.py`: boots the combined image, seals a drive, runs the guide, saves a file from the Terminal, reboots on
the same drive and checks that the account and the file are back. `tests/test_boot_motion.py` covers NeBoot's cross-fade.
