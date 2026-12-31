# How NeOS moves

Everything that changes on screen in NeOS is a motion written in **oP (Motion P-Type)**, the animation sister of P-Type
(`P-Type/docs/MOTION.md`). The choreography lives in one file, [`shell/motion.p`](../shell/motion.p), which the build expands to
core P (`p op shell/motion.p -o build/motion.p`) before the self-hosted compiler reads it.

| what | motion |
|---|---|
| NeSecure, NeBoot menu, Bedrock, terminal, shutdown: any change of full screen | cross-fade from the frame that was showing to the new one, 340 ms, `inout_sine` |
| setup to sign-in to desktop | the same cross-fade for what leaves; what arrives is a film (below) |
| window opens | fades in over 180 ms and rises 30 px on a spring (stiffness 320, damping 26: a little overshoot) |
| window closes or minimises | fades and sinks 36 px over 170 ms (`in_cubic`); the window stays in the table until it is invisible |
| window restores | fades back in and rises on the same spring |
| snap, maximise, tile, restore size | the drawn rectangle chases the real one on a spring (260 / 32, no wobble) and keeps its velocity if you change your mind half way |
| window dragged by the pointer | follows exactly, no lag |
| Start | the bottom bar grows into it on a spring (420 / 38) and goes back in 170 ms; what is in it stands still and is uncovered |
| the search line, when something is typed | reaches out over the apps beside it on a spring (420 / 40) |
| sign-in, from rest to the password | on a spring (260 / 32): the clock and the tiles rise 40 px and are gone by half way, the picture and the field rise 30 px into place while the wallpaper goes out of focus |

## Arriving and leaving

Start-up, sign in, lock, shut down and restart are each one short film, written in [`shell/flow.p`](../shell/flow.p). They play
over the live background, which never stops or cuts, and each ends on exactly the frame the shell draws without it. Every value
is a plain function of the time since the film began, on the motion clock. Times in seconds; they are the cue points of the
sounds (docs/AUDIO.md), and each film asks for its sound at its time 0.

| film | what happens |
|---|---|
| start-up (5.4 s, sound 1) | 0 dark. 0 to 1.2 the room comes out of the dark to a third of its light. 1.2 a glass plate with the NeOS mark lands in the middle. 1.2 to 3.5 the light runs in along the glass from the left. 3.9 the plate fades. 4.2 the sign-in screen (or first-time setup) glides in: the panel first, settling from the right with a little overshoot, the clock and the crew a moment later from the left. NeBoot hands the screen to the shell at once and the shell plays this; the old lava-lamp start-up is no longer shown |
| sign in (1.2 s, sound 2) | the sign-in screen fades away (the cross-fade); from 0.1 the two bars fade in and settle 10 px into place; from 0.25 the windows rise 44 px with a little overshoot, each 70 ms after the one before |
| lock, log out, auto-lock (1.3 s, sound 3) | windows sink 36 px and fade, the bars leave; at 0.26 the sign-in screen starts to arrive as after start-up |
| shut down (4.5 s, sound 4) and restart (3.5 s, sound 5) | from 0.1 windows sink one after another, from 0.3 the bars leave (on the sign-in screen: the panel and the clock); 0.5 a plate says "Shutting down" or "Restarting"; the room dims a little; 1.6 to 3.0 the dark runs along the glass from the left; the plate goes last; black, no pointer. Only at 4.5 s (3.5 s) is the host asked for the power through `G_POWER`, so the sound can end; the host then shows no screen of its own |

With the strip's fluid engine joined, the soda itself comes and goes ([`shell/pour.p`](../shell/pour.p)): at start-up the glass is
empty and the soda runs in from the left between 1.5 and 3.9 s, just behind the light; at the end it runs out between 0.5 and
2.4 s. What is not in the glass waits in a reserve and is let in place by place, and what is in the glass flows by its own rules,
so the amount of soda stays the same.

"Reduce motion" runs the motion clock twelve times as fast, so each film is over almost at once. A film draws groups of things
at one strength with the same kept-rectangle blend a window fade uses, and the light as plain veils, so it runs with and without
a graphics card. It knows nothing of how the background is drawn.

**Time.** The host pushes the clock in with `mo_clock_set`: NeBoot reads the TSC once per loop (2^(NEOS_TS-5) cycles per millisecond,
so the recorder's slow-motion build slows the animations by the same factor); the Linux simulator counts 33 ms per tick, so a recording
is the same on every run.

**Cost.** A fade is a 64-bit blend of two frames, two pixels per word (about the cost of one `present`), and only while it runs. A
window fade only touches the window's own rectangle. NeBoot's partial-redraw scenes are never blended in place: the blend goes to the
display only. Under QEMU's software emulation a frame is slow, so NeBoot times its first blended frame and stretches the fade (up to
1.2 s) until it shows several frames; on real hardware or KVM it is 340 ms.

Tests: `tests/test_motion.py` and `tests/test_flow.py` (Linux simulator, on real frames; the simulator's `B` begins start-up) and
`tests/test_boot_motion.py` (QEMU).
