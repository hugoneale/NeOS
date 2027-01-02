; Trackpads, touch screens and pens that describe themselves as HID digitizers (usage page 0d): what their reports mean and what the
; fingers on them ask for. How the reports arrive is someone else's work (svc/touch.p over I2C). Written from the
; HID usage tables and the report layouts a precision touchpad and a touch screen have to offer. Compact P-Type.
;
;   trackpad      one finger moves, a tap or a press is the left button, two fingers tapping or pressing the right one, three the
;                 middle one; a press in the lower right corner is the right one too. Tap, then touch and move: drags. Two
;                 fingers scroll, the page following them. What the pad calls a palm is not a finger
;   touch screen  the pointer is where the finger is and the left button is down while it touches; held still for 0.7 seconds it is the
;                 right button; two fingers scroll
;   pen           hovering moves, touching is the left button, its side button the right one
;
; What goes out are the pointer events of kernel/hid.p (ptr_pack, rel_move). `now` is always the clock in ticks, 100 a second.
const TP_UNITS 4
const TP_FMAX 192
const TP_FING 10
; what a unit has, as bits: a trackpad, a touch screen, a pen, a plain mouse (what a trackpad is until it is told otherwise)
const TP_PAD 1
const TP_SCREEN 2
const TP_PEN 4
const TP_MOUSE 8
; words of TPU, 64 for each unit
const TU_HAS 0
const TU_NF 1
const TU_RID 2
; the setting that turns a mouse into a trackpad: its report, its first bit, its bits, and the bits of that whole report
const TU_MRID 3
const TU_MOFF 4
const TU_MSIZE 5
const TU_MBITS 6
; the fingers of the frame being put together: how many there will be, how many came, how many of them touch
const TU_WANT 8
const TU_GOT 9
const TU_N 10
; fingers of the frame before, when the last report came
const TU_PN 11
const TU_SEEN 12
const TU_BTN 13
; 1 when its reports carry the time
const TU_TIME 14
; trackpad: buttons the desktop was told, the pad's own button as it was, what that press stands for
const TU_SENT 16
const TU_PHYS 17
const TU_PBTN 18
; this touch: since when, most fingers, farthest from where they began (0.001 mm), 1 when it cannot be a tap
const TU_T0 19
const TU_MOST 20
const TU_FAR 21
const TU_USED 22
; what is left over of a movement and of the wheel
const TU_AX 23
const TU_AY 24
const TU_AW 25
; a tap: 0 none, 1 the button is down and waits, 2 a finger came back and drags; until when; its button
const TU_TAP 26
const TU_TAPT 27
const TU_TAPB 28
const TU_HOLD 29
; touch screen: 0 nobody, 1 touched and not yet pressed, 2 pressed, 3 scrolling, 4 waiting for every finger to go; the finger, where it
; is, where it began, when, where the scrolling is
const TU_ST 32
const TU_ID 33
const TU_X 34
const TU_Y 35
const TU_X0 36
const TU_Y0 37
const TU_TS 38
const TU_SY 39
const TU_PEN 40
static TPU 2048
; fields, 4 words each: 0 report | what it is part of << 8 | finger << 16 | bits << 24 | signed << 32 | first bit << 40; 1 usage;
; 2 smallest value (low 32 bits) and largest; 3 the length the range stands for, in 0.001 mm (0: not said)
static TPF 24576
; fingers, 8 words each, this frame and the one before for each unit: number, x, y, where it began
static TPC 5120
; the parser: 0 page, 1 and 2 smallest and largest value, 3 and 4 the same as lengths, 5 exponent, 6 unit, 7 bits, 8 count, 9 report,
; 10 usages waiting, 11 and 12 a range of usages, 13 1 when there is one; 16 on: what `push` kept
static TPS 1024
static TPN 512
; bits so far of every report, input and feature
static TPB 4096
; the fingers of one report: 0 what is known, 1 touches, 2 is a finger, 3 number, 4 x, 5 y
static TPR 1024

fn tu_get u k -> i64
  t = static TPU
  ret t.u64[u * 64 + k]
