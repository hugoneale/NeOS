; type/tt.p: typefaces for the office apps. Reads TrueType files (.ttf with glyf outlines), tells how wide letters are at any size and
; turns each letter into a small picture of how much of every pixel it covers, bold and slanted too. Compact P-Type, whole numbers only.
;
; All of this runs inside the app's own program: a typeface file is something a user brings along, and the desktop never reads one.
; The desktop only gets the finished pictures (apps/sheet.p: sheet_put) and is told where to paint them (sheet_run).
; Every name starts with tt_ or TT_: several apps build on this file (app.txt: uses type/tt.p).
;
;   tt_open(ino) -> face or below 0     read a typeface file
;   tt_pick(family, style) -> use        which face draws that family bold or italic, and what has to be made up
;   tt_adv(use, size, byte) -> 64ths     how far a letter moves the pen
;   tt_width(use, size, s) -> pixels
;   tt_draw(use, size, x << 16 | y, s, col) -> pixels    y is the line the letters stand on
;   tt_frame()                           once at the start of every drawing
; A letter is a byte of Windows-1252, the code page of RTF and of PDF's standard encoding.
const TT_FACES 24
const TT_POOL 3145728
const TT_MAXPT 3000
const TT_MAXW 320
const TT_CELLS 102400
const TT_SHEET 524288
const TT_BOLD 1
const TT_ITALIC 2
const TT_MONO 4
; the files, one after the other
static TTD 3145728
; a face: 32 cells
static TTF 6144
const TT_F_OFF 0
const TT_F_LEN 1
const TT_F_CMAP 2
const TT_F_CFMT 3
const TT_F_GLYF 4
const TT_F_LOCA 5
const TT_F_HMTX 6
const TT_F_UPEM 7
const TT_F_LFMT 8
const TT_F_NHM 9
const TT_F_NGL 10
const TT_F_ASC 11
const TT_F_DESC 12
const TT_F_GAP 13
const TT_F_STYLE 14
const TT_F_NAME 15
const TT_F_NLEN 16
const TT_F_NENC 17
const TT_F_FAM 18
const TT_F_INO 19
const TT_F_GLEN 20
const TT_F_SUB 21
const TT_F_SLEN 22
const TT_F_SENC 23
const TT_F_NQ 24
const TT_F_SQ 25
; the glyph of each byte, + 1 (0: not looked up yet): 24 faces x 256
static TTG 12288
; the outline being worked on
static TTPX 24064
static TTPY 24064
static TTPF 3008
static TTPE 4096
; how much of each pixel is covered, as it adds up
static TTA 819216
; the finished picture: 8 bytes that say how large it is and where it sits, then a byte a pixel
static TTO 102416
; pictures on their way to the sheet
static TTS 4096
; where each picture is in the sheet: 4096 places of two cells
static TTC 65536
; the run being drawn
static TTR 8192
static TTN 96
static TTL 2048
static TTX 256
const TT_X_FACES 0
const TT_X_USED 1
const TT_X_NP 2
const TT_X_NC 3
const TT_X_W 4
const TT_X_H 5
const TT_X_TOP 6
const TT_X_STAGE 7
const TT_X_STAGED 8
const TT_X_NOSHEET 9
const TT_X_NFAM 10
const TT_X_INIT 11
const TT_X_MADE 12
const TT_X_BX 13
const TT_X_BY 14
; the first face of each family
const TT_X_FAM 16

table TT_CP 0x20ac 0x81 0x201a 0x192 0x201e 0x2026 0x2020 0x2021 0x2c6 0x2030 0x160 0x2039 0x152 0x8d 0x17d 0x8f 0x90 0x2018 0x2019 0x201c 0x201d 0x2022 0x2013 0x2014 0x2dc 0x2122 0x161 0x203a 0x153 0x9d 0x17e 0x178

fn tt_x k:i64 -> i64
  t = static TTX
  ret t.u64[k]
endfn

fn tt_xs k:i64 v:i64
  t = static TTX
  t.u64[k] = v
endfn

fn tt_f f:i64 k:i64 -> i64
  t = static TTF
  ret t.u64[f * 32 + k]
endfn

fn tt_fs f:i64 k:i64 v:i64
  t = static TTF
  t.u64[f * 32 + k] = v
endfn

fn tt_abs v:i64 -> i64
  if v < 0
    ret 0 - v
  end
  ret v
endfn

; ---------------------------------------------------------------- reading the file: big-endian, and never past the pool
fn tt_r8 o:i64 -> i64
  d = static TTD
  if o u>= TT_POOL
    ret 0
  end
  ret d[o]
endfn

fn tt_r16 o:i64 -> i64
  d = static TTD
  if o u>= TT_POOL - 1
    ret 0
  end
  ret (d[o] << 8) | d[o + 1]
endfn

fn tt_r16s o:i64 -> i64
  v = tt_r16(o)
  ret (v ^ 0x8000) - 0x8000
endfn

fn tt_r32 o:i64 -> i64
  d = static TTD
  if o u>= TT_POOL - 3
    ret 0
  end
  ret (d[o] << 24) | (d[o + 1] << 16) | (d[o + 2] << 8) | d[o + 3]
endfn

; where table `tag` of the file at `base` (n bytes) starts, from the start of the pool; 0 when it has none or it does not lie inside
fn tt_table base:i64 n:i64 tag:i64 -> i64
  nt = tt_r16(base + 4)
  if nt > 64
    nt = 64
  end
  for i 0 nt
    r = base + 12 + i * 16
    if tt_r32(r) == tag
      o = tt_r32(r + 8)
      l = tt_r32(r + 12)
      if o u>= n
        ret 0
      end
      if l u> n - o
        ret 0
      end
      ret base + o
    end
  end
  ret 0
endfn

; the part of the character table to read: Unicode, all of it if the file has that, else the first 65536
fn tt_cmap_pick f:i64 cm:i64
  n = tt_r16(cm + 2)
  if n > 32
    n = 32
  end
  best = 0
  bo = 0
  bf = 0
  for i 0 n
    r = cm + 4 + i * 8
    pl = tt_r16(r)
    en = tt_r16(r + 2)
    o = cm + tt_r32(r + 4)
    fm = tt_r16(o)
    q = 0
    if fm == 4
      if pl == 0
        q = 1
      end
      if pl == 3
        if en == 1
          q = 2
        end
      end
    end
    if fm == 12
      if pl == 0
        q = 3
      end
      if pl == 3
        if en == 10
          q = 4
        end
      end
    end
    if q > best
      best = q
      bo = o
      bf = fm
    end
  end
  tt_fs(f, TT_F_CMAP, bo)
  tt_fs(f, TT_F_CFMT, bf)
