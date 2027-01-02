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
| A real PC with a **Ryzen 4000 or 5000 processor's graphics** (Renoir, Lucienne) | the processor; the card once the driver is switched on | the driver draws the desktop on a stand-in for the chip (`tests/amd`), **not yet on a real one**: under Linux a real one drew most of a recorded picture right, and lost what went into two buffers: [GPU-AMD.md](GPU-AMD.md) |
| A real PC with an **Intel processor's graphics** of 2015 to 2020 | the processor | a driver is written and switched off, **not tried on anything**: [GPU-INTEL.md](GPU-INTEL.md) |
| Any other real PC (NVIDIA, newer Intel, other AMD) | the processor | no driver; the plan is in [GPU-AMD.md](GPU-AMD.md) |

Settings for each virtual machine: [RUN-IN-VM.md](RUN-IN-VM.md).

## How it works

1. **The shell draws as always** (`fx_fill`, text, icons, glass ...). When a card is in use, each of these functions notes
   a *quad* instead of touching pixels: 16 whole numbers saying what, where and in which colour (`gpu/draw.p`).
2. **`gpu/exec.p`** turns the list into passes: background, runs of quads, and for every glass panel a small blurred copy
   of what is behind it.
3. **A driver** sends the passes to the card: `gpu/virgl.p` (virtio-gpu 3D), `gpu/svga.p` (VMware SVGA3D, which
   VirtualBox speaks too), `gpu/amd.p` or `gpu/intel.p`.
4. **The shaders** are written once, in Python (`gpu/shaders.py`, language in `gpu/shader_ir.py`). The build turns them into
   TGSI text for the first driver and DirectX 10 (SM 4.0) tokens for the second. For AMD and Intel chips they are compiled
   ahead of time with Mesa, and the result is in the repository (`gpu/amd`, `gpu/intel`).

If a card turns a command down, or does not answer for ten seconds, NeOS goes back to the processor and the desktop stays up.

To add something to draw: one function in the shell that draws all of it, and at its top `if gq_on() != 0`, a function
of `gpu/draw.p` that notes the quad, `ret`. Then a kind for it in the `quad` shader. Never write to the frame buffer
outside such a function, because the card would not know.

## Soda Fluid

The background is one strip of thick clear glass, twisted from the left of the screen to the right, standing still in a pale room. It
is part filled with soda that runs through it.

**The glass** is path traced once, off line, in Blender's Cycles (`tools/soda3d/glass.py`), three ways: with air in it, full of
clear soda, and full of soda that lets no light through, which is the light that reaches the eye without passing through soda.
`tools/bake_knot.py` puts the three in `assets/knot.bin`, in the light of the room NeOS draws. The bake's own tracer
(`gpu/logo.py`) still says, for every second pixel, where its look passes through the room of the soda: the ways.

**The soda** (`shell/soda.p`, `sd_wide`). The strip's soda is 512 x 32 columns that stand upright in every cut of the strip, side by
side across it, each on its own piece of the glass floor. A step is the shallow water equations in the form with local inertia
(Bates, Horritt and Fewtrell 2010), along the strip and across it: the flow follows the slope of the surface, the slope of the
strip and a pump that does not push evenly, against friction that grows as the stream gets shallow. So the soda sloshes from side to
side and waves run both ways. What leaves a column enters the next, so the
amount is the same to the last bit; a column under the glass roof pushes back harder, as in pipe flow. One step for a picture of the
soda every 48 ms, and what is shown lies between the last two pictures.

**Drawing it** (`shell/lava.p`). At four places along each way the height of the column there, less the place's own height, says
how far under the surface it lies; straight between them, that gives the length of the way inside the soda. Where the way meets no
soda the pixel is the glass with air in it. Where it does, it is the light that never passes through soda, plus the light that does,
less what the soda holds back over that length (Beer and Lambert), plus a little light of the soda's own. `lv_tint(colour, strength)`
sets what the soda holds back: its brightest part passes almost freely, the others the less the weaker they are in the colour.

Four things make it read as a liquid and not as paint. The dye is strong (strength 420), so thin soda is pale and deep soda is a
full red. The room's light enters through the surface, so soda just under it sends on more light than soda far below (`own` in
`lv_at`): the body has a top and a depth. Where the surface meets the glass a fine bright line runs along it (`LV_RIM`), brighter on
the nearer wall. And the edge of the soda is soft over a small height (`LV_SOFT`), and the lit picture is mixed with the pixels
around it, twice as widely where the glass breaks the view (`lv_soft`): the baked ways are rough there, and without this the soda's
outline looked torn.

**No bubbles.** The soda had bubbles of gas rising in it. They are taken out: drawn this small they did not look real, and they made
the picture restless. The soda is still, clear liquid, and what moves is its surface.

