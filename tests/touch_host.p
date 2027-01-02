; The trackpad and touch screen driver (kernel/i2chid.p, kernel/touch.p) as a Linux program, for tests/test_touch.py. The hardware is
; made up here: up to two bus controllers of the kind AMD and Intel use, register by register, with devices on them that speak HID
; over I2C. They are strict: a register written at a time the manual forbids, a queue that overflows and a byte read that is not there are
; told as "E n".
; stdin is bytes, one command after another:
;   1 row ctrl addr reg(2) vid(2) pid(2) flags n(2) description     a device. flags: 1 says its last report again when it has no new
;                                                                  one, 2 Intel's controller, held in reset
;   2 row n(2) report                                              its next report
;   3 n                                                            n ticks pass, the driver is called in each
;   4 row what                                                     0 all is well, 1 does not answer, 2 the controller stands still
;   5                                                              what the driver knows of each device
; stdout: "P kind buttons x y wheel" a pointer event, "F row report bytes" a setting written, "C row n" a command, "D row ..." for 5
static IN 1048576
static OUT 262144
static G 256
; G: 0 output length, 1 clock, 2 rows, 3 calls of the status register, 4 somebody stands still
static RG 4096
; RG, 128 words for each controller: 0 on, 1 target, 2 CTL, 3 abort, 4 queue head, 5 queue tail, 6 reset (Intel), 7 transfer runs,
; 8 bytes written in it, 9 where the reading is, 10 what is read (0 input, 1 HID description, 2 report description, 3 nothing), 11 row,
; 12 asked and not taken, 16 to 79 the queue, 80 on FSH FSL SSH SSL HOLD
static WB 1024
static DV 4096
; DV, 32 words for each row: 0 there, 1 controller, 2 address, 3 register, 4 vendor, 5 product, 6 flags, 7 description's length,
; 8 what is wrong with it, 9 reports waiting: first, 10 after the last, 11 awake, 12 has said that its reset is done
static DS 16384
static RQ 262144
; RQ: for each row 256 reports of 128 bytes: length, then the report

fn g k -> i64
  s = static G
  ret s.u64[k]
endfn

fn gs k v
  s = static G
  s.u64[k] = v
endfn

fn flush
  o = static OUT
  k = g(0)
  if k != 0
    s = slice o 0 k
    r = syscall 1 1 s
  end
  gs(0, 0)
endfn

fn out c
  o = static OUT
  k = g(0)
  o[k] = c
  gs(0, k + 1)
  if k u> 262000
    flush()
  end
endfn

fn num v
  out(32)
  if v < 0
    out(45)
    num1(0 - v)
  else
    num1(v)
  end
endfn

fn num1 v
  d = 1
  while v / d >= 10
    d = d * 10
  end
  while d > 0
    out(48 + v / d % 10)
    d = d / 10
  end
endfn

fn wrong n
  out(69)
  num(n)
  out(10)
endfn

fn ticks_now -> i64
  if g(4) != 0
    gs(1, g(1) + 1)
  end
  ret g(1)
endfn

fn ih_nap n
  gs(1, g(1) + n)
endfn

fn ptr_push w
  out(80)
  num(w & 15)
  num((w >> 4) & 255)
  x = (w >> 16) & 0xffff
  y = (w >> 32) & 0xffff
  if (w & 15) == 0
    x = sar(x << 48, 48)
    y = sar(y << 48, 48)
  end
  num(x)
  num(y)
  num(sar(w << 8, 56))
  out(10)
endfn

fn mouse_put b0 cx cy
  gs(5, g(5) + 1)
endfn

fn dv r k -> i64
  d = static DV
  ret d.u64[r * 32 + k]
endfn

fn dvs r k v
  d = static DV
  d.u64[r * 32 + k] = v
endfn

fn rg c k -> i64
  d = static RG
  ret d.u64[c * 128 + k]
endfn

fn rgs c k v
  d = static RG
  d.u64[c * 128 + k] = v
endfn

fn w16 v k -> i64
  ret (v >> (k * 8)) & 255
endfn