endfn

; the family name (1) and the style's name (2): Windows' if it is there, else the Macintosh one
fn tt_names f:i64 nm:i64
  n = tt_r16(nm + 2)
  if n > 200
    n = 200
  end
  so = nm + tt_r16(nm + 4)
  for i 0 n
    r = nm + 6 + i * 12
    pl = tt_r16(r)
    id = tt_r16(r + 6)
    l = tt_r16(r + 8)
    o = so + tt_r16(r + 10)
    enc = 0
    ok = 0
    if pl == 3
      enc = 1
      ok = 2
    end
    if pl == 0
      enc = 1
      ok = 1
    end
    if pl == 1
      ok = 1
    end
    ; a file that sorts its faces into a family of more than four says so in names 16 and 17: those win
    if id == 16
      id = 1
      ok = ok * 4
    end
    if id == 17
      id = 2
      ok = ok * 4
    end
    if ok != 0
      if id == 1
        if ok >= tt_f(f, TT_F_NQ)
          tt_fs(f, TT_F_NAME, o)
          tt_fs(f, TT_F_NLEN, l)
          tt_fs(f, TT_F_NENC, enc)
          tt_fs(f, TT_F_NQ, ok)
        end
      end
      if id == 2
        if ok >= tt_f(f, TT_F_SQ)
          tt_fs(f, TT_F_SUB, o)
          tt_fs(f, TT_F_SLEN, l)
          tt_fs(f, TT_F_SENC, enc)
          tt_fs(f, TT_F_SQ, ok)
        end
      end
    end
  end
endfn

; a name of face f as plain letters: which = TT_F_NAME or TT_F_SUB. Returns the length
fn tt_name f:i64 which:i64 dst:buf -> i64
  o = tt_f(f, which)
  l = tt_f(f, which + 1)
  wide = tt_f(f, which + 2)
  step = 1
  if wide != 0
    step = 2
  end
  n = 0
  m = len(dst)
  i = 0
  while i + step <= l
    c = tt_r8(o + i)
    if wide != 0
      c = (c << 8) | tt_r8(o + i + 1)
    end
    if c < 32
      c = 63
    end
    if c > 126
      c = 63
    end
    if n < m
      dst[n] = c
      n += 1
    end
    i += step
  end
  ret n
endfn

; small letters for comparing names
fn tt_low c:i64 -> i64
  if c >= 65
    if c <= 90
      ret c + 32
    end
  end
  ret c
endfn

; 1 when a and b are the same name, whatever the case
fn tt_same a:buf b:buf -> i64
  n = len(a)
  if n != len(b)
    ret 0
  end
  for i 0 n
    if tt_low(a[i]) != tt_low(b[i])
      ret 0
    end
  end
  ret 1
endfn

; 1 when the name a has the small letters w somewhere in it
fn tt_has a:buf w:buf -> i64
  n = len(a)
  m = len(w)
  if m > n
    ret 0
  end
  last = n - m + 1
  for i 0 last
    k = 0
    while k < m
      if tt_low(a[i + k]) != w[k]
        break
      end
      k += 1
    end
    if k == m
      ret 1
    end
  end
  ret 0
endfn

; the family of the face just read: the one of an earlier face with the same name, or a new one
fn tt_family f:i64
  a = static TTN
  b = slice a 48 48
  a = slice a 0 48
  n = tt_name(f, TT_F_NAME, a)
  a = slice a 0 n
  for g 0 f
    m = tt_name(g, TT_F_NAME, b)
    c = slice b 0 m
    if tt_same(a, c) != 0
      tt_fs(f, TT_F_FAM, tt_f(g, TT_F_FAM))
      ret
    end
  end
  k = tt_x(TT_X_NFAM)
  tt_fs(f, TT_F_FAM, k)
  tt_xs(TT_X_FAM + k, f)
  tt_xs(TT_X_NFAM, k + 1)
endfn

; read the file that lies at the end of the pool (n bytes) as the next face. Returns the face, -1 when there is no room for another,
; -2 when it is not a typeface this can draw (no TrueType outlines: an OpenType file with PostScript outlines, a collection)
fn tt_parse n:i64 -> i64
  t = static TTF
  g = static TTG
  f = tt_x(TT_X_FACES)
  if f >= TT_FACES
    ret 0 - 1
  end
  base = tt_x(TT_X_USED)
  v = tt_r32(base)
  ok = 0
  if v == 0x10000
    ok = 1
  end
  if v == 0x74727565
    ok = 1
  end
  if ok == 0
    ret 0 - 2
  end
  for k 0 32
    t.u64[f * 32 + k] = 0
  end
  head = tt_table(base, n, 0x68656164)
  hhea = tt_table(base, n, 0x68686561)
  maxp = tt_table(base, n, 0x6d617870)
  cm = tt_table(base, n, 0x636d6170)
  tt_fs(f, TT_F_GLYF, tt_table(base, n, 0x676c7966))
  tt_fs(f, TT_F_LOCA, tt_table(base, n, 0x6c6f6361))
  tt_fs(f, TT_F_HMTX, tt_table(base, n, 0x686d7478))
  if head * hhea * maxp * cm == 0
    ret 0 - 2
  end
  if tt_f(f, TT_F_GLYF) * tt_f(f, TT_F_LOCA) * tt_f(f, TT_F_HMTX) == 0
    ret 0 - 2
  end
  tt_fs(f, TT_F_OFF, base)
  tt_fs(f, TT_F_LEN, n)
  tt_fs(f, TT_F_GLEN, base + n - tt_f(f, TT_F_GLYF))
  up = tt_r16(head + 18)
  if up < 16
    ret 0 - 2
  end
  if up > 16384
    ret 0 - 2
  end
  tt_fs(f, TT_F_UPEM, up)
  tt_fs(f, TT_F_LFMT, tt_r16(head + 50))
  st = 0
  ms = tt_r16(head + 44)
  if ms & 1 != 0
    st = st | TT_BOLD
  end
  if ms & 2 != 0
    st = st | TT_ITALIC
  end
  ; heavier than 550 counts as bold, whatever the file calls it
  os2 = tt_table(base, n, 0x4f532f32)
  if os2 != 0
    if tt_r16(os2 + 4) >= 550
      st = st | TT_BOLD
    end
  end
  post = tt_table(base, n, 0x706f7374)
  if post != 0
    if tt_r32(post + 12) != 0
      st = st | TT_MONO
    end
  end
  tt_fs(f, TT_F_STYLE, st)
  tt_fs(f, TT_F_ASC, tt_r16s(hhea + 4))
  tt_fs(f, TT_F_DESC, 0 - tt_r16s(hhea + 6))
  tt_fs(f, TT_F_GAP, tt_r16s(hhea + 8))
  nh = tt_r16(hhea + 34)
  if nh == 0
    ret 0 - 2
  end
  tt_fs(f, TT_F_NHM, nh)
  tt_fs(f, TT_F_NGL, tt_r16(maxp + 4))
  tt_cmap_pick(f, cm)
  if tt_f(f, TT_F_CMAP) == 0
    ret 0 - 2
  end
  nm = tt_table(base, n, 0x6e616d65)
  if nm != 0
    tt_names(f, nm)
  end
  for k 0 256
    g.u16[f * 256 + k] = 0
  end
  tt_family(f)
  tt_xs(TT_X_FACES, f + 1)
  tt_xs(TT_X_USED, (base + n + 7) & (0 - 8))
  ret f
