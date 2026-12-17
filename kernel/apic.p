; Local APIC: enable, calibrate its timer against the PIT, run it periodic as the scheduler tick (vector 0x40).
mmio LAPIC 0xfee00000 4096
const LA_ID 8
const LA_TPR 0x20
const LA_EOI 0x2c
const LA_SVR 0x3c
const LA_LINT0 0xd4
const LA_LINT1 0xd8
const LA_TIMER 0xc8
const LA_INIT 0xe0
const LA_CUR 0xe4
const LA_DIV 0xf8
static LAC 64
; LAC words: 0 present, 1 counts per 10 ms, 2 ticks per second wanted

fn lapic_present -> i64 !hw
  x = cpuid 1 3
  r = shr x 9
  r = and r 1
  ret r
endfn

fn lapic_eoi !hw
  l = mmio LAPIC
  st32 l LA_EOI 0
endfn

fn lapic_init !hw
  c = static LAC
  p = call lapic_present
  st64 c 0 p
  if eq p 0
    ret
  end
  m = rdmsr 0x1b
  m = or m 0x800
  wrmsr 0x1b m
  l = mmio LAPIC
  st32 l LA_TPR 0
  st32 l LA_SVR 0x1ff
  st32 l LA_LINT0 0x700
  st32 l LA_LINT1 0x400
  st32 l LA_TIMER 0x10040
  st32 l LA_DIV 3
endfn

fn lapic_id -> i64 !hw
  l = mmio LAPIC
  x = ld32 l LA_ID
  x = shr x 24
  ret x
endfn

; measure the timer over 10 PIT ticks (100 ms at 100 Hz): the result is counts per 10 ms
fn lapic_calibrate -> i64 !hw
  l = mmio LAPIC
  t0 = call kst_get 0
  t1 = add t0 1
  loop
    now = call kst_get 0
    if uge now t1
      break
    end
    sti
    hlt
  end
  t1 = call kst_get 0
  st32 l LA_INIT 0xffffffff
  t2 = add t1 10
  loop
    now = call kst_get 0
    if uge now t2
      break
    end
    sti
    hlt
  end
  cur = ld32 l LA_CUR
  st32 l LA_INIT 0
  used = sub 0xffffffff cur
  r = udiv used 10
  c = static LAC
  st64 c 1 r
  ret r
endfn

; periodic timer at hz ticks per second on vector 0x40
fn lapic_start hz:i64 !hw
  c = static LAC
  per10 = ld64 c 1
  per = mul per10 100
  cnt = udiv per hz
  l = mmio LAPIC
  st32 l LA_TIMER 0x20040
  st32 l LA_DIV 3
  st32 l LA_INIT cnt
endfn

fn lapic_tick fa:i64 !hw
  call sched_tick fa
endfn
