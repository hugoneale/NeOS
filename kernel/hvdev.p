; Twin Core, step T3: the small parts of the virtual PC a guest system cannot do without (docs/TWIN.md).
;   - the two interrupt controllers of a PC (8259), and interrupts delivered into the guest
;   - the timer chip (8254): channel 0 raises interrupt 0, channel 2 is the one systems measure the processor's speed against
;   - the first serial port (16550 at 0x3f8, interrupt 4): what the guest sends is kept, and can be shown in NeOS's log
;   - the clock chip's ports (0x70, 0x71): answers, with no time in it yet
; Everything here is arithmetic on a guest's own record: none of it touches a device of the real PC. Time is the processor's
; cycle counter, which the guest reads at the same rate.
static HVD 2048
; one guest is 64 words. Controllers at 0 (first) and 8 (second), each:
const HPC_IRR 0
const HPC_ISR 1
const HPC_IMR 2
const HPC_BASE 3
const HPC_STEP 4
const HPC_ICW4 5
const HPC_RDISR 6
; timer channels at 16, 24, 32, each:
const HPT_RELOAD 0
const HPT_MODE 1
const HPT_ACC 2
const HPT_WTOG 3
const HPT_WLO 4
const HPT_START 5
const HPT_RTOG 6
const HPT_LATCH 7
const HD_DUE 40
const HD_PER 41
const HD_P61 42
const HD_IER 44
const HD_LCR 45
const HD_MCR 46
const HD_DLL 47
const HD_DLM 48
const HD_SCR 49
const HD_THRE 50
const HD_SERN 51
const HD_CMOS 52
const HD_ECHO 53
static HVSER 16384
static HVSIN 1024
const HD_INH 55
const HD_INT 56
const HD_KEYS 57
; HVSER: 4096 bytes per guest of what it sent to its serial port (the newest are kept: it is a ring)

fn hvd_get g:i64 f:i64 -> i64
  t = static HVD
  i = shl g 6
  i = add i f
  r = ld64 t i
  ret r
endfn

fn hvd_set g:i64 f:i64 x:i64
  t = static HVD
  i = shl g 6
  i = add i f
  st64 t i x
endfn

; a PC's devices as they are at power-on
fn hvd_reset g:i64
  for i 0 64
    call hvd_set g i 0
  end
  call hvd_set g HPC_IMR 0xff
  k = add 8 HPC_IMR
  call hvd_set g k 0xff
  call hvd_set g HPC_BASE 8
  k = add 8 HPC_BASE
  call hvd_set g k 0x70
endfn

; the processor's cycles per second, measured once against the scheduler's clock
fn hvd_hz -> i64 !hw
  s = static HVS
  hz = ld64 s 7
  if ne hz 0
    ret hz
  end
  t0 = call ticks_now
  t1 = t0
  loop
    t1 = call ticks_now
    if ne t1 t0
      break
    end
    pause
  end
  a = rdtsc
  lim = add t1 5
  loop
    t1 = call ticks_now
    if uge t1 lim
      break
    end
    pause
  end
  b = rdtsc
  hz = sub b a
  hz = mul hz 20
  if eq hz 0
    hz = 1000000000
  end
  st64 s 7 hz
  ret hz
endfn

; ---- interrupt controllers

; the line (0 to 7) controller pc of guest g would send next, or -1. extra: lines asked for from outside the record (the cascade)
fn hvd_pic_line g:i64 pc:i64 extra:i64 -> i64
  k = add pc HPC_IRR
  irr = call hvd_get g k
  irr = or irr extra
  k = add pc HPC_IMR
  imr = call hvd_get g k
  k = add pc HPC_ISR
  isr = call hvd_get g k
  nm = xor imr 0xff
  want = and irr nm
  r = -1
  for i 0 8
    b = shl 1 i
    x = and isr b
    if ne x 0
      break
    end
    x = and want b
    if ne x 0
      r = i
      break
    end
  end
  ret r
endfn

; 1 when an interrupt waits for the guest
fn hvd_irq_peek g:i64 -> i64
  s2 = call hvd_pic_line g 8 0
  ex = 0
  if ge s2 0
    ex = 4
  end
  m = call hvd_pic_line g 0 ex
  r = 0
  if ge m 0
    r = 1
  end
  ret r
endfn

fn hvd_pic_take g:i64 pc:i64 line:i64
  b = shl 1 line
  k = add pc HPC_ISR
  x = call hvd_get g k
  x = or x b
  call hvd_set g k x
  k = add pc HPC_IRR
  x = call hvd_get g k
  nb = xor b 0xff
  x = and x nb
  call hvd_set g k x
