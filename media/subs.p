; media/subs.p: the written words of a film, from a file beside it: SubRip (.srt) or WebVTT (.vtt). Compact P-Type. Every name here
; starts with sb_ or SB.
;   The program brings   sb_pull(off, n) -> got   up to n bytes (4032 at most) of the file from off into SBIN
;   n = sb_read(size)    how many pieces there are, 0 when it is no such file. Of a file above 512 KB the first 512 KB are read
;   c = sb_at(ms)        the piece that is shown at ms, -1 none
;   sb_get(c, SB_...)    when it comes and goes, in ms, and where its words are in SBT: lines with a 10 between, UTF-8
; A file in UTF-8 is taken as it is, one that is not as Latin-1, one in UTF-16 is put into UTF-8. Marks like <i> and {\an8} go.
; tests/test_media_subs.py.
const SB_FROM 0
const SB_TO 1
const SB_TEXT 2
const SB_LEN 3
const SB_MAX 6000
static SBIN 4096
static SBF 524288
static SBT 786432
static SBC 192000
; 0 pieces, 1 bytes in SBT, 2 bytes in SBF, 3 1: Latin-1
static SBS 64

fn sb_get c:i64 f:i64 -> i64
  s = static SBC
  ret s.u64[c * 4 + f]
endfn

fn sb_s i:i64 -> i64
  s = static SBS
  ret s.u64[i]
endfn

fn sb_set i:i64 v:i64
  s = static SBS
  s.u64[i] = v
endfn

; a number at p: the number * 16 + its digits; at most nine
fn sb_num p:i64 -> i64
  b = static SBF
  n = sb_s(2)
  v = 0
  k = 0
  while p < n
    c = b[p]
    if c < 48
      break
    end
    if c > 57
      break
    end
    if k > 8
      break
    end
    v = v * 10 + c - 48
    k += 1
    p += 1
  end
  ret v * 16 + k
endfn

; a time at p, 01:02:03,456 or 02:03.456: ms * 64 + the bytes it takes; 0 when there is none
fn sb_time p:i64 -> i64
  b = static SBF
  n = sb_s(2)
  a = p
  v = 0
  parts = 0
  while parts < 3
    d = sb_num(p)
    k = d & 15
    if k == 0
      ret 0
    end
    v = v * 60 + (d >> 4)
    p += k
    parts += 1
    if p >= n
      break
    end
    if b[p] != 58
      break
    end
    p += 1
  end
  if parts < 2
    ret 0
  end
  ms = 0
  if p < n
    c = b[p]
    if c == 44
      c = 46
    end
    if c == 46
      d = sb_num(p + 1)
      k = d & 15
      ms = d >> 4
      if k == 1
        ms = ms * 100
      end
      if k == 2
        ms = ms * 10
      end
      while k > 3
        ms = ms / 10
        k -= 1
      end
      p += 1 + (d & 15)
    end
  end
  if p - a > 60
    ret 0
  end
  ret (v * 1000 + ms) * 64 + p - a
endfn

fn sb_blank p:i64 -> i64
  b = static SBF
  n = sb_s(2)
  while p < n
    c = b[p]
    if c != 32
      if c != 9
        break
      end
    end
    p += 1
  end
  ret p
endfn

; one byte of the words, from Latin-1 as two
fn sb_put c:i64
  t = static SBT
  o = sb_s(1)
  if o > len(t) - 4
    ret
  end
  if c >= 128
    if sb_s(3) == 1
      t[o] = 0xc0 | (c >> 6)
      t[o + 1] = 0x80 | (c & 63)
      sb_set(1, o + 2)
      ret
    end
  end
  t[o] = c
  sb_set(1, o + 1)
endfn

; the line that starts at p: where the next one does
fn sb_line p:i64 -> i64
  b = static SBF
  n = sb_s(2)
  while p < n
    p += 1
    if b[p - 1] == 10
      break
    end
  end
  ret p
endfn

; where the line that starts at p ends, without the bytes that end it
fn sb_end p:i64 -> i64
  b = static SBF
  e = sb_line(p)
  while e > p
    if b[e - 1] != 10
      if b[e - 1] != 13
        break
      end
    end
    e -= 1
  end
  ret e
endfn

; the words from p up to an empty line; where that is
fn sb_words p:i64 -> i64
  b = static SBF
  n = sb_s(2)
  t = static SBT
  from = sb_s(1)
  lines = 0
  while p < n
    e = sb_end(p)
    if sb_blank(p) >= e
      if lines > 0
        break
      end
      ; some files have an empty line right under the time
      if e < n
        q = sb_line(p)
        if sb_num(q) & 15 != 0
          break
        end
      end
    else
      if lines > 0
        sb_put(10)
      end
      lines += 1
      skip = 0
      for i p e
        c = b[i]
        if c == 60
          ; "<" begins a mark when a letter, "/" or a number stands after it: "a < b" stays
          if i + 1 < e
            d = b[i + 1] | 32
            if d == 47
              skip = 62
            end
            if d >= 97
              if d <= 122
                skip = 62
              end
            end
          end
        end
        if c == 123
          if i + 1 < e
            if b[i + 1] == 92
              skip = 125
            end
          end
        end
        if skip == 0
          sb_put(c)
        end
        if c == skip
          skip = 0
        end
      end
    end
    p = sb_line(p)
  end
  ; a line that held nothing but marks leaves a 10 at the end
  o = sb_s(1)
  while o > from
    c = t[o - 1]
    if c != 10
      if c != 32
        break
      end
    end
    o -= 1
  end
  sb_set(1, o)
  ret p
