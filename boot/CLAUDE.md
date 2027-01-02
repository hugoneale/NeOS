# boot/

Two things live here: NeBoot, and the entry of the whole system.

| Job | Files | Test |
|---|---|---|
| Entry of the full image: kernel core up, then NeBoot and the desktop | `os.p` (`docs/INTEGRATION.md`) | `tests/test_os.py` |
| NeBoot screens: unlock, set password, boot menu | `main.p ui.p gfx.p cursor.p fwfb.p` (`docs/NEBOOT.md`) | `tests/test_neboot.py`, `tests/test_boot_motion.py` |
| Terminal mode (tiled terminals) | `term.p` | `tests/test_neboot.py` |
| NeSecure: password hash and drive encryption | `argon2.p crypto.p` (`docs/SECURITY.md`) | `tests/test_argon2.py`, `tests/test_wipe.py`, `tests/test_recovery.py` |
| Updates and the trial start | `upd.p` | `tests/test_update.py`, `tests/test_slots.py` |
| Paired devices, network side | `link.p` (panel side is `apps/link.p`) | `tests/test_devices.py` |
| `fetch` in the Terminal | `web.p webtext.p tlsio.p` | `tests/test_os_fetch.py` |
| Time: how long a millisecond is (`docs/KERNEL.md`, "Time") | `clock.p`, `kernel/pmt.p` | `tests/test_clock.py` |
| Hardware layer, keys | `hw.p set2.p blkglue.p` | |
| Keyboard layouts | `keys.py` (`docs/KEYS.md`) | `tests/test_keys.py` |

`standalone*.p`, `blkstub.p` and `gpu/none.p` are for NeBoot built by itself (`tools/build-boot.sh`), with no kernel under it.
`hw.p` holds the first statics of the image, and their order matters: `tools/build-os.sh` says why.
`main.p` is 49 KB: search it, do not read it whole. Texts come from `gentexts.py`.