endfn

; the processor takes the waiting interrupt: its vector, or -1
fn hvd_irq_ack g:i64 -> i64
  s2 = call hvd_pic_line g 8 0
  ex = 0
  if ge s2 0
    ex = 4
  end
  m = call hvd_pic_line g 0 ex
  if lt m 0
    ret -1
  end
  call hvd_pic_take g 0 m
  v = call hvd_get g HPC_BASE
  v = and v 0xf8
  v = add v m
  if eq m 2
    if ge s2 0
      call hvd_pic_take g 8 s2
      k = add 8 HPC_BASE
      v = call hvd_get g k
      v = and v 0xf8
      v = add v s2
    end
  end
  ret v
endfn

; a device of the virtual PC asks for interrupt n (0 to 15)
fn hvd_irq_raise g:i64 n:i64
  pc = 0
  if uge n 8
    pc = 8
    n = sub n 8
  end
  b = shl 1 n
  k = add pc HPC_IRR
  x = call hvd_get g k
  x = or x b
  call hvd_set g k x
endfn

fn hvd_pic_out g:i64 pc:i64 data:i64 val:i64
  ks = add pc HPC_STEP
  step = call hvd_get g ks
  if eq data 0
    i1 = and val 0x10
    if ne i1 0
      ; start of the set-up sequence
      k = add pc HPC_IMR
      call hvd_set g k 0
      k = add pc HPC_ISR
      call hvd_set g k 0
      k = add pc HPC_IRR
      call hvd_set g k 0
      k = add pc HPC_ICW4
      x = and val 1
      call hvd_set g k x
      call hvd_set g ks 2
      ret
    end
    o3 = and val 8
    if ne o3 0
      x = and val 3
      k = add pc HPC_RDISR
      if eq x 2
        call hvd_set g k 0
      end
      if eq x 3
        call hvd_set g k 1
      end
      ret
    end
    ; end of interrupt: the named line, or the one in service with the highest priority
    cmd = and val 0xe0
    k = add pc HPC_ISR
    isr = call hvd_get g k
    if eq cmd 0x60
      n = and val 7
      b = shl 1 n
      nb = xor b 0xff
      isr = and isr nb
      call hvd_set g k isr
    end
    if eq cmd 0x20
      for i 0 8
        b = shl 1 i
        x = and isr b
        if ne x 0
          nb = xor b 0xff
          isr = and isr nb
          break
        end
      end
      call hvd_set g k isr
    end
    ret
  end
  if eq step 2
    k = add pc HPC_BASE
    call hvd_set g k val
    call hvd_set g ks 3
    ret
  end
  if eq step 3
    k = add pc HPC_ICW4
    x = call hvd_get g k
    nx = 0
    if ne x 0
      nx = 4
    end
    call hvd_set g ks nx
    ret
  end
  if eq step 4
    call hvd_set g ks 0
    ret
  end
  k = add pc HPC_IMR
  x = and val 0xff
  call hvd_set g k x
endfn

fn hvd_pic_in g:i64 pc:i64 data:i64 -> i64
  k = add pc HPC_IMR
  if eq data 0
    k = add pc HPC_RDISR
    x = call hvd_get g k
    k = add pc HPC_IRR
    if ne x 0
      k = add pc HPC_ISR
    end
  end
  r = call hvd_get g k
  ret r
endfn

; ---- timer chip

; chip ticks (1,193,182 a second) since the channel was started
fn hvd_pit_elapsed g:i64 ch:i64 -> i64 !hw
  hz = call hvd_hz
  now = rdtsc
  k = add ch HPT_START
  st = call hvd_get g k
  dt = sub now st
  q = udiv dt hz
  r = urem dt hz
  q = mul q 1193182
  r = mul r 1193182
  r = udiv r hz
  q = add q r
  ret q
endfn

fn hvd_pit_count g:i64 ch:i64 -> i64 !hw
  k = add ch HPT_RELOAD
  rl = call hvd_get g k
  if eq rl 0
    ret 0
  end
  el = call hvd_pit_elapsed g ch
  k = add ch HPT_MODE
  md = call hvd_get g k
  c = 0
  if uge md 2
    c = urem el rl
    c = sub rl c
  else
    if ult el rl
      c = sub rl el
    end
  end
  c = and c 0xffff
  ret c
endfn