**At night.** The asset holds a second traced set (`tools/soda3d/glass_night`, `NIGHT=1 BACK=10` in `render.py`): the same glass in a
dark room under cool lamps, with one lamp behind the strip that the camera does not see, so the soda glows where the light passes
through it. `lv_night(1)` picks it (word 15 of `LVC`); `lv_still` sees the change, unpacks parts 10 to 12 of `knot.bin` in place
of 2, 3 and 9 and lays the dark wall, and the next frame is drawn again in full. The soda's own light is taken weaker at night.
The asset's head now holds 16 places, and the asset is 5.2 MB (was 2.7 MB).

**With a card** the processor still lights the strip, and the card shows that picture (`GT_STRIP`): both draw the same.

**The target, and where the live picture is not the real thing.** `tools/soda3d` holds a full 3D solver for the same strip (`soda.c`:
FLIP on a staggered grid, 455,000 parts of soda, pressure by conjugate gradients, bubbles as bodies of gas) and the Blender scene
that path traces its result (`render.py`): about 0.4 s a step and 30 s a picture, far from live. One step of it at live size
takes 36 ms on one core, so it does not run on the desktop. Against it the live picture is simpler in these ways. The soda's moving
surface does not bend the light: a pixel is either the glass with air or the glass full of soda, mixed where the soda is thin. The
soda is a layer with a height in each column: it cannot fold over, splash or let go of drops. Along the strip the weight is taken
much weaker than across it, and the waves run slower than in a real glass of this size.

Without a card: about 39 ms of processor time a frame on the empty desktop at 1920 x 1080 in the simulator.

## The lava lamp

The liquid drawn in the glass is now the soda above. `shell/fluid.p`, the lava described here, is still built and tested but no
longer shown; glass, floating and the split between card and processor are as written.

The background of the Lava plasma theme is an infinity knot and a ribbon of clear glass with lava moving inside. Nothing of it
is a film or a drawn animation: the glass is followed ray by ray, and the lava is a liquid that is worked out as it goes.

**The lava** (`shell/fluid.p`). Each tube is a closed channel of 512 x 32 cells with two liquids that do not mix. Heat goes in
at the lowest places and leaves at the highest; hot lava becomes lighter than the clear liquid. Every step works out:

| What | How |
|---|---|
| weight and buoyancy | along the tube as the glass really lies in space; warm lava rises, cold lava sinks |
| surface tension | a Cahn-Hilliard field: drops round off, join and pinch off, and the amount of lava stays the same to the last bit |
| flow | slow, thick flow between walls, kept as a stream function, so that it squeezes nothing |
| heat | carried with the flow, and spreading |

It is all whole numbers in P-Type, on the processor, with or without a card. A step of both tubes takes about 3 ms on a
processor of 2020 and there are at most 20 a second, spread over several pictures. A slower machine gets slower lava, not a
slower desktop. The pictures between two steps are blended. `tests/test_fluid.py` lets it run for ten minutes of desktop time.

**It evolves.** The current along each tube swells and fades (`FL_TP`) and the warm places grow hotter and cooler in turn, a wave that
wanders along the tube (`FL_TH`), so the lava keeps breaking up and joining in new ways. Two seconds change about a quarter of the picture.

**It floats.** Glass and lava hang in a thick liquid themselves: three long waves run through the finished picture and the whole turns a
little, each at its own pace (`lv_sway` in `shell/lava.p`, `sway` in `gpu/logo.py`; the numbers in both must be the same). No place moves
more than 32 pixels, and the edges of the screen stand still. The card reads between pixels with a cubic, the processor with a mix of four.

**The glass** (`gpu/logo.py`). The shapes are formulas, so they are as sharp as the screen. A ray is bent where it enters
and leaves, thrown back inside where the angle is too flat, and loses colour over its way. The glass and the camera stand
still, so with a card this is done once, at the screen's own size: one ray for every pixel in the first picture, then 15
more for each, an eighth of the screen a frame (3 more on a slow card). What is kept: the light in front of the lava, the
light behind it, and the way each pixel looks through the lava in up to two tubes. For every picture the card then walks these
ways through the lava as it is now and lights it.

**Without a card** the glass comes from `assets/knot.bin`, at 1920 x 1080, made by the same shader (`tools/bake_knot.py`), and
the processor lights the same lava along the way of every second pixel across and down, half of them in each picture
(`shell/lava.p`), and lays them over the glass in the next; the floating goes on in each. Where neighbouring ways break off from each other their light is mixed, so that edges stay smooth. The file also holds what the engine needs:
how the tubes lie, where they are warmed, and a first moment of the lava. Run the tool after a change of the shape, the light
or the heat.

With a card the kept pictures take about 115 MB of the card's memory at 1920 x 1080.
