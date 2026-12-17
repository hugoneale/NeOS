; Interrupts: GICv2 (QEMU virt: distributor 0x08000000, cpu interface 0x08010000) and the generic timer.
; The virtual timer is PPI 27. `timer_start hz` programs a 100 Hz periodic tick; each tick re-arms the timer.
static GST 32
; GST words: 0 timer reload value (counter ticks per period), 1 frequency, 2 interrupts seen, 3 unknown interrupts

fn gic_init !hw
  d = mmio GICD
  c = mmio GICC
  st32 d 0 0
  ; all interrupts group 0, priority 0xa0 for the timer PPI
  st32 d 0x40 0x08000000
  st32 c 1 0xff
  st32 c 0 1
  st32 d 0 1
endfn

fn timer_start hz:i64 !hw
  g = static GST
  f = mrs cntfrq_el0
  tv = udiv f hz
  st64 g 0 tv
  st64 g 1 f
  msr cntv_tval_el0 tv
  msr cntv_ctl_el0 1
  isb
endfn

fn timer_rearm !hw
  g = static GST
  tv = ld64 g 0
  msr cntv_tval_el0 tv
endfn

fn timer_freq -> i64
  g = static GST
  r = ld64 g 1
  ret r
endfn

; IRQ exception: returns the frame to resume
fn irq_dispatch fa:i64 -> i64 !hw
  c = mmio GICC
  g = static GST
  iar = ld32 c 3
  id = and iar 1023
  r = fa
  if eq id 1023
    ret fa
  end
  n = ld64 g 2
  n = add n 1
  st64 g 2 n
  if eq id TIMER_INTID
    call timer_rearm
    r = call sched_tick fa
  else
    u = ld64 g 3
    u = add u 1
    st64 g 3 u
  end
  st32 c 4 iar
  ret r
endfn
