; apps/termlook.p (compact P-Type): how the Terminal looks (docs/APPS.md, "The Terminal"). Classic or not, the colours, the size of the text,
; how much of the desktop shows through, and the cursor. All of it is one file of plain "name = number" lines,
; /home/neo/Interface/terminal.txt, which every open Terminal reads again when it has changed.
; The styles: 0 follows the theme, 1 to 7 are NeOS's own, 8 to 11 the person's, 12 one that is being changed and not kept yet
const TMS_STYLE 0
const TMS_CLASSIC 1
const TMS_SIZE 2     ; 0 to 3
const TMS_SEE 3      ; 0 to 40 percent
const TMS_CUR 4      ; 0 a line, 1 a block, 2 a line below; each view has one of its own: the classic one is in TMS_CUR2
const TMS_CUR2 5
const TMS_KEPT 6     ; the cells before this are in the file
const TMS_VER 6      ; the version of the file these came from
const TMS_DIRTY 7    ; 1: to be written at the next tick
const TMS_SWATCH 8   ; the colour that is being changed, and its hue, strength and light
const TMS_H 9
const TMS_S 10
const TMS_L 11
const TMS_OWN 8
const TMS_DRAFT 12
const TMS_N 13
static TMS 128
; the colours of styles 8 to 12, nine each; -1 in the first: there is none
static TMO 360
; the nine colours, as tmc(k)
const TC_BG 0
const TC_INK 1
const TC_MUT 2
const TC_DIR 3
const TC_CMD 4
const TC_ERR 5
const TC_ACC 6
const TC_BAR 7
const TC_FLD 8
static TMF 2048

fn tms k:i64 -> i64
  t = static TMS
  ret t.u64[k]
endfn
fn tms_put k:i64 v:i64
  t = static TMS
  if t.u64[k] == v
    ret
  end
  t.u64[k] = v
  if k < TMS_KEPT
    t.u64[TMS_DIRTY] = 1
  end
endfn
fn tms_own s:i64 k:i64 -> i64
  t = static TMO
  ret t.u64[(s - TMS_OWN) * 9 + k]
endfn
fn tms_own_put s:i64 k:i64 v:i64
  t = static TMO
  t.u64[(s - TMS_OWN) * 9 + k] = v
  tms_put(TMS_DIRTY, 1)
endfn
fn tms_has s:i64 -> i64
  if s < TMS_OWN
    ret 1
  end
  if tms_own(s, 0) < 0
    ret 0
  end
  ret 1
endfn
; a place for one more style of the person's own, or -1
fn tms_free -> i64
  for s TMS_OWN TMS_DRAFT
    if tms_own(s, 0) < 0
      ret s
    end
  end
  ret 0 - 1
endfn

; one of nine colours, packed two and two
fn tms_of9 k:i64 a:i64 b:i64 c:i64 d:i64 e:i64 -> i64
  v = a
  if k >= 2
    v = b
  end
  if k >= 4
    v = c
  end
  if k >= 6
    v = d
  end
  if k >= 8
    ret e
  end
  if k & 1 == 0
    ret v >> 24
  end
  ret v & 0xffffff
