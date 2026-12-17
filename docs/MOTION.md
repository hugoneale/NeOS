# How NeOS moves

Everything that changes on screen in NeOS is a motion written in **oP (Motion P-Type)**, the animation sister of P-Type
(`P-Type/docs/MOTION.md`). The choreography lives in one file, [`shell/motion.p`](../shell/motion.p), which the build expands to
core P (`p op shell/motion.p -o build/motion.p`) before the self-hosted compiler reads it.

| what | motion |
|---|---|
| NeSecure, NeBoot menu, Bedrock, terminal, shutdown: any change of full screen | cross-fade from the frame that was showing to the new one, 340 ms, `inout_sine` |
| NeOS start-up (lava lamp) to the desktop; setup to login to desktop | the same cross-fade |
| window opens | fades in over 180 ms and rises 30 px on a spring (stiffness 320, damping 26: a little overshoot) |
| window closes or minimises | fades and sinks 36 px over 170 ms (`in_cubic`); the window stays in the table until it is invisible |
| window restores | fades back in and rises on the same spring |
| snap, maximise, tile, restore size | the drawn rectangle chases the real one on a spring (260 / 32, no wobble) and keeps its velocity if you change your mind half way |
| window dragged by the pointer | follows exactly, no lag |
| Start / Spotlight | rises 24 px and fades in, sinks away on close |

**Time.** The host pushes the clock in with `mo_clock_set`: NeBoot reads the TSC once per loop (2^(NEOS_TS-5) cycles per millisecond,
so the recorder's slow-motion build slows the animations by the same factor); the Linux simulator counts 33 ms per tick, so a recording
is the same on every run.

**Cost.** A fade is a 64-bit blend of two frames, two pixels per word (about the cost of one `present`), and only while it runs. A
window fade only touches the window's own rectangle. NeBoot's partial-redraw scenes are never blended in place: the blend goes to the
display only. Under QEMU's software emulation a frame is slow, so NeBoot times its first blended frame and stretches the fade (up to
1.2 s) until it shows several frames; on real hardware or KVM it is 340 ms.

Tests: `tests/test_motion.py` (Linux simulator, 14 checks on real frames) and `tests/test_boot_motion.py` (QEMU).