endfn

; a piece into the list, in the order of its time; the files have them so almost always
fn sb_add from:i64 to:i64 at:i64 n:i64
  s = static SBC
  i = sb_s(0)
  if i >= SB_MAX
    ret
  end
  sb_set(0, i + 1)
  while i > 0
    if s.u64[i * 4 - 4] <= from
      break
    end
    for k 0 4
      s.u64[i * 4 + k] = s.u64[i * 4 - 4 + k]
    end
    i -= 1
  end
  s.u64[i * 4] = from
  s.u64[i * 4 + 1] = to
  s.u64[i * 4 + 2] = at
  s.u64[i * 4 + 3] = n
endfn

; UTF-16 in SBF, the low byte first when low is 1, goes to UTF-8 in place of itself: never longer, when it is read from behind a gap
fn sb_wide n:i64 low:i64 -> i64
  b = static SBF
  t = static SBT
  n = imin(n, 260000)
  for i 0 n
    t[i] = b[i]
  end
  o = 0
  hold = 0
  i = 2
  while i + 1 < n
    c = t[i] * 256 + t[i + 1]
    if low == 1
      c = t[i + 1] * 256 + t[i]
    end
    i += 2
    out = 1
    if c >= 0xd800
      if c < 0xdc00
        hold = c
        out = 0
      else
        if c < 0xe000
          c = 0x10000 + ((hold - 0xd800) << 10) + c - 0xdc00
          if hold == 0
            out = 0
          end
          hold = 0
        end
      end
    end
    if out == 1
      if c < 128
        b[o] = c
        o += 1
      else
        if c < 0x800
          b[o] = 0xc0 | (c >> 6)
          b[o + 1] = 0x80 | (c & 63)
          o += 2
        else
          if c < 0x10000
            b[o] = 0xe0 | (c >> 12)
            b[o + 1] = 0x80 | ((c >> 6) & 63)
            b[o + 2] = 0x80 | (c & 63)
            o += 3
          else
            b[o] = 0xf0 | ((c >> 18) & 7)
            b[o + 1] = 0x80 | ((c >> 12) & 63)
            b[o + 2] = 0x80 | ((c >> 6) & 63)
            b[o + 3] = 0x80 | (c & 63)
            o += 4
          end
        end
      end
    end
  end
  ret o
endfn

; 1 when the n bytes are good UTF-8 (the last letter may be cut)
fn sb_utf8 n:i64 -> i64
  b = static SBF
  more = 0
  for i 0 n
    c = b[i]
    if more > 0
      if c & 0xc0 != 0x80
        ret 0
      end
      more -= 1
    else
      if c >= 128
        if c < 0xc2
          ret 0
        end
        more = 1
        if c >= 0xe0
          more = 2
        end
        if c >= 0xf0
          more = 3
        end
        if c > 0xf4
          ret 0
        end
      end
    end
  end
  ret 1
endfn

fn sb_read size:i64 -> i64
  b = static SBF
  w = static SBIN
  for i 0 8
    sb_set(i, 0)
  end
  n = 0
  size = imin(size, 524288)
  while n < size
    k = sb_pull(n, imin(size - n, 4032))
    if k <= 0
      break
    end
    k = imin(k, size - n)
    for i 0 k
      b[n + i] = w[i]
    end
    n += k
  end
  p = 0
  if n > 3
    if b[0] * 256 + b[1] == 0xfffe
      n = sb_wide(n, 1)
    else
      if b[0] * 256 + b[1] == 0xfeff
        n = sb_wide(n, 0)
      else
        if b[0] * 65536 + b[1] * 256 + b[2] == 0xefbbbf
          p = 3
        end
      end
    end
  end
  sb_set(2, n)
  if sb_utf8(n) == 0
    sb_set(3, 1)
  end
  while p < n
    q = sb_blank(p)
    a = sb_time(q)
    next = sb_line(p)
    if a != 0
      q = sb_blank(q + (a & 63))
      if q + 3 < n
        if b[q] * 65536 + b[q + 1] * 256 + b[q + 2] == 0x2d2d3e
          z = sb_time(sb_blank(q + 3))
          if z != 0
            at = sb_s(1)
            next = sb_words(next)
            l = sb_s(1) - at
            if l > 0
              if z >> 6 > a >> 6
                sb_add(a >> 6, z >> 6, at, l)
              end
            end
          end
        end
      end
    end
    p = next
  end
  ret sb_s(0)
endfn

; the last piece that began at or before ms and has not ended, -1 none
fn sb_at ms:i64 -> i64
  lo = 0
  hi = sb_s(0)
  while lo < hi
    m = (lo + hi) / 2
    if sb_get(m, SB_FROM) <= ms
      lo = m + 1
    else
      hi = m
    end
  end
  i = lo - 1
  for turn 0 8
    if i < 0
      break
    end
    if sb_get(i, SB_TO) > ms
      ret i
    end
    i -= 1
  end
  ret 0 - 1
endfn
