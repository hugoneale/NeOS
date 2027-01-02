; HID over I2C: how a trackpad or touch screen inside a laptop is talked to, and the bus controller it hangs on. The controller is
; Synopsys's "DesignWare" block, which AMD builds into its processors and Intel into its chipsets; what its registers mean was
; taken from the FreeBSD driver (sys/dev/ichiic, BSD licence), and the talk with the device from Microsoft's public description of HID over I2C.
; Where everything is comes from the PC's ACPI tables (the rows of kernel/i2crow.p), and what the reports mean is kernel/touch.p's.
;
; No interrupts: once a tick each device is asked for the length of its next report, two bytes, and the rest is read only when there
; is one. Nothing waits for ever: a transfer that stands still for three ticks is given up, and a device that fails again and again is
; started afresh, at first after a second and then less and less often.
;
; What it needs from whoever runs it: dw_rd(c, off), dw_wr(c, off, v) for the registers of the controller of row c,
; ticks_now() and ih_nap(ticks). Compact P-Type.
const DW_CTL 0x00
const DW_TAR 0x04
const DW_DATA 0x10
const DW_SSH 0x14
const DW_SSL 0x18
const DW_FSH 0x1c
const DW_FSL 0x20
const DW_MASK 0x30
const DW_RAW 0x34
const DW_RXTL 0x38
const DW_TXTL 0x3c
const DW_CLR 0x40
const DW_CLRABRT 0x54
const DW_EN 0x6c
const DW_STA 0x70
const DW_HOLD 0x7c
const DW_WHY 0x80
const DW_ENST 0x9c
const DW_PARAM 0xf4
const DW_TYPE 0xfc
; words of ICS, 32 for each device
const IC_ON 0
; 0 not started, 1 works, 2 to be started again at IC_WHEN
const IC_WHEN 1
const IC_FAILS 2
const IC_BACK 3
; the ticks to wait the next time; the controller's queue; where it has got to (for the report): the step that failed
const IC_DEPTH 4
const IC_STEP 5
const IC_ERR 6
; from the device's description: report description's length and register, input register and longest input, command and data register, ids
const IC_RDLEN 8
const IC_RDREG 9
const IC_INMAX 10
const IC_CMD 11
const IC_DAT 12
const IC_VEN 13
const IC_PRO 14
const IC_LASTN 15
const IC_BUSY 16
; the last time something came, reports so far, failed reads since the last good one
const IC_COUNT 17
const IC_MISS 18
const IC_TICK 19
static ICS 1024
; the device each controller is set to (+ 1), by the first row that has that controller
static ICC 64
static ICW 256
static ICR 4096
static ICB 1024
static ICL 4096

fn ic_get i k -> i64
  s = static ICS
  ret s.u64[i * 32 + k]
endfn

fn ic_set i k v
  s = static ICS
  s.u64[i * 32 + k] = v
endfn

; the first row on the same controller as row i: two devices can share one
fn dw_of i -> i64
  for k 0 i
    if ih_get(k, IH_BASE) == ih_get(i, IH_BASE)
      ret k
    end
  end
  ret i
endfn

; switch the controller off (on 0) or on, and wait until it is so; 0, or -5
fn dw_enable i on -> i64
  dw_wr(i, DW_EN, on)
  t = ticks_now()
  n = 0
  loop
    if (dw_rd(i, DW_ENST) & 1) == on
      ret 0
    end
    n += 1
    if (n & 255) == 0
      if ticks_now() - t u> 3 break
    end
  end
  ret -5
endfn

