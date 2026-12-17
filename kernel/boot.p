; NeOS kernel (P-Type). Built by tools/build.sh from kernel/*.p and the generated build/kgen.p.
; Order matters: this file first (the compiler wants `target bare` before anything else).
target bare
const DEBUGCON 0xe9
const EXITPORT 0xf4
const COM1 0x3f8
const PAGE 4096