endfn
; colour k of style s
fn tms_col s:i64 k:i64 -> i64
  if s >= TMS_OWN
    ret tms_own(s, k)
  end
  if s == 1
    ret tms_of9(k, 0x1d1b1af2ece8, 0xb5aca6ffcb94, 0x9ee0bdffb3b8, 0xe88b962b2826, 0x262321)
  end
  if s == 2
    ret tms_of9(k, 0x0c0c0cdcdcdc, 0x9a9a9a6ea8ff, 0x7fdc8aff7b72, 0xdcdcdc1c1c1c, 0x141414)
  end
  if s == 3
    ret tms_of9(k, 0x06140b63f08c, 0x3fb065a5ffbf, 0xc9ffd8ffd166, 0x63f08c0d2415, 0x0a1c10)
  end
  if s == 4
    ret tms_of9(k, 0x1a1003ffb640, 0xc48f3cffd58a, 0xffe3b0ff8a66, 0xffb6402a1b07, 0x211504)
  end
  if s == 5
    ret tms_of9(k, 0x012456eef3fb, 0xa9bddbffe08a, 0x9fe8ffff9d9d, 0xffe08a0e3570, 0x0a2d63)
  end
  if s == 6
    ret tms_of9(k, 0xfbf8f11c1a17, 0x5a554c7a4a12, 0x1f5f57a3283a, 0x8a5a2befeadd, 0xfffdf8)
  end
  if s == 7
    ret tms_of9(k, 0x000000ffffff, 0xffffffffe600, 0x5cff8fff9a9a, 0xffffff202020, 0x000000)
  end
  ; the theme's own
  if k == TC_BG
    ret th_card()
  end
  if k == TC_INK
    ret th_ink()
  end
  if k == TC_MUT
    ret th_muted()
  end
  if k == TC_DIR
    ret pu_ink(PU_AMBER)
  end
  if k == TC_CMD
    ret pu_ink(PU_GREEN)
  end
  if k == TC_ERR
    ret pu_ink(PU_ROSE)
  end
  if k == TC_ACC
    ret th_acc_text()
  end
  if k == TC_BAR
    ret mix(th_card(), th_ink(), 16)
  end
  ret mix(th_card(), th_field(), 256)
endfn
fn tmc k:i64 -> i64
  ret tms_col(tms(TMS_STYLE), k)
endfn
; 1 when colour c is a dark one
fn tms_dark c:i64 -> i64
  if (c >> 16 & 255) * 77 + (c >> 8 & 255) * 150 + (c & 255) * 29 < 32768
    ret 1
  end
  ret 0
endfn
; what the desktop puts behind the letters: 0 its own glass, else 1 << 56 | how solid << 24 | colour (shell/tabs.p, ts_paper)
fn tms_paper -> i64
  see = tms(TMS_SEE)
  if tms(TMS_STYLE) + see == 0
    ret 0
  end
  ret 1 << 56 | (255 - see * 255 / 100) << 24 | tmc(TC_BG)
endfn
fn tms_font -> i64
  k = tms(TMS_SIZE)
  if k == 1
    ret F_MONO
  end
  if k == 2
    ret F_TERM18
  end
  if k == 3
    ret F_TERM22
  end
  ret F_TERM13
endfn
; from one line to the next
fn tms_rh -> i64
  k = tms(TMS_SIZE)
  if k == 1
    ret 22
  end
  if k == 2
    ret 26
  end
  if k == 3
    ret 31
  end
  ret 19
endfn
fn tms_px -> i64
  k = tms(TMS_SIZE)
  if k == 1
    ret 15
  end
  if k == 2
    ret 18
  end
  if k == 3
    ret 22
  end
  ret 13
endfn
fn tms_cursor -> i64
  ret tms(TMS_CUR + tms(TMS_CLASSIC))
endfn

; ---------------------------------------------------------------- the file
; the file, made when it is not there and make is 1; 0 for none
fn tms_file make:i64 -> i64
  b = static ATB
  n = atext(AT_LK_DIR)
  s = slice b 0 n
  d = afs_resolve(1, s)
  if d == 0
    if make == 0
      ret 0
    end
    s = slice b 0 9
    home = afs_resolve(1, s)
    if home == 0
      ret 0
    end
    m = n - 10
    s = slice b 10 m
    d = vfs_make(home, s, VKIND_DIR)
  end
  n = atext(AT_TST_FILE)
  s = slice b 0 n
  f = vfs_find(d, s)
  if f == 0
    if make != 0
      f = vfs_make(d, s, VKIND_FILE)
    end
  end
  ret f
