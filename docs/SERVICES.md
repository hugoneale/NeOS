# Services: the network, the disk controllers, the file system, USB and sound outside the kernel

A service is a program in ring 3, in its own address space, that owns one kind of device and answers requests for it. The kernel
starts it from an image that came with the system, gives it exactly its device and its name, and starts it again when it ends.
The network's is a module: loaded only when there is an adapter, and it can be taken out while NeOS runs ([MODULES.md](MODULES.md)).
There are five. The network: the adapter's driver and the whole stack run in `svc/net.p`. The disk controllers: the drivers
for virtio-blk, AHCI and NVMe run in `svc/disk.p`. The file system: NeFS, its journal and the calls on paths run in
`svc/files.p`, which drives no device. USB: the xHCI controllers, hubs, keyboards, mice, tablets, touchpads and USB drives run
in `svc/usb.p`. Sound: the HDA and AC'97 drivers and the mixer run in `svc/sound.p`. USB and sound are modules like the
network. While the system runs, the kernel's part in each is the client that asks.

Roadmap step 3.4. Its check, "kill the network service: it restarts, and nothing else stops", is `tests/test_services.py` (the
kernel alone, on four adapters) and `tests/test_os_services.py` (the booted desktop, from the Terminal). For the disk service
and the files service it is `tests/test_os_disk.py`: each is ended in the middle of requests while a file is written, and
nothing is lost. For USB it is `tests/test_usbmod.py` (the kernel alone) and `tests/test_os_usb.py` (the desktop, started
from a USB stick while the service is ended under it); for sound `tests/test_sound.py` and `tests/test_os_sound.py`.

## Map of the code

| file | what |
|---|---|
| `kernel/udev.p` | a device for a process: system calls 30 to 36, ports, device memory, giving it all back when the process ends |
| `kernel/svc.p` | the table of services, starting one, the watcher that starts it again |
| `kernel/umsg.p` | links (see [PROGRAMS.md](PROGRAMS.md)), and now the kernel's own side of one: `kl_link`, `kl_send`, `kl_recv` |
| `kernel/netcli.p` | the network as the desktop's threads see it: `nc_tcp_connect`, `nc_udp_send`, `nc_status` and so on, each a request |
| `kernel/hwmem.p`, `svc/rt.p` | the same few names (`dma_alloc`, `dma_pa`, `pci_bar`, `kst_get`) inside the kernel and outside it, so a driver is one source |
| `svc/net.p` | the network service: start the adapter, lease an address, then answer requests and poll |
| `svc/disk.p` | the disk service: find the controllers, then read and write sectors when asked |
| `kernel/blkcli.p` | the disk service as the block layer sees it; asks again when the service was started anew |
| `svc/files.p` | the files service: NeFS and the calls on paths and open files, on blocks the kernel unseals for it |
| `kernel/volsrv.p` | the kernel thread that is the sealed volume for the files service: one block in, one block out |
| `kernel/vfscli.p` | the file system as the shell's thread sees it, with the names of `kernel/vfs.p`; mounts and reopens after a restart |
| `svc/usb.p` | the USB service: the drivers of [USB.md](USB.md) around a loop that polls the controllers and answers for the drives |
| `kernel/usbcli.p` | the kernel's table of USB drives and its requests to the service; finds each drive again after a restart |
| `kernel/input.p` | the keyboard and pointer rings, which the USB service fills through system call 38 |
| `svc/sound.p` | the sound service: the drivers and mixer of [AUDIO.md](AUDIO.md), polled there |
| `svc/touch.p` | the touch service: trackpads and touch screens on a laptop's I2C bus, see [TOUCH.md](TOUCH.md) |
| `svc/cues.p` | NeOS's fifteen sounds in the sound service: the bank the desktop hands over, unpacked and played by number |
| `kernel/sndcli.p` | sound as the desktop sees it: volume, mute, the chime, a sound by number, how loud it is; each a request that waits half a second at most |
| `kernel/blkdrv.p` | the same drivers called directly, where they still run in one program with the block layer: the kernel of the tests and the installer |
| `svc/SVCS`, `tools/build_svcs.sh`, `svc/gen.py` | which services there are, how each is built, and how it gets into the image (`build/svcgen.p`) |

## What a service is given