endfn

; read the typeface in file ino. Returns the face, or below 0 (tt_parse; -3 the file is empty or too large)
fn tt_open ino:i64 -> i64
  d = static TTD
  n = afs_size(ino)
  base = tt_x(TT_X_USED)
  if n < 64
    ret 0 - 3
  end
  if n > TT_POOL - base
    ret 0 - 3
  end
  s = slice d base n
  if afs_read(ino, 0, s, n) != n
    ret 0 - 3
  end
  f = tt_parse(n)
  if f >= 0
    tt_fs(f, TT_F_INO, ino)
  end
  ret f
endfn

fn tt_faces -> i64
  ret tt_x(TT_X_FACES)
endfn

fn tt_families -> i64
  ret tt_x(TT_X_NFAM)
endfn

; forget every face and every picture made from one
fn tt_forget
  tt_xs(TT_X_FACES, 0)
  tt_xs(TT_X_USED, 0)
  tt_xs(TT_X_NFAM, 0)
  tt_cache_new()
endfn

; the name of family k into dst; returns the length
fn tt_fam_name k:i64 dst:buf -> i64
  if k u>= tt_x(TT_X_NFAM)
    ret 0
  end
  ret tt_name(tt_x(TT_X_FAM + k), TT_F_NAME, dst)
endfn

; the family called s, or -1
fn tt_fam_find s:buf -> i64
  b = static TTN
  b = slice b 0 48
  nf = tt_x(TT_X_NFAM)
  for k 0 nf
    n = tt_fam_name(k, b)
    c = slice b 0 n
    if tt_same(c, s) != 0
      ret k
    end
  end
  ret 0 - 1
endfn

bytes TT_W_SANS "sans"
bytes TT_W_MONO "mono"
bytes TT_W_COUR "courier"
bytes TT_W_CONS "consol"
bytes TT_W_TIMES "times"
bytes TT_W_SERIF "serif"
bytes TT_W_GEORG "georgia"
bytes TT_W_CAMB "cambria"
bytes TT_W_GARA "garamond"
bytes TT_W_ROMAN "roman"
bytes TT_W_NSANS "NeOS Sans"
bytes TT_W_NSERIF "NeOS Serif"
bytes TT_W_NMONO "NeOS Mono"

; a word from one of the tables above into TTN at 48; returns a view of it
fn tt_word which:i64 -> i64
  b = static TTN
  n = 0
  if which == 0
    n = TT_W_SANS.len
    for i 0 n
      b[48 + i] = TT_W_SANS(i)
    end
  end
  if which == 1
    n = TT_W_MONO.len
    for i 0 n
      b[48 + i] = TT_W_MONO(i)
    end
  end
  if which == 2
    n = TT_W_COUR.len
    for i 0 n
      b[48 + i] = TT_W_COUR(i)
    end
  end
  if which == 3
    n = TT_W_CONS.len
    for i 0 n
      b[48 + i] = TT_W_CONS(i)
    end
  end
  if which == 4
    n = TT_W_TIMES.len
    for i 0 n
      b[48 + i] = TT_W_TIMES(i)
    end
  end
  if which == 5
    n = TT_W_SERIF.len
    for i 0 n
      b[48 + i] = TT_W_SERIF(i)
    end
  end
  if which == 6
    n = TT_W_GEORG.len
    for i 0 n
      b[48 + i] = TT_W_GEORG(i)
    end
  end
  if which == 7
    n = TT_W_CAMB.len
    for i 0 n
      b[48 + i] = TT_W_CAMB(i)
    end
  end
  if which == 8
    n = TT_W_GARA.len
    for i 0 n
      b[48 + i] = TT_W_GARA(i)
    end
  end
  if which == 9
    n = TT_W_ROMAN.len
    for i 0 n
      b[48 + i] = TT_W_ROMAN(i)
    end
  end
  if which == 10
    n = TT_W_NSANS.len
    for i 0 n
      b[48 + i] = TT_W_NSANS(i)
    end
  end
  if which == 11
    n = TT_W_NSERIF.len
    for i 0 n
      b[48 + i] = TT_W_NSERIF(i)
    end
  end
  if which == 12
    n = TT_W_NMONO.len
    for i 0 n
      b[48 + i] = TT_W_NMONO(i)
    end
  end
  ret n
endfn

fn tt_has_word s:buf which:i64 -> i64
  b = static TTN
  n = tt_word(which)
  w = slice b 48 n
  ret tt_has(s, w)
endfn

; the family to use for a name from another computer: the same name if it is here, else NeOS Mono for typewriter faces (Courier New,
; Consolas), NeOS Serif for faces with serifs (Times New Roman, Georgia, Cambria), and NeOS Sans for everything else
fn tt_fam_like s:buf -> i64
  b = static TTN
  w = slice b 48 1
  k = tt_fam_find(s)
  if k >= 0
    ret k
  end
  want = 10
  if tt_has_word(s, 0) == 0
    for q 4 10
      if tt_has_word(s, q) != 0
        want = 11
      end
    end
  end
  for q 1 4
    if tt_has_word(s, q) != 0
      want = 12
    end
  end
  n = tt_word(want)
  w = slice b 48 n
  k = tt_fam_find(w)
  if k < 0
    k = 0
  end
  ret k
