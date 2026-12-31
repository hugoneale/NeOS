# What NeOS needs from P-Type

Found while building K0. Each item becomes a change in P-Language, with tests there.

1. String literals in `pc` (core P-Type has none; K0 packs bytes into integers by hand, see `msg_*` in `kernel/kernel.p`). Needs the preprocessor ported into `pc`.
2. (done in P-Type 1.1) Interrupt handlers: `isr`/`esr` function forms, `iframe`, `lidt`/`lgdt`/`ltr`.
3. `pc` support for `static` data larger than the stack-set buffers, and `struct`/`enum`/`table` sugar (currently Python front end only).
4. (done in P-Type 1.1) Memory above 4 GiB: `phys addr len` windows, `setcr3`, `invlpg`, `rdmsr`/`wrmsr`, `cpuid`.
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

## Found while building the kernel core (K1-K3)

19. (done in P-Type 1.2: atomics for the kernel lock, `target user` for ring-3 programs; no new return form was needed, the kernel rewrites the saved frame; `syscall`/`sysret` still missing) A ring-3 return form: `iretq` to user segments works through the saved frame (`iframe` words 17 and 20 are writable),
    but there is no TSS/syscall helper set; `swapgs` and `sysretq` are missing for a fast syscall path.
20. `int N` takes only a constant vector. A computed `int` would need a jump table (rare; the kernel does not need it).
21. A 64-byte `static` indexed past its end is a trap with no message: sizes are in bytes, indexes in elements. Three
    kernel bugs were exactly this. A compile-time "index is a constant outside the buffer" check would catch them.
22. Function pointers: dispatch by vector is an if-chain because `fnaddr` can store an address but not call it.
    An indirect `call` form (capability-checked) would remove the chains in `vec_dispatch` and IRQ handling.
23. `pc` has no `popcnt`-style `ctz`/`clz`; the frame allocator scans bit by bit inside a word. `ctz` and `clz` would speed it up.
24. Strings are still packed by `kernel/gen.py`; string literals in `pc` (item 1) would delete that generator.
25. (done in the Python toolchain, P-Type `--target aarch64-bare`) AArch64 bare-metal target. Still open: the same target in the self-hosted `pc`, and a Python front end that allows buf slots beyond the first 10 (see docs/ARM64.md).

## Found while building the core apps

26. The self-hosted `pc` has no `min`, `max` or `abs` operations (the language reference lists them); apps define `imin` and `imax`.
27. The compact form is only available through `p op` (Python); `slice` takes only simple operands there, so every offset or length expression needs a temporary line.
28. Comparisons cannot be used as values (`d = a == b`), `&&` and `||` do not exist, and loop bounds must be single operands.
29. A parameter or variable named like a condition code (`le`, `lt`, `ge`, ...) or `slot` breaks compact lowering with confusing messages.
30. A `static` is sized in bytes but `.u64[i]` indexes cells; an index past the end traps with no message (this cost four bugs again). A trap location report (function name) from the self-hosted compiler would save a gdb session each time.
31. Six argument slots again forced packed arguments (`pk`, `fit`) in the widget kit; a struct or record argument (item 15) would remove them.

## Found while building storage (WS2/WS3)

12. `mmio` is a keyword, so `mmio = ...` as a variable name gives the unhelpful `pc` error 29. Same family as item 10: reserved words should be refused with their own message.
13. `ret call f x` is not accepted (error 62 on the line, no hint): `ret` takes a value, not a call.
14. A `static` is sized in bytes but `ld64`/`st64` index in 8-byte elements, and an out-of-range index becomes an `#UD` trap in the kernel with no source line. A debug build that reports the function and index would have saved most of the debugging time here.
15. `slice b off n` with a variable offset works and is how NeOS passes a sub-range of a buffer. It should be in the language reference with that example.
16. Variable first assigned as a `buf` and later as an integer (`w = static X` then `w = call f`) is error 7. Fine, but the message should name both types.

## Found while building the network stack (N1-N6)

26. Parameter or variable names that are operation names (`len`, `rem`, `max`, `min`, `abs`, `div`) fail with error 9 and
    no message; the compiler should say "reserved word".
27. A name cannot change type (`b = static X` then `b = addr b`): error 7, no hint.
28. A value-returning function without `-> i64` is error 61; a one-line message per code would help (see item 12).
29. Seven parameters are refused (error 26, see item 6); a struct/record argument form would remove the packing.
30. No 128-bit multiply (`mulhi`/`umulh`) and no add-with-carry: X25519 and Poly1305 for TLS will use 16-bit limbs.

## Found while building TLS and Wi-Fi

31. No inline expressions: `sa+224` as an operand is rejected (error 83 or a bare code). Every address needs its own `add` line.
32. A variable first assigned inside an `if` or loop ends at that block; the error is the generic one.
33. No 64x64 to 128 multiply: Curve25519 and Poly1305 use 16-bit and 26-bit limbs, which costs roughly 10x over a native `mulhi`.
34. Names that clash with another file (`sha256` in `boot/crypto.p`) give error 22 with no file or name. A namespace or at least the name in the message is needed.
## Found while building SMP and user space (K3b)

35. `popcnt` is a #UD on QEMU's default CPU model (no POPCNT): the kernel counts bits by hand. A feature check, or a software
    fallback in `pc`, would make the operation safe everywhere.
36. A naked entry form (no prologue, no saved registers) would allow `syscall`/`sysret` and a hand-written AP trampoline in
    P-Type itself; today the trampoline is a byte blob in `kernel/gen_smp.py`.
37. User programs cannot form a pointer except through `phys`, which needs `!hw` (the tests use it to attack the kernel on
    purpose). A user-mode `phys` would be wrong; a user heap buf from `mmap` should have a language form (`x = mmap_buf n`).
38. No per-CPU statics: per-CPU data is an array indexed by `cpu_id`.

## Found while building the hypervisor (Twin Core T1)

39. No forms for the AMD-V instructions (`vmrun`, `vmload`, `vmsave`, `clgi`, `stgi`) nor, later, Intel's (`vmxon`, `vmlaunch`, `vmresume`,
    `vmread`, `vmwrite`). NeOS keeps them in a 45-byte stub and reaches it by rewriting a saved interrupt frame (`kernel/hv.p`), which
    costs two interrupts for every switch between NeOS and a guest. A `vmrun` form that saves and loads the general registers around
    the instruction would remove the stub and both interrupts.