A process starts with nothing. `svc_start` gives a service two things: one PCI class it may drive (`udev_grant`), and the name it
answers to (`/run/net`, `/run/disk`, `/run/files`; the files service gets no device class). Everything else it has to ask for:

| Number | Call | Answer |
|---|---|---|
| 30 | `dev_get(n, field)` | a field of the n-th device of its class; `n = -1` counts them. Devices of other classes do not exist for it |
| 31 | `dev_claim(bdf)` | the device is this process's until it ends. -16 when another process has it. A process can hold four |
| 32 | `dev_bar(bdf, k)` | a port base, and those ports work from now on; or the address its registers are mapped at in this process |
| 33 | `dev_cfg(bdf, off, how, value)` | its configuration space. The header, which says where the device sits, can only be read |
| 34 | `dma(pages)` | pages next to each other below 4 GiB, zeroed, for the device to read and write. Only for a process that holds a device |
| 35 | `dev_pa(address)` | where a byte of that memory really is, to tell the device |
| 36 | `nap(ticks)` | sleep until the time has passed or a message has come |
| 39 | `smart(how, 64 words)` | what the driver has learned about its device, kept by the kernel so that it is still there after a restart of the service, and the desktop writes it to the drive: 0 read, 1 store, 2 is it on the drive, 3 what the drive had ([SMART.md](SMART.md)) |

A program without a grant gets -13 from every one of them (`user/nodev.p`). A second process with the same grant can see the
adapter and cannot take it (`user/devbusy.p`).

**Ports.** `in` and `out` fault in ring 3. The fault handler looks at the instruction and does it for the process when the port
belongs to a base register it asked for, and ends the process otherwise. A driver's source therefore reads the same on both
sides. Each port access costs a fault; virtio-net's legacy interface and the RTL8139 use a handful per packet.

**Device memory.** Rings and buffers come from `dma_alloc`, and the device is told `dma_pa` of them. Inside the kernel the two are
the same number. In a service they are not: the driver works with its own addresses and the device with the real ones.
`kernel/virtio.p`, `e1000.p`, `rtl8139.p`, `vblk.p`, `ahci.p`, `nvme.p` and the block layer's own buffer were changed to ask
instead of assuming.

**When it ends.** However the process ends, the device is told to stop writing memory by itself (bus mastering off) before the
pages go back to the allocator, its ports and registers are forgotten, and it is free for the next process.

## The watcher

`svc_thread` looks at every service ten times a second. One whose process has ended is started again from its image: a fresh
address space, the device reset by its driver, a new lease. One that has not called `nap` for 30 seconds counts as hung and is
ended first. Five ends within a minute leave a service down and shown as failed: restarting for ever would hide a fault.

In the tests a restart takes about 0.1 s on virtio, e1000e and RTL8139 and about 1.1 s on e1000 (its reset waits), in QEMU.

## Asking the network service

Whoever may link to `/run/net` sends requests of five words (what, four values) and bytes, and gets four words and bytes back.
A message holds 256 bytes; a longer send or receive goes through a parking place of 2048 bytes per link (`svc/net.p` has the
list of requests). Receiving never waits inside the service: the caller asks again a tick later, so one slow caller cannot hold
up another. Today the only caller is the kernel's client, for the tray and for the link between paired devices.

After a restart the old connections are gone, as when a cable is pulled. `nc_epoch` goes up; the link between paired devices
forgets its sockets and opens them again (`ln_lost`).

In the Terminal: `services` shows both services and how often each was started again, `services crash` ends the network
service by a real fault, `services crash disk` the disk service, `services crash files` the files service.

## The disk service

`svc/disk.p` is the block table (`kernel/blk.p`) and the three drivers, the same sources `tests/test_storage.py` runs inside the
kernel. It holds every storage controller the machine has and nothing else: no file, no key. What is on the drive is sealed
before it gets there (`kernel/vol.p` is still in the kernel), so the service only ever sees sectors it cannot read.

The kernel starts it when NeBoot looks for the drive NeOS is on, before anyone has typed a password. A drive of the service is
a row of kind 6 in the kernel's block table, and `blk_rw` on it becomes a request: five words (read, write or flush, the drive,
the first sector, at most 16 sectors) and one word back. The sectors do not travel in messages. The service reads into and
writes from one buffer of 8 KiB whose address it tells in its hello, and the kernel copies between that buffer and the caller,
through the service's own page tables, with the link checked under the kernel's lock.