endfn

; which face draws family fam in style st (TT_BOLD | TT_ITALIC): face | what the face lacks and has to be made up << 8
fn tt_pick fam:i64 st:i64 -> i64
  st = st & 3
  nf = tt_x(TT_X_FACES)
  best = 0 - 1
  bq = 0 - 1
  for f 0 nf
    if tt_f(f, TT_F_FAM) == fam
      fs = tt_f(f, TT_F_STYLE) & 3
      if fs & st == fs
        q = 1
        if fs & TT_BOLD != 0
          q += 2
        end
        if fs & TT_ITALIC != 0
          q += 3
        end
        if q > bq
          bq = q
          best = f
        end
      end
    end
  end
  if best < 0
    best = tt_x(TT_X_FAM + fam)
    if fam u>= tt_x(TT_X_NFAM)
      best = 0
    end
    ret best
  end
  ret best | ((st & (3 ^ (tt_f(best, TT_F_STYLE) & 3))) << 8)
endfn

; ---------------------------------------------------------------- letters and widths
; the glyph of Unicode character c in face f; 0 when the face has none
fn tt_gid f:i64 c:i64 -> i64
  o = tt_f(f, TT_F_CMAP)
  if tt_f(f, TT_F_CFMT) == 12
    n = tt_r32(o + 12)
    if n > 20000
      n = 20000
    end
    lo = 0
    hi = n
    while lo < hi
      mid = (lo + hi) / 2
      r = o + 16 + mid * 12
      if c > tt_r32(r + 4)
        lo = mid + 1
      else
        hi = mid
      end
    end
    if lo < n
      r = o + 16 + lo * 12
      s = tt_r32(r)
      if c >= s
        ret (tt_r32(r + 8) + c - s) & 0xffff
      end
    end
    ret 0
  end
  if c > 0xffff
    ret 0
  end
  sx = tt_r16(o + 6)
  n = sx / 2
  lo = 0
  hi = n
  while lo < hi
    mid = (lo + hi) / 2
    if c > tt_r16(o + 14 + mid * 2)
      lo = mid + 1
    else
      hi = mid
    end
  end
  if lo >= n
    ret 0
  end
  sp = o + 16 + sx + lo * 2
  s = tt_r16(sp)
  if c < s
    ret 0
  end
  dl = tt_r16(sp + sx)
  rp = sp + sx * 2
  ro = tt_r16(rp)
  if ro == 0
    ret (c + dl) & 0xffff
  end
  g = tt_r16(rp + ro + (c - s) * 2)
  if g == 0
    ret 0
  end
  ret (g + dl) & 0xffff
endfn

; the glyph of a byte (Windows-1252), or of a letter from 256 on by its number
fn tt_glyph_of f:i64 b:i64 -> i64
  if b >= 256
    g = tt_gid(f, b)
    if g >= tt_f(f, TT_F_NGL)
      g = 0
    end
    ret g
  end
  t = static TTG
  k = f * 256 + (b & 255)
  g = t.u16[k]
  if g != 0
    ret g - 1
  end
  c = b & 255
  if c >= 128
    if c < 160
      c = TT_CP(c - 128)
    end
  end
  g = tt_gid(f, c)
  if g >= tt_f(f, TT_F_NGL)
    g = 0
  end
  t.u16[k] = g + 1
  ret g
endfn

; how far glyph g moves the pen, in the face's own units
fn tt_gadv f:i64 g:i64 -> i64
  nh = tt_f(f, TT_F_NHM)
  if g >= nh
    g = nh - 1
  end
  ret tt_r16(tt_f(f, TT_F_HMTX) + g * 4)
endfn

; how thick bold is made at this size, in pixels
fn tt_fat size:i64 -> i64
  ret 1 + size / 26
endfn

; Text is a byte a letter (Windows-1252), or UTF-8 when the use (fu) has TT_U8 set. The letter at byte i of s: its byte in Windows-1252,
; its number for one of the letters with marks from 256 to 383 that the face has, or TT_OTHER for one that is drawn with the desktop's own
; letters and emoji | how many bytes it takes << 32
const TT_U8 0x1000000
const TT_OTHER 512
fn tt_next fu:i64 s:buf i:i64 -> i64
  one = 1 << 32
  c = s[i]
  if fu & TT_U8 == 0
    ret c | one
  end
  if c < 0xc2
    ret c | one
  end
  m = 1
  u = c & 31
  if c >= 0xe0
    m = 2
    u = c & 15
  end
  if c >= 0xf0
    m = 3
    u = c & 7
  end
  if i + m >= len(s)
    ret 63 | one
  end
  for j 0 m
    d = s[i + 1 + j]
    if d & 0xc0 != 0x80
      ret 63 | one
    end
    u = (u << 6) | (d & 63)
  end
  r = TT_OTHER
  if u - 256 u< 128
    if tt_glyph_of(fu & 255, u) != 0
      r = u
    end
  end
  if u - 160 u< 96
    r = u
  else
    for j 0 32
      if TT_CP(j) == u
        r = 128 + j
      end
    end
  end
  ret r | ((m + 1) << 32)
endfn
; the desktop's font that is nearest to this face in this size
fn tt_near fu:i64 size:i64 -> i64
  f = F_SMALL
  if size >= 16
    f = F_BODY
  end
  if size >= 19
    f = F_ROWT
  end
  if size >= 25
    f = F_H2
  end
  if size >= 33
    f = F_H1
  end
  if tt_f(fu & 255, TT_F_STYLE) & TT_MONO != 0
    f = F_MONO
    if size >= 17
      f = F_MONO2
    end
  end
  ret f
endfn

; how far byte b moves the pen in 64ths of a pixel. use = face | made-up style << 8
fn tt_adv fu:i64 size:i64 b:i64 -> i64
  f = fu & 255
  a = tt_gadv(f, tt_glyph_of(f, b)) * size * 64 / tt_f(f, TT_F_UPEM)
  if (fu >> 8) & TT_BOLD != 0
    a += tt_fat(size) * 64
  end
  ret a
endfn