; channel 2's output line, which port 0x61 shows
fn hvd_pit_out2 g:i64 -> i64 !hw
  rl = call hvd_get g 32
  if eq rl 0
    ret 0
  end
  el = call hvd_pit_elapsed g 32
  md = call hvd_get g 33
  r = 0
  if uge md 2
    c = urem el rl
    h = shr rl 1
    if ult c h
      r = 1
    end
  else
    if uge el rl
      r = 1
    end
  end
  ret r
endfn

fn hvd_pit_load g:i64 ch:i64 rl:i64 !hw
  if eq rl 0
    rl = 65536
  end
  k = add ch HPT_RELOAD
  call hvd_set g k rl
  now = rdtsc
  k = add ch HPT_START
  call hvd_set g k now
  if eq ch 16
    hz = call hvd_hz
    per = mul rl hz
    per = udiv per 1193182
    if eq per 0
      per = 1
    end
    due = add now per
    call hvd_set g HD_DUE due
    md = call hvd_get g 17
    if ult md 2
      per = 0
    end
    call hvd_set g HD_PER per
  end
endfn

fn hvd_pit_out g:i64 port:i64 val:i64 !hw
  if eq port 0x43
    c = shr val 6
    c = and c 3
    if eq c 3
      ret
    end
    ch = shl c 3
    ch = add ch 16
    acc = shr val 4
    acc = and acc 3
    if eq acc 0
      x = call hvd_pit_count g ch
      x = or x 0x10000
      k = add ch HPT_LATCH
      call hvd_set g k x
      ret
    end
    md = shr val 1
    md = and md 7
    if uge md 6
      md = sub md 4
    end
    k = add ch HPT_MODE
    call hvd_set g k md
    k = add ch HPT_ACC
    call hvd_set g k acc
    k = add ch HPT_WTOG
    call hvd_set g k 0
    k = add ch HPT_RTOG
    call hvd_set g k 0
    k = add ch HPT_RELOAD
    call hvd_set g k 0
    if eq ch 16
      call hvd_set g HD_DUE 0
    end
    ret
  end
  c = sub port 0x40
  ch = shl c 3
  ch = add ch 16
  k = add ch HPT_ACC
  acc = call hvd_get g k
  val = and val 0xff
  if eq acc 1
    call hvd_pit_load g ch val
  end
  if eq acc 2
    x = shl val 8
    call hvd_pit_load g ch x
  end
  if eq acc 3
    kt = add ch HPT_WTOG
    tg = call hvd_get g kt
    kl = add ch HPT_WLO
    if eq tg 0
      call hvd_set g kl val
      call hvd_set g kt 1
    else
      lo = call hvd_get g kl
      x = shl val 8
      x = or x lo
      call hvd_set g kt 0
      call hvd_pit_load g ch x
    end
  end
endfn

fn hvd_pit_in g:i64 port:i64 -> i64 !hw
  if eq port 0x43
    ret 0xff
  end
  c = sub port 0x40
  ch = shl c 3
  ch = add ch 16
  kl = add ch HPT_LATCH
  lt = call hvd_get g kl
  v = and lt 0xffff
  if eq lt 0
    v = call hvd_pit_count g ch
  end
  k = add ch HPT_ACC
  acc = call hvd_get g k
  r = and v 0xff
  if eq acc 2
    r = shr v 8
    call hvd_set g kl 0
  end
  if eq acc 1
    call hvd_set g kl 0
  end
  if eq acc 3
    kt = add ch HPT_RTOG
    tg = call hvd_get g kt
    if eq tg 0
      call hvd_set g kt 1
      ; the high byte must belong to the same count: hold it until it is read
      x = or v 0x10000
      call hvd_set g kl x
    else
      r = shr v 8
      call hvd_set g kt 0
      call hvd_set g kl 0
    end
  end
  r = and r 0xff
  ret r
endfn

; the timer's interrupt, when it is due. Several periods missed while the guest did not run count as one
fn hvd_tick g:i64 !hw
  due = call hvd_get g HD_DUE
  if eq due 0
    ret
  end
  now = rdtsc
  if ult now due
    ret
  end
  call hvd_irq_raise g 0
  per = call hvd_get g HD_PER
  if eq per 0
    call hvd_set g HD_DUE 0
    ret
  end
  due = add due per
  if ule due now
    due = add now per
  end
  call hvd_set g HD_DUE due
endfn

; 1 while something can still wake a guest that waits for an interrupt
fn hvd_armed g:i64 -> i64
  due = call hvd_get g HD_DUE
  r = 0
  if ne due 0
    r = 1
  end
  ret r
endfn

; ---- serial port