endfn

fn tu_set u k v
  t = static TPU
  t.u64[u * 64 + k] = v
endfn

; ---------------------------------------------------------------- the description
; a length as the device says it, in 0.001 mm; 0 when the unit is not a length
fn tp_len v ex un -> i64
  r = 0
  if (un & 0xff) == 0x11
    r = v * 10000
  end
  if (un & 0xff) == 0x13
    r = v * 25400
  end
  e = ex & 15
  if e >= 8
    for i e 16
      r = r / 10
    end
  else
    for i 0 e
      r = r * 10
    end
  end
  if r > 2000000
    r = 0
  end
  if r < 1000
    r = 0
  end
  ret r
endfn

; is this usage one the code below reads
fn tp_wanted us -> i64
  p = us >> 16
  k = us & 0xffff
  if p == 9
    if k - 1 u< 3
      ret 1
    end
  end
  if p == 1
    if k - 0x30 u< 2
      ret 1
    end
    if k == 0x38
      ret 1
    end
  end
  if p == 13
    if k == 0x42
      ret 1
    end
    if k == 0x47
      ret 1
    end
    if k == 0x51
      ret 1
    end
    if k == 0x54
      ret 1
    end
    if k == 0x32
      ret 1
    end
    if k == 0x44
      ret 1
    end
  end
  ret 0
endfn

fn tp_add u us off fl app fing
  s = static TPS
  f = static TPF
  n = tu_get(u, TU_NF)
  if n u>= TP_FMAX
    ret
  end
  sz = s.u64[7]
  if sz u> 32
    ret
  end
  if sz == 0
    ret
  end
  o = (u * TP_FMAX + n) * 4
  sg = 0
  if s.u64[1] < 0
    sg = 1
  end
  f.u64[o] = (s.u64[9] & 255) | (app << 8) | (fing << 16) | (sz << 24) | (sg << 32) | (off << 40)
  f.u64[o + 1] = us
  f.u64[o + 2] = (s.u64[1] & 0xffffffff) | (s.u64[2] << 32)
  f.u64[o + 3] = tp_len(s.u64[4] - s.u64[3], s.u64[5], s.u64[6])
  tu_set(u, TU_NF, n + 1)
endfn

; an input or feature item: its fields. feat 1 for a feature
fn tp_item u fl feat app fing
  s = static TPS
  us = static TPN
  b = static TPB
  ri = (s.u64[9] & 255) + feat * 256
  off = b.u64[ri]
  cnt = s.u64[8]
  if cnt u> 4096
    cnt = 4096
  end
  sz = s.u64[7] & 255
  nu = s.u64[10]
  if (fl & 3) == 2
    for i 0 cnt
      x = 0
      if s.u64[13] != 0
        x = s.u64[11] + i
        if x u> s.u64[12]
          x = s.u64[12]
        end
      else
        if nu != 0
          j = i
          if j u>= nu
            j = nu - 1
          end
          x = us.u64[j & 63]
        end
      end
      if feat == 0
        if x == 0xd0056
          tu_set(u, TU_TIME, 1)
        end
        if app != 0
          if tp_wanted(x) != 0
            tp_add(u, x, off + i * sz, fl, app, fing)
          end
        end
      else
        if x == 0xd0052
          tu_set(u, TU_MRID, s.u64[9] & 255)
          tu_set(u, TU_MOFF, off + i * sz)
          tu_set(u, TU_MSIZE, sz)
        end
      end
    end
  end
  b.u64[ri] = off + cnt * sz
endfn