; the width of s in 64ths of a pixel, and in whole pixels
fn tt_width64 fu:i64 size:i64 s:buf -> i64
  f = fu & 255
  n = len(s)
  up = tt_f(f, TT_F_UPEM)
  w = 0
  fat = 0
  if (fu >> 8) & TT_BOLD != 0
    fat = tt_fat(size) * 64
  end
  i = 0
  while i < n
    b = tt_next(fu, s, i)
    k = b >> 32
    b = b & 0xffffffff
    if b != TT_OTHER
      w += tt_gadv(f, tt_glyph_of(f, b)) * size * 64 / up + fat
    else
      t = slice s i k
      w += dtw(tt_near(fu, size), t) * 64
    end
    i += k
  end
  ret w
endfn

fn tt_width fu:i64 size:i64 s:buf -> i64
  ret (tt_width64(fu, size, s) + 32) >> 6
endfn

; how far the letters reach above and below the line they stand on, and from one line to the next, in pixels
fn tt_asc fu:i64 size:i64 -> i64
  f = fu & 255
  u = tt_f(f, TT_F_UPEM)
  ret (tt_f(f, TT_F_ASC) * size + u - 1) / u
endfn

fn tt_desc fu:i64 size:i64 -> i64
  f = fu & 255
  u = tt_f(f, TT_F_UPEM)
  ret (tt_f(f, TT_F_DESC) * size + u - 1) / u
endfn

fn tt_line_h fu:i64 size:i64 -> i64
  f = fu & 255
  u = tt_f(f, TT_F_UPEM)
  ret ((tt_f(f, TT_F_ASC) + tt_f(f, TT_F_DESC) + tt_f(f, TT_F_GAP)) * size + u - 1) / u
endfn

; ---------------------------------------------------------------- the outline of a glyph, in the face's units
; where glyph g starts in the file and how long it is: off << 24 | length; 0 for a glyph without a shape
fn tt_gloc f:i64 g:i64 -> i64
  if g >= tt_f(f, TT_F_NGL)
    ret 0
  end
  lo = tt_f(f, TT_F_LOCA)
  a = 0
  b = 0
  if tt_f(f, TT_F_LFMT) == 0
    a = tt_r16(lo + g * 2) * 2
    b = tt_r16(lo + g * 2 + 2) * 2
  else
    a = tt_r32(lo + g * 4)
    b = tt_r32(lo + g * 4 + 4)
  end
  if b <= a
    ret 0
  end
  if b > tt_f(f, TT_F_GLEN)
    ret 0
  end
  ret ((tt_f(f, TT_F_GLYF) + a) << 24) | (b - a)
endfn

; a plain glyph at o with nc outlines: its points are added to the ones already there. 0 when it does not fit
fn tt_simple o:i64 nc:i64 -> i64
  pe = static TTPE
  pf = static TTPF
  px = static TTPX
  py = static TTPY
  np0 = tt_x(TT_X_NP)
  nc0 = tt_x(TT_X_NC)
  if nc0 + nc > 500
    ret 0
  end
  last = 0
  for i 0 nc
    last = tt_r16(o + 10 + i * 2)
    pe.u64[nc0 + i] = np0 + last
  end
  n = last + 1
  if np0 + n > TT_MAXPT
    ret 0
  end
  p = o + 10 + nc * 2
  p += 2 + tt_r16(p)
  i = 0
  while i < n
    fl = tt_r8(p)
    p += 1
    pf[np0 + i] = fl
    i += 1
    if fl & 8 != 0
      r = tt_r8(p)
      p += 1
      while r > 0
        if i >= n
          break
        end
        pf[np0 + i] = fl
        i += 1
        r -= 1
      end
    end
  end
  v = 0
  for i 0 n
    fl = pf[np0 + i]
    if fl & 2 != 0
      d = tt_r8(p)
      p += 1
      if fl & 16 != 0
        v += d
      else
        v -= d
      end
    else
      if fl & 16 == 0
        v += tt_r16s(p)
        p += 2
      end
    end
    px.u64[np0 + i] = v
  end
  v = 0
  for i 0 n
    fl = pf[np0 + i]
    if fl & 4 != 0
      d = tt_r8(p)
      p += 1
      if fl & 32 != 0
        v += d
      else
        v -= d
      end
    else
      if fl & 32 == 0
        v += tt_r16s(p)
        p += 2
      end
    end
    py.u64[np0 + i] = v
  end
  tt_xs(TT_X_NP, np0 + n)
  tt_xs(TT_X_NC, nc0 + nc)
  ret 1
endfn

; move and stretch the points from `from` on: m = where the four numbers of the stretch stand in the file (0: none), then dx dy
fn tt_place from:i64 m:i64 dx:i64 dy:i64
  px = static TTPX
  py = static TTPY
  a = 16384
  b = 0
  c = 0
  d = 16384
  if m != 0
    k = m & 3
    m = m >> 2
    a = tt_r16s(m)
    d = a
    if k == 2
      d = tt_r16s(m + 2)
    end
    if k == 3
      b = tt_r16s(m + 2)
      c = tt_r16s(m + 4)
      d = tt_r16s(m + 6)
    end
  end
  n = tt_x(TT_X_NP)
  for i from n
    x = px.u64[i]
    y = py.u64[i]
    px.u64[i] = sar(x * a + y * c, 14) + dx
    py.u64[i] = sar(x * b + y * d, 14) + dy
  end
endfn

; the outline of glyph g of face f, added to the points; a glyph made of others is followed four deep. 0 when it does not fit
fn tt_outline f:i64 g:i64 deep:i64 -> i64
  l = tt_gloc(f, g)
  if l == 0
    ret 1
  end
  o = l >> 24
  nc = tt_r16s(o)
  if nc >= 0
    ret tt_simple(o, nc)
  end
  if deep >= 4
    ret 0
  end
  p = o + 10
  parts = 0
  loop
    fl = tt_r16(p)
    sub = tt_r16(p + 2)
    p += 4
    dx = 0
    dy = 0
    if fl & 1 != 0
      dx = tt_r16s(p)
      dy = tt_r16s(p + 2)
      p += 4
    else
      dx = ((tt_r8(p) ^ 128) - 128)
      dy = ((tt_r8(p + 1) ^ 128) - 128)
      p += 2
    end
    if fl & 2 == 0
      dx = 0
      dy = 0
    end
    m = 0
    if fl & 8 != 0
      m = (p << 2) | 1
      p += 2
    end
    if fl & 0x40 != 0
      m = (p << 2) | 2
      p += 4
    end
    if fl & 0x80 != 0
      m = (p << 2) | 3
      p += 8
    end
    from = tt_x(TT_X_NP)
    if tt_outline(f, sub, deep + 1) == 0
      ret 0
    end
    tt_place(from, m, dx, dy)
    parts += 1
    if fl & 0x20 == 0
      break
    end
    if parts >= 16
      break
    end
  end
  ret 1