fn hvd_ser_put g:i64 ch:i64 !hw
  sb = static HVSER
  n = call hvd_get g HD_SERN
  i = and n 4095
  k = shl g 12
  k = add k i
  st8 sb k ch
  n = add n 1
  call hvd_set g HD_SERN n
  e = call hvd_get g HD_ECHO
  if ne e 0
    call putc ch
  end
endfn

; how many bytes the guest has sent, and one of the newest 4096 of them
fn hv_serial_count g:i64 -> i64
  n = call hvd_get g HD_SERN
  ret n
endfn

fn hv_serial_byte g:i64 i:i64 -> i64
  sb = static HVSER
  i = and i 4095
  k = shl g 12
  k = add k i
  r = ld8 sb k
  ret r
endfn

fn hv_serial_echo g:i64 on:i64
  call hvd_set g HD_ECHO on
endfn

; ---- typing to the guest: bytes that arrive on its serial port. 256 per guest wait in a ring; the thread that types writes
; only the head, the thread that runs the guest only the tail
fn hvd_ser_avail g:i64 -> i64
  h = call hvd_get g HD_INH
  t = call hvd_get g HD_INT
  r = sub h t
  ret r
endfn

; what the guest sees of them: nothing until it has asked to be told of arriving bytes. A driver that sets the port up
; reads and throws away whatever is there first, and a line typed before that must not be lost to it
fn hvd_ser_seen g:i64 -> i64
  ier = call hvd_get g HD_IER
  ier = and ier 1
  if eq ier 0
    ret 0
  end
  r = call hvd_ser_avail g
  ret r
endfn

; one byte typed to the guest. 0 when 256 already wait
fn hv_serial_type g:i64 ch:i64 -> i64
  n = call hvd_ser_avail g
  if uge n 256
    ret 0
  end
  sb = static HVSIN
  h = call hvd_get g HD_INH
  i = and h 255
  k = shl g 8
  k = add k i
  st8 sb k ch
  h = add h 1
  call hvd_set g HD_INH h
  call hvd_set g HD_KEYS 1
  ret 1
endfn

; someone may type to this guest: while it waits for an interrupt it is not taken for halted for good
fn hv_serial_open g:i64
  call hvd_set g HD_KEYS 1
endfn

fn hvd_keys g:i64 -> i64
  r = call hvd_get g HD_KEYS
  ret r
endfn

; bytes wait and the guest asked to be told: its serial port's interrupt. Called before every turn
fn hvd_ser_pump g:i64
  n = call hvd_ser_avail g
  if eq n 0
    ret
  end
  ier = call hvd_get g HD_IER
  ier = and ier 1
  if ne ier 0
    call hvd_irq_raise g 4
  end
endfn

fn hvd_ser_out g:i64 reg:i64 val:i64 !hw
  val = and val 0xff
  lcr = call hvd_get g HD_LCR
  dlab = shr lcr 7
  if eq reg 0
    if ne dlab 0
      call hvd_set g HD_DLL val
      ret
    end
    call hvd_ser_put g val
    ; sent at once, so "ready for the next byte" is true again straight away
    ier = call hvd_get g HD_IER
    ier = and ier 2
    if ne ier 0
      call hvd_set g HD_THRE 1
      call hvd_irq_raise g 4
    end
    ret
  end
  if eq reg 1
    if ne dlab 0
      call hvd_set g HD_DLM val
      ret
    end
    old = call hvd_get g HD_IER
    call hvd_set g HD_IER val
    nw = and val 2
    od = and old 2
    if ne nw 0
      if eq od 0
        call hvd_set g HD_THRE 1
        call hvd_irq_raise g 4
      end
    end
    ret
  end
  if eq reg 3
    call hvd_set g HD_LCR val
  end
  if eq reg 4
    call hvd_set g HD_MCR val
  end
  if eq reg 7
    call hvd_set g HD_SCR val
  end
endfn

