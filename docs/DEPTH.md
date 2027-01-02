# Depth: the desktop as a space

The desktop is not a flat picture. From back to front it has the lamp (glass with lava inside), the windows, the panels and bars, and
the pointer. Each has a height, light falls on all of them from one place, and the dear parts are drawn only as often and as well as
anyone can see. This page says what is real, what stands in for the real thing, and what is still to come.

The code is `shell/scene.p`. `tests/test_scene.py` checks every rule on this page.

## What is ray traced, and what is not

| Part | How it is made | Is it ray tracing? |
|---|---|---|
| The glass of the lamp | A ray for every pixel is bent where it enters and leaves, thrown back inside where the angle is too flat, and loses colour over its way (`gpu/logo.py`). With a card: 16 rays a pixel, in the first two seconds. Without one: the same rays, made when NeOS is built and kept on the disc at 1920 x 1080 | **Yes**, once. The glass and the eye stand still, so the ways are kept |
| The soda inside it | A stream with a free surface, worked out as it goes (shallow water equations, `shell/soda.p`). Each frame, every kept way is cut by the surface as it is now | **Yes, along kept ways.** New light every frame, no new rays |
| Shadows of windows | From each window's height (below). Soft, never traced | No |
| Light of the lava on windows, reflections of windows in the glass | Not there yet. They will be a blurred bright copy of the lava (glow) and never true light paths | No |

**Rays traced afresh in every frame are not feasible in NeOS today, and this is why.** NeOS has no driver for a real graphics chip
(see [GPU.md](GPU.md)): on a real PC and in most virtual machines the processor draws, in whole numbers, and a ray for each of two
million pixels with its bounces takes seconds, not a sixtieth of one. The cards of virtual machines that NeOS can drive (virtio 3D, VMware SVGA) offer
ordinary shaders and no ray tracing hardware; behind them is often the host's processor again. So NeOS traces what stands still once
and keeps it, and works out anew only what moves. The picture is the same one a full trace would give for a lamp that stands still.

## Only what is seen

The lamp costs about half of a frame on a machine without a card. `sc_due` decides in every frame whether a new picture of it is
worked out. If not, the last one is laid back (a copy, about a twentieth of the cost) as it is.

A new picture is due when the last one is older than the longest of these:

| Why | Time between two pictures |
|---|---|
| The level the machine holds (below): 3, 2, 1, 0 | 30, 66, 133, 400 ms |
| No lamp in plain sight: all of it lies behind the frosted glass of windows that have come to rest | 250 ms |
| A window is in the hand | 96 ms |

and at once when the lamp comes back into sight, when the screen changes size, or when the clock was set back.

*In plain sight* is worked out on a grid of 60 x 270 cells: where the glass is (from `assets/knot.bin`, with the 32 pixels it may
float), less the cells wholly under a window that is fully shown and has stopped moving. A window that moves, fades or is held hides
nothing. Less than a sixty-fourth of the lamp left over counts as hidden.

A clock that stands still (the lava is switched off, or a test holds it) gets the finished picture once and then only copies.

With a card the same answer decides whether the card walks the lava again (`gx_lamp` in `gpu/exec.p`); the floating is one cheap pass
and goes on in every frame.

Not done yet: skipping the part of the lamp under a window that covers only some of it, and drawing nothing at all under a window
that lets nothing through.

## A level the machine can hold

`sc_feed` hears how long every frame took, in real milliseconds (`ms_cycles` in `boot/hw.p` measures the processor's counter against
the timer chip once). It keeps a running mean.

- Over 34 ms for 24 frames in a row: one level down.
- Under 22 ms for 240 frames in a row: one level up.
- A level that was given back and is lost again within 600 frames is next tried after twice as long, up to 15360 frames. A machine
  that cannot hold a level stops trying, and the desktop does not waver.

A slow machine gets a calmer lamp, never a slower desktop. `sc_pin(level)` sets the level by hand and `sc_pin(0 - 1)` gives the
choice back; Settings will get this as three choices (full, light, still).

## When nothing needs drawing

Until NeOS 0.16.0 the desktop drew the whole screen in every round of its loop, so one processor was at 100% for as long as NeOS was on.
Now `rs_want` (`shell/scene.p`) says each round whether a picture is wanted, and a round without one ends in a rest: the processor
halts until the next tick, a key, the pointer or a program that asks for something (`host_nap`, `boot/os.p`).