; read the description d as unit u; what the unit has (TP_PAD and the others), 0 when nothing here is of use
fn tp_parse u d:buf -> i64
  n = len(d)
  if u u>= TP_UNITS
    ret 0
  end
  s = static TPS
  us = static TPN
  b = static TPB
  for i 0 64
    tu_set(u, i, 0)
    s.u64[i] = 0
  end
  for i 0 512
    b.u64[i] = 0
  end
  app = 0
  has = 0
  fing = 0
  cur = 0
  depth = 0
  fdep = 0
  sp = 0
  i = 0
  while i u< n
    c = d[i]
    i += 1
    if c == 0xfe
      if i u>= n break
      i += d[i] + 2
    else
      sz = c & 3
      if sz == 3
        sz = 4
      end
      if i + sz u> n break
      v = 0
      for k 0 sz
        v = v | (d[i + k] << (k * 8))
      end
      i += sz
      sv = v
      if sz != 0
        sv = sar(v << (64 - sz * 8), 64 - sz * 8)
      end
      t = c & 0xfc
      if t == 0x04
        s.u64[0] = v
      end
      if t == 0x14
        s.u64[1] = sv
      end
      if t == 0x24
        ; the largest value is unsigned when the smallest is not below zero, whatever its top bit says
        s.u64[2] = sv
        if s.u64[1] >= 0
          s.u64[2] = v
        end
      end
      if t == 0x34
        s.u64[3] = sv
      end
      if t == 0x44
        s.u64[4] = sv
        if s.u64[3] >= 0
          s.u64[4] = v
        end
      end
      if t == 0x54
        s.u64[5] = v
      end
      if t == 0x64
        s.u64[6] = v
      end
      if t == 0x74
        s.u64[7] = v & 255
      end
      if t == 0x84
        s.u64[9] = v
        tu_set(u, TU_RID, 1)
      end
      if t == 0x94
        s.u64[8] = v
      end
      if t == 0xa4
        if sp u< 4
          for k 0 10
            s.u64[16 + sp * 10 + k] = s.u64[k]
          end
          sp += 1
        end
      end
      if t == 0xb4
        if sp != 0
          sp -= 1
          for k 0 10
            s.u64[k] = s.u64[16 + sp * 10 + k]
          end
        end
      end
      w = v
      if sz u< 4
        w = (s.u64[0] << 16) | v
      end
      if t == 0x08
        k = s.u64[10]
        if k u< 64
          us.u64[k] = w
          s.u64[10] = k + 1
        end
      end
      if t == 0x18
        s.u64[11] = w
        s.u64[13] = 1
      end
      if t == 0x28
        s.u64[12] = w
      end
      if (c & 0x0c) == 0
        ; a main item: what it is about has been said
        x = 0
        if s.u64[10] != 0
          x = us.u64[0]
        end
        if t == 0xa0
          depth += 1
          if v == 1
            app = 0
            fing = 0
            if x == 0xd0005
              app = TP_PAD
            end
            if x == 0xd0004
              app = TP_SCREEN
            end
            if x == 0xd0002
              app = TP_PEN
            end
            if x == 0x10002
              app = TP_MOUSE
            end
          end
          if x == 0xd0022
            fing += 1
            cur = fing
            fdep = depth
          end
        end
        if t == 0xc0
          if depth == fdep
            cur = 0
            fdep = 0
          end
          if depth != 0
            depth -= 1
          end
          if depth == 0
            app = 0
          end
        end
        if t == 0x80
          tp_item(u, v, 0, app, cur)
          has = has | app
        end
        if t == 0xb0
          tp_item(u, v, 1, app, cur)
        end
        s.u64[10] = 0
        s.u64[13] = 0
      end
    end
  end
  ; only what can say where a finger is counts
  m = tu_get(u, TU_MRID)
  if tu_get(u, TU_MSIZE) != 0
    tu_set(u, TU_MBITS, b.u64[256 + m])
  end
  if tu_get(u, TU_NF) == 0
    has = 0
  end
  tu_set(u, TU_HAS, has)
  ret has
endfn

; the report that turns unit u from a mouse into a trackpad, without its number (TU_MRID), into r; its bytes, 0 when it has none
fn tp_mode u r:buf -> i64
  if tu_get(u, TU_MSIZE) == 0
    ret 0
  end
  if (tu_get(u, TU_HAS) & TP_PAD) == 0
    ret 0
  end
  n = (tu_get(u, TU_MBITS) + 7) >> 3
  if n u> len(r)
    ret 0
  end
  for i 0 n
    r[i] = 0
  end
  ; 3: a trackpad
  o = tu_get(u, TU_MOFF)
  for i 0 2
    k = (o + i) >> 3
    r[k] = r[k] | (1 << ((o + i) & 7))
  end
  ret n