endfn

; ---------------------------------------------------------------- from outline to coverage
; one row of an edge: it runs from xa to xb (xa <= xb) while it falls by dy, all in 65536ths; dir is 1 or -1
fn tt_cell i:i64 v:i64
  a = static TTA
  a.u64[i] = a.u64[i] + v
endfn

fn tt_span row:i64 xa:i64 xb:i64 dy:i64 dir:i64
  w = tt_x(TT_X_W)
  i0 = xa >> 16
  i1 = (xb + 65535) >> 16
  if i1 >= w
    i1 = w - 1
  end
  if i0 >= w - 1
    i0 = w - 2
  end
  if i1 <= i0 + 1
    xm = ((xa + xb) >> 1) - (i0 << 16)
    if xm > 65536
      xm = 65536
    end
    v = (dy * xm) >> 16
    tt_cell(row + i0, dir * (dy - v))
    tt_cell(row + i0 + 1, dir * v)
    ret
  end
  s = 0x100000000 / (xb - xa)
  f0 = xa - (i0 << 16)
  t = 65536 - f0
  a0 = (s * ((t * t) >> 16)) >> 17
  f1 = xb - ((i1 - 1) << 16)
  am = (s * ((f1 * f1) >> 16)) >> 17
  tt_cell(row + i0, dir * ((dy * a0) >> 16))
  if i1 == i0 + 2
    tt_cell(row + i0 + 1, dir * ((dy * (65536 - a0 - am)) >> 16))
  else
    a1 = (s * (98304 - f0)) >> 16
    tt_cell(row + i0 + 1, dir * ((dy * (a1 - a0)) >> 16))
    v = dir * ((dy * s) >> 16)
    e = i1 - 1
    b0 = i0 + 2
    for xi b0 e
      tt_cell(row + xi, v)
    end
    a2 = a1 + (i1 - i0 - 3) * s
    tt_cell(row + i1 - 1, dir * ((dy * (65536 - a2 - am)) >> 16))
  end
  tt_cell(row + i1, dir * ((dy * am) >> 16))
endfn

; a straight edge from (x0, y0) to (x1, y1), in 65536ths of a pixel, none below 0: every pixel it passes gets its share
fn tt_edge x0:i64 y0:i64 x1:i64 y1:i64
  if y0 == y1
    ret
  end
  dir = 1
  if y0 > y1
    t = y0
    y0 = y1
    y1 = t
    t = x0
    x0 = x1
    x1 = t
    dir = 0 - 1
  end
  w = tt_x(TT_X_W)
  h = tt_x(TT_X_H)
  dyt = y1 - y0
  dxt = x1 - x0
  yi = y0 >> 16
  x = x0
  yc = y0
  while yc < y1
    yn = (yi + 1) << 16
    if yn > y1
      yn = y1
    end
    xn = x0 + dxt * (yn - y0) / dyt
    if yi < h
      if x < xn
        tt_span(yi * w, x, xn, yn - yc, dir)
      else
        tt_span(yi * w, xn, x, yn - yc, dir)
      end
    end
    x = xn
    yc = yn
    yi += 1
  end
endfn

; a curve from (x0, y0) to (x1, y1) that bends towards (cx, cy), as short straight edges
fn tt_curve x0:i64 y0:i64 cx:i64 cy:i64 x1:i64 y1:i64
  dev = tt_abs(x0 - cx * 2 + x1) + tt_abs(y0 - cy * 2 + y1)
  n = 1
  while n * n * 32768 < dev
    n += 1
    if n >= 40
      break
    end
  end
  ax = x0
  ay = y0
  for i 1 n
    t = i * 65536 / n
    mt = 65536 - t
    qa = (mt * mt) >> 16
    qb = (mt * t) >> 15
    qc = (t * t) >> 16
    bx = (qa * x0 + qb * cx + qc * x1) >> 16
    by = (qa * y0 + qb * cy + qc * y1) >> 16
    tt_edge(ax, ay, bx, by)
    ax = bx
    ay = by
  end
  tt_edge(ax, ay, x1, y1)
endfn

; outline number c: its points from s to e
fn tt_contour s:i64 e:i64
  px = static TTPX
  py = static TTPY
  pf = static TTPF
  if e <= s
    ret
  end
  sx = px.u64[s]
  sy = py.u64[s]
  k = s + 1
  lim = e + 1
  if pf[s] & 1 == 0
    k = s
    if pf[e] & 1 != 0
      sx = px.u64[e]
      sy = py.u64[e]
      lim = e
    else
      sx = (sx + px.u64[e]) >> 1
      sy = (sy + py.u64[e]) >> 1
    end
  end
  x = sx
  y = sy
  cx = 0
  cy = 0
  bent = 0
  for j k lim
    qx = px.u64[j]
    qy = py.u64[j]
    if pf[j] & 1 != 0
      if bent != 0
        tt_curve(x, y, cx, cy, qx, qy)
      else
        tt_edge(x, y, qx, qy)
      end
      x = qx
      y = qy
      bent = 0
    else
      if bent != 0
        mx = (cx + qx) >> 1
        my = (cy + qy) >> 1
        tt_curve(x, y, cx, cy, mx, my)
        x = mx
        y = my
      end
      cx = qx
      cy = qy
      bent = 1
    end
  end
  if bent != 0
    tt_curve(x, y, cx, cy, sx, sy)
  else
    tt_edge(x, y, sx, sy)
  end
endfn