; set row i's controller up for row i's device; 0 or negative
fn dw_select i -> i64
  c = static ICC
  k = dw_of(i)
  if c.u64[k] == i + 1
    ret 0
  end
  c.u64[k] = 0
  ty = dw_rd(i, DW_TYPE) & 0xffffffff
  if ty != 0x44570140
    if ih_get(i, IH_KIND) != 2
      ret -19
    end
    ; Intel's comes up held in reset
    dw_wr(i, 0x204, 0)
    dw_wr(i, 0x204, 3)
    ty = dw_rd(i, DW_TYPE) & 0xffffffff
    if ty != 0x44570140
      ret -19
    end
  end
  if ih_get(i, IH_KIND) == 2
    ; out of reset, whoever used it before
    if (dw_rd(i, 0x204) & 3) != 3
      dw_wr(i, 0x204, 3)
    end
  end
  if dw_enable(i, 0) != 0
    ret -5
  end
  dw_wr(i, DW_MASK, 0)
  ; the clock, in the controller's own ticks: what the tables say, or what the firmware left there when that is no faster than is
  ; right for a controller that runs at 150 MHz, which is as fast as they come
  fast = 1
  if ih_get(i, IH_SPEED) u< 400000
    fast = 0
  end
  rh = DW_SSH
  rl = DW_SSL
  h0 = 600
  l0 = 720
  if fast != 0
    rh = DW_FSH
    rl = DW_FSL
    h0 = 90
    l0 = 200
  end
  h = ih_get(i, IH_HCNT)
  l = ih_get(i, IH_LCNT)
  if ic_min(h, l) == 0
    h = ic_max(dw_rd(i, rh) & 0xffff, h0)
    l = ic_max(dw_rd(i, rl) & 0xffff, l0)
    if h > 2000
      h = h0
    end
    if l > 2000
      l = l0
    end
  end
  dw_wr(i, rh, h)
  dw_wr(i, rl, l)
  hd = ih_get(i, IH_HOLD)
  if hd == 0
    hd = dw_rd(i, DW_HOLD) & 0xffff
    if hd == 0
      hd = 45
    end
  end
  dw_wr(i, DW_HOLD, hd)
  ; the one who asks, never one who answers; a second start without a stop is allowed
  m = 0x63
  if fast != 0
    m = 0x65
  end
  dw_wr(i, DW_CTL, m)
  dw_wr(i, DW_TAR, ih_get(i, IH_ADDR))
  dw_wr(i, DW_RXTL, 0)
  dw_wr(i, DW_TXTL, 0)
  d = ((dw_rd(i, DW_PARAM) >> 8) & 255) + 1
  if d u< 4
    d = 16
  end
  ic_set(i, IC_DEPTH, ic_min(d, 32))
  if dw_enable(i, 1) != 0
    ret -5
  end
  x = dw_rd(i, DW_CLR)
  c.u64[k] = i + 1
  ret 0
endfn

; a transfer went wrong: the controller is stopped, and set up again before the next one
fn dw_fail i
  c = static ICC
  ; 2: give the transfer up and let go of the bus
  dw_wr(i, DW_EN, 3)
  for n 0 2000
    if (dw_rd(i, DW_EN) & 2) == 0 break
  end
  x = dw_enable(i, 0)
  c.u64[dw_of(i)] = 0
endfn

; the first nw bytes of ICW out, then n bytes into r, and a stop at the end when `stop` is 1. 0; -6 the device did not answer, -5 it stood still
fn dw_run i nw r:buf n stop -> i64
  w = static ICW
  all = nw + n
  dep = ic_get(i, IC_DEPTH)
  sent = 0
  got = 0
  t = ticks_now()
  idle = 0
  loop
    st = dw_rd(i, DW_STA)
    idle += 1
    if sent u< all
      if (st & 2) != 0
        v = 0x100
        go = 0
        if sent u< nw
          v = w[sent]
          go = 1
        else
          if sent - nw - got u< dep
            go = 1
          end
          if sent == nw
            if nw != 0
              v = 0x500
            end
          end
        end
        if sent + 1 == all
          if stop != 0
            v = v | 0x200
          end
        end
        if go != 0
          dw_wr(i, DW_DATA, v)
          sent += 1
          idle = 0
        end
      end
    end
    if got u< n
      if (st & 8) != 0
        r[got] = dw_rd(i, DW_DATA)
        got += 1
        idle = 0
      end
    end
    if (dw_rd(i, DW_RAW) & 0x40) != 0
      ic_set(i, IC_ERR, dw_rd(i, DW_WHY) & 0xffffffff)
      x = dw_rd(i, DW_CLRABRT)
      dw_fail(i)
      ret -6
    end
    if sent == all
      if got == n
        if stop == 0
          ret 0
        end
        ; the last byte is out and the bus is free
        if (dw_rd(i, DW_STA) & 0x24) == 4
          if (dw_rd(i, DW_RAW) & 0x40) == 0
            ret 0
          end
        end
      end
    end
    if idle == 0
      t = ticks_now()
    end
    if (idle & 255) == 255
      if ticks_now() - t u> 3 break
    end
  end
  ic_set(i, IC_ERR, -5)
  dw_fail(i)
  ret -5