endfn

; ---------------------------------------------------------------- one report
fn tp_bits b:buf off sz sg -> i64
  r = 0
  for i 0 sz
    k = off + i
    if (k >> 3) u>= len(b) break
    r = r | (((b[k >> 3] >> (k & 7)) & 1) << i)
  end
  if sg != 0
    r = sar(r << (64 - sz), 64 - sz)
  end
  ret r
endfn

; value v of the field at word o, from its own range to 0..top
fn tp_scale o v top -> i64
  f = static TPF
  x = f.u64[o + 2]
  lo = sar(x << 32, 32)
  hi = sar(x, 32)
  if hi <= lo
    ret 0
  end
  if v < lo
    ret 0
  end
  if v > hi
    ret top
  end
  ret (v - lo) * top / (hi - lo)
endfn

; a report of n bytes from unit u. A frame (every finger at one moment) can take several
fn tp_report u b:buf now
  if u u>= TP_UNITS
    ret
  end
  nb = len(b)
  if nb == 0
    ret
  end
  f = static TPF
  r = static TPR
  rid = 0
  skip = 0
  if tu_get(u, TU_RID) != 0
    rid = b[0]
    skip = 8
  end
  for i 0 128
    r.u64[i] = 0
  end
  app = 0
  btn = 0
  cc = -1
  whl = 0
  dx = 0
  dy = 0
  top = 0
  nf = tu_get(u, TU_NF)
  for i 0 nf
    o = (u * TP_FMAX + i) * 4
    w = f.u64[o]
    if (w & 255) == rid
      app = (w >> 8) & 255
      fi = (w >> 16) & 15
      us = f.u64[o + 1]
      v = tp_bits(b, skip + (w >> 40), (w >> 24) & 255, (w >> 32) & 1)
      if (us >> 16) == 9
        btn = btn | ((v & 1) << ((us & 0xffff) - 1))
      end
      if us == 0xd0054
        cc = v
      end
      if us == 0x10038
        whl = v
      end
      if app == TP_MOUSE
        if us == 0x10030
          dx = v
        end
        if us == 0x10031
          dy = v
        end
      else
        q = fi * 8
        k = r.u64[q]
        if us == 0xd0042
          r.u64[q + 1] = v
          k = k | 1
        end
        if us == 0xd0047
          r.u64[q + 2] = v
          k = k | 2
        end
        if us == 0xd0051
          r.u64[q + 3] = v
          k = k | 4
        end
        if us == 0xd0032
          r.u64[q + 6] = v
          k = k | 32
        end
        if us == 0xd0044
          r.u64[q + 7] = v
        end
        ; a finger can name its middle and its contact point: the first is taken
        ln = 32767
        if app == TP_PAD
          ln = f.u64[o + 3]
        end
        if us == 0x10030
          if (k & 8) == 0
            if ln == 0
              ln = 100000
            end
            r.u64[q + 4] = tp_scale(o, v, ln)
            k = k | 8
          end
        end
        if us == 0x10031
          if (k & 16) == 0
            if ln == 0
              ln = 60000
            end
            r.u64[q + 5] = tp_scale(o, v, ln)
            k = k | 16
          end
        end
        r.u64[q] = k
        if fi u> top
          top = fi
        end
      end
    end
  end
  if app == 0
    ret
  end
  if app == TP_MOUSE
    tp_mouse(u, btn, dx, dy, whl)
    ret
  end
  tu_set(u, TU_SEEN, now)
  if app == TP_PEN
    tp_pen(u)
    ret
  end
  tu_set(u, TU_BTN, btn)
  first = 1
  if top == 0
    ; fields that are in no finger's own group: one finger
    first = 0
  end
  if cc < 0
    ; it never says how many: every report is a frame
    cc = top + 1 - first
    tu_set(u, TU_WANT, 0)
    tu_set(u, TU_GOT, 0)
  end
  if cc > 0
    tu_set(u, TU_WANT, cc)
    tu_set(u, TU_GOT, 0)
    tu_set(u, TU_N, 0)
  else
    if tu_get(u, TU_GOT) u>= tu_get(u, TU_WANT)
      ; nobody there: a frame too
      tu_set(u, TU_WANT, 0)
      tu_set(u, TU_N, 0)
    end
  end
  c = static TPC
  want = tu_get(u, TU_WANT)
  got = tu_get(u, TU_GOT)
  for i 0 16
    fi = first + i
    if fi u> top break
    if got u>= want break
    got += 1
    q = fi * 8
    k = r.u64[q]
    ok = 0
    if (k & 24) == 24
      ok = 1
    end
    if (k & 1) != 0
      if r.u64[q + 1] == 0
        ok = 0
      end
    end
    if app == TP_PAD
      if (k & 2) != 0
        if r.u64[q + 2] == 0
          ok = 0
        end
      end
    end
    n = tu_get(u, TU_N)
    if ok != 0
      if n u< TP_FING
        p = u * 160 + n * 8
        id = fi
        if (k & 4) != 0
          id = r.u64[q + 3]
        end
        c.u64[p] = id
        c.u64[p + 1] = r.u64[q + 4]
        c.u64[p + 2] = r.u64[q + 5]
        tu_set(u, TU_N, n + 1)
      end
    end
  end
  tu_set(u, TU_GOT, got)
  if got u>= want
    if app == TP_PAD
      tp_pad(u, now)
    else
      tp_screen(u, now)
    end
  end