; byte k of what row r's device answers
fn answer r what k -> i64
  if what == 1
    v = 0
    if k u< 2
      v = w16(30, k)
    end
    if k == 3
      v = 1
    end
    if k - 4 u< 2
      v = w16(dv(r, 7), k - 4)
    end
    ; report description at 0x21, input 0x24 of 64 bytes, command 0x22, data 0x23
    if k == 6
      v = 0x21
    end
    if k == 8
      v = 0x24
    end
    if k == 10
      v = 64
    end
    if k == 16
      v = 0x22
    end
    if k == 18
      v = 0x23
    end
    if k - 20 u< 2
      v = w16(dv(r, 4), k - 20)
    end
    if k - 22 u< 2
      v = w16(dv(r, 5), k - 22)
    end
    ret v
  end
  if what == 2
    d = static DS
    if k u< dv(r, 7)
      ret d[r * 4096 + k]
    end
    ret 0
  end
  if what == 0
    if dv(r, 12) == 0
      ret 0
    end
    h = dv(r, 9)
    if h == dv(r, 10)
      if (dv(r, 6) & 1) == 0
        ret 0
      end
      if h == 0
        ret 0
      end
      h -= 1
    end
    q = static RQ
    at = (r * 256 + (h & 255)) * 128
    n = q[at] + 2
    if k u< 2
      ret w16(n, k)
    end
    if k u< n
      ret q[at + k - 1]
    end
  end
  ret 0
endfn

; the bytes of a write have all come: a stop, or a start to read
fn taken c read
  n = rg(c, 8)
  r = rg(c, 11)
  w = static WB
  b = c * 512
  what = 0
  if n != 0
    what = 3
    reg = w[b] | (w[b + 1] << 8)
    if reg == dv(r, 3)
      what = 1
    end
    if reg == 0x21
      what = 2
    end
    if reg == 0x22
      op = w[b + 3] & 15
      if n == 4
        out(67)
        num(r)
        num(op)
        num(w[b + 2])
        out(10)
        if op == 1
          dvs(r, 12, 0)
          dvs(r, 9, 0)
          dvs(r, 10, 0)
        end
        if op == 8
          dvs(r, 11, 1 - (w[b + 2] & 1))
        end
      else
        out(70)
        num(r)
        for i 2 n
          num(w[b + i])
        end
        out(10)
      end
    end
  end
  if read != 0
    if what == 3
      wrong(9)
    end
  end
  rgs(c, 10, what)
  rgs(c, 8, 0)
endfn

; the transfer is over
fn done c
  r = rg(c, 11)
  if rg(c, 8) != 0
    taken(c, 0)
  else
    if rg(c, 10) == 0
      if rg(c, 9) u>= 2
        if dv(r, 12) == 0
          dvs(r, 12, 1)
        else
          h = dv(r, 9)
          if h != dv(r, 10)
            q = static RQ
            n = q[(r * 256 + (h & 255)) * 128] + 2
            if rg(c, 9) != n
              ; the report was not read whole
              wrong(8)
            end
            dvs(r, 9, h + 1)
          end
        end
      end
    end
  end
  rgs(c, 7, 0)
endfn

fn ctl i -> i64
  ret dv(i, 1)
endfn

fn dw_wr i off v
  c = ctl(i)
  if off == 0x204
    rgs(c, 6, v)
    ret
  end
  if off == 0x6c
    if (v & 2) != 0
      rgs(c, 7, 0)
      rgs(c, 8, 0)
      v = v & 1
    end
    if rg(c, 7) != 0
      if v == 0
        wrong(1)
      end
    end
    rgs(c, 0, v & 1)
    rgs(c, 4, 0)
    rgs(c, 5, 0)
    rgs(c, 3, 0)
    ret
  end
  if off == 0x10
    if rg(c, 0) == 0
      wrong(2)
    end
    if rg(c, 3) != 0
      ; after an abort nothing more is taken
      ret
    end
    if rg(c, 7) == 0
      rgs(c, 7, 1)
      rgs(c, 8, 0)
      rgs(c, 9, 0)
      rgs(c, 10, 0)
      r = -1
      for k 0 4
        if dv(k, 0) != 0
          if dv(k, 1) == c
            if dv(k, 2) == rg(c, 1)
              if dv(k, 8) != 1
                r = k
              end
            end
          end
        end
      end
      if r < 0
        rgs(c, 3, 1)
        rgs(c, 7, 0)
        ret
      end
      rgs(c, 11, r)
    end
    if (v & 0x100) == 0
      w = static WB
      n = rg(c, 8)
      w[c * 512 + n] = v
      rgs(c, 8, n + 1)
    else
      if rg(c, 8) != 0
        if (v & 0x400) == 0
          wrong(3)
        end
        taken(c, 1)
      end
      k = rg(c, 9)
      t = rg(c, 5)
      if t - rg(c, 4) u>= 32
        wrong(4)
      end
      rgs(c, 16 + (t & 63), answer(rg(c, 11), rg(c, 10), k))
      rgs(c, 5, t + 1)
      rgs(c, 9, k + 1)
    end
    if (v & 0x200) != 0
      done(c)
    end
    ret
  end
  ; everything else can only be set while the controller is off
  if rg(c, 0) != 0
    wrong(5)
  end
  if off == 4
    rgs(c, 1, v)
  end
  if off == 0
    rgs(c, 2, v)
  end
  if off - 0x14 u< 16
    rgs(c, 80 + (off >> 2), v)
  end
