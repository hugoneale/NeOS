; GDT and TSS for every CPU. One shared GDT:
;   0x00 null | 0x08 kernel code | 0x10 kernel data | 0x18 TSS of the boot CPU (two slots)
;   0x28 user data (ring 3, selector 0x2b) | 0x30 user code (ring 3, selector 0x33)
;   0x38 + 0x10 * (n - 1): TSS of CPU n (n >= 1)
; Every CPU has its own TSS with two interrupt stacks: IST1 for the double fault, IST2 for every hardware interrupt
; and the yield vector, so a context switch never runs on (or races with) the stack of the thread it switches away
; from. TSS.rsp0 is set per thread to the top of its kernel stack: ring 3 -> ring 0 entries (system calls and
; faults) land there.
; as many processors as NeOS starts (a core with two threads is two of them). More than that are left alone
const MAXCPU 16
const SEL_KCODE 8
const SEL_KDATA 16
const SEL_UDATA 0x2b
const SEL_UCODE 0x33
const ISTSZ 16384
static GDT 296
static TSS 2048
static ISTK 524288

fn tss_sel cpu:i64 -> i64
  r = 0x18
  if ne cpu 0
    r = mul cpu 16
    r = add r 40
  end
  ret r
endfn

fn tss_base cpu:i64 -> i64 !hw
  t = static TSS
  b = addr t
  o = mul cpu 128
  b = add b o
  ret b
endfn

fn gdt_tss_desc g:buf idx:i64 tb:i64 !hw
  w = 103
  b0 = and tb 0xffffff
  b0 = shl b0 16
  w = or w b0
  ty = shl 0x89 40
  w = or w ty
  b3 = shr tb 24
  b3 = and b3 0xff
  b3 = shl b3 56
  w = or w b3
  st64 g idx w
  i1 = add idx 1
  b4 = shr tb 32
  st64 g i1 b4
endfn

fn tss_set_ist t:buf wi:i64 top:i64 !hw
  lo = and top 0xffffffff
  hi = shr top 32
  st32 t wi lo
  w1 = add wi 1
  st32 t w1 hi
endfn

fn gdt_init !hw
  g = static GDT
  st64 g 0 0
  st64 g 1 0x00af9a000000ffff
  st64 g 2 0x00cf92000000ffff
  st64 g 5 0x00cff2000000ffff
  st64 g 6 0x00affa000000ffff
  k = static ISTK
  kb = addr k
  t = static TSS
  for c 0 MAXCPU
    ; TSS image of CPU c: IST1 (u32 words 9, 10), IST2 (11, 12), IO map base 104
    s1 = mul c 2
    s1 = mul s1 ISTSZ
    s1 = add s1 kb
    s1 = add s1 ISTSZ
    s1 = and s1 -16
    tw = mul c 128
    w = slice t tw 128
    i1 = add s1 0
    call tss_set_ist w 9 i1
    s2 = add s1 ISTSZ
    call tss_set_ist w 11 s2
    st16 w 51 104
    tb = call tss_base c
    idx = 3
    if ne c 0
      idx = mul c 2
      idx = add idx 5
    end
    call gdt_tss_desc g idx tb
  end
  s = slice g 0 296
  lgdt s
  ltr 0x18
endfn

; load the shared GDT and this CPU's TSS (called on every application processor)
fn gdt_load_ap cpu:i64 !hw
  g = static GDT
  s = slice g 0 296
  lgdt s
  sel = call tss_sel cpu
  ltr sel
endfn

; ring 0 stack for entries from ring 3 on this CPU
fn tss_set_rsp0 cpu:i64 top:i64 !hw
  t = static TSS
  tw = mul cpu 128
  w = slice t tw 128
  lo = and top 0xffffffff
  hi = shr top 32
  st32 w 1 lo
  st32 w 2 hi
endfn
