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
; LAC words: 0 present, 1 counts per 10 ms, 2 ticks per second wanted, 3 measured without the old PC timer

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
; wait until the old PC timer has ticked up to `until`; 0 when it does not tick at all (newer Intel laptops switch it off)
fn pit_wait until:i64 -> i64 !hw
  t0 = rdtsc
  loop
    now = call kst_get 0
    if uge now until
      ret 1
    end
    late = call waited t0 2
    if ne late 0
      ret 0
    end
    sti
    pause
  end
  ret 0
endfn

; the processor's own clock rate in ticks per second, as the processor reports it (leaf 0x15, else 0x16); 0 when it does not say
fn tsc_hz_cpuid -> i64 !hw
  mx = cpuid 0 0
  r = 0
  if uge mx 0x15
    den = cpuid 0x15 0
    num = cpuid 0x15 1
    hz = cpuid 0x15 2
    if ne den 0
      if ne num 0
        if ne hz 0
          r = mul hz num
          r = udiv r den
        end
      end
    end
  end
  if eq r 0
    if uge mx 0x16
      mhz = cpuid 0x16 0
      mhz = and mhz 0xffff
      r = mul mhz 1000000
    end
  end
  ret r
endfn

; counts of the LAPIC timer in one of the 10 ms of the old PC timer; 0 when that one is switched off
fn lapic_window -> i64 !hw
  l = mmio LAPIC
  t0 = call kst_get 0
  t1 = add t0 1
  ok = call pit_wait t1
  if eq ok 0
    ret 0
  end
  t1 = call kst_get 0
  st32 l LA_INIT 0xffffffff
  t2 = add t1 10
  ok = call pit_wait t2
  cur = ld32 l LA_CUR
  st32 l LA_INIT 0
  if eq ok 0
    ret 0
  end
  used = sub 0xffffffff cur
  r = udiv used 10
  ret r
endfn

; counts of the LAPIC timer in 10 ms, measured against the old PC timer; where that one is switched off, against the
; processor's clock at the rate the processor reports, and failing that a guess for a 3 GHz clock so that the system still starts
fn lapic_calibrate -> i64 !hw
  l = mmio LAPIC
  c = static LAC
  ; three windows, and the middle one counts: a machine that stood still for a moment in one of them (a virtual one whose host was
  ; busy, a real one in its firmware) would have made the clock run fast or slow until the next start
  u0 = call lapic_window
  if ne u0 0
    u1 = call lapic_window
    u2 = call lapic_window
    if ult u1 u0
      r = u0
      u0 = u1
      u1 = r
    end
    r = u2
    if ult u2 u0
      r = u0
    end
    if ugt u2 u1
      r = u1
    end
    if ne r 0
      st64 c 1 r
      ret r
    end
  end
  hz = call tsc_hz_cpuid
  if eq hz 0
    hz = 3000000000
  end
  st64 c 3 1
  want = udiv hz 100
  st32 l LA_INIT 0xffffffff
  ts = rdtsc
  loop
    t = rdtsc
    t = sub t ts
    if uge t want
      break
    end
    pause
  end
  cur = ld32 l LA_CUR
  st32 l LA_INIT 0
  r = sub 0xffffffff cur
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
endfn

fn lapic_tick fa:i64 !hw
  ; a guest in a box whose time is up goes back to its host first (kernel/box.p)
  call box_tick fa
  call sched_tick fa
endfn