**When it ends** in the middle of a request, the caller waits in `rblk_rw`. The watcher starts a new service, the client says
hello again, checks that it finds the same drives with the same sizes, and asks again. Reading or writing the same sectors
twice does no harm, so nothing is lost and the caller only sees a pause. `tests/test_os_disk.py` writes 768 KiB while the
service is ended three times in the middle of a request (`shell/disktest.p`, switched on with `disktest` on the kernel's command
line), reads every block back, crashes the service once more from the Terminal (`services crash disk`), and checks the file
again after a restart, on virtio-blk, AHCI and NVMe.

What stays in the kernel, and why:

* **Legacy IDE.** Its ports (0x1f0, 0x170) are not described by a device's base registers, so there is nothing to hand out.
  NeBoot's own PIO path and `kernel/ide.p` are unchanged, and a machine with only an IDE disk never starts the disk service.
* **The live disc's RAM disk**, which is memory.
* **The installer** (`tools/build-installer.sh`) is its own image and keeps the drivers inside: it runs once, from the disc.

**A kernel that has stopped** cannot ask a process for anything: nothing is scheduled any more. For the one sector it leaves
behind ([REPORTS.md](REPORTS.md)) the three drivers are in the kernel image a second time and run only then (`blk_emergency`):
the controllers are found and reset as at a first start, whatever the service was doing with them, and the kernel writes the
sector itself. `tests/test_reports.py nvme` checks it. So the drivers' code has not left the kernel image; what has left is
every use of it while the system runs.

Owed: every chunk of 8 KiB is one round trip between two processes where it used to be a function call, and that has not been
measured yet.

## The files service

**Who holds the key.** The drive's key and everything that uses it stay in the kernel (`kernel/vol.p`). The files service is
NeFS (`kernel/nefs_blk.p`, `kernel/nefs.p`) and the calls on paths (`kernel/vfs.p`), the sources `tests/test_storage.py` and
`tests/test_vfs.py` run inside the kernel, built as a process. Where that code calls `vol_read` and `vol_write`, the service
asks: a kernel thread (`vol_thread`, `kernel/volsrv.p`) links to `/run/files`, says that it is the volume, and from then on
unseals one block into the service's memory or takes one from there, seals it and writes it. So the service sees the files in
the clear, which is its work, and never the key, a password or another program's memory. A fault in the largest and most
intricate code that used to be in the kernel now ends one process.

**Asking it.** `kernel/vfscli.p` has every call the shell's thread used (`vfs_open`, `vfs_read`, `vfs_write`, `vfs_stat`,
`vfs_readdir`, `vfs_rename` and so on) under its old name, each one request. Paths and contents go through a transfer buffer of
64 KiB in the service, copied by the kernel. Nothing above changed: the apps' tree, saving it (`shell/persist.p`), and the file
calls 12 to 15 of programs all still run on the shell's thread and call the same names.

**When it ends.** The client keeps, for each open file, its path, how it was opened and where it is at. When the service is
gone, the caller waits; the watcher starts a new one, the volume links to it, the client mounts again (which replays the
journal), opens the open files again at their places, and asks again. Every change is one journal transaction, so it happened
whole or not at all, and a write at a known place can be asked twice. `tests/test_os_disk.py` writes 440 KiB while the service
is ended three times in the middle of a request, reads every block back, crashes it from the Terminal (`services crash files`),
and checks the file again after a restart of the machine.

**The chain.** A write from the shell is now: shell's thread, files service, volume thread, disk service, and back. Measured
in QEMU without hardware virtualization, two processors, virtio-blk: 768 KiB written and synced in 2.3 s through the services
against 1.3 s on the branch this is based on, with everything in the kernel; read back in 0.11 s against 0.06 s. So about 1.8
times slower there. It has not been measured on a real machine.

Not moved with it: unlocking, changing the password and the recovery key, and sealing a fresh drive are the kernel's
(`kernel/vol.p`, NeBoot) and the installer's. The installer and the kernel of the tests keep the file system inside.

## USB

The whole of USB is one process, because keyboard, mouse and drives share the controller. Three things had to be new.

**Memory the device names.** A USB driver follows addresses the controller hands back (a finished transfer names its place
in a ring), so it keeps physical addresses throughout and turns one into a pointer with `dma_va`: the same address inside
the kernel, and in the service a fixed window where system call 37 (`dma_at`) puts each frame at its physical address plus
`U_PHYS_BASE`. The frames are low ones, because some controllers take 32-bit addresses only.