fn hvd_ser_in g:i64 reg:i64 -> i64
  lcr = call hvd_get g HD_LCR
  dlab = shr lcr 7
  r = 0
  if eq reg 0
    if ne dlab 0
      r = call hvd_get g HD_DLL
    else
      n = call hvd_ser_seen g
      if ne n 0
        sb = static HVSIN
        t = call hvd_get g HD_INT
        i = and t 255
        k = shl g 8
        k = add k i
        r = ld8 sb k
        t = add t 1
        call hvd_set g HD_INT t
      end
    end
  end
  if eq reg 1
    r = call hvd_get g HD_IER
    if ne dlab 0
      r = call hvd_get g HD_DLM
    end
  end
  if eq reg 2
    r = 1
    t = call hvd_get g HD_THRE
    n = call hvd_ser_seen g
    ier = call hvd_get g HD_IER
    ier = and ier 1
    if eq ier 0
      n = 0
    end
    if ne n 0
      ; a byte waits: that comes before "ready for the next byte"
      r = 4
    else
      if ne t 0
        r = 2
        call hvd_set g HD_THRE 0
      end
    end
  end
  if eq reg 3
    r = lcr
  end
  if eq reg 4
    r = call hvd_get g HD_MCR
  end
  if eq reg 5
    r = 0x60
    n = call hvd_ser_seen g
    if ne n 0
      r = 0x61
    end
  end
  if eq reg 6
    r = 0xb0
  end
  if eq reg 7
    r = call hvd_get g HD_SCR
  end
  ret r
endfn

; ---- all ports. Returns 1 when the port belongs to a part above; the value read goes through HD_CMOS+1 (word 54)
const HD_INVAL 54
fn hvd_io g:i64 port:i64 isin:i64 val:i64 -> i64 !hw
  r = 0
  pc = -1
  if eq port 0x20
    pc = 0
  end
  if eq port 0x21
    pc = 0
  end
  if eq port 0xa0
    pc = 8
  end
  if eq port 0xa1
    pc = 8
  end
  if ge pc 0
    d = and port 1
    if ne isin 0
      r = call hvd_pic_in g pc d
    else
      call hvd_pic_out g pc d val
    end
    call hvd_set g HD_INVAL r
    ret 1
  end
  if uge port 0x40
    if ule port 0x43
      if ne isin 0
        r = call hvd_pit_in g port
      else
        call hvd_pit_out g port val
      end
      call hvd_set g HD_INVAL r
      ret 1
    end
  end
  if eq port 0x61
    if ne isin 0
      r = call hvd_get g HD_P61
      o = call hvd_pit_out2 g
      o = shl o 5
      r = or r o
    else
      old = call hvd_get g HD_P61
      nv = and val 3
      call hvd_set g HD_P61 nv
      og = and old 1
      ng = and nv 1
      if eq og 0
        if ne ng 0
          ; the gate of channel 2 opens: it counts from the start again
          now = rdtsc
          call hvd_set g 37 now
        end
      end
    end
    call hvd_set g HD_INVAL r
    ret 1
  end
  if uge port 0x3f8
    if ule port 0x3ff
      reg = sub port 0x3f8
      if ne isin 0
        r = call hvd_ser_in g reg
      else
        call hvd_ser_out g reg val
      end
      call hvd_set g HD_INVAL r
      ret 1
    end
  end
  if eq port 0x70
    if eq isin 0
      x = and val 0x7f
      call hvd_set g HD_CMOS x
    end
    call hvd_set g HD_INVAL 0xff
    ret 1
  end
  if eq port 0x71
    ; register 0x0d says the clock chip's battery is good; the time itself reads as zeros for now
    x = call hvd_get g HD_CMOS
    if eq x 0x0d
      r = 0x80
    end
    if eq x 0x0b
      r = 0x02
    end
    call hvd_set g HD_INVAL r
    ret 1
  end
  ret 0
endfn

fn hvd_inval g:i64 -> i64
  r = call hvd_get g HD_INVAL
  ret r
endfn

; ---- the interrupt into the guest. Called before every turn
fn hvd_inject g:i64 v:buf !hw
  ; a delivery that the last exit cut short is finished first
  inj = ld64 v HVC_INJ
  x = shr inj 31
  x = and x 1
  if ne x 0
    ret
  end
  xi = ld64 v 17
  st64 v 17 0
  x = shr xi 31
  x = and x 1
  if ne x 0
    st64 v HVC_INJ xi
    ret
  end
  ctl = ld64 v 12
  ic = ld32 v 3
  ctl = and ctl 0xffffffffffe0feff
  ic = and ic 0xffffffef
  p = call hvd_irq_peek g
  if ne p 0
    rf = ld64 v HVX_RFL
    rf = shr rf 9
    rf = and rf 1
    sh = ld64 v 13
    sh = and sh 1
    if eq sh 0
      if ne rf 0
        vec = call hvd_irq_ack g
        e = or vec 0x80000000
        st64 v HVC_INJ e
        p = 0
      end
    end
  end
  if ne p 0
    ; the guest cannot take it this instant: ask the processor to hand over the moment it can
    ctl = or ctl 0x1f0100
    ic = or ic 0x10
  end
  st64 v 12 ctl
  st32 v 3 ic
endfn
