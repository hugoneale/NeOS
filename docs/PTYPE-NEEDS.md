# What NeOS needs from P-Type

Found while building K0. Each item becomes a change in P-Language, with tests there.

1. String literals in `pc` (core P-Type has none; K0 packs bytes into integers by hand, see `msg_*` in `kernel/kernel.p`). Needs the preprocessor ported into `pc`.
2. Interrupt handlers: an `iret` function form and an IDT helper (K1).
3. `pc` support for `static` data larger than the stack-set buffers, and `struct`/`enum`/`table` sugar (currently Python front end only).
4. Memory above 4 GiB (page tables beyond the identity-mapped first 4 GiB) for K2.
5. Optimiser in `pc` for hot paths (renderer).