; the points to pixels (65536ths) at this size, slanted if st says so, moved so that none is below 0 and y runs down.
; Leaves the picture's width and height (TT_X_W, TT_X_H) and where it sits (TT_X_BX, TT_X_BY). 0 when there is nothing to draw
fn tt_fit up:i64 size:i64 st:i64 -> i64
  px = static TTPX
  py = static TTPY
  n = tt_x(TT_X_NP)
  minx = 0x7fffffffffff
  miny = minx
  maxx = 0 - minx
  maxy = maxx
  k = size * 65536
  for i 0 n
    x = px.u64[i]
    y = py.u64[i]
    if st & TT_ITALIC != 0
      x += sar(y * 13, 6)
    end
    x = x * k / up
    y = y * k / up
    px.u64[i] = x
    py.u64[i] = y
    if x < minx
      minx = x
    end
    if x > maxx
      maxx = x
    end
    if y < miny
      miny = y
    end
    if y > maxy
      maxy = y
    end
  end
  fat = 0
  if st & TT_BOLD != 0
    fat = tt_fat(size)
  end
  x0 = sar(minx, 16)
  y1 = sar(maxy + 65535, 16)
  w = sar(maxx + 65535, 16) - x0 + 2 + fat
  h = y1 - sar(miny, 16)
  if w > TT_MAXW
    ret 0
  end
  if w * h > TT_CELLS
    ret 0
  end
  if h <= 0
    ret 0
  end
  for i 0 n
    px.u64[i] = px.u64[i] - (x0 << 16)
    py.u64[i] = (y1 << 16) - py.u64[i]
  end
  tt_xs(TT_X_W, w)
  tt_xs(TT_X_H, h)
  tt_xs(TT_X_BX, x0)
  tt_xs(TT_X_BY, y1)
  ret 1
endfn

; every outline's edges into the cells
fn tt_trace
  a = static TTA
  pe = static TTPE
  n = tt_x(TT_X_NP)
  m = tt_x(TT_X_W) * tt_x(TT_X_H) + 2
  for i 0 m
    a.u64[i] = 0
  end
  nc = tt_x(TT_X_NC)
  s = 0
  for c 0 nc
    e = pe.u64[c]
    if e < n
      tt_contour(s, e)
    end
    s = e + 1
  end
endfn

; the cells summed up into the picture in TTO, thickened by `fat` pixels
fn tt_sum fat:i64
  a = static TTA
  o = static TTO
  w = tt_x(TT_X_W)
  h = tt_x(TT_X_H)
  m = w * h
  acc = 0
  for i 0 m
    acc += a.u64[i]
    v = tt_abs(acc)
    if v > 65536
      v = 65536
    end
    o[8 + i] = (v * 255 + 32768) >> 16
  end
  for r 0 fat
    for y 0 h
      row = 8 + y * w
      x = w - 1
      while x > 0
        v = o[row + x] + o[row + x - 1]
        if v > 255
          v = 255
        end
        o[row + x] = v
        x -= 1
      end
    end
  end
endfn

; the picture of glyph g of face f at `size` pixels, style st made up (TT_BOLD thicker, TT_ITALIC slanted), into TTO: 8 bytes
; (width, height, how far right of the pen its left edge is, how far above the line its top is; 16 bits each, the last two
; with a sign), then a byte a pixel. Returns the bytes used; 8 with width 0 for a glyph without a shape or one too large
fn tt_picture f:i64 g:i64 size:i64 st:i64 -> i64
  o = static TTO
  o.u64[0] = 0
  tt_xs(TT_X_NP, 0)
  tt_xs(TT_X_NC, 0)
  if tt_outline(f, g, 0) == 0
    ret 8
  end
  if tt_x(TT_X_NP) == 0
    ret 8
  end
  if tt_fit(tt_f(f, TT_F_UPEM), size, st) == 0
    ret 8
  end
  tt_trace()
  fat = 0
  if st & TT_BOLD != 0
    fat = tt_fat(size)
  end
  tt_sum(fat)
  o.u16[0] = tt_x(TT_X_W)
  o.u16[1] = tt_x(TT_X_H)
  o.u16[2] = tt_x(TT_X_BX) & 0xffff
  o.u16[3] = tt_x(TT_X_BY) & 0xffff
  ret 8 + tt_x(TT_X_W) * tt_x(TT_X_H)
endfn

; ---------------------------------------------------------------- the pictures in the window's sheet
fn tt_cache_new
  c = static TTC
  for i 0 8192
    c.u64[i] = 0
  end
  tt_xs(TT_X_TOP, 0)
  tt_xs(TT_X_STAGE, 0)
  tt_xs(TT_X_STAGED, 0)
  tt_xs(TT_X_MADE, 0)
endfn

; send what waits to the sheet
fn tt_flush
  s = static TTS
  n = tt_x(TT_X_STAGED)
  if n == 0
    ret
  end
  s = slice s 0 n
  if sheet_put(tt_x(TT_X_STAGE), s) == 0
    tt_xs(TT_X_NOSHEET, 1)
  end
  tt_xs(TT_X_STAGE, tt_x(TT_X_STAGE) + n)
  tt_xs(TT_X_STAGED, 0)
endfn

; once at the start of every drawing: when the sheet is nearly full, begin it again. A window that has no sheet asks again
fn tt_frame
  first = 0
  if tt_x(TT_X_INIT) == 0
    tt_xs(TT_X_INIT, 1)
    first = 1
  end
  if tt_x(TT_X_NOSHEET) != 0
    first = 1
  end
  if tt_x(TT_X_TOP) > TT_SHEET * 3 / 4
    first = 1
  end
  if first != 0
    tt_cache_new()
    ; eight bytes that are a picture of nothing: is there a sheet for this window?
    o = static TTO
    o.u64[0] = 0
    t = slice o 0 8
    if sheet_put(0, t) == 0
      tt_xs(TT_X_NOSHEET, 1)
    else
      tt_xs(TT_X_NOSHEET, 0)
      tt_xs(TT_X_TOP, 8)
      tt_xs(TT_X_STAGE, 8)
    end
  end
  sheet_clip(0, 0, 0, 0)
endfn

; 1 while the desktop has given this window no sheet: the app then draws with the desktop's own fonts
fn tt_plain -> i64
  ret tt_x(TT_X_NOSHEET)
endfn

; put the picture in TTO (n bytes) into the sheet; returns where it is, or -1 when the sheet is full
fn tt_store n:i64 -> i64
  o = static TTO
  s = static TTS
  n8 = (n + 7) & (0 - 8)
  top = tt_x(TT_X_TOP)
  if top + n8 > TT_SHEET
    ret 0 - 1
  end
  if n8 > 4032
    tt_flush()
    off = 0
    while off < n8
      m = n8 - off
      if m > 4032
        m = 4032
      end
      s = slice o off m
      if sheet_put(top + off, s) == 0
        tt_xs(TT_X_NOSHEET, 1)
      end
      off += m
    end
    tt_xs(TT_X_STAGE, top + n8)
  else
    if tt_x(TT_X_STAGED) + n8 > 4032
      tt_flush()
    end
    st = tt_x(TT_X_STAGED)
    for i 0 n8
      s[st + i] = o[i]
    end
    tt_xs(TT_X_STAGED, st + n8)
  end
  tt_xs(TT_X_TOP, top + n8)
  ret top
