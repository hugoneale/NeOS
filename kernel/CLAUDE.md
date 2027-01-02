# kernel/

One program, joined in the order of `kernel/PARTS`. `docs/KERNEL.md` explains the design. `kernel/a64/` is a separate, smaller
AArch64 kernel (`tools/build_a64.sh`, `docs/ARM64.md`).

| Job | Files | Test |
|---|---|---|
| Start-up, interrupts, CPUs | `boot.p main.p mbi.p idt.p pic.p apic.p tss.p smp.p panic.p trace.p scrlog.p` | `tests/test_kernel.py` |
| Memory | `pmm.p vm.p heap.p hwmem.p` | `tests/test_kernel.py` |
| Who may have how much memory (`docs/MEMORY.md`) | `budget.p`, `bud_none.p` (the kernel alone; the full image has `ai/model.p`) | `tests/test_kernel.py`, `tests/test_os_model.py` |
| Large buffers of the full image, taken at start-up | `late.p`, the list `LATE`, `tools/latemem.py` | `tests/test_iso.py`, `tests/test_install.py nvme --uefi` |
| Threads, capabilities, IPC | `sched.p cap.p ipc.p` | `tests/test_kernel.py` |
| Processes, system calls, windows for programs | `proc.p usrv.p umsg.p lend.p` (`docs/PROGRAMS.md`) | `tests/test_programs.py` |
| Drivers that learn | `smart.p` (the frame, built into a service, not the kernel), `svc/smartnet.p`, `svc/smartsnd.p`, `ktest13.p`, `p12_smart` in `ktest12.p` (`docs/SMART.md`) | `tests/test_smartdrv.py`, `tests/test_smartsnd.py` |
| Services and modules | `svc.p mod.p udev.p pkg.p` (`docs/SERVICES.md`, `docs/MODULES.md`) | `tests/test_services.py`, `tests/test_modules.py` |
| Disks | `blk.p blkdrv.p vblk.p ahci.p nvme.p ide.p` | `tests/test_storage.py`, `tests/test_slowdrive.py` |
| Sealed volume, file system | `vol.p volsrv.p nefs_blk.p nefs.p vfs.p settings.p` (`docs/STORAGE.md`) | `tests/test_storage.py` |
| Network | `nic.p virtio.p e1000.p rtl8139.p rtl8125.p net.p dhcp.p tcp.p ip6.p wifi.p` (`docs/NETWORK.md`) | `tests/test_net.py`, `tests/test_wifi.py` |
| Crypto, TLS, HTTPS | `sha.p sha1.p aes.p gcm.p aead.p curve25519.p ed25519.p bn.p pk.p x509.p tls.p https.p rng.p hwrng.p` | `tests/test_tls.py`, `tests/test_https.py` |
| USB | `xhci.p usb.p hid.p usbms.p input.p` (`docs/USB.md`) | `tests/test_usb.py`, `tests/test_usbdrive.py` |
| Trackpads and touch screens inside a laptop, its keys for the light | `i2crow.p i2cdev.p i2chid.p touch.p hotkey.p`, `svc/touch.p` (`docs/TOUCH.md`) | `tests/test_touch.py`, `tests/test_aml.py i2c keys`, `tests/test_laptop.py` |
| Sound | `hda.p ac97.p mixer.p chime.p` (`docs/AUDIO.md`) | `tests/test_audio.py`, `tests/test_sound.py` |
| ACPI, battery, power, TPM | `aml.p acpi.p battery.p power.p tpm.p` (`docs/POWER.md`) | `tests/test_aml.py`, `tests/test_battery.py`, `tests/test_power.py`, `tests/test_tpm.py` |
| PS/2, PCI | `ps2.p pci.p` | `tests/test_kernel.py` |

Things to know before changing anything:

- `ktest*.p`, `nettest.p`, `tlstest.p`, `audtest.p`, `wifitest.p` are boot self tests. A kernel command line switch picks them, and
  the Python test reads their lines from the serial port.
- `*cli.p` files (`netcli.p blkcli.p vfscli.p sndcli.p usbcli.p`) are the kernel's side of a service. In the full image the driver
  itself is not in the kernel: `tools/build-os.sh` filters it out and the service in `svc/` carries it. A driver change usually
  has to work in both places, so run the kernel test and the matching `tests/test_os_*.py`.
- `gen*.py` write tables and test vectors into `build/`. `strings_*.txt` are the kernel's words.
- `aml.p`, `battery.p` and `acpi.p` are compact P-Type.
- Anything that holds megabytes asks the budget first (`bud_take`, `docs/MEMORY.md`). `pmm_alloc` alone is for the kernel's own needs.
- A thread marked `T_GUARD` (`sched.p`) ends alone on a fault. Only for a thread that computes on memory of its own and takes no lock.
- A `static` of 1 MiB or more that starts as zeros does not stay in the full image: put its name in `kernel/LATE` (`NAME when asked` for one its owner takes and returns itself). The build
  (`tools/imgend.py`) stops when the image ends above 384 MiB in memory, because a UEFI PC with 512 MB would not start it.
  Not in that list: a buffer the boot loader fills (`DISK`), one the frame allocator needs (`PMB`), and, until that path has a
  test, one a graphics card reads by address (`gpu/exec.p`).
