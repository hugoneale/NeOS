# Depth: the desktop as a space

The desktop is not a flat picture. From back to front it has the lamp (glass with lava inside), the windows, the panels and bars, and
the pointer. Each has a height, light falls on all of them from one place, and the dear parts are drawn only as often and as well as
anyone can see. This page says what is real, what stands in for the real thing, and what is still to come.

The code is `shell/scene.p`. `tests/test_scene.py` checks every rule on this page.

## What is ray traced, and what is not

| Part | How it is made | Is it ray tracing? |
|---|---|---|
| The glass of the lamp | A ray for every pixel is bent where it enters and leaves, thrown back inside where the angle is too flat, and loses colour over its way (`gpu/logo.py`). With a card: 16 rays a pixel, in the first two seconds. Without one: the same rays, made when NeOS is built and kept on the disc at 1920 x 1080 | **Yes**, once. The glass and the eye stand still, so the ways are kept |
| The lava inside it | A liquid that is worked out as it goes: buoyancy, surface tension, thick flow, heat (`shell/fluid.p`). Each frame, every kept way is walked through the lava as it is now | **Yes, along kept ways.** New light every frame, no new rays |
| Shadows of windows | From each window's height (below). Soft, never traced | No |
| Light of the lava on windows, reflections of windows in the glass | Not there yet. They will be a blurred bright copy of the lava (glow) and never true light paths | No |

**Rays traced afresh in every frame are not feasible in NeOS today, and this is why.** NeOS has no driver for a real graphics chip
(see [GPU.md](GPU.md)): on a real PC and in most virtual machines the processor draws, in whole numbers, and a ray for each of two
million pixels with its bounces takes seconds, not a sixtieth of one. The cards of virtual machines that NeOS can drive (virtio 3D, VMware SVGA) offer
ordinary shaders and no ray tracing hardware; behind them is often the host's processor again. So NeOS traces what stands still once
and keeps it, and works out anew only what moves. The picture is the same one a full trace would give for a lamp that stands still.

## Only what is seen

The lamp costs about half of a frame on a machine without a card. `sc_due` decides in every frame whether a new picture of it is
worked out. If not, the last one is laid back (a copy, about a twentieth of the cost) and only the bubbles move.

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

## The plasma globe

The desktop of the plasma look shows a plasma globe (`shell/globe.p`): a hollow glass ball with an electrode on a glass stem, and
streamers from the electrode to the glass. The boot and installer screens keep the lamp with lava.

| Part | How it is worked out | Ray traced? |
|---|---|---|
| Glass, electrode, stem, stand, floor, reflections | Traced once when NeOS is built (`tools/bake_globe.py`, the scene in `tools/globe/still.html`): refraction at index 1.5 through a wall 0.045 thick, Fresnel reflection, loss of colour along the way. Kept in `assets/globe.bin` (0.36 MB): a small picture for the soft floor and the sharp pixels of the globe itself | **Yes**, once. Nothing in it moves |
| Streamers | 22 threads of light, some forked. A thread glows as a Gaussian around its middle line; the light along a line of sight through such a thread is again a Gaussian across it, brighter by true length over seen length. That sum is exact, so the threads are drawn as soft lines with no rays at all | No rays needed: the integral has a closed form |
| Light through the glass | Each pixel of streamer light is dimmed by what the glass lets through at that distance from the middle (Fresnel on both faces, loss in the wall), from a table made with the still part | Along kept ways |
| Glow | The streamer light at a quarter of the size, blurred three times with a box, added in linear light, then one tone curve (ACES) and gamma for everything | No |

Where the feet stand on the glass is simulated: they push each other apart, drift upwards as warm gas does, are pulled towards the
pointer when it rests on the bare glass, waver, and strike anew after a few seconds or when they wander too low.

All light is summed in linear units (262144 is 1.0) in whole numbers. The globe uses the same `sc_due` as the lamp: the same four
levels, the slower pace while a window is dragged or the glass is covered, and a still picture when the clock stands. With a card the
processor still works out the streamers and hands the card only the square that changed. Cost without a card, 1920 x 1080, processor
time for a frame in the simulator: 46 ms on the empty desktop (the lamp: 41), 61 with Files open, 64 behind a full-screen window.

Not done yet: streamer colours from the look, the globe's light on windows, and streamers worked out on the card itself.

## A level the machine can hold

`sc_feed` hears how long every frame took, in real milliseconds (`ms_cycles` in `boot/hw.p` measures the processor's counter against
the timer chip once). It keeps a running mean.

- Over 34 ms for 24 frames in a row: one level down.
- Under 22 ms for 240 frames in a row: one level up.
- A level that was given back and is lost again within 600 frames is next tried after twice as long, up to 15360 frames. A machine
  that cannot hold a level stops trying, and the desktop does not waver.

A slow machine gets a calmer lamp, never a slower desktop. `sc_pin(level)` sets the level by hand and `sc_pin(0 - 1)` gives the
choice back; Settings will get this as three choices (full, light, still).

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