endfn

; what a trackpad says while it still acts as a mouse
fn tp_mouse u btn dx dy whl
  was = tu_get(u, TU_SENT)
  if dx | dy | whl | (btn ^ was) != 0
    rel_move(btn, dx, dy, whl)
    tu_set(u, TU_SENT, btn)
  end
endfn

; ---------------------------------------------------------------- trackpad
; tell the desktop: moved by dx, dy, the wheel by wh, and the buttons as they stand now
fn tp_tell u dx dy wh
  b = tu_get(u, TU_PBTN)
  if tu_get(u, TU_TAP) != 0
    b = b | tu_get(u, TU_TAPB)
  end
  was = tu_get(u, TU_SENT)
  if dx | dy | wh | (b ^ was) != 0
    x = tp_part(dx)
    y = tp_part(dy)
    rel_move(b, x, y, wh)
    x = dx - x
    y = dy - y
    if tp_abs(dx) > 12
      x = 0
    end
    if tp_abs(dy) > 12
      y = 0
    end
    if x | y != 0
      rel_move(b, x, y, 0)
    end
    tu_set(u, TU_SENT, b)
  end
endfn

; the desktop doubles a mouse's steps of more than 6 points (boot/hw.p, mouse_byte), which a trackpad that has its own way to speed up
; has no use for: a longer way goes out as two short steps, and a long one as half of it. This is the first step
fn tp_part d -> i64
  a = tp_abs(d)
  if a <= 6
    ret d
  end
  if a > 12
    a = (a + 1) / 2
  else
    a = 6
  end
  if d < 0
    ret 0 - a
  end
  ret a
endfn

fn tp_abs v -> i64
  if v < 0
    ret 0 - v
  end
  ret v
endfn