endfn
; the name of line i of the file into b from p on; where it ends
fn tms_name i:i64 b:buf p:i64 -> i64
  a = static ATB
  n = 0
  if i < TMS_KEPT
    n = atext(AT_TST_K0 + i)
  else
    i -= TMS_KEPT
    n = atext(AT_TST_OWN)
    if i / 9 == 4
      n = atext(AT_TST_DRAFT)
    end
    for q 0 n
      b[p + q] = a[q]
    end
    p += n
    if i / 9 < 4
      b[p] = 49 + i / 9
      p += 1
    end
    b[p] = 95
    p += 1
    n = atext(AT_TST_C0 + i % 9)
  end
  for q 0 n
    b[p + q] = a[q]
  end
  ret p + n
endfn
const TMS_LINES 51
fn tms_save
  f = tms_file(1)
  if f == 0
    ret
  end
  t = static TMF
  p = 0
  for i 0 TMS_LINES
    k = i - TMS_KEPT
    ok = 1
    if k >= 0
      ok = tms_has(TMS_OWN + k / 9)
    end
    if ok != 0
      p = tms_name(i, t, p)
      t[p] = 32
      t[p + 1] = 61
      t[p + 2] = 32
      p += 3
      if k < 0
        p = uw_utoa(t, p, tms(i))
      else
        v = tms_own(TMS_OWN + k / 9, k % 9)
        t[p] = 48
        t[p + 1] = 120
        p += 2
        for q 0 6
          d = v >> (20 - q * 4) & 15
          if d > 9
            d += 39
          end
          t[p] = 48 + d
          p += 1
        end
      end
      t[p] = 10
      p += 1
    end
  end
  vfs_trunc(f, 0)
  r = afs_write(f, 0, t, p)
  tms_put(TMS_DIRTY, 0)
  tms_put(TMS_VER, vget(f, V_VER) + 1)
endfn
; a number as the file has it: 12 or 0x1d1b1a; -1 for none
fn tms_num s:buf a:i64 e:i64 -> i64
  base = 10
  if e - a > 2
    if s[a + 1] | 32 == 120
      base = 16
      a += 2
    end
  end
  if a >= e
    ret 0 - 1
  end
  v = 0
  while a < e
    c = s[a]
    d = 99
    if c - 48 u< 10
      d = c - 48
    end
    if (c | 32) - 97 u< 6
      d = (c | 32) - 87
    end
    if d >= base
      ret 0 - 1
    end
    v = imin(v * base + d, 0xffffff)
    a += 1
  end
  ret v
endfn
; a line that is wrong is passed over; what the file does not name is as it was shipped
fn tms_reset
  for k 0 TMS_KEPT
    tms_put(k, 0)
  end
  tms_put(TMS_SIZE, 1)
  tms_put(TMS_CUR2, 1)
  o = static TMO
  for k 0 45
    o.u64[k] = 0 - 1
  end
  tms_put(TMS_DIRTY, 0)
endfn
fn tms_load f:i64
  tms_reset()
  t = static TMF
  n = afs_read(f, 0, t, 2048)
  w = static TMW
  i = 0
  while i < n
    a = i
    while i < n
      if t[i] == 10
        break
      end
      i += 1
    end
    e = i
    i += 1
    m = a
    while m < e
      if t[m] == 61
        break
      end
      m += 1
    end
    z = m
    while z > a
      if t[z - 1] > 32
        break
      end
      z -= 1
    end
    m += 1
    while m < e
      if t[m] > 32
        break
      end
      m += 1
    end
    while e > m
      if t[e - 1] > 32
        break
      end
      e -= 1
    end
    if z > a
      if m < e
        v = tms_num(t, m, e)
        if v >= 0
          for k 0 TMS_LINES
            if tms_name(k, w, 0) == z - a
              same = 1
              l = z - a
              for q 0 l
                if w[q] != t[a + q]
                  same = 0
                end
              end
              if same != 0
                tms_take(k, v)
              end
            end
          end
        end
      end
    end
  end
  ; a colour a style does not name is one that can be read on its ground
  for s TMS_OWN TMS_N
    if tms_has(s) != 0
      g = tms_own(s, TC_BG)
      like = 6
      if tms_dark(g) != 0
        like = 1
      end
      for k 1 9
        if tms_own(s, k) < 0
          v = tms_col(like, k)
          if k == TC_BAR
            v = mix(g, tms_own(s, TC_INK), 22)
          end
          if k == TC_FLD
            v = mix(g, tms_own(s, TC_INK), 10)
          end
          tms_own_put(s, k, v)
        end
      end
    end
  end
  if tms_has(tms(TMS_STYLE)) == 0
    tms_put(TMS_STYLE, 0)
  end
  tms_put(TMS_DIRTY, 0)
