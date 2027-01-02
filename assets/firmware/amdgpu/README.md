# Firmware of AMD graphics chips

These files are AMD's, not part of NeOS's own source and not under its licence. `LICENSE.amdgpu` in this folder is theirs: they may be copied
and passed on, unchanged and in binary form only, with that text. They must not be taken apart.

| File | For |
|---|---|
| `renoir_ce.bin`, `renoir_pfp.bin`, `renoir_me.bin`, `renoir_mec.bin` | the front end that reads drawing commands |
| `renoir_rlc.bin` | the part that runs the graphics engine's clocks and power |

Chips: the graphics inside Ryzen 4000 and some Ryzen 5000 processors (Renoir, Lucienne: PCI 1002:1636 and 1002:164c). They come from the
linux-firmware collection (Ubuntu package linux-firmware-amd-graphics 20240318.git3b128b60-0ubuntu3.5). The chip checks their signature itself.
`gpu/amd/pack.py` puts them into the asset pack; `gpu/amd.p` hands them to the chip.