; every finger of this frame is matched with itself in the last one: in word 5 and 6 of a finger how far it came, and where it began
fn tp_match u now
  c = static TPC
  n = tu_get(u, TU_N)
  pn = tu_get(u, TU_PN)
  far = tu_get(u, TU_FAR)
  for i 0 n
    p = u * 160 + i * 8
    c.u64[p + 3] = c.u64[p + 1]
    c.u64[p + 4] = c.u64[p + 2]
    c.u64[p + 5] = 0
    c.u64[p + 6] = 0
    for j 0 pn
      q = u * 160 + 80 + j * 8
      if c.u64[q] == c.u64[p]
        c.u64[p + 3] = c.u64[q + 3]
        c.u64[p + 4] = c.u64[q + 4]
        c.u64[p + 5] = c.u64[p + 1] - c.u64[q + 1]
        c.u64[p + 6] = c.u64[p + 2] - c.u64[q + 2]
        break
      end
    end
    d = tp_abs(c.u64[p + 1] - c.u64[p + 3]) + tp_abs(c.u64[p + 2] - c.u64[p + 4])
    if d > far
      far = d
    end
  end
  tu_set(u, TU_FAR, far)
endfn

; this frame becomes the last one
fn tp_keep u
  c = static TPC
  n = tu_get(u, TU_N)
  m = n * 8
  for i 0 m
    c.u64[u * 160 + 80 + i] = c.u64[u * 160 + i]
  end
  tu_set(u, TU_PN, n)
endfn

; the pad's own button went down: which one it stands for
fn tp_which u -> i64
  c = static TPC
  f = static TPF
  n = tu_get(u, TU_N)
  if n == 2
    ret 2
  end
  if n == 3
    ret 4
  end
  if n != 1
    ret 1
  end
  ; the corner: the right 40 percent of the lowest 20
  w = 100000
  h = 60000
  nf = tu_get(u, TU_NF)
  for i 0 nf
    o = (u * TP_FMAX + i) * 4
    if ((f.u64[o] >> 8) & 255) == TP_PAD
      if f.u64[o + 3] != 0
        if f.u64[o + 1] == 0x10030
          w = f.u64[o + 3]
        end
        if f.u64[o + 1] == 0x10031
          h = f.u64[o + 3]
        end
      end
    end
  end
  if c.u64[u * 160 + 1] * 10 > w * 6
    if c.u64[u * 160 + 2] * 10 > h * 8
      ret 2
    end
  end
  ret 1
endfn

fn tp_pad u now
  c = static TPC
  n = tu_get(u, TU_N)
  pn = tu_get(u, TU_PN)
  if pn == 0
    if n != 0
      tu_set(u, TU_T0, now)
      tu_set(u, TU_MOST, 0)
      tu_set(u, TU_FAR, 0)
      tu_set(u, TU_USED, 0)
      tu_set(u, TU_AX, 0)
      tu_set(u, TU_AY, 0)
      tu_set(u, TU_AW, 0)
      if tu_get(u, TU_TAP) == 1
        tu_set(u, TU_TAP, 2)
      end
    end
  end
  if n > tu_get(u, TU_MOST)
    tu_set(u, TU_MOST, n)
  end
  tp_match(u, now)
  ; the pad's own button
  ph = tu_get(u, TU_BTN)
  if ph != tu_get(u, TU_PHYS)
    tu_set(u, TU_PHYS, ph)
    b = 0
    if ph != 0
      b = ph
      if ph == 1
        b = tp_which(u)
      end
      tu_set(u, TU_USED, 1)
      ; pressing a pad moves the finger a little: that is not meant
      tu_set(u, TU_HOLD, now + 8)
    end
    tu_set(u, TU_PBTN, b)
  end
  ; the finger that moved most, and how far they moved together
  best = 0
  dx = 0
  dy = 0
  sy = 0
  for i 0 n
    p = u * 160 + i * 8
    x = c.u64[p + 5]
    y = c.u64[p + 6]
    d = tp_abs(x) + tp_abs(y)
    if d > best
      best = d
      dx = x
      dy = y
    end
    sy += y
  end
  far = tu_get(u, TU_FAR)
  mode = 0
  if n == 1
    mode = 1
  end
  if n == 2
    mode = 2
  end
  if n u>= 2
    if tu_get(u, TU_PBTN) != 0
      mode = 1
    end
  end
  if n != pn
    ; a finger came or went: what the others seem to have moved is not meant
    mode = 0
  end
  px = 0
  py = 0
  wh = 0
  if mode == 1
    if far > 300
      if now >= tu_get(u, TU_HOLD)
        ; 8 points of the screen for a millimetre, up to 24 for a fast finger
        g = best
        if g > 1500
          g = 1500
        end
        g = 8 + g * 16 / 1500
        ax = tu_get(u, TU_AX) + dx * g
        ay = tu_get(u, TU_AY) + dy * g
        px = ax / 1000
        py = ay / 1000
        tu_set(u, TU_AX, ax - px * 1000)
        tu_set(u, TU_AY, ay - py * 1000)
      end
    end
  end
  if mode == 2
    if far > 1000
      tu_set(u, TU_USED, 1)
      aw = tu_get(u, TU_AW) + sy / 2
      wh = aw / 4000
      tu_set(u, TU_AW, aw - wh * 4000)
    end
  end
  tp_tell(u, px, py, wh)
  if n == 0
    if pn != 0
      if tu_get(u, TU_TAP) == 2
        tu_set(u, TU_TAP, 0)
        tp_tell(u, 0, 0, 0)
      end
      if tu_get(u, TU_USED) == 0
        if now - tu_get(u, TU_T0) <= 20
          if far < 1500
            m = tu_get(u, TU_MOST)
            if m u<= 3
              b = 1
              w = 18
              if m == 2
                b = 2
                w = 2
              end
              if m == 3
                b = 4
                w = 2
              end
              tu_set(u, TU_TAPB, b)
              tu_set(u, TU_TAPT, now + w)
              tu_set(u, TU_TAP, 1)
              tp_tell(u, 0, 0, 0)
            end
          end
        end
      end
    end
  end
  tp_keep(u)