endfn

fn dw_rd i off -> i64
  c = ctl(i)
  if off == 0x204
    ret rg(c, 6)
  end
  if (dv(i, 6) & 2) != 0
    if rg(c, 6) != 3
      ret 0xffffffff
    end
  end
  if off == 0xfc
    ret 0x44570140
  end
  if off == 0xf4
    ; queues of 32
    ret 0x1f1f00
  end
  if off == 0x9c
    ret rg(c, 0)
  end
  if off == 0x6c
    ret rg(c, 0)
  end
  if off == 0x34
    ret rg(c, 3) << 6
  end
  if off == 0x80
    ret 1
  end
  if off == 0x54
    rgs(c, 3, 0)
    ret 0
  end
  if off == 0x70
    if g(4) != 0
      ret 0x20
    end
    ; ready only every third time it is asked
    n = g(3) + 1
    gs(3, n)
    if n % 3 != 0
      ret 0x24 & (4 | (rg(c, 7) << 5))
    end
    s = 6 | (rg(c, 7) << 5)
    if rg(c, 4) != rg(c, 5)
      s = s | 8
    end
    ret s
  end
  if off == 0x10
    h = rg(c, 4)
    if h == rg(c, 5)
      wrong(6)
      ret 0
    end
    rgs(c, 4, h + 1)
    ret rg(c, 16 + (h & 63))
  end
  if off - 0x14 u< 16
    ret rg(c, 80 + (off >> 2))
  end
  ret 0
endfn

fn main -> i64
  b = static IN
  n = 0
  loop
    s = slice b n 65536
    r = syscall 0 0 s
    if r <= 0 break
    n += r
    if n u> 900000 break
  end
  p = 0
  while p u< n
    op = b[p]
    r = b[p + 1]
    if op == 1
      dvs(r, 0, 1)
      dvs(r, 1, b[p + 2])
      dvs(r, 2, b[p + 3])
      dvs(r, 3, b[p + 4] | (b[p + 5] << 8))
      dvs(r, 4, b[p + 6] | (b[p + 7] << 8))
      dvs(r, 5, b[p + 8] | (b[p + 9] << 8))
      fl = b[p + 10]
      dvs(r, 6, fl)
      m = b[p + 11] | (b[p + 12] << 8)
      dvs(r, 7, m)
      d = static DS
      for i 0 m
        d[r * 4096 + i] = b[p + 13 + i]
      end
      ih_set(r, IH_BASE, 0x1000 * (b[p + 2] + 1))
      ih_set(r, IH_ADDR, b[p + 3])
      ih_set(r, IH_REG, b[p + 4] | (b[p + 5] << 8))
      ih_set(r, IH_SPEED, 400000)
      ih_set(r, IH_KIND, 1 + (fl >> 1))
      ic_set(r, IC_ON, 2)
      gs(2, r + 1)
      p += 13 + m
    end
    if op == 2
      m = b[p + 2] | (b[p + 3] << 8)
      q = static RQ
      t = dv(r, 10)
      at = (r * 256 + (t & 255)) * 128
      q[at] = m
      for i 0 m
        q[at + 1 + i] = b[p + 4 + i]
      end
      dvs(r, 10, t + 1)
      p += 4 + m
    end
    if op == 3
      for i 0 r
        gs(1, g(1) + 1)
        for k 0 g(2)
          x = ic_poll(k, g(1))
        end
      end
      p += 2
    end
    if op == 4
      dvs(r, 8, b[p + 2])
      gs(4, 0)
      if b[p + 2] == 2
        gs(4, 1)
      end
      p += 3
    end
    if op == 5
      for k 0 g(2)
        out(68)
        num(k)
        num(ic_get(k, IC_ON))
        num(ic_get(k, IC_STEP))
        num(tu_get(k, TU_HAS))
        num(tu_get(k, TU_NF))
        num(ic_get(k, IC_COUNT))
        num(ic_get(k, IC_FAILS))
        out(10)
      end
      p += 1
    end
    if op - 1 u>= 5
      wrong(7)
      break
    end
  end
  flush()
  ret 0
endfn