**Input.** The service decodes reports and hands the kernel scan codes, mouse packets and pointer events with system call
38, which only a process holding a claimed serial-bus device may use. The rings stay in the kernel (`kernel/input.p`), so
what was typed is not lost with the service, and when the service ends every key and button it held is let go.

**The drive NeOS runs from.** The table of USB drives is the kernel's (`kernel/usbcli.p`), not the service's. When the
service ends, the rows stay. The new service finds the devices again, and each drive it reports is matched to the row it
was by its size and a sum of its first sector (for a write to that sector that was under way: either sum). A read or write
caught in between is asked again and its caller only sees a pause, as with the disk service. Requests carry a number, so
an answer to an older question is never taken for the current one. The Terminal refuses `modules out usb` while the
system's drive is a USB drive. `tests/test_os_usb.py` ends the service three times in the middle of writing 768 KiB to the
stick NeOS runs from, then crashes it with a real fault, and finds every block right after a restart.

Limits: a service that ends five times within a minute is left down (`kernel/svc.p`), also when the system's drive hangs
on it: its reads and writes are then refused after a minute of waiting each. Two drives of the same size with the same first sector (two blank
sticks of one make) cannot be told apart after a restart of the service. A kernel that has stopped leaves no report on a
USB drive, as before. The installer and the kernel of the tests keep USB inside.

## Sound

`svc/sound.p` owns PCI class 4 and runs the mixer's poll itself. The desktop asks through `kernel/sndcli.p`: status, master
volume, mute, play the chime, be quiet. No request waits longer than half a second, so a dead sound service costs a silent
chime and nothing else. Volume and mute are told to a new service again.

NeOS's own sounds (the five pieces and ten small sounds of `tools/mkmusic.py`, 593 KiB) are more than a service's image may
hold (256 KiB), so the service does not bring them: the desktop has them in its asset pack and copies the part it needs into
the service's memory the first time a sound is played, as the kernel copies sectors into the disk service's buffer, and again
for a service that is new (`shell/sound.p`, requests 6 and 7). The service checks each record before it plays from it
(`snd_ok` in `svc/cues.p`). Request 8 says how loud the mix is, which the desktop asks only while something plays: the
colours follow it ([LOOK.md](LOOK.md)). The Terminal has `sound`, `services crash sound`
and `modules out sound` / `modules in sound`.

## What this does and does not give

* A fault in the driver or the stack (a wrong pointer, an endless loop, a frame from the network that makes it stumble) ends one
  process. The kernel, the desktop and every other program go on, and the network is back within about a second.
* The service cannot read or write the kernel's or another program's memory through its own addresses, cannot touch another
  device's ports or registers, and cannot move its device.
* **Not given:** a device that may write memory by itself can be told by its driver to write anywhere. Only an IOMMU stops that,
  and NeOS does not program one yet. A driver out here is safe against its own mistakes, not against being taken over.
* **Not moved:** the sealed volume, by choice: the key stays in the kernel. **Not moved yet:** legacy IDE, the PS/2 keyboard and
  mouse, and graphics.
* The kernel has twelve link ends of its own and uses seven (network, disk, files, volume, sound, two for USB).
* **Not in the service:** the virtual Wi-Fi radio and TLS. The radio is still built and tested inside the kernel only
  (`tests/test_wifi.py`). TLS runs on the desktop's side, in the network thread, and asks the service for plain TCP
  (`boot/tlsio.p`): the keys of a connection and the root certificates never enter the service, and the service never sees a page.
* A connect, a send and a name lookup still wait inside the service, so they hold up other callers for up to a few seconds.
* A service image is carried in the kernel image as code that writes it out, six words to a call, which takes about 1.35
  times its size (it was four times before sound, with its chime, came in).

## Adding a service

One line in `svc/SVCS`: its name, the PCI class it may drive (or `class/0xccsspp` for a module that is to be loaded only
for one subclass and interface, as USB is for xHCI), its sources. A driver that is to run on both sides takes its
device memory from `dma_alloc`, tells the device `dma_pa`, and finds its registers with `pci_bar`. Register it at start with
`svc_add`, start it with `svc_start`, and give it a test that kills it.
