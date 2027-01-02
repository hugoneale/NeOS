# tests/

One script per check; the first lines of each say what it proves. Run them with `tools/quiet.py` and read `build/logs/<name>.log`
only when one fails, with `grep`, not whole.

- No virtual machine, seconds: anything on the simulator or built as a Linux program. `test_touch test_fkeys test_apps test_settings test_windows test_ux test_controls
  test_keyboard test_line test_clips test_drag test_privacy test_emoji test_snip test_shot test_layout test_contrast test_frame test_motion test_scene test_fluid test_engram test_contracts test_look_words test_lineicons test_menus test_tabs test_session test_session_apps test_session_web test_change
  test_vfs test_pic test_web test_js test_page test_browserbar test_forms test_av test_keep test_gz test_aml test_argon2 test_agents test_agent_model test_sound_files test_backup test_backup_app test_organise test_sorting`, and `test_shell.sh`.
- Everything else boots QEMU. The kernel alone, a minute or so each: `test_kernel test_storage test_net test_usb test_tls
  test_https test_audio test_services test_modules`.
- Whole system in QEMU, slow: every `test_os_*.py`, `test_tabs_os.py`, and `test_os.py`. `test_os_model.py` builds an image with a small model
  of its own (`build/neos-os-model.bin`) and puts `build/neos-os.bin` back as it was.
- The disc, slowest (needs `tools/build-iso.sh` and GRUB tools): `test_iso test_install test_signed test_slots test_repair
  test_update test_tpm test_realpc test_latency test_rules`.

`qemu_driver.py` is the shared helper for driving QEMU. `neos_run.py` runs one program of NeOS (`build/prog/<name>.bin`) on this machine, with
the test as its desktop: use it for a window that is a program, before any test that boots. `*_main.p`, `*_host.p` and `vfs_walk.p` are the few lines of P-Type that
wrap a source file into a Linux test program. `data/`, `vectors/`, `aml/`, `web/` and `svga/` are test data: do not read them.
A new test also needs a line in `.github/workflows/test.yml`: a test no group runs goes stale without anyone noticing, as
`test_windows.py` did when Getting Started moved to the middle of the screen. Only these are outside the groups, each for a reason:
`test_iso_model.py` and `test_agent_model.py` with `AI_MODEL` set (they need the language model's file, which is not in the
repository), `test_kernel_a64.py` (the AArch64 kernel, `docs/ARM64.md`), and `test_boot.sh` (a wrapper of `test_kernel.py`).