endfn

; ---------------------------------------------------------------- touch screen
fn tp_at u btn wh
  ptr_push(ptr_pack(1, btn, tu_get(u, TU_X), tu_get(u, TU_Y), wh))
endfn

fn tp_screen u now
  c = static TPC
  n = tu_get(u, TU_N)
  st = tu_get(u, TU_ST)
  if st == 0
    if n != 0
      p = u * 160
      tu_set(u, TU_ID, c.u64[p])
      tu_set(u, TU_X, c.u64[p + 1])
      tu_set(u, TU_Y, c.u64[p + 2])
      tu_set(u, TU_X0, c.u64[p + 1])
      tu_set(u, TU_Y0, c.u64[p + 2])
      tu_set(u, TU_TS, now)
      tu_set(u, TU_ST, 1)
      tp_at(u, 0, 0)
      st = 1
    end
  end
  if n == 0
    if st == 1
      ; shorter than the wait for a second finger: a press and a release
      tp_at(u, 1, 0)
      tp_at(u, 0, 0)
    end
    if st == 2
      tp_at(u, 0, 0)
    end
    tu_set(u, TU_ST, 0)
    tu_set(u, TU_PN, 0)
    ret
  end
  tu_set(u, TU_PN, n)
  found = 0
  moved = 0
  sy = 0
  for i 0 n
    p = u * 160 + i * 8
    sy += c.u64[p + 2]
    if c.u64[p] == tu_get(u, TU_ID)
      found = 1
      if c.u64[p + 1] != tu_get(u, TU_X)
        moved = 1
      end
      if c.u64[p + 2] != tu_get(u, TU_Y)
        moved = 1
      end
      if st u<= 2
        tu_set(u, TU_X, c.u64[p + 1])
        tu_set(u, TU_Y, c.u64[p + 2])
      end
    end
  end
  sy = sy / n
  if st == 1
    if n u>= 2
      tu_set(u, TU_ST, 3)
      tu_set(u, TU_SY, sy)
      tu_set(u, TU_MOST, n)
      ret
    end
  end
  if st u<= 2
    if found == 0
      ; its finger has gone and another is there: the press ends, and the other one starts nothing
      if st == 1
        tp_at(u, 1, 0)
      end
      tp_at(u, 0, 0)
      tu_set(u, TU_ST, 4)
      ret
    end
  end
  if st == 1
    d = tp_abs(tu_get(u, TU_X) - tu_get(u, TU_X0)) + tp_abs(tu_get(u, TU_Y) - tu_get(u, TU_Y0))
    if d > 250
      ; pressed where the finger came down, so that what it takes hold of is what was under it
      ptr_push(ptr_pack(1, 1, tu_get(u, TU_X0), tu_get(u, TU_Y0), 0))
      tu_set(u, TU_ST, 2)
      tp_at(u, 1, 0)
    end
    ret
  end
  if st == 2
    if moved != 0
      tp_at(u, 1, 0)
    end
  end
  if st == 3
    if n == tu_get(u, TU_MOST)
      w = (sy - tu_get(u, TU_SY)) / 1000
      if w != 0
        tu_set(u, TU_SY, tu_get(u, TU_SY) + w * 1000)
        tp_at(u, 0, w)
      end
    else
      tu_set(u, TU_MOST, n)
      tu_set(u, TU_SY, sy)
    end
  end