endfn

; a whole transfer: the first nw bytes of ICW out, n bytes into r
fn ic_xfer i nw r:buf n -> i64
  e = dw_select(i)
  if e != 0
    ic_set(i, IC_ERR, e)
    ret e
  end
  ret dw_run(i, nw, r, n, 1)
endfn

; the next report of device i into ICB. Its length with the two bytes that say it, 0 when there is none, or negative
fn ic_next i -> i64
  e = dw_select(i)
  if e != 0
    ret e
  end
  b = static ICB
  e = dw_run(i, 0, b, 2, 0)
  if e != 0
    ret e
  end
  n = b[0] | (b[1] << 8)
  if n - 3 u> ic_get(i, IC_INMAX) - 3
    ; nothing there. The transfer has to end with a byte that is not wanted
    t = slice b 2 1
    e = dw_run(i, 0, t, 1, 1)
    if e != 0
      ret e
    end
    ret 0
  end
  m = n - 2
  t = slice b 2 m
  e = dw_run(i, 0, t, m, 1)
  if e != 0
    ret e
  end
  ret n
endfn

; two bytes at place k of what is sent
fn ic_w2 k v
  w = static ICW
  w[k] = v
  w[k + 1] = v >> 8
endfn

; a command to device i: 1 reset, 8 power (arg 0 on, 1 sleep)
fn ic_cmd i op arg -> i64
  ic_w2(0, ic_get(i, IC_CMD))
  ic_w2(2, (op << 8) | arg)
  r = static ICR
  ret ic_xfer(i, 4, r, 0)
endfn

; feature report number rid of n bytes, which stand in ICR
fn ic_feature i rid n -> i64
  w = static ICW
  r = static ICR
  if n u> 200
    ret -22
  end
  ic_w2(0, ic_get(i, IC_CMD))
  k = 4
  if rid u< 15
    ic_w2(2, 0x330 | rid)
  else
    ic_w2(2, 0x33f)
    w[4] = rid
    k = 5
  end
  ic_w2(k, ic_get(i, IC_DAT))
  ; the length counts itself and the report's number
  m = 2
  if rid != 0
    m = 3
  end
  ic_w2(k + 2, n + m)
  k += 4
  if rid != 0
    w[k] = rid
    k += 1
  end
  for j 0 n
    w[k + j] = r[j]
  end
  ret ic_xfer(i, k + n, r, 0)
endfn