| Last key or movement | A picture every | At most this share of the time |
|---|---|---|
| a key, a button or the wheel under 1.5 seconds ago, the pointer with a button held, or the pointer just come onto another control | 16 ms | all of it, on a slow machine |
| the pointer moved under 3 seconds ago | 50 ms; the pointer itself is laid over the picture and is quicker | a half |
| up to 20 seconds | 100 ms | a third |
| up to 2 minutes | 200 ms | a quarter |
| longer | 500 ms, and the soda stands still | a tenth |

A program that draws is shown at once, so a film keeps its speed. A game that fills the screen has every picture. Where a graphics card
draws, only the 16 ms hold. Test: `tests/test_os_rest.py`.

## Only what changed

Until NeOS 0.17.0 every picture was painted whole, though most change a hundredth of the screen. Now the processor paints only the parts
that are another than in the last picture (`shell/part.p`). With a graphics card nothing is different: the card paints all of it.

1. **The shell draws as always**, and each drawing function notes what it was asked instead of touching pixels, as it does for a card.
2. **The screen is cut into tiles of 32 pixels.** Each tile keeps one number of 64 bits, made from every drawing that touches it, in
   order, with its place, its colour and everything else it depends on. Glass also takes the numbers of the tiles round it, because its
   blur reaches 31 pixels, and the place of the pointer where its edge shines.
3. **A tile whose number is the one of the last picture is left alone.** In the others all drawings are painted again, cut to those tiles.
   Under glass the tiles beside them are painted too, as far up as the glass, and get their finished pixels back.
4. Only rows with a painted tile are compared with the screen and sent to it.

The wallpaper is kept apart, with a count for each tile of how often it changed. The soda writes into it and only the tiles it moved in count.

The result is the same to the bit. `tests/test_part.py` draws several hundred pictures both ways (windows, menus, themes, and random
clicks and keys) and compares every pixel. In the simulator `~ 0` paints everything whole, `~ 2` paints the last picture once more from
its list and counts the pixels that differ.

For whoever adds to the desktop:

- A new function that writes pixels notes itself (`rp_new`, `rp_arg`, `rp_seal`) and is painted from `rp_cut`, inside the clip (`clx`, `cly`),
  or from `rp_whole` when it cannot be cut.
- Everything the pixels depend on is an argument, or a count that grows when it changes: the serial of a picture, `rp_other` for small
  pictures and painted backgrounds, `gq_forget` for sheets of letters.
- Code outside the desktop that writes into `FB` calls `rp_spoil`, and the next picture is painted whole.
- Code that reads `FB` while the desktop is drawn asks `rp_show` first (`shell/ground.p` does).

## How high things float

| Level | What |
|---|---|
| 1 | a card on a sheet |
| 2 | a window at rest |
| 3 | the window in use, a panel |
| 4 | a menu, the app drawer, a dialogue |
| 5 | a window in the hand |

A window moves between 2, 3 and 5 on a spring (`sc_lift`), so picking one up visibly lifts it off the ones beneath. `raise_at` in
`shell/draw2.p` makes the shadows for any height in between: the wide soft shadow falls further, spreads and darkens with the height, and
the tight dark one at the edge fades as the window leaves the ground. Both drawing paths use the shadow they already had, so the
picture is the same with and without a card.

## What it costs and saves

Measured in the simulator at 1920 x 1080, processor time for a frame, before and after. The machine was a shared one, so read
them as about:

| Case | Before | After |
|---|---|---|
| Desktop at rest | 41 ms | 41 ms |
| A window being dragged | 50 ms | 42 ms |
| A window that fills the screen | 77 ms | 60 ms |
| Level 0 (a machine that cannot keep up), at rest | 41 ms | about 22 ms |

## Next

1. The lava as glowing liquid: colour from heat (Planck's law at three wavelengths), a tone curve, and glow as a blurred bright copy.
2. The look of the final mockups: the tube, its studio light and the floor under it.
3. Skip what a solid window covers altogether, and keep finished window surfaces between frames.
4. The three choices in Settings, and the numbers of this page in System Monitor.
