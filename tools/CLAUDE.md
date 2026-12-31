# tools/

- `quiet.py`: run tests and builds with one line of output each. Use it for every run.
- `build*.sh`: one per image; the table in the top `CLAUDE.md` says which. Each carries its own list of sources, so a file that
  belongs to several images is added in several scripts.
- `gen*.py`: words and tables to P-Type (`gentext.py` the shell's, `genagents.py` the agents', `genvega.py` VEGA's, `genweb.py` the
  page engine's, `genlook.py`, `genstudio.py`, `gendesk.py`, `genupd.py`).
- `lineicons.py`: the line icons, as curves.
- `mk*.py`: images and packages (`mkiso_image.py`, `mkdisk.py`, `mkgrub.py`, `mkpkg.py`, `mkupdate.py`, `mkassets.py`).
- `shot.py`, `shotlib.py`, `make_app_shots.py`, `webshot.py`, `ppm2png.py`: screenshots from the simulator.
- `run.sh`, `run_a64.sh`: boot in QEMU by hand. `setup.sh`: what a fresh Debian or Ubuntu needs.
- `latemem.py`, `imgend.py`: parts of `build-os.sh`. The first takes the buffers named in `kernel/LATE` out of the image (they are
  taken at start-up, `kernel/late.p`); the second prints where the image ends in memory and stops the build above 384 MiB.
- `pcerr.sh LINE`: shows the kernel source around a line number the compiler reported for the joined kernel build.