endfn
static TMW 64
fn tms_take k:i64 v:i64
  if k >= TMS_KEPT
    k -= TMS_KEPT
    tms_own_put(TMS_OWN + k / 9, k % 9, v)
    ret
  end
  top = 2
  if k == TMS_STYLE
    top = TMS_DRAFT
  end
  if k == TMS_CLASSIC
    top = 1
  end
  if k == TMS_SIZE
    top = 3
  end
  if k == TMS_SEE
    top = 40
  end
  tms_put(k, clamp(v, 0, top))
endfn
; at the start, and every tick: what was changed here is written, what another window or a person wrote is read
fn tms_sync
  if tms(TMS_DIRTY) != 0
    tms_save()
    ret
  end
  f = tms_file(0)
  if f == 0
    if tms(TMS_VER) != 1
      tms_reset()
      tms_put(TMS_VER, 1)
    end
    ret
  end
  if tms(TMS_VER) != vget(f, V_VER) + 1
    tms_load(f)
    tms_put(TMS_VER, vget(f, V_VER) + 1)
  end
endfn

; ---------------------------------------------------------------- a colour as its hue (0 to 359), strength and light (0 to 100)
fn tms_part h:i64 s:i64 l:i64 -> i64
  ; l and s in thousandths; the part of a colour whose place on the circle is h
  a = s * imin(l, 1000 - l) / 1000
  k = (h + 360) % 360 * 10 / 3
  ; k: thirtieths of a turn in hundredths, 0 to 1200
  t = imin(k - 300, 900 - k)
  t = clamp(t, 0 - 100, 100)
  ret clamp((l * 100 - a * t) * 255 / 100000, 0, 255)
endfn
fn tms_hsl h:i64 s:i64 l:i64 -> i64
  s *= 10
  l *= 10
  ret tms_part(h, s, l) << 16 | tms_part(h + 240, s, l) << 8 | tms_part(h + 120, s, l)
endfn
; the colour c into the cells of the one that is being changed
fn tms_split c:i64
  r = c >> 16 & 255
  g = c >> 8 & 255
  b = c & 255
  hi = imax(r, imax(g, b))
  lo = imin(r, imin(g, b))
  d = hi - lo
  sum = hi + lo
  tms_put(TMS_L, (sum * 100 + 255) / 510)
  if d == 0
    tms_put(TMS_S, 0)
    ret
  end
  low = sum
  if sum > 255
    low = 510 - sum
  end
  tms_put(TMS_S, (d * 100 + low / 2) / low)
  h = 0
  if hi == r
    h = (g - b) * 60 / d
  else
    if hi == g
      h = 120 + (b - r) * 60 / d
    else
      h = 240 + (r - g) * 60 / d
    end
  end
  tms_put(TMS_H, (h + 360) % 360)
endfn
; how well colour a can be read on b, in tenths: 45 is enough for words
fn tms_lum c:i64 -> i64
  r = c >> 16 & 255
  g = c >> 8 & 255
  b = c & 255
  ret (r * r * 213 + g * g * 715 + b * b * 72) / 65025
endfn
fn tms_read a:i64 b:i64 -> i64
  a = tms_lum(a)
  b = tms_lum(b)
  ret (imax(a, b) + 50) * 10 / (imin(a, b) + 50)
endfn
