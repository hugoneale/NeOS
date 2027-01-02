; How many cycles of the processor's counter a real millisecond has. Every animation, caret and film, and the scheduler's tick
; (kernel/apic.p), run by this one figure, so a wrong one speeds the whole system up or slows it down.
;
; No single clock is there on every PC: newer laptops switch the old timer chip off, and the processor does not always say its
; rate. So each clock that answers is asked (the timer chip, the ACPI timer, the processor itself), and a figure counts when two of
; them agree within 3 %. Otherwise the battery clock, which every PC has, is watched for one second and decides. While the desktop
; runs, tsc_check compares the figure with the battery clock again and corrects it: under a hypervisor every clock can run unevenly while the system starts, and two can agree on
; something wrong. docs/KERNEL.md, "Time".
;
; TSCK words: 0 1 once measured, 1 cycles in a millisecond, 2 and 3 the cycle and the millisecond it counts from,
;   4 where the figure is from (1 timer chip, 2 ACPI timer, 3 the processor, 4 battery clock, 0 a guess), 5 the timer chip answered,
;   6 corrections made; the check: 7 the last cycle seen, 8 the second last seen (plus 1), 9 the cycle that second began at, 10 how
;   long before it the clock was last looked at, 11 seconds passed, 12 what the last check found when it was wrong, 13 the cycle
;   the next look is due at
;   14 1 once the battery clock has confirmed the figure
static TSCK 128
const PMT_HZ 3579545
const PIT_HZ 1193182
; a clock that has not run for 20 ms after this many cycles (54 ms at 5 GHz) is taken as switched off
const TSC_DEAD 0x10000000

; the battery clock's second, or -1 while it is just counting on and what it shows means nothing (2 ms in every second)
fn cmos_sec -> i64 !hw
  f = call irq_save
  outb 0x70 10
  u = inb 0x71
  outb 0x70 0
  v = inb 0x71
  outb 0x70 11
  b = inb 0x71
  call irq_restore f
  u = and u 0x80
  if ne u 0
    ret -1
  end
  ; some clocks count in plain binary, most in two decimal digits
  b = and b 4
  if eq b 0
    h = shr v 4
    h = mul h 10
    v = and v 15
    v = add v h
  end
  ret v
endfn

; one look at a clock: 1 the timer chip's second channel, which counts down from 65535, 2 the ACPI timer on port p, which counts up
fn tsc_look w:i64 p:i64 -> i64 !hw
  if eq w 2
    v = inl p
    v = and v 0xffffff
    ret v
  end
  outb 0x43 0x80
  v = inb 0x42
  h = inb 0x42
  h = shl h 8
  v = or v h
  v = sub 0xffff v
  ret v
endfn

; the clock and the processor's counter at the same moment. Something may come in between (an interrupt, another machine's turn on
; the processor), so the closest of five looks counts. o: word 0 the clock, word 1 the counter
fn tsc_pair w:i64 p:i64 o:buf !hw
  best = -1
  for i 0 5
    f = call irq_save
    a = rdtsc
    v = call tsc_look w p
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

; cycles in a millisecond against clock w, which runs at hz and wraps at mask; 0 when it stands still
static TSCA 16
static TSCB 16
fn tsc_against w:i64 p:i64 hz:i64 mask:i64 -> i64 !hw
  if eq w 1
    ; gate on, loudspeaker off, count down once from 65535 (55 ms)
    g = inb 0x61
    g = and g 0xfc
    g = or g 1
    outb 0x61 g
    outb 0x43 0xb0
    outb 0x42 0xff
    outb 0x42 0xff
  end
  a = static TSCA
  b = static TSCB
  call tsc_pair w p a
  v0 = ld64 a 0
  t0 = ld64 a 1
  want = udiv hz 50
  loop
    v = call tsc_look w p
    v = sub v v0
    v = and v mask
    if uge v want
      break
    end
    t = rdtsc
    t = sub t t0
    if ugt t TSC_DEAD
      ret 0
    end
    pause
  end
  call tsc_pair w p b
  v = ld64 b 0
  v = sub v v0
  v = and v mask
  t = ld64 b 1
  t = sub t t0
  if eq v 0
    ret 0
  end
  t = mul t hz
  r = udiv t v
  r = udiv r 1000
  r = call tsc_sane r
  ret r
endfn

; under 100 MHz or over 20 GHz is not a measurement
fn tsc_sane r:i64 -> i64
  if ult r 100000
    ret 0
  end
  if ugt r 20000000
    ret 0
  end
  ret r
endfn

; 1 when a and b are within pc percent of each other, and neither is 0
fn tsc_near a:i64 b:i64 pc:i64 -> i64
  if eq a 0
    ret 0
  end
  if eq b 0
    ret 0
  end
  d = sub a b
  if lt d 0
    d = sub 0 d
  end
  d = mul d 100
  m = mul a pc
  if ugt d m
    ret 0
  end
  ret 1
endfn

; what the processor says its counter's rate is: leaf 0x15, else its nominal rate in leaf 0x16; ticks per second, 0 when it says nothing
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

; wait for the battery clock's next second; the cycle it began at, 0 when it stands still (2^34 cycles: three seconds at 5 GHz)
fn tsc_edge !hw -> i64
  t0 = rdtsc
  s = call cmos_sec
  loop
    n = call cmos_sec
    t = rdtsc
    if ge n 0
      if lt s 0
        s = n
      end
      if ne n s
        ret t
      end
    end
    d = sub t t0
    if ugt d 0x400000000
      ret 0
    end
    pause
  end
  ret 0
