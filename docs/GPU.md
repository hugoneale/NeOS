# Drawing with the graphics card

The desktop is drawn by the graphics card when NeOS has a driver for it, and by the processor otherwise. Both ways run
the same shell code and show the same picture.

## What works where

| Where NeOS runs | Who draws | Checked how |
|---|---|---|
| QEMU, GNOME Boxes or virt-manager with a **virtio 3D** card | the card | every test run (`tests/test_gpu.py`), on software OpenGL |
| **VirtualBox** with the VMSVGA controller and 3D acceleration on | the card | on a stand-in card made from the rules in VirtualBox's source (`tests/svga`); **not yet in VirtualBox itself** |
| VMware Workstation or Player with 3D acceleration on | meant to be the card (the same driver) | **not checked** |
| Any other virtual screen (std VGA, QXL, VBoxVGA, 3D off) | the processor | every test run |
| **A real PC**, whatever the card (NVIDIA, AMD, Intel) | the processor | there is no driver for real graphics chips |

NVIDIA, AMD and Intel chips each need a driver of their own, with memory management, firmware (signed by the maker, for
current NVIDIA and AMD chips) and a shader compiler for the chip. None of that is in NeOS.

Settings for each virtual machine: [RUN-IN-VM.md](RUN-IN-VM.md).

## How it works

1. **The shell draws as always** (`fx_fill`, text, icons, glass ...). When a card is in use, each of these functions notes
   a *quad* instead of touching pixels: 16 whole numbers saying what, where and in which colour (`gpu/draw.p`).
2. **`gpu/exec.p`** turns the list into passes: background, runs of quads, and for every glass panel a small blurred copy
   of what is behind it.
3. **A driver** sends the passes to the card: `gpu/virgl.p` (virtio-gpu 3D) or `gpu/svga.p` (VMware SVGA3D, which
   VirtualBox speaks too).
4. **The shaders** are written once, in Python (`gpu/shaders.py`, language in `gpu/shader_ir.py`). The build turns them into
   TGSI text for the first driver and DirectX 10 (SM 4.0) tokens for the second.

If a card turns a command down, or does not answer for ten seconds, NeOS goes back to the processor and the desktop stays up.

To add something to draw: one function in the shell that draws all of it, and at its top `if gq_on() != 0`, a function
of `gpu/draw.p` that notes the quad, `ret`. Then a kind for it in the `quad` shader. Never write to the frame buffer
outside such a function, because the card would not know.

## The lava lamp

The background of the Lava plasma theme is a glass infinity knot with lava moving inside. The glass is traced ahead of time by
`tools/bake_knot.py` (run it only to change the shape or the light; the result is `assets/knot.bin`). Besides the picture of
the glass, the file says for every pixel where in the tube the eye looks and how much lava lies in the way. NeOS moves eight
blobs of lava along the tube and works out only their colour, live: at half size with a card, at a quarter without one
(`shell/lava.p`). Light mode shows the same picture: its panels are frosted enough for dark text.
