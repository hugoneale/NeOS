; Local APIC: enable, calibrate its timer (boot/clock.p knows the time), run it periodic as the scheduler tick (vector 0x40).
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
; LAC words: 0 present, 1 counts per 10 ms, 2 ticks per second wanted, 3 measured without the old PC timer,
;   4 what every CPU's timer counts down from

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

; the timer's count and the processor's counter at the same moment, the closest of five looks. o: word 0 the count, word 1 the counter
fn lapic_pair o:buf !hw
  l = mmio LAPIC
  best = -1
  for i 0 5
    f = call irq_save
    a = rdtsc
    v = ld32 l LA_CUR
    b = rdtsc
    call irq_restore f
    d = sub b a
    if ult d best
      best = d
      d = shr d 1
      a = add a d
      st64 o 0 v
      st64 o 1 a
    end
  end
endfn

; counts of the LAPIC timer in 10 ms, measured for 20 ms against the processor's counter, whose own rate boot/clock.p knows
static LAPA 16
static LAPB 16
fn lapic_calibrate -> i64 !hw
  l = mmio LAPIC
  c = static LAC
  cy = call ms_cycles
  k = static TSCK
  t = ld64 k 5
  if eq t 0
    st64 c 3 1
  end
  a = static LAPA
  b = static LAPB
  st32 l LA_INIT 0xffffffff
  call lapic_pair a
  t0 = ld64 a 1
  want = mul cy 20
  loop
    t = rdtsc
    t = sub t t0
    if uge t want
      break
    end
    pause
  end
  call lapic_pair b
  st32 l LA_INIT 0
  n = ld64 a 0
  m = ld64 b 0
  n = sub n m
  t = ld64 b 1
  t = sub t t0
  n = mul n cy
  n = mul n 10
  r = udiv n t
  if eq r 0
    r = 1
  end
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
  st64 c 4 cnt
endfn

; boot/clock.p has corrected how long a millisecond is: the tick follows. Each CPU's own timer takes it over at its next tick
fn tick_rate old:i64 new:i64 !hw
  c = static LAC
  v = ld64 c 1
  v = mul v new
  v = udiv v old
  st64 c 1 v
  v = ld64 c 4
  v = mul v new
  v = udiv v old
  if eq v 0
    v = 1
  end
  st64 c 4 v
endfn

fn lapic_tick fa:i64 !hw
  c = static LAC
  want = ld64 c 4
  l = mmio LAPIC
  have = ld32 l LA_INIT
  ; a processor that rests keeps its timer off (kernel/sched.p)
  c0 = call cpu_id
  if ne c0 0
    r = call cpu_rests c0
    if ne r 0
      want = 0
    end
  end
  if ne have want
    st32 l LA_INIT want
  end
  ; a guest in a box whose time is up goes back to its host first (kernel/box.p)
  call box_tick fa
  call sched_tick fa
endfn
