# Services: drivers and the network outside the kernel

A service is a program in ring 3, in its own address space, that owns one kind of device and answers requests for it. The kernel
starts it from an image that came with the system, gives it exactly its device and its name, and starts it again when it ends.
The network is the first one: the adapter's driver and the whole stack run in `svc/net.p`, and the NeOS image has no network code
in the kernel besides the client that asks it.

Roadmap step 3.4. Its check, "kill the network service: it restarts, and nothing else stops", is `tests/test_services.py` (the
kernel alone, on four adapters) and `tests/test_os_services.py` (the booted desktop, from the Terminal).

## Map of the code

| file | what |
|---|---|
| `kernel/udev.p` | a device for a process: system calls 30 to 36, ports, device memory, giving it all back when the process ends |
| `kernel/svc.p` | the table of services, starting one, the watcher that starts it again |
| `kernel/umsg.p` | links (see [PROGRAMS.md](PROGRAMS.md)), and now the kernel's own side of one: `kl_link`, `kl_send`, `kl_recv` |
| `kernel/netcli.p` | the network as the desktop's threads see it: `nc_tcp_connect`, `nc_udp_send`, `nc_status` and so on, each a request |
| `kernel/hwmem.p`, `svc/rt.p` | the same few names (`dma_alloc`, `dma_pa`, `pci_bar`, `kst_get`) inside the kernel and outside it, so a driver is one source |
| `svc/net.p` | the network service: start the adapter, lease an address, then answer requests and poll |
| `svc/SVCS`, `tools/build_svcs.sh`, `svc/gen.py` | which services there are, how each is built, and how it gets into the image (`build/svcgen.p`) |

## What a service is given

A process starts with nothing. `svc_start` gives a service two things: one PCI class it may drive (`udev_grant`), and the name it
answers to (`/run/net`). Everything else it has to ask for:

| Number | Call | Answer |
|---|---|---|
| 30 | `dev_get(n, field)` | a field of the n-th device of its class; `n = -1` counts them. Devices of other classes do not exist for it |
| 31 | `dev_claim(bdf)` | the device is this process's until it ends. -16 when another process has it |
| 32 | `dev_bar(k)` | a port base, and those ports work from now on; or the address its registers are mapped at in this process |
| 33 | `dev_cfg(off, how, value)` | its configuration space. The header, which says where the device sits, can only be read |
| 34 | `dma(pages)` | pages next to each other below 4 GiB, zeroed, for the device to read and write |
| 35 | `dev_pa(address)` | where a byte of that memory really is, to tell the device |
| 36 | `nap(ticks)` | sleep until the time has passed or a message has come |

A program without a grant gets -13 from every one of them (`user/nodev.p`). A second process with the same grant can see the
adapter and cannot take it (`user/devbusy.p`).

**Ports.** `in` and `out` fault in ring 3. The fault handler looks at the instruction and does it for the process when the port
belongs to a base register it asked for, and ends the process otherwise. A driver's source therefore reads the same on both
sides. Each port access costs a fault; virtio-net's legacy interface and the RTL8139 use a handful per packet.

**Device memory.** Rings and buffers come from `dma_alloc`, and the device is told `dma_pa` of them. Inside the kernel the two are
the same number. In a service they are not: the driver works with its own addresses and the device with the real ones.
`kernel/virtio.p`, `e1000.p` and `rtl8139.p` were changed to ask instead of assuming.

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

In the Terminal: `services` shows the service and how often it was started again, `services crash` ends it by a real fault.

## What this does and does not give

* A fault in the driver or the stack (a wrong pointer, an endless loop, a frame from the network that makes it stumble) ends one
  process. The kernel, the desktop and every other program go on, and the network is back within about a second.
* The service cannot read or write the kernel's or another program's memory through its own addresses, cannot touch another
  device's ports or registers, and cannot move its device.
* **Not given:** a device that may write memory by itself can be told by its driver to write anywhere. Only an IOMMU stops that,
  and NeOS does not program one yet. A driver out here is safe against its own mistakes, not against being taken over.
* **Not moved yet:** storage drivers, the sealed volume and the file system; USB, input, sound and graphics. They are still in
  the kernel. The sealed volume holds the drive's key and NeBoot unlocks it before anything else runs, so files need more than
  a move: who holds the key has to be decided first.
* **Not in the service:** the virtual Wi-Fi radio and TLS. Both are still built and tested inside the kernel
  (`tests/test_wifi.py`, `tests/test_tls.py`); nothing in the desktop uses them yet.
* A connect, a send and a name lookup still wait inside the service, so they hold up other callers for up to a few seconds.
* A service image is carried in the kernel image as code that writes it out, which takes about four times its size (60 KiB of
  service, about 280 KiB of image).

## Adding a service

One line in `svc/SVCS`: its name, the PCI class it may drive, its sources. A driver that is to run on both sides takes its
device memory from `dma_alloc`, tells the device `dma_pa`, and finds its registers with `pci_bar`. Register it at start with
`svc_add`, start it with `svc_start`, and give it a test that kills it.
