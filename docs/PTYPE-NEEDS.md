# What NeOS needs from P-Type

Found while building K0. Each item becomes a change in P-Language, with tests there.

1. String literals in `pc` (core P-Type has none; K0 packs bytes into integers by hand, see `msg_*` in `kernel/kernel.p`). Needs the preprocessor ported into `pc`.
2. Interrupt handlers: an `iret` function form and an IDT helper (K1).
3. `pc` support for `static` data larger than the stack-set buffers, and `struct`/`enum`/`table` sugar (currently Python front end only).
4. Memory above 4 GiB (page tables beyond the identity-mapped first 4 GiB) for K2.
5. Optimiser in `pc` for hot paths (renderer).

## Found while building NeBoot and NeSecure

6. A function takes at most 6 argument slots and a `buf` costs two, so `fn f fb:buf a b c d e` is refused (`pc` error 26). NeBoot works round it by reading the frame buffer from a `static` inside each function. Either raise the limit or allow spilling arguments to the stack.
7. A variable first assigned inside an `if` or `else` block does not exist after it (`pc` error 4, reported on the line that later uses it). Declare it before the block. A clearer message, or function-level scope, would save time.
8. No string literals (see 1). `boot/gentexts.py` packs every string into `st64` stores and also emits the SHA-256 constants and the keyboard maps.
9. The self-hosted `pc` runs about 20 to 50 times slower than the optimising toolchain on pixel loops under QEMU's software emulation, so NeBoot caches the glass scene and redraws only small rectangles. Porting the optimiser into `pc` (5) would remove that workaround.
10. Parameter names that are operation names (`sub`, `add`, ...) are silently treated as the operation.
11. The self-hosted `pc` does not know `sext8/16/32` or `zext8/16/32` (error 55), although the language reference lists them. NeBoot uses `shl 48` then `sar 48`.
12. `pc` error codes are bare numbers (26, 4, 34, 43, 55). A one-line message per code ("missing !hw capability", "unknown operation") would make the self-hosted compiler much quicker to use.
13. `lib/fx.p` names: `FX_RAD` is the material blur radius and `FX_RR` the corner radius. Reading `FX_RAD` as the corner radius made a skipped-interior loop write past the frame buffer. Clearer names, or a `fx_rect_get` helper, would prevent that.
14. Binary assets have no language support: NeBoot packs fonts and images into a hash-checked pack on the drive and reads it into a `static`. An `embed "file"` form that puts bytes into the image would remove the extra drive area for small assets.
15. (shell) Function calls are limited to 6 parameter slots, so style/state has to go through globals (see `sty` in `shell/ui.p`). A struct/record argument form would fix this.
16. (shell) The 5x7 built-in font has no lowercase `x` and no real anti-aliased type; the shell needs the high-resolution font from the asset pack (NeBoot thread).
17. (fixed in P-Type, with the oP PR) `lib/fx.p` panels were limited to about one million pixels including the blur margin (4 MiB buffers), so a maximised or half-screen window trapped in the renderer. The buffers are 10 MiB now.
18. (oP) `ms_now`-style clocks need `!hw`, which would spread through the whole shell; the host pushes the time in with `mo_clock_set` instead.