endfn

fn tsc_battery !hw -> i64
  a = call tsc_edge
  if eq a 0
    ret 0
  end
  b = call tsc_edge
  if eq b 0
    ret 0
  end
  r = sub b a
  r = udiv r 1000
  r = call tsc_sane r
  ret r
endfn

fn tsc_measure !hw
  c = static TSCK
  pit = call tsc_against 1 0 PIT_HZ 0xffff
  if ne pit 0
    st64 c 5 1
  end
  pm = 0
  port = call pmt_port
  if ne port 0
    pm = call tsc_against 2 port PMT_HZ 0xffffff
  end
  cpu = call tsc_hz_cpuid
  cpu = udiv cpu 1000
  cpu = call tsc_sane cpu
  r = 0
  from = 0
  n = call tsc_near pit cpu 3
  if ne n 0
    r = pit
    from = 1
  end
  n = call tsc_near pm cpu 3
  if ne n 0
    r = pm
    from = 2
  end
  n = call tsc_near pm pit 3
  if ne n 0
    r = pm
    from = 2
  end
  if eq r 0
    r = call tsc_battery
    from = 4
  end
  ; not even the battery clock: whatever there is, and failing that a guess for 3 GHz
  if eq r 0
    r = pm
    from = 2
  end
  if eq r 0
    r = pit
    from = 1
  end
  if eq r 0
    r = cpu
    from = 3
  end
  if eq r 0
    r = 3000000
    from = 0
  end
  st64 c 1 r
  st64 c 4 from
  st64 c 0 1
endfn

; cycles in a real millisecond, never 0
fn ms_cycles !hw -> i64
  c = static TSCK
  v = ld64 c 0
  if eq v 0
    call tsc_measure
  end
  v = ld64 c 1
  ret v
endfn

; real milliseconds since the PC was switched on
fn tsc_ms !hw -> i64
  cy = call ms_cycles
  c = static TSCK
  t = rdtsc
  from = ld64 c 2
  ms = ld64 c 3
  if ult t from
    ret ms
  end
  t = sub t from
  t = udiv t cy
  t = add t ms
  ret t
endfn

; count on with a new figure from cycle t and millisecond ms, so that no clock on the screen jumps
fn tsc_rebase cy:i64 t:i64 ms:i64 !hw
  c = static TSCK
  f = call irq_save
  st64 c 1 cy
  st64 c 2 t
  st64 c 3 ms
  call irq_restore f
endfn

; once a round of the desktop: is a second still a second? Eight seconds of the battery clock are measured, over and over, and until
; the figure was confirmed once, as few of them as two: a wrong start is put right about five seconds after the first picture. Two
; measurements in a row that agree with each other and not with the figure replace it. One that began or ended with the desktop busy
; for more than a thirty-second part of it says nothing, and neither does one in which somebody set the clock
fn tsc_check !hw
  c = static TSCK
  ms = call tsc_ms
  t = rdtsc
  last = ld64 c 7
  if ult t last
    ; the counter began again (the PC slept)
    cy = ld64 c 1
    from = ld64 c 2
    base = ld64 c 3
    d = sub last from
    d = udiv d cy
    ms = add base d
    call tsc_rebase cy t ms
    st64 c 7 t
    st64 c 8 0
    st64 c 13 0
    ret
  end
  due = ld64 c 13
  if ult t due
    ret
  end
  gap = sub t last
  st64 c 7 t
  cy = ld64 c 1
  ; looking every 10 ms is enough
  due = mul cy 10
  due = add due t
  st64 c 13 due
  s = call cmos_sec
  if lt s 0
    ret
  end
  s = add s 1
  was = ld64 c 8
  if eq s was
    ret
  end
  st64 c 8 s
  n = ld64 c 11
  went = sub s was
  if eq went -59
    went = 1
  end
  if eq was 0
    went = 0
  end
  ; the first look, or somebody set the clock: begin again
  if ne went 1
    st64 c 9 0
    st64 c 11 0
    ret
  end
  t0 = ld64 c 9
  if eq t0 0
    st64 c 9 t
    st64 c 10 gap
    st64 c 11 0
    ret
  end
  n = add n 1
  st64 c 11 n
  sure = ld64 c 14
  least = 2
  if ne sure 0
    least = 8
  end
  if lt n least
    ret
  end
  r = sub t t0
  lim = shr r 5
  g0 = ld64 c 10
  rough = 0
  if ugt gap lim
    rough = 1
  end
  if ugt g0 lim
    rough = 1
  end
  ; too rough over so few seconds: a longer stretch may still do
  if ne rough 0
    if lt n 8
      ret
    end
  end
  st64 c 9 t
  st64 c 10 gap
  st64 c 11 0
  if ne rough 0
    ret
  end
  n = mul n 1000
  r = udiv r n
  r = call tsc_sane r
  ok = call tsc_near cy r 6
  if ne ok 0
    st64 c 12 0
    st64 c 14 1
    ret
  end
  old = ld64 c 12
  st64 c 12 r
  ok = call tsc_near old r 6
  if eq ok 0
    ret
  end
  r = add r old
  r = shr r 1
  ms = call tsc_ms
  t = rdtsc
  call tsc_rebase r t ms
  st64 c 12 0
  st64 c 4 4
  n = ld64 c 6
  n = add n 1
  st64 c 6 n
  ; the scheduler's tick was set with the old figure
  call tick_rate cy r
endfn
