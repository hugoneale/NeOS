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

## Soda Fluid

The background is an infinity knot and a ribbon of thick clear glass in a pale room, part filled with soda that runs round it, with
bubbles rising through it. Glass and room are as below (traced ray by ray, once); what moves is new.

**The soda** (`shell/soda.p`). Each tube is a closed channel of 512 cells holding how full it is and how much flows on. A step is the
shallow water equations in the form with local inertia (Bates, Horritt and Fewtrell 2010): the flow follows the slope of the surface,
the slope of the tube and a push that keeps it running, against friction that grows as the stream gets shallow. What leaves a cell
enters the next, so the amount is the same to the last bit; a tube that is nearly full pushes back harder, as in pipe flow, and never
overfills. There are 3 steps for a picture of the soda every 48 ms, and what is shown lies between the last two pictures.

**Its surface** is level in every cut of the tube, the way weight really points there (a table from `tools/bake_knot.py`). A look
that the bake kept passes through the room of the soda along a short straight way; how deep a place lies under a level surface
changes evenly along it, so the two ends of the way give the length inside the soda exactly, with no steps along it. Over that
length the soda takes green and blue from the light behind it about six times as fast as red (Beer-Lambert) and adds a little light
of its own.

**The bubbles.** Gas comes out at fixed places on the glass, as in a real glass, each sending a string of bubbles. A bubble rises in
the cut of the tube and up the tube where it climbs, faster the larger it is, is carried by the stream, wavers as it rises, joins
one it touches (volumes add), rests under the surface and bursts. It is drawn where the bent light shows that place: from the kept
ways NeOS works out once, for each cell along a tube, which pixel shows its middle and how far a step across it moves on the screen.

**Where it is not the real thing.** The optics are those of a tube filled with clear liquid: the kept ways cannot bend anew at a
surface that moves, so the soda's surface tints and catches light but does not refract. Along the tube the weight is taken much
weaker than across it; at true strength the soda would lie still in the two lowest bends. A bubble is a small picture of a ball of
gas, not a traced one. With a card the bubbles are laid over the floating glass and do not float with it.

Without a card: about 39 ms of processor time a frame on the empty desktop at 1920 x 1080 in the simulator (the lava before it: 41).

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