endfn

; where the picture of byte b is in the sheet, made now if it is not there yet: use = face | made-up style << 8.
; -1 for a letter without a shape (a space) and for one that cannot be shown now
fn tt_glyph fu:i64 size:i64 b:i64 -> i64
  c = static TTC
  o = static TTO
  key = (1 << 62) | ((b & 511) << 40) | ((size & 0xffff) << 16) | (fu & 0xffff)
  i = ((key * 0x9e3779b97f4a7c15) >> 52) & 4095
  loop
    e = c.u64[i * 2]
    if e == key
      ret c.u64[i * 2 + 1] - 1
    end
    if e == 0
      break
    end
    i = (i + 1) & 4095
  end
  if tt_x(TT_X_MADE) >= 3000
    ret 0 - 1
  end
  f = fu & 255
  n = tt_picture(f, tt_glyph_of(f, b), size, (fu >> 8) & 255)
  at = 0 - 1
  if o.u16[0] != 0
    at = tt_store(n)
    if at < 0
      ret 0 - 1
    end
  end
  c.u64[i * 2] = key
  c.u64[i * 2 + 1] = at + 1
  tt_xs(TT_X_MADE, tt_x(TT_X_MADE) + 1)
  ret at
endfn

; draw s in colour col with its first letter's pen at x on the line y (xy = x << 16 | y): use = face | made-up style << 8.
; Returns its width in pixels
fn tt_draw fu:i64 size:i64 xy:i64 s:buf col:i64 -> i64
  r = static TTR
  f = fu & 255
  n = len(s)
  if n > 2040
    n = 2040
  end
  up = tt_f(f, TT_F_UPEM)
  fat = 0
  if (fu >> 8) & TT_BOLD != 0
    fat = tt_fat(size) * 64
  end
  pen = 0
  k = 0
  i = 0
  while i < n
    b = tt_next(fu, s, i)
    m = b >> 32
    b = b & 0xffffffff
    px = (pen + 32) >> 6
    if b != TT_OTHER
      at = tt_glyph(fu, size, b)
      if at >= 0
        if px < 32768
          r.u32[k] = (at >> 3) | (px << 17)
          k += 1
        end
      end
      pen += tt_gadv(f, tt_glyph_of(f, b)) * size * 64 / up + fat
    else
      t = slice s i m
      e = tt_near(fu, size)
      pen += dt(e, (xy >> 16) + px, (xy & 0xffff) - fasc(e), t, col) * 64
    end
    i += m
  end
  if k != 0
    tt_flush()
    k4 = k * 4
    r = slice r 0 k4
    sheet_run(xy >> 16, xy & 0xffff, col, r)
  end
  ret (pen + 32) >> 6
endfn

; how many bytes of s fit into maxw pixels
fn tt_cut fu:i64 size:i64 s:buf maxw:i64 -> i64
  n = len(s)
  w = 0
  lim = maxw * 64
  i = 0
  while i < n
    k = tt_next(fu, s, i) >> 32
    t = slice s i k
    w += tt_width64(fu, size, t)
    if w > lim
      ret i
    end
    i += k
  end
  ret n
endfn

; like tt_draw, and in a window without a sheet with the desktop's own font that is nearest in size
fn tt_text fu:i64 size:i64 xy:i64 s:buf col:i64 -> i64
  if tt_x(TT_X_NOSHEET) == 0
    ret tt_draw(fu, size, xy, s, col)
  end
  f = tt_near(fu, size)
  n = len(s)
  maxw = tt_width(fu, size, s) + 4
  while n > 0
    t = slice s 0 n
    if dtw(f, t) <= maxw
      break
    end
    n = u8_back(s, n)
  end
  t = slice s 0 n
  dt(f, xy >> 16, (xy & 0xffff) - fasc(f), t, col)
  ret tt_width(fu, size, s)
endfn

; ---------------------------------------------------------------- the typefaces on this computer
; /home/neo/Fonts, where the user's own typefaces are; made if `make` says so. 0 when it is not there
fn tt_user_dir make:i64 -> i64
  b = static TTN
  b.u64[0] = 0x656e2f656d6f682f
  b.u64[1] = 0x6f
  s = slice b 0 9
  home = afs_resolve(1, s)
  if home == 0
    ret 0
  end
  b.u64[0] = 0x73746e6f46
  s = slice b 0 5
  d = vfs_find(home, s)
  if d == 0
    if make != 0
      d = vfs_make(home, s, VKIND_DIR)
    end
  end
  ret d
endfn

; 1 when file i is called something.ttf
fn tt_is_ttf i:i64 -> i64
  b = static TTN
  if vfs_kind(i) != VKIND_FILE
    ret 0
  end
  t = slice b 0 48
  n = vfs_name(i, t)
  if n < 5
    ret 0
  end
  if b[n - 4] != 46
    ret 0
  end
  if tt_low(b[n - 3]) != 116
    ret 0
  end
  if tt_low(b[n - 2]) != 116
    ret 0
  end
  if tt_low(b[n - 1]) != 102
    ret 0
  end
  ret 1
endfn

; every typeface file in folder dir; returns how many were read
fn tt_load_dir dir:i64 -> i64
  l = static TTL
  if dir == 0
    ret 0
  end
  n = vfs_list(dir, l)
  got = 0
  for k 0 n
    i = l.u64[k]
    if tt_is_ttf(i) != 0
      if tt_open(i) >= 0
        got += 1
      end
    end
  end
  ret got
endfn

; the typefaces NeOS brings (/system/fonts), then the user's own (/home/neo/Fonts). Forgets what was read before
fn tt_load_all -> i64
  b = static TTN
  tt_forget()
  b.u64[0] = 0x2f6d65747379732f
  b.u64[1] = 0x73746e6f66
  s = slice b 0 13
  n = tt_load_dir(afs_resolve(1, s))
  n += tt_load_dir(tt_user_dir(0))
  ret n
endfn