; start device i: what it is, its description, and a trackpad told to be one. 1 when it works, otherwise IC_STEP says how far it came
fn ic_start i -> i64
  r = static ICR
  ic_set(i, IC_ON, 2)
  ic_set(i, IC_MISS, 0)
  ic_set(i, IC_LASTN, 0)
  ic_set(i, IC_STEP, 1)
  ic_w2(0, ih_get(i, IH_REG))
  e = -1
  for k 0 3
    ; a device that sleeps may miss the first call
    e = ic_xfer(i, 2, r, 30)
    if e != -6 break
    ih_nap(2)
  end
  if e != 0
    ret 0
  end
  ic_set(i, IC_STEP, 2)
  if (r[0] | (r[1] << 8)) != 30
    ret 0
  end
  ic_set(i, IC_RDLEN, r[4] | (r[5] << 8))
  ic_set(i, IC_RDREG, r[6] | (r[7] << 8))
  ic_set(i, IC_INMAX, ic_min(ic_max(r[10] | (r[11] << 8), 3), 1024))
  ic_set(i, IC_CMD, r[16] | (r[17] << 8))
  ic_set(i, IC_DAT, r[18] | (r[19] << 8))
  ic_set(i, IC_VEN, r[20] | (r[21] << 8))
  ic_set(i, IC_PRO, r[22] | (r[23] << 8))
  n = ic_get(i, IC_RDLEN)
  if n - 1 u>= 4096
    ret 0
  end
  ic_set(i, IC_STEP, 3)
  e = ic_cmd(i, 8, 0)
  if e != 0
    ret 0
  end
  ih_nap(6)
  ic_set(i, IC_STEP, 4)
  e = ic_cmd(i, 1, 0)
  if e != 0
    ret 0
  end
  ; it says that it is done with an empty report. Half a second is plenty; one that says nothing is asked all the same
  ih_nap(5)
  for k 0 22
    if ic_next(i) == 0 break
    ih_nap(2)
  end
  ic_set(i, IC_STEP, 5)
  ic_w2(0, ic_get(i, IC_RDREG))
  e = ic_xfer(i, 2, r, n)
  if e != 0
    ret 0
  end
  ic_set(i, IC_STEP, 6)
  ds = slice r 0 n
  if tp_parse(i, ds) == 0
    ret 0
  end
  ic_set(i, IC_STEP, 7)
  m = tp_mode(i, r)
  if m != 0
    e = ic_feature(i, tu_get(i, TU_MRID), m)
    ; one that will not be told stays a mouse, and is read as one
    ih_nap(1)
  end
  ic_set(i, IC_STEP, 0)
  ic_set(i, IC_ON, 1)
  ic_set(i, IC_BACK, 0)
  ic_set(i, IC_BUSY, ticks_now())
  ret 1
endfn

; it does not work: try again later, each time later
fn ic_later i now
  b = ic_get(i, IC_BACK)
  if b == 0
    b = 50
  end
  b = ic_min(b * 2, 3000)
  ic_set(i, IC_BACK, b)
  ic_set(i, IC_ON, 2)
  ic_set(i, IC_WHEN, now + b)
  ic_set(i, IC_FAILS, ic_get(i, IC_FAILS) + 1)
endfn

; once a tick: what device i has to say. 1 when something came
fn ic_poll i now -> i64
  on = ic_get(i, IC_ON)
  if on != 1
    if on == 2
      if now >= ic_get(i, IC_WHEN)
        if ic_start(i) == 0
          ic_later(i, ticks_now())
        end
      end
    end
    ret 0
  end
  ; nobody has touched it for two seconds: every other tick will do
  if now - ic_get(i, IC_BUSY) > 200
    if (now & 1) != 0
      tp_tick(i, now)
      ret 0
    end
  end
  b = static ICB
  l = static ICL
  any = 0
  for k 0 6
    n = ic_next(i)
    if n < 0
      m = ic_get(i, IC_MISS) + 1
      if n == -5
        ; the controller stands still, as it does after the PC has slept
        m += 15
      end
      ic_set(i, IC_MISS, m)
      if m > 40
        ; not a word for 40 ticks: start it again
        tp_drop(i, now)
        ic_later(i, now)
        ret any
      end
      break
    end
    ic_set(i, IC_MISS, 0)
    if n == 0 break
    ; some say their last report again when they have no new one
    same = 0
    if n == ic_get(i, IC_LASTN)
      same = 1
      for j 0 n
        if b[j] != l[i * 1024 + j]
          same = 0
          break
        end
      end
    end
    if same != 0
      ; a finger that lies still, when the reports carry no time that would tell the two apart
      if tu_get(i, TU_TIME) == 0
        tu_set(i, TU_SEEN, now)
      end
      break
    end
    for j 0 n
      l[i * 1024 + j] = b[j]
    end
    ic_set(i, IC_LASTN, n)
    ln = n - 2
    rp = slice b 2 ln
    tp_report(i, rp, now)
    ic_set(i, IC_COUNT, ic_get(i, IC_COUNT) + 1)
    ic_set(i, IC_BUSY, now)
    any = 1
  end
  tp_tick(i, now)
  ret any
endfn

fn ic_min a b -> i64
  if a < b
    ret a
  end
  ret b
endfn

fn ic_max a b -> i64
  if a > b
    ret a
  end
  ret b
endfn