endfn

; ---------------------------------------------------------------- pen
fn tp_pen u
  r = static TPR
  q = 0
  if (r.u64[0] & 24) != 24
    q = 8
  end
  k = r.u64[q]
  if (k & 24) != 24
    ret
  end
  near = 1
  if (k & 32) != 0
    near = r.u64[q + 6]
  end
  b = 0
  if near != 0
    if r.u64[q + 1] != 0
      b = 1
    end
    if r.u64[q + 7] != 0
      b = 2
    end
    tu_set(u, TU_X, r.u64[q + 4])
    tu_set(u, TU_Y, r.u64[q + 5])
  end
  if near | (b ^ tu_get(u, TU_PEN)) != 0
    tp_at(u, b, 0)
  end
  tu_set(u, TU_PEN, b)
endfn

; ---------------------------------------------------------------- time
; call it every tick or so: a tap's button is let go, a finger that stays still becomes the right button, and a finger whose
; going was never told is let go
fn tp_tick u now
  has = tu_get(u, TU_HAS)
  if has == 0
    ret
  end
  quiet = now - tu_get(u, TU_SEEN)
  if (has & TP_PAD) != 0
    if tu_get(u, TU_TAP) == 1
      if now >= tu_get(u, TU_TAPT)
        tu_set(u, TU_TAP, 0)
        tp_tell(u, 0, 0, 0)
      end
    end
    if tu_get(u, TU_PN) != 0
      if quiet > 15
        if tu_get(u, TU_PHYS) == 0
          tu_set(u, TU_USED, 1)
          tu_set(u, TU_N, 0)
          tp_pad(u, now)
        end
      end
    end
  end
  if (has & TP_SCREEN) != 0
    st = tu_get(u, TU_ST)
    held = now - tu_get(u, TU_TS)
    if st == 1
      if held >= 5
        tp_at(u, 1, 0)
        tu_set(u, TU_ST, 2)
        st = 2
      end
    end
    if st == 2
      if held >= 70
        d = tp_abs(tu_get(u, TU_X) - tu_get(u, TU_X0)) + tp_abs(tu_get(u, TU_Y) - tu_get(u, TU_Y0))
        if d <= 250
          tp_at(u, 0, 0)
          tp_at(u, 2, 0)
          tp_at(u, 0, 0)
          tu_set(u, TU_ST, 4)
        else
          ; it has moved: from now on it is a drag, however still it is held
          tu_set(u, TU_X0, -100000)
        end
      end
    end
    if st != 0
      if quiet > 15
        tu_set(u, TU_N, 0)
        tp_screen(u, now)
      end
    end
  end
endfn

; whatever unit u holds down is let go: its device is being started again
fn tp_drop u now
  tu_set(u, TU_BTN, 0)
  tu_set(u, TU_N, 0)
  tu_set(u, TU_USED, 1)
  if (tu_get(u, TU_HAS) & TP_PAD) != 0
    tu_set(u, TU_TAP, 0)
    tp_pad(u, now)
  end
  if (tu_get(u, TU_HAS) & TP_SCREEN) != 0
    tp_screen(u, now)
  end
endfn
