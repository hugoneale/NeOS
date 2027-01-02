# Modules: drivers loaded when they are needed

A module is a driver that is not running until the machine has a device for it, and that can be taken out and put back while NeOS runs.
Roadmap step 5.12. Its check, "load, use and remove a driver without a restart", is `tests/test_modules.py` (the kernel alone, on four
network adapters) and `tests/test_os_modules.py` (the booted desktop, from the Terminal). For the sound driver it is `tests/test_sound.py`
and `tests/test_os_sound.py`, for the USB driver `tests/test_usbmod.py` and `tests/test_os_usb.py`.

A loaded module is a service like any other ([SERVICES.md](SERVICES.md)): a ring 3 process with one class of device, watched and started
again when it ends. No driver code is ever loaded into the kernel's own address space.

## Using it

There are four modules: `net`, `sound`, `usb` and, on a laptop that has one, `touch` for its trackpad and touch screen ([TOUCH.md](TOUCH.md)). In the Terminal `modules` says how each stands, `modules out` takes the network's
driver out and `modules in` loads it again, and `modules out sound`, `modules in usb` and so on do it for the others. On a PC without
the device a module is not loaded, and `modules in` is refused. The choice is not remembered: after a restart a driver is loaded again
when there is a device for it.

`modules out usb` is refused, and `modules` says "stays", while NeOS runs from a USB drive: the system's drive hangs on that driver.
Taking USB out also takes the USB keyboard and mouse; a laptop's own keyboard and touchpad (PS/2) go on, and on a PC with USB input
only there is then nothing left to type `modules in usb` with, until a restart.

## How it goes

| Call (`kernel/mod.p`) | What it does |
|---|---|
| `mod_add(a, n)` | takes in a signed package: copies it, checks the copy, keeps it. Nothing of it runs |
| `mod_builtin(img, class, name)` | the same for a service image that came inside the system image, which needs no check of its own |
| `mod_scan()` | starts every known module this machine has a device for |
| `mod_load(m)`, `mod_unload(m)` | starts one, takes one out. Out means: the process ended, the device told to stop writing memory, its ports and memory given back, and the watcher told not to start it again |
| `mod_remove(m)` | forgets one that is out and gives its memory back |

`modules learned` says what the network and sound drivers learned about this machine, and `modules learned off`, `on` and `forget` are
your say in it ([SMART.md](SMART.md)).

There is room for 8 modules, beside the 8 services of `kernel/svc.p` that a loaded one takes a place in.

## The interface and its number

What a module and the kernel share is the image header (`kernel/proc.p`), the device calls 30 to 36 (`kernel/udev.p`) and links
(`kernel/umsg.p`). Together they have one number, `MOD_IFACE`, now 1. A module names the number it was built for, and one the kernel does
not have is refused before it runs. A change that would break an older module raises the number.

## The package

The format and the check are those of every signed package (`kernel/pkg.p`, `tools/mkpkg.py`, [SECURITY.md](SECURITY.md)). For a driver,
field a is the PCI class code (class, subclass, interface: a module is loaded for a device of that class, and when the lower two bytes
are not zero only for one with exactly that code, as `usb` is for xHCI, 0x0c0330) and field b the interface number. `tools/build_svcs.sh` makes one of each driver service in `build/mod/`:

    tools/mkpkg.py --kind driver --name net --a 0x020000 --b 1 build/svc/net.bin build/mod/net.mod

After `pkg_check` has passed, `mod_add` also refuses what is not a driver (-5), another interface number (-6), no room (-7), a payload
that is no program (-8), a name already taken (-9), and a name longer than 8 letters or a right that only programs have (-4).

## Found on the way

The network stack gave out the same local ports from the start each time its process was started. A server still closing the old
connection then dropped the new one, so a connection made right after a restart could fail, after a crash as well as after `modules in`.
Ports now start at a different place each time, and the test's server closes slowly so that this stays found.

## What is not done

* **Network, sound and USB are modules in the desktop.** The disk service starts before anyone signs in and holds the drive NeOS is on,
  so it is not one that can be taken out. Graphics, legacy IDE and PS/2 are still inside the kernel ([SERVICES.md](SERVICES.md)) and
  have to become services before they can be modules.
* **The desktop's drivers are still carried in the system image.** One uses no memory of its own while it is out, but the image is not smaller.
* **No way yet to hand NeOS a driver package from a file.** The kernel takes one in while running, and the test does that with packages
  from the boot loader. Installing from files or the network is the open half of step 5.11.
* **Matching for the network and sound looks at the PCI class only**, not the subclass: a PC whose only network card is Wi-Fi loads
  the driver, which then finds no adapter it knows.
* **Devices are looked for once, at start.** A card plugged in later is not noticed.
* `mod_add` shares the static buffers of the signature code with TLS, so it must not run beside a TLS connection until those have a lock.
