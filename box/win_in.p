; box/win_in.p: what the person types, and reading it (after box/win_file.p): the program's standard input, the scanf family, atof, and
; the few questions a program asks about the console. What is typed is the window's (prog/box.p): it hands over whole lines, each with
; 13 10 at its end, and Ctrl+Z on a line of its own ends the input. A program that wants more than is there waits: its thread is put
; aside, and when a line comes the question it asked is asked again from the start, so nothing is half read.
; The file that includes this one brings wh_inn -> i64 (letters waiting), wh_in i, wh_indrop n, wh_inend -> i64 (1: no more will come)
; and wh_inask (the program waits for the person).
;
; WYS: 0 a letter put back + 1, 1 the end was met, 2 where scanf reads (0 memory, 1 the person, 2 an open file), 3 the address or file,
; 4 the letter there (-1 none), 5 it was fetched, 6 how many were read, 7 more has to be typed first, 8 digits, 9 power of ten, 10 below 0
static WYS 128
; the digits of a number with a point, and two whole numbers of 32 bits a word, the lowest first
static WYD 800
const WY_DIG 780
const WY_L 140
static WYN 1120
static WYM 1120
; the letters %[ takes
static WYT 256

fn wy_reset
  s = static WYS
  for i 0 16
    s.u64[i] = 0
  end
endfn

fn wy_ready had:i64 -> i64
  if wh_inn() != had
    ret 1
  end
  ret wh_inend()
endfn

; not enough was typed yet: question f is asked again when there is more
fn wy_wait f:i64 -> i64 !hw !os
  c = static WBC
  wh_inask()
  c.u64[16] = c.u64[16] - 2
  ret wq_wait(WK_IN, wh_inn(), 0, -1, f)
endfn

fn wy_isin a:i64 -> i64
  s = static WB
  if a == s.u64[WB_TEB] + 4096 + 0xb00
    ret 1
  end
  ret 0
endfn

; the letters waiting, with one that was put back before them
fn wy_n -> i64
  s = static WYS
  if s.u64[0] != 0
    ret wh_inn() + 1
  end
  ret wh_inn()
endfn

fn wy_at i:i64 -> i64
  s = static WYS
  if s.u64[0] != 0
    if i == 0
      ret s.u64[0] - 1
    end
    i -= 1
  end
  ret wh_in(i)
endfn

fn wy_drop n:i64
  s = static WYS
  if n == 0
    ret
  end
  if s.u64[0] != 0
    s.u64[0] = 0
    n -= 1
  end
  wh_indrop(n)
endfn

; ---- one letter after the other for scanf
fn wy_cur -> i64 !hw
  s = static WYS
  if s.u64[5] != 0
    ret s.u64[4]
  end
  v = -1
  k = s.u64[2]
  if k == 0
    a = s.u64[3] + s.u64[6]
    if wg_ok(a, 1) != 0
      v = wg8(a)
      if v == 0
        v = -1
      end
    end
  end
  if k == 1
    loop
      if s.u64[6] >= wy_n()
        v = -1
        if wh_inend() == 0
          s.u64[7] = 1
        end
        break
      end
      v = wy_at(s.u64[6])
      if v != 13 break
      s.u64[6] = s.u64[6] + 1
    end
  end
  if k == 2
    v = wf_getc(s.u64[3])
  end
  s.u64[4] = v
  s.u64[5] = 1
  ret v
endfn

fn wy_next
  s = static WYS
  s.u64[6] = s.u64[6] + 1
  s.u64[5] = 0
endfn

fn wy_from k:i64 a:i64
  s = static WYS
  s.u64[2] = k
  s.u64[3] = a
  s.u64[5] = 0
  s.u64[6] = 0
  s.u64[7] = 0
endfn

fn wy_blank c:i64 -> i64
  if c == 32
    ret 1
  end
  if c >= 9
    if c <= 13
      ret 1
    end
  end
  ret 0
endfn

fn wy_skip !hw
  while wy_blank(wy_cur()) != 0
    wy_next()
  end
endfn

; ---- a number with a point
fn wy_muladd x:buf m:i64 a:i64
  for i 0 WY_L
    v = x.u64[i] * m + a
    x.u64[i] = v & 0xffffffff
    a = v >> 32
  end
endfn

fn wy_shl x:buf n:i64
  w = n >> 5
  b = n & 31
  i = WY_L
  while i > 0
    i -= 1
    v = 0
    if i >= w
      v = x.u64[i - w] << b
      if i > w
        v = v | (x.u64[i - w - 1] >> (32 - b))
      end
    end
    x.u64[i] = v & 0xffffffff
  end
endfn

fn wy_len x:buf -> i64
  i = WY_L
  while i > 0
    i -= 1
    v = x.u64[i]
    if v != 0
      n = i * 32
      while v != 0
        n += 1
        v = v >> 1
      end
      ret n
    end
  end
  ret 0
endfn

fn wy_cmp x:buf y:buf -> i64
  i = WY_L
  while i > 0
    i -= 1
    a = x.u64[i]
    b = y.u64[i]
    if a u< b
      ret -1
    end
    if a u> b
      ret 1
    end
  end
  ret 0
endfn

fn wy_sub x:buf y:buf
  k = 0
  for i 0 WY_L
    v = x.u64[i] - y.u64[i] - k
    k = 0
    if v < 0
      v += 0x100000000
      k = 1
    end
    x.u64[i] = v
  end
endfn

; read one, at most w letters: how many digits it had (0: there is no number here)
fn wy_float w:i64 -> i64 !hw
  s = static WYS
  d = static WYD
  n = 0
  e = 0
  all = 0
  neg = 0
  dot = 0
  c = wy_cur()
  sg = 0
  if c == 45
    neg = 1
    sg = 1
  end
  if c == 43
    sg = 1
  end
  if sg != 0
    if w > 0
      wy_next()
      w -= 1
    end
  end
  while w > 0
    c = wy_cur()
    if c == 46
      if dot != 0 break
      dot = 1
    else
      v = c - 48
      if v u> 9 break
      all += 1
      if n == 0
        if v == 0
          ; zeros before the first digit only move the point
          if dot != 0
            e -= 1
          end
          v = -1
        end
      end
      if v >= 0
        if n < WY_DIG
          d[n] = v
          n += 1
          if dot != 0
            e -= 1
          end
        else
          ; so far behind that only "something more" counts: it can break a tie
          if v != 0
            d[WY_DIG - 1] = d[WY_DIG - 1] | 1
          end
          if dot == 0
            e += 1
          end
        end
      end
    end
    wy_next()
    w -= 1
  end
  if all == 0
    ret 0
  end
  if w > 0
    if (wy_cur() | 32) == 101
      ; the letter e counts only with digits behind it. In memory it is given back when there are none, as strtod does
      at = s.u64[6]
      wy_next()
      w -= 1
      en = 0
      c = 0
      if w > 0
        c = wy_cur()
      end
      if c == 45
        en = 1
      end
      if c == 45
        c = 43
      end
      if c == 43
        wy_next()
        w -= 1
      end
      x = 0
      k = 0
      while w > 0
        v = wy_cur() - 48
        if v u> 9 break
        if x < 100000
          x = x * 10 + v
        end
        k += 1
        wy_next()
        w -= 1
      end
      if k == 0
        if s.u64[2] == 0
          s.u64[6] = at
          s.u64[5] = 0
        end
      end
      if en != 0
        x = 0 - x
      end
      e += x
    end
  end
  s.u64[8] = n
  s.u64[9] = e
  s.u64[10] = neg
  ret all
endfn

; it as the bits of a floating point number with p bits (53 or 24), rounded once, a tie to the even one
fn wy_bits p:i64 -> i64 !hw
  s = static WYS
  d = static WYD
  a = static WYN
  b = static WYM
  bias = 1023
  sign = s.u64[10] << 63
  if p == 24
    bias = 127
    sign = s.u64[10] << 31
  end
  inf = (bias * 2 + 1) << (p - 1)
  n = s.u64[8]
  e = s.u64[9]
  if n == 0
    ret sign
  end
  if n + e > 310
    wt_range()
    ret sign | inf
  end
  if n + e < -330
    wt_range()
    ret sign
  end
  for i 0 WY_L
    a.u64[i] = 0
    b.u64[i] = 0
  end
  b.u64[0] = 1
  for i 0 n
    wy_muladd(a, 10, d[i])
  end
  while e > 0
    wy_muladd(a, 10, 0)
    e -= 1
  end
  while e < 0
    wy_muladd(b, 10, 0)
    e += 1
  end
  ; a / b between 1 and 2, times two to the x
  x = wy_len(a) - wy_len(b)
  if x > 0
    wy_shl(b, x)
  else
    wy_shl(a, 0 - x)
  end
  if wy_cmp(a, b) < 0
    wy_shl(a, 1)
    x -= 1
  end
  if x > bias
    wt_range()
    ret sign | inf
  end
  m = p
  if x < 1 - bias
    m = p - (1 - bias - x)
    wt_range()
  end
  if m < 0
    ret sign
  end
  q = 0
  for i 0 m
    q = q << 1
    if wy_cmp(a, b) >= 0
      wy_sub(a, b)
      q = q | 1
    end
    wy_shl(a, 1)
  end
  r = wy_cmp(a, b)
  if r == 0
    r = q & 1
  end
  if r > 0
    q += 1
  end
  if m == p
    q = q + ((x + bias - 1) << (p - 1))
  end
  if q >= inf
    wt_range()
  end
  ret sign | q
endfn

; ---- scanf
fn wy_put a:i64 v:i64 z:i64 -> i64 !hw
  if wg_ok(a, z) == 0
    ret wb_bad(a)
  end
  for i 0 z
    wp8(a + i, v)
    v = v >> 8
  end
  ret 0
endfn

; a whole number in base b (0: the number says), at most w letters. Its digits' count; the value in WYS 8
fn wy_whole b:i64 w:i64 -> i64 !hw
  s = static WYS
  neg = 0
  c = wy_cur()
  if c == 45
    neg = 1
    c = 43
  end
  if c == 43
    wy_next()
    w -= 1
  end
  v = 0
  n = 0
  if w > 0
    if wy_cur() == 48
      wy_next()
      w -= 1
      n = 1
      if b == 0
        b = 8
      end
      if w > 0
        if (wy_cur() | 32) == 120
          if b != 10
            wy_next()
            w -= 1
            b = 16
          end
        end
      end
    end
  end
  if b == 0
    b = 10
  end
  while w > 0
    g = wt_digit(wy_cur())
    if g u>= b break
    v = v * b + g
    n += 1
    wy_next()
    w -= 1
  end
  if neg != 0
    v = 0 - v
  end
  s.u64[8] = v
  ret n
endfn

; the letters between [ and ] at p of the format into WYT: where the format goes on
fn wy_set p:i64 -> i64 !hw
  t = static WYT
  no = 0
  if wt_at(p) == 94
    no = 1
    p += 1
  end
  for i 0 256
    t[i] = no
  end
  first = 1
  loop
    c = wt_at(p)
    if c == 0
      ret p
    end
    if c == 93
      if first == 0 break
    end
    first = 0
    e = c
    if wt_at(p + 1) == 45
      z = wt_at(p + 2)
      if z != 93
        if z != 0
          e = z
          p += 2
        end
      end
    end
    i = c
    while i <= e
      t[i] = 1 - no
      i += 1
    end
    p += 1
  end
  ret p + 1
endfn

; the letters of %s, %c and %[: into a (0 for %*), wide when z is 2. How many, or -1 when a is not the program's
fn wy_text cv:i64 w:i64 a:i64 z:i64 -> i64 !hw
  t = static WYT
  n = 0
  while n < w
    c = wy_cur()
    if c < 0 break
    if cv == 115
      if wy_blank(c) != 0 break
    end
    if cv == 91
      if t[c] == 0 break
    end
    if a != 0
      if wy_put(a + n * z, c, z) != 0
        ret -1
      end
    end
    n += 1
    wy_next()
  end
  if a != 0
    if cv != 99
      if n != 0
        if wy_put(a + n * z, 0, z) != 0
          ret -1
        end
      end
    end
  end
  ret n
endfn

; the format at p, the places for what is read in the list ap: 0 with the answer in WYS 11, 2 when the program has ended
fn wy_scan p:i64 ap:i64 -> i64 !hw
  s = static WYS
  got = 0
  ended = 0
  loop
    c = wt_at(p)
    if c == 0 break
    p += 1
    if wy_blank(c) != 0
      wy_skip()
    else
      cv = 0
      if c == 37
        if wt_at(p) == 37
          p += 1
          wy_skip()
        else
          cv = 1
        end
      end
      if cv == 0
        v = wy_cur()
        if v != c
          if v < 0
            ended = 1
          end
          break
        end
        wy_next()
      else
        drop = 0
        if wt_at(p) == 42
          drop = 1
          p += 1
        end
        w = 0
        loop
          v = wt_at(p) - 48
          if v u> 9 break
          w = w * 10 + v
          p += 1
        end
        ; the size: 4 bytes, h 2, hh 1, l 4 (a number with a point 8, letters wide), ll and I64 8
        z = 4
        lng = 0
        loop
          v = wt_at(p)
          k = 0
          if v == 104
            z = z / 2
            k = 1
          end
          if v == 108
            lng += 1
            k = 1
          end
          if v == 119
            lng += 1
            k = 1
          end
          if v == 76
            lng += 1
            k = 1
          end
          if v == 73
            k = 1
            if wt_at(p + 1) == 54
              lng = 2
              k = 3
            end
            if wt_at(p + 1) == 51
              k = 3
            end
          end
          if k == 0 break
          p += k
        end
        cv = wt_at(p)
        if cv == 0 break
        p += 1
        if lng > 1
          z = 8
        end
        wide = 1
        if lng != 0
          wide = 2
        end
        if cv == 83
          cv = 115
          wide = 2
        end
        if cv == 67
          cv = 99
          wide = 2
        end
        a = 0
        if drop == 0
          a = wg64(ap)
          ap += 8
          if wg_ok(a, 1) == 0
            ret wb_bad(a)
          end
        end
        if cv == 110
          ; how many letters so far; it takes none and does not count
          if a != 0
            if wy_put(a, s.u64[6], z) != 0
              ret 2
            end
          end
        else
          if cv == 91
            p = wy_set(p)
          else
            if cv != 99
              wy_skip()
            end
          end
          if w == 0
            w = 1 << 30
            if cv == 99
              w = 1
            end
          end
          if wy_cur() < 0
            ended = 1
            break
          end
          kind = 0
          b = 10
          if cv == 100
            kind = 1
          end
          if cv == 117
            kind = 1
          end
          if cv == 105
            kind = 1
            b = 0
          end
          if (cv | 32) == 120
            kind = 1
            b = 16
          end
          if cv == 112
            kind = 1
            b = 16
            z = 8
          end
          if cv == 111
            kind = 1
            b = 8
          end
          if (cv | 32) - 101 u< 3
            kind = 2
          end
          if cv == 115
            kind = 3
          end
          if cv == 99
            kind = 3
          end
          if cv == 91
            kind = 3
          end
          if kind == 0 break
          if kind == 1
            n = wy_whole(b, w)
            if n == 0 break
            if a != 0
              if wy_put(a, s.u64[8], z) != 0
                ret 2
              end
            end
          end
          if kind == 2
            n = wy_float(w)
            if n == 0 break
            if a != 0
              pb = 24
              z = 4
              if lng != 0
                pb = 53
                z = 8
              end
              if wy_put(a, wy_bits(pb), z) != 0
                ret 2
              end
            end
          end
          if kind == 3
            n = wy_text(cv, w, a, wide)
            if n < 0
              ret 2
            end
            if n == 0 break
            if cv == 99
              if n < w
                ended = 1
                break
              end
            end
          end
          if drop == 0
            got += 1
          end
        end
      end
    end
  end
  if got == 0
    if ended != 0
      got = 0xffffffff
    end
  end
  s.u64[11] = got
  ret 0
endfn

fn wy_scanf f:i64 -> i64 !hw !os
  c = static WBC
  s = static WYS
  sp = c.u64[19]
  if wg_ok(sp + 8, 32) == 0
    ret wb_bad(sp)
  end
  wp64(sp + 8, c.u64[13])
  wp64(sp + 16, c.u64[12])
  wp64(sp + 24, c.u64[7])
  wp64(sp + 32, c.u64[6])
  at = 1
  if f == WBF_SCANF
    at = 0
    wy_from(1, 0)
  end
  if f == WBF_FSCANF
    if wy_isin(c.u64[13]) != 0
      wy_from(1, 0)
    else
      k = wf_stream(c.u64[13])
      if k < 0
        ret wf_ret(0xffffffff)
      end
      wy_from(2, k)
    end
  end
  if f == WBF_SSCANF
    if wg_ok(c.u64[13], 1) == 0
      ret wb_bad(c.u64[13])
    end
    wy_from(0, c.u64[13])
  end
  if wy_scan(wg64(sp + 8 + at * 8), sp + 16 + at * 8) != 0
    ret 2
  end
  if s.u64[2] == 1
    if s.u64[7] != 0
      ret wy_wait(f)
    end
    if s.u64[11] == 0xffffffff
      s.u64[1] = 1
    end
    wy_drop(s.u64[6])
  end
  if s.u64[2] == 2
    ; the letter it looked at and did not take
    if s.u64[5] != 0
      if s.u64[4] >= 0
        t = static WBFT
        t.u64[s.u64[3] * 8 + 3] = s.u64[4] + 1
      end
    end
  end
  ret wf_ret(s.u64[11])
endfn

; ---- the program's standard input
; n bytes for ReadFile and ReadConsole: up to the end of one line, 13 10 included. wide: 16-bit letters. pn gets how many
fn wy_line f:i64 a:i64 n:i64 pn:i64 wide:i64 -> i64 !hw !os
  if pn != 0
    if wg_ok(pn, 4) == 0
      ret wf_ret(0)
    end
  end
  if wg_ok(a, n * wide) == 0
    wf_err(998)
    ret wf_ret(0)
  end
  g = 0
  if n != 0
    if wy_n() == 0
      if wh_inend() == 0
        ret wy_wait(f)
      end
    end
    while g < n
      if g >= wy_n() break
      v = wy_at(g)
      wp8(a + g * wide, v)
      if wide == 2
        wp8(a + g * 2 + 1, 0)
      end
      g += 1
      if v == 10 break
    end
    wy_drop(g)
  end
  if pn != 0
    wp32(pn, g)
  end
  ret wf_ret(1)
endfn

fn wy_std f:i64 -> i64 !hw !os
  c = static WBC
  s = static WYS
  a0 = c.u64[13]
  a1 = c.u64[12]
  a2 = c.u64[7]
  m = 0
  v = 0
  if f == WBF_GETCHAR
    m = 1
  end
  if f == WBF_FGETC
    m = wy_isin(a0)
  end
  if f == WBF_GETC
    m = wy_isin(a0)
  end
  if m != 0
    loop
      if wy_n() == 0
        if wh_inend() == 0
          ret wy_wait(f)
        end
        s.u64[1] = 1
        ret wf_ret(0xffffffff)
      end
      v = wy_at(0)
      wy_drop(1)
      if v != 13 break
    end
    ret wf_ret(v)
  end
  ; a line: fgets keeps its end, gets does not
  n = 0
  if f == WBF_FGETS
    if wy_isin(a2) != 0
      n = a1 & 0xffffffff
      m = 1
    end
  end
  if f == WBF_GETS
    n = 0x7fffffff
    m = 2
  end
  if m != 0
    if n == 0
      ret wf_ret(0)
    end
    have = wy_n()
    i = 0
    g = 0
    full = 0
    if n == 1
      full = 1
    end
    while i < have
      if full != 0 break
      v = wy_at(i)
      i += 1
      if v == 10
        full = 1
      end
      if v != 13
        g += 1
      end
      if g >= n - 1
        full = 1
      end
    end
    if full == 0
      if wh_inend() == 0
        ret wy_wait(f)
      end
      s.u64[1] = 1
      if g == 0
        ret wf_ret(0)
      end
    end
    g = 0
    for j 0 i
      v = wy_at(j)
      if v != 13
        if m == 2
          if v == 10 break
        end
        if wg_ok(a0 + g, 2) == 0
          ret wb_bad(a0 + g)
        end
        wp8(a0 + g, v)
        g += 1
      end
    end
    wp8(a0 + g, 0)
    wy_drop(i)
    ret wf_ret(a0)
  end
  if f == WBF_FREAD
    if wy_isin(c.u64[6]) == 0
      ret 0
    end
    if a1 == 0
      ret wf_ret(0)
    end
    if a2 u> udiv(WB_HEAPMAX, a1)
      ret wf_ret(0)
    end
    n = a1 * a2
    if n == 0
      ret wf_ret(0)
    end
    if wg_ok(a0, n) == 0
      ret wb_bad(a0)
    end
    ; it wants all n, or the end. More than can wait at once is given in part
    have = wy_n()
    i = 0
    g = 0
    while i < have
      if g >= n break
      if wy_at(i) != 13
        g += 1
      end
      i += 1
    end
    if g < n
      if wh_inend() == 0
        if have < 3000
          ret wy_wait(f)
        end
      else
        s.u64[1] = 1
      end
    end
    g = 0
    for j 0 i
      v = wy_at(j)
      if v != 13
        wp8(a0 + g, v)
        g += 1
      end
    end
    wy_drop(i)
    ret wf_ret(udiv(g, a1))
  end
  if f == WBF_UNGETC
    if wy_isin(a1) == 0
      ret 0
    end
    v = a0 & 0xffffffff
    if v == 0xffffffff
      ret wf_ret(v)
    end
    if s.u64[0] != 0
      ret wf_ret(0xffffffff)
    end
    s.u64[0] = (v & 255) + 1
    s.u64[1] = 0
    ret wf_ret(v & 255)
  end
  if f == WBF_FEOF
    if wy_isin(a0) != 0
      ret wf_ret(s.u64[1] * WFO_EOF)
    end
  end
  if f == WBF_CLEARERR
    if wy_isin(a0) != 0
      s.u64[1] = 0
      ret 1
    end
  end
  if f == WBF_READ_FILE
    if a0 == 0x11
      ret wy_line(f, a1, a2 & 0xffffffff, c.u64[6], 1)
    end
  end
  if a0 == 0x11
    if f == WBF_READ_CONSOLE_A
      ret wy_line(f, a1, a2 & 0xffffffff, c.u64[6], 1)
    end
    if f == WBF_READ_CONSOLE_W
      ret wy_line(f, a1, a2 & 0xffffffff, c.u64[6], 2)
    end
  end
  ret 0
endfn

; ---- what it asks about the console
fn wy_con f:i64 -> i64 !hw !os
  c = static WBC
  s = static WB
  a0 = c.u64[13]
  a1 = c.u64[12]
  m = 0
  if a0 - 0x11 u< 3
    m = 1
  end
  if f == WBF_GET_CONSOLE_MODE
    if m == 0
      wf_err(6)
      ret wf_ret(0)
    end
    if wg_ok(a1, 4) == 0
      ret wf_ret(0)
    end
    ; lines, shown as they are typed; for output, control letters and line ends carried out
    v = 3
    if a0 == 0x11
      v = 7
    end
    wp32(a1, v)
    ret wf_ret(1)
  end
  if f == WBF_SET_CONSOLE_MODE
    ret wf_ret(m)
  end
  if f == WBF_SET_CONSOLE_OUTPUT_CP
    ret wf_ret(1)
  end
  if f == WBF_SET_CONSOLE_CP
    ret wf_ret(1)
  end
  if f == WBF_GET_CONSOLE_OUTPUT_CP
    ret wf_ret(437)
  end
  if f == WBF_GET_CONSOLE_CP
    ret wf_ret(437)
  end
  w = 0
  if f == WBF_WRITE_CONSOLE_A
    w = 1
  end
  if f == WBF_WRITE_CONSOLE_W
    w = 2
  end
  if w != 0
    n = c.u64[7] & 0xffffffff
    if m == 0
      wf_err(6)
      ret wf_ret(0)
    end
    if n != 0
      if wg_ok(a1, n * w) == 0
        wf_err(998)
        ret wf_ret(0)
      end
    end
    if w == 1
      wb_outn(a1, n)
    else
      ; through eight bytes of the process block's page, as printf does. What is no plain letter becomes ?
      o = s.u64[WB_TEB] + 4096 + 0xd20
      k = 0
      for i 0 n
        v = wg16(a1 + i * 2)
        if v u> 126
          v = 63
        end
        wp8(o + k, v)
        k += 1
        if k == 8
          wb_out(o, k)
          k = 0
        end
      end
      if k != 0
        wb_out(o, k)
      end
    end
    p = c.u64[6]
    if p != 0
      if wg_ok(p, 4) != 0
        wp32(p, n)
      end
    end
    ret wf_ret(1)
  end
  if f == WBF_U_ISATTY
    r = 0
    if (a0 & 0xffffffff) u< 3
      r = 64
    end
    ret wf_ret(r)
  end
  if f == WBF_U_FILENO
    k = wf_stream(a0)
    if k >= 0
      ret wf_ret(k + 3)
    end
    v = a0 - (s.u64[WB_TEB] + 4096 + 0xb00)
    if v u< 144
      ret wf_ret(v / 48)
    end
    ret wf_ret(0xffffffff)
  end
  ret 0
endfn

fn wb_in f:i64 -> i64 !hw !os
  c = static WBC
  s = static WYS
  m = 0
  if f == WBF_SCANF
    m = 1
  end
  if f == WBF_FSCANF
    m = 1
  end
  if f == WBF_SSCANF
    m = 1
  end
  if m != 0
    ret wy_scanf(f)
  end
  if f == WBF_ATOF
    m = 1
  end
  if f == WBF_STRTOD
    m = 2
  end
  if m != 0
    ; the answer goes back in rax, and the stub the program called puts it where a number with a point belongs (wb_stubf)
    a = c.u64[13]
    if wg_ok(a, 1) == 0
      ret wb_bad(a)
    end
    wy_from(0, a)
    wy_skip()
    v = 0
    if wy_float(1 << 30) != 0
      v = wy_bits(53)
      a = a + s.u64[6]
    end
    if m == 2
      e = c.u64[12]
      if e != 0
        if wg_ok(e, 8) == 0
          ret wb_bad(e)
        end
        wp64(e, a)
      end
    end
    ret wf_ret(v)
  end
  r = wy_std(f)
  if r != 0
    ret r
  end
  ret wy_con(f)
endfn
