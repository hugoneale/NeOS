; pkg/slides: the window. Tools, the slides small at the left, the slide being worked on, its notes; and the show.
static SLD_NM 96
static SLD_OL 4096
static SLD_LS 16384
static SLD_B 512
bytes SLD_P_HOME "/home/neo"
bytes SLD_P_DOCS "Documents"
bytes SLD_P_SERIF "serif"
bytes SLD_P_MONO "mono"
; a theme: the ground, the title, the text, the accent, the family (0 without serifs, 1 with, 2 typewriter)
table SLD_TH 0xffffff 0x1a1a1a 0x3a3a3a 0xc8102e 0 0x2a0c12 0xffffff 0xf0d8dc 0xff5a4d 0 0x14181f 0xffffff 0xc9d1dc 0x4da3ff 0 0xf7f1e3 0x2b2118 0x4a3f33 0x9c5a1e 1 0x0f2a1e 0xf2fff7 0xcfe9da 0x5fd39a 0 0xfafafa 0x111111 0x333333 0x1f66c8 2
const SLD_MODE 16
const SLD_NEXT 17
const SLD_NOPEN 18
const SLD_OSEL 19
const SLD_OTOP 20
const SLD_OVER 21
const SLD_READY 22
const SLD_PLAY 23
const SLD_TTOP 24
const SLD_FAM 25
; the pen of a block of text: its left edge, width, the height reached, size, how it is set (0 left, 1 centred), colour,
; face, 1 when only measuring, where the caret is or -1, 1 for points, the slide's width
const SLD_BX 30
const SLD_BW 31
const SLD_BY 32
const SLD_BSZ 33
const SLD_BAL 34
const SLD_BCOL 35
const SLD_BFU 36
const SLD_BDRY 37
const SLD_BCAR 38
const SLD_BBUL 39
const SLD_BSC 40
const SLD_BACC 41
const SLD_BMAIN 42

; ---------------------------------------------------------------- files
; 1 when file i is called something.md
fn sld_fkind i:i64 -> i64
  b = static SLD_B
  if vfs_kind(i) != VKIND_FILE
    ret 0
  end
  t = slice b 128 96
  n = vfs_name(i, t)
  if n < 4
    ret 0
  end
  if b[128 + n - 3] != 46
    ret 0
  end
  if tt_low(b[128 + n - 2]) != 109
    ret 0
  end
  if tt_low(b[128 + n - 1]) != 100
    ret 0
  end
  ret 1
endfn

fn sld_load ino:i64
  f = static SLD_F
  b = static SLD_NM
  n = afs_size(ino)
  if n > 262000
    sld_s(SLD_MSG, AT_SLD_M_BIG)
    ret
  end
  if afs_read(ino, 0, f, n) != n
    sld_s(SLD_MSG, AT_SLD_M_BIG)
    ret
  end
  sld_read(n)
  t = slice b 0 90
  m = vfs_name(ino, t)
  sld_s(SLD_NAMEN, m)
  sld_s(SLD_INO, ino)
  sld_s(SLD_MSG, 0)
  sld_s(SLD_MODE, 0)
  sld_s(SLD_TTOP, 0)
endfn

fn sld_store ino:i64
  f = static SLD_F
  n = sld_write()
  if afs_put(ino, f, n) == 0
    sld_s(SLD_MSG, AT_SLD_M_FULL)
    ret
  end
  sld_s(SLD_INO, ino)
  sld_s(SLD_DIRTY, 0)
  sld_s(SLD_MSG, AT_SLD_M_SAVED)
  sld_s(SLD_MODE, 0)
  sld_after()
endfn

fn sld_after
  nx = sld_g(SLD_NEXT)
  sld_s(SLD_NEXT, 0)
  if nx == 1
    sld_fresh()
    sld_s(SLD_MSG, 0)
    sld_s(SLD_TTOP, 0)
  end
  if nx == 2
    sld_find_docs()
    sld_s(SLD_MODE, 1)
  end
  if nx == 4
    sld_s(SLD_DIRTY, 0)
    wm_close(cw())
  end
  if nx & 255 == 5
    sld_load(nx >> 8)
  end
endfn

fn sld_save
  if sld_g(SLD_INO) == 0
    sld_s(SLD_MODE, 2)
    sld_s(SLD_OVER, 0)
    ret
  end
  sld_store(sld_g(SLD_INO))
endfn

; ---------------------------------------------------------------- files
; the folder new documents go to: /home/neo/Documents
fn sld_docs -> i64
  b = static SLD_B
  n = SLD_P_HOME.len
  for i 0 n
    b[i] = SLD_P_HOME(i)
  end
  s = slice b 0 n
  home = afs_resolve(1, s)
  if home == 0
    ret 0
  end
  n = SLD_P_DOCS.len
  for i 0 n
    b[i] = SLD_P_DOCS(i)
  end
  s = slice b 0 n
  d = vfs_find(home, s)
  if d == 0
    d = vfs_make(home, s, VKIND_DIR)
  end
  ret d
endfn

fn sld_scan d:i64
  l = static SLD_LS
  o = static SLD_OL
  n = imin(vfs_list(d, l), 2000)
  k = sld_g(SLD_NOPEN)
  for i 0 n
    f = l.u64[i]
    if sld_fkind(f) != 0
      if k < 200
        o.u64[k] = f
        k += 1
      end
    end
  end
  sld_s(SLD_NOPEN, k)
endfn

; every document in the home folder and the folders in it
fn sld_find_docs
  l = static SLD_LS
  o = static SLD_OL
  sld_s(SLD_NOPEN, 0)
  d = sld_docs()
  if d == 0
    ret
  end
  home = vfs_parent(d)
  sld_scan(d)
  sld_scan(home)
  n = imin(vfs_list(home, l), 2000)
  m = 0
  for i 0 n
    f = l.u64[i]
    if vfs_kind(f) == VKIND_DIR
      if f != d
        if m < 24
          o.u64[220 + m] = f
          m += 1
        end
      end
    end
  end
  for i 0 m
    sld_scan(o.u64[220 + i])
  end
  sld_s(SLD_OTOP, 0)
  sld_s(SLD_OSEL, 0)
endfn

; ---------------------------------------------------------------- what lies over the pages
fn sld_card x:i64 y:i64 w:i64 h:i64
  rrect(x, y + 3, w, h, pk(14, 0x30121a, 60))
  rrect(x, y, w, h, pk(14, th_card(), 256))
  hit(99, x, y, w, h)
endfn

fn sld_over_open x:i64 y:i64 w:i64 h:i64
  b = static SLD_B
  o = static SLD_OL
  cw2 = imin(w - 80, 720)
  cx = x + (w - cw2) / 2
  cy = y + 150
  ch = h - 200
  sld_card(cx, cy, cw2, ch)
  dk(F_ROWT, cx + 24, cy + 20, AT_SLD_OPENT, th_ink())
  dk(F_SMALL, cx + 24, cy + 54, AT_SLD_OPENH, th_muted())
  n = sld_g(SLD_NOPEN)
  if n == 0
    dk(F_BODY, cx + 24, cy + 100, AT_SLD_NONE, th_muted())
  end
  rows = (ch - 150) / 40
  top = sld_g(SLD_OTOP)
  sel = sld_g(SLD_OSEL)
  for r 0 rows
    i = top + r
    if i < n
      ry = cy + 86 + r * 40
      on = 0
      if i == sel
        on = 1
      end
      row_bg(cx + 12, ry, cw2 - 24, 38, on)
      f = o.u64[i]
      file_icon(cx + 22, ry + 7, IC_FILE)
      t = slice b 0 96
      m = vfs_name(f, t)
      t = slice b 0 m
      dtf(F_BODY, cx + 58, ry + 8, t, fit(cw2 - 330, th_ink()))
      t = slice b 96 96
      m = vfs_path(vfs_parent(f), t)
      t = slice b 96 m
      dtf(F_SMALL, cx + cw2 - 250, ry + 10, t, fit(226, th_muted()))
      hit(200 + r, cx + 12, ry, cw2 - 24, 38)
    end
  end
  btn(60, cx + cw2 - 120, cy + ch - 52, 96, AT_SLD_CANCEL)
endfn

fn sld_over_save x:i64 y:i64 w:i64 h:i64
  b = static SLD_NM
  cx = x + (w - 520) / 2
  cy = y + 190
  sld_card(cx, cy, 520, 210)
  dk(F_ROWT, cx + 24, cy + 20, AT_SLD_SAVET, th_ink())
  dk(F_SMALL, cx + 24, cy + 54, AT_SLD_SAVEH, th_muted())
  n = sld_g(SLD_NAMEN)
  s = slice b 0 n
  tfield(cx + 24, cy + 90, 472, s, 1)
  hit(61, cx + 24, cy + 90, 472, 36)
  btn(63, cx + 296, cy + 150, 96, AT_SLD_CANCEL)
  hot_set(1)
  btn(62, cx + 400, cy + 150, 96, AT_SLD_SAVE)
endfn

fn sld_over_ask x:i64 y:i64 w:i64 h:i64
  cx = x + (w - 520) / 2
  cy = y + 190
  sld_card(cx, cy, 520, 170)
  dk(F_ROWT, cx + 24, cy + 20, AT_SLD_ASKT, th_ink())
  dk(F_SMALL, cx + 24, cy + 54, AT_SLD_ASKH, th_muted())
  btn(66, cx + 152, cy + 110, 96, AT_SLD_CANCEL)
  btn(64, cx + 256, cy + 110, 136, AT_SLD_DONT)
  hot_set(1)
  btn(65, cx + 400, cy + 110, 96, AT_SLD_SAVE)
endfn

; ---------------------------------------------------------------- the keys
; a key for a one-line field of at most max letters: text in b, its length in cell k
fn sld_field b:buf k:i64 c:i64 max:i64
  sld_s(k, ln_without(b, ln_edit(b, sld_g(k), max, c), 47))
endfn

; do nx (see sld_after), asking first when there is work to lose
fn sld_then nx:i64
  sld_s(SLD_NEXT, nx)
  if sld_g(SLD_DIRTY) != 0
    sld_s(SLD_MODE, 3)
    ret
  end
  sld_after()
endfn

; save under the name in the field
fn sld_save_named
  b = static SLD_NM
  n = sld_g(SLD_NAMEN)
  if n == 0
    sld_s(SLD_MSG, AT_SLD_M_NAME)
    ret
  end
  ; .md unless the name ends so
  has = 0
  if n > 4
    if b[n - 3] == 46
      if tt_low(b[n - 2]) == 109
        if tt_low(b[n - 1]) == 100
          has = 1
        end
      end
    end
  end
  if has == 0
    if n > 80
      n = 80
    end
    b[n] = 46
    b[n + 1] = 109
    b[n + 2] = 100
    n += 3
    sld_s(SLD_NAMEN, n)
  end
  d = sld_docs()
  if d == 0
    sld_s(SLD_MSG, AT_SLD_M_FULL)
    ret
  end
  s = slice b 0 n
  ino = vfs_find(d, s)
  if ino != 0
    if ino != sld_g(SLD_INO)
      if sld_g(SLD_OVER) != ino
        sld_s(SLD_OVER, ino)
        sld_s(SLD_MSG, AT_SLD_M_EXISTS)
        ret
      end
    end
  else
    ino = vfs_make(d, s, VKIND_FILE)
    if ino == 0
      sld_s(SLD_MSG, AT_SLD_M_FULL)
      ret
    end
  end
  sld_s(SLD_OVER, 0)
  sld_store(ino)
endfn

; ---------------------------------------------------------------- drawing a slide
; v of the slide's 1280 units in pixels, for the slide width in SLD_BSC
fn sld_px v:i64 -> i64
  ret v * sld_g(SLD_BSC) / 1280
endfn

; set the pen: left edge and width (packed x << 32 | w), size in units, how it is set, colour
fn sld_pen xw:i64 y:i64 size:i64 al:i64 col:i64
  sld_s(SLD_BX, xw >> 32)
  sld_s(SLD_BW, xw & 0xffffffff)
  sld_s(SLD_BY, y)
  sld_s(SLD_BSZ, imax(sld_px(size), 4))
  sld_s(SLD_BAL, al)
  sld_s(SLD_BCOL, col)
endfn

; field f of slide i with the pen as set: lines broken between words to the width. Leaves the height reached in SLD_BY
fn sld_block i:i64 f:i64
  d = static SLD_D
  fu = sld_g(SLD_BFU)
  size = sld_g(SLD_BSZ)
  n = sld_flen(i, f)
  o = i * SLD_REC + sld_foff(f)
  lh = size * 5 / 4
  car = sld_g(SLD_BCAR)
  has = 0
  if car >= 0
    s = slice d o n
    has = ln_has(s, n, car)
  end
  dry = sld_g(SLD_BDRY)
  p = 0
  loop
    ; one line of the field: from p to e
    e = p
    while e < n
      if d[o + e] == 10
        break
      end
      e += 1
    end
    lev = 0
    while p < e
      if d[o + p] != 9
        break
      end
      lev += 1
      p += 1
    end
    x0 = sld_g(SLD_BX)
    bw = sld_g(SLD_BW)
    if sld_g(SLD_BBUL) != 0
      x0 += lev * sld_px(56)
      bw -= lev * sld_px(56)
      if dry == 0
        if e > p
          r = imax(size / 4, 2)
          rrect(x0 - size * 3 / 4, sld_g(SLD_BY) + lh / 2 - r / 2, r, r, pk(r / 2, sld_g(SLD_BACC), 256))
        end
      end
    end
    ; its rows
    loop
      rem = e - p
      a = o + p
      s = slice d a rem
      m = rem
      if rem > 0
        m = tt_cut(fu, size, s, bw)
        if m < rem
          k = m
          while k > 0
            if s[k - 1] == 32
              break
            end
            k -= 1
          end
          if k > 0
            m = k
          end
        end
        if m == 0
          m = imin(tt_next(fu, s, 0) >> 32, rem)
        end
      end
      s = slice d a m
      tw = tt_width(fu, size, s)
      tx = x0
      if sld_g(SLD_BAL) == 1
        tx = x0 + (bw - tw) / 2
      end
      y = sld_g(SLD_BY)
      if dry == 0
        if has != 0
          ; what is selected of this line
          a0 = clamp(ln_lo() - p, 0, m)
          z = clamp(ln_hi() - p, 0, m)
          if z > a0
            at = o + p
            t = slice d at a0
            x1 = tt_width(fu, size, t)
            t = slice d at z
            rrect(tx + x1, y + size / 6, tt_width(fu, size, t) - x1, size, pk(0, sld_g(SLD_BACC), 70))
          end
        end
        if m > 0
          tt_text(fu, size, (tx << 16) | (y + size), s, sld_g(SLD_BCOL))
        end
        if car >= p
          last = 0
          if p + m >= e
            last = 1
          end
          if car < p + m + last
            cn = car - p
            s = slice d a cn
            cx = tx + tt_width(fu, size, s)
            rrect(cx, y + size / 6, imax(size / 14, 2), size, pk(0, sld_g(SLD_BACC), 256))
          end
        end
      end
      sld_s(SLD_BY, y + lh)
      p += m
      if p >= e
        break
      end
    end
    if sld_g(SLD_BBUL) != 0
      sld_s(SLD_BY, sld_g(SLD_BY) + size / 4)
    end
    p = e + 1
    if p > n
      break
    end
  end
endfn

; how high field f of slide i comes out at size units
fn sld_measure i:i64 f:i64 size:i64 -> i64
  y0 = sld_g(SLD_BY)
  was = sld_g(SLD_BSZ)
  sld_s(SLD_BSZ, imax(sld_px(size), 4))
  sld_s(SLD_BDRY, 1)
  sld_block(i, f)
  sld_s(SLD_BDRY, 0)
  h = sld_g(SLD_BY) - y0
  sld_s(SLD_BY, y0)
  sld_s(SLD_BSZ, was)
  ret h
endfn

; the largest of a few sizes at which field f fits into room pixels of height, from size units down
fn sld_fit i:i64 f:i64 size:i64 room:i64 -> i64
  for k 0 6
    if sld_measure(i, f, size) <= room
      break
    end
    size = size * 85 / 100
  end
  ret size
endfn

; a word for an empty field of the slide being worked on
fn sld_hint k:i64 col:i64
  b = static ATB
  n = atext(k)
  s = slice b 0 n
  fu = sld_g(SLD_BFU)
  size = sld_g(SLD_BSZ)
  tw = tt_width(fu, size, s)
  tx = sld_g(SLD_BX)
  if sld_g(SLD_BAL) == 1
    tx += (sld_g(SLD_BW) - tw) / 2
  end
  tt_text(fu, size, (tx << 16) | (sld_g(SLD_BY) + size), s, col)
endfn

; title and body of slide i, each with its pen already chosen by the layout: this draws one of them, with caret and hint
fn sld_part i:i64 f:i64 hintk:i64
  sld_s(SLD_BCAR, 0 - 1)
  main = sld_g(SLD_BMAIN)
  if main != 0
    if sld_g(SLD_FOCUS) == f + 1
      sld_s(SLD_BCAR, sld_g(SLD_CAR))
    else
      if sld_flen(i, f) == 0
        sld_hint(hintk, mix(sld_g(SLD_BCOL), SLD_TH(sld_g(SLD_THEME) * 5), 150))
      end
    end
  end
  sld_block(i, f)
  sld_s(SLD_BCAR, 0 - 1)
endfn

; slide i at x, y, w pixels wide (9 high for 16 wide). main: it is the one being worked on
fn sld_render i:i64 x:i64 y:i64 w:i64 main:i64
  th = sld_g(SLD_THEME) * 5
  h = w * 9 / 16
  sld_s(SLD_BSC, w)
  sld_s(SLD_BMAIN, main)
  sld_s(SLD_BACC, SLD_TH(th + 3))
  sld_s(SLD_BBUL, 0)
  sld_s(SLD_BDRY, 0)
  fam = sld_g(SLD_FAM + SLD_TH(th + 4))
  bold = tt_pick(fam, 1)
  plain = tt_pick(fam, 0)
  ct = SLD_TH(th + 1)
  cb = SLD_TH(th + 2)
  rrect(x, y, w, h, pk(0, SLD_TH(th), 256))
  sheet_clip(x, y, w, h)
  lay = sld_layout(i)
  left = x + sld_px(110)
  wide = w - sld_px(220)
  if lay == 0
    rrect(x, y + h - sld_px(28), w, sld_px(28), pk(0, SLD_TH(th + 3), 256))
    sld_s(SLD_BFU, bold | TT_U8)
    sld_pen((left << 32) | wide, y + sld_px(210), 84, 1, ct)
    sld_s(SLD_BSZ, imax(sld_px(sld_fit(i, 0, 84, sld_px(220))), 4))
    sld_part(i, 0, AT_SLD_H_TITLE)
    sld_s(SLD_BFU, plain | TT_U8)
    sld_pen((left << 32) | wide, sld_g(SLD_BY) + sld_px(26), 36, 1, cb)
    sld_part(i, 1, AT_SLD_H_SUB)
  end
  if lay == 1
    rrect(x + sld_px(70), y + sld_px(66), sld_px(12), sld_px(60), pk(0, SLD_TH(th + 3), 256))
    sld_s(SLD_BFU, bold | TT_U8)
    sld_pen((left << 32) | wide, y + sld_px(62), 54, 0, ct)
    sld_s(SLD_BSZ, imax(sld_px(sld_fit(i, 0, 54, sld_px(80))), 4))
    sld_part(i, 0, AT_SLD_H_TITLE)
    sld_s(SLD_BFU, plain | TT_U8)
    sld_s(SLD_BBUL, 1)
    sld_pen(((left + sld_px(40)) << 32) | (wide - sld_px(40)), y + sld_px(180), 36, 0, cb)
    sld_s(SLD_BSZ, imax(sld_px(sld_fit(i, 1, 36, h - sld_px(220))), 4))
    sld_part(i, 1, AT_SLD_H_BODY)
    sld_s(SLD_BBUL, 0)
  end
  if lay == 2
    rrect(left, y + sld_px(250), sld_px(140), sld_px(12), pk(0, SLD_TH(th + 3), 256))
    sld_s(SLD_BFU, bold | TT_U8)
    sld_pen((left << 32) | wide, y + sld_px(290), 72, 0, ct)
    sld_s(SLD_BSZ, imax(sld_px(sld_fit(i, 0, 72, sld_px(200))), 4))
    sld_part(i, 0, AT_SLD_H_TITLE)
    sld_s(SLD_BFU, plain | TT_U8)
    sld_pen((left << 32) | wide, sld_g(SLD_BY) + sld_px(20), 32, 0, cb)
    sld_part(i, 1, AT_SLD_H_SUB)
  end
  if lay == 3
    sld_s(SLD_BFU, bold | TT_U8)
    sld_pen((left << 32) | wide, y + sld_px(56), 30, 0, SLD_TH(th + 3))
    sld_part(i, 0, AT_SLD_H_TITLE)
    sld_s(SLD_BFU, plain | TT_U8)
    sld_pen((left << 32) | wide, y + sld_px(150), 56, 1, ct)
    size = sld_fit(i, 1, 56, h - sld_px(240))
    bh = sld_measure(i, 1, size)
    sld_pen((left << 32) | wide, y + sld_px(130) + imax((h - sld_px(200) - bh) / 2, 0), size, 1, ct)
    sld_part(i, 1, AT_SLD_H_BODY)
  end
  sheet_clip(0, 0, 0, 0)
endfn

; where the title's part of the slide ends, in units from the top, for a click
fn sld_split lay:i64 -> i64
  if lay == 0
    ret 420
  end
  if lay == 1
    ret 165
  end
  if lay == 2
    ret 400
  end
  ret 120
endfn

; ---------------------------------------------------------------- the window
; where everything is (apps/frame.p): two rows of tools, 1 the slides small, 2 the slide and its notes, 3 the foot; 4 how the slide is set out
fn sld_tree w:i64
  fm_begin()
  r = el_open(EK_COL, 255)
  el_pad(r, 0, 0, 0)
  i = el_open(EK_COL, 5)
  el_pad(i, 4, 1, 2)
  el(i, EC_GROW, 1)
  i = fm_tools()
  el_pad(i, 0, 0, 1)
  i = fm_word_tool(10, 64, 5 << 16 | AT_SLD_NEW, 0)
  i = fm_word_tool(11, 68, 1 << 16 | AT_SLD_OPEN, 0)
  i = fm_word_tool(12, 64, 34 << 16 | AT_SLD_SAVE, 0)
  i = fm_word_tool(13, 88, 226 << 16 | AT_SLD_SAVEAS, 0)
  el(i, EC_RANK, 6)
  fm_gap(1)
  i = fm_word_tool(14, 68, 212 << 16 | AT_SLD_UNDO, 0)
  i = fm_word_tool(15, 68, 190 << 16 | AT_SLD_REDO, 0)
  fm_gap(2)
  i = fm_word_tool(16, 110, 227 << 16 | AT_SLD_PLAY, 1)
  el_close()
  i = fm_tools()
  el_pad(i, 0, 0, 1)
  i = fm_word_tool(20, 96, 83 << 16 | AT_SLD_ADD, 0)
  i = fm_word_tool(21, 92, 57 << 16 | AT_SLD_DUP, 0)
  el(i, EC_RANK, 5)
  i = fm_word_tool(22, 72, 31 << 16 | AT_SLD_DEL, 0)
  i = fm_word_tool(23, 92, 85 << 16 | AT_SLD_UP, 0)
  el(i, EC_RANK, 6)
  i = fm_word_tool(24, 112, 86 << 16 | AT_SLD_DOWN, 0)
  el(i, EC_RANK, 6)
  fm_gap(3)
  i = fm_part(4, 384, 384, 36)
  el(i, EC_SW, 240)
  el(i, EC_RANK, 4)
  fm_gap(4)
  i = fm_word_tool(25, 150, 123 << 16 | AT_SLD_T0 + sld_g(SLD_THEME), 0)
  el_close()
  el_close()
  i = el_open(EK_ROW, 6)
  el_pad(i, 0, 0, 0)
  el(i, EC_GROW, 1)
  el(i, EC_GROWY, 1)
  if w >= 620
    i = fm_part(1, 212, 212, 60)
    el(i, EC_GROWY, 1)
  end
  i = fm_part(2, 200, 600, 60)
  el(i, EC_GROW, 1)
  el(i, EC_GROWY, 1)
  el_close()
  i = fm_part(3, 200, 600, 30)
  el(i, EC_GROW, 1)
  el_close()
endfn

; the slides small, one under the other
fn sld_strip x:i64 y:i64 h:i64
  b = static SLD_B
  n = sld_g(SLD_N)
  cur = sld_g(SLD_CUR)
  rows = imax(h / 112, 1)
  top = sld_g(SLD_TTOP)
  if cur < top
    top = cur
  end
  if cur >= top + rows
    top = cur - rows + 1
  end
  sld_s(SLD_TTOP, top)
  for r 0 rows
    i = top + r
    if i < n
      ty = y + r * 112
      if i == cur
        rrect(x + 30, ty - 4, 176, 103, pk(6, th_acc(), 256))
      else
        rrect(x + 33, ty - 1, 170, 97, pk(2, th_line(), 256))
      end
      sld_render(i, x + 34, ty, 168, 0)
      m = sld_digits(b, i + 1)
      s = slice b 0 m
      dsr(F_SMALL, x + 26, ty + 2, s, th_muted())
      hit(300 + r, x + 4, ty - 6, 204, 110)
    end
  end
endfn

fn sld_digits b:buf v:i64 -> i64
  if v >= 10
    b[0] = 48 + v / 10
    b[1] = 48 + v % 10
    ret 2
  end
  b[0] = 48 + v
  ret 1
endfn

; the show: the slide as large as the window lets it be, on black
fn sld_show x:i64 y:i64 w:i64 h:i64
  b = static SLD_B
  top = y + 44
  hh = h - 44
  rrect(x, top, w, hh, pk(0, 0x000000, 256))
  sw = imin(w, hh * 16 / 9)
  sh = sw * 9 / 16
  sld_render(sld_g(SLD_CUR), x + (w - sw) / 2, top + (hh - sh) / 2, sw, 0)
  hit(50, x, top, w, hh)
endfn

fn sld_mirror win:i64
  cur = sld_g(SLD_CUR)
  as_set(win, 0, sld_g(SLD_N))
  as_set(win, 1, cur)
  as_set(win, 2, sld_layout(cur))
  as_set(win, 3, sld_flen(cur, 0))
  as_set(win, 4, sld_flen(cur, 1))
  as_set(win, 5, sld_g(SLD_DIRTY))
  as_set(win, 6, sld_g(SLD_MODE))
  as_set(win, 7, sld_g(SLD_THEME))
  as_set(win, 8, sld_g(SLD_FOCUS))
  as_set(win, 9, sld_g(SLD_PLAY))
  as_set(win, 10, sld_flen(cur, 2))
  as_set(win, 11, sld_g(SLD_NOPEN))
endfn

fn sld_draw win:i64 x:i64 y:i64 w:i64 h:i64
  b = static SLD_B
  nm = static SLD_NM
  tt_frame()
  if sld_g(SLD_READY) != 1
    dk(F_BODY, x + 24, y + 70, AT_SLD_M_NOFONT, th_ink())
    ret
  end
  if sld_g(SLD_PLAY) != 0
    sld_show(x, y, w, h)
    ret
  end
  cur = sld_g(SLD_CUR)
  sld_tree(w)
  fm_solve(A_SLIDES, x, y + TITLEH, w, h - TITLEH)
  i = fm_at(6)
  rrect(x, fm_y(i) + 4, w, imax(fm_h(i) - 4, 1), pk(0, th_line(), 120))
  fm_draw(A_SLIDES, win)
  i = fm_at(4)
  if fm_w(i) != 0
    segs(30, fm_x(i), fm_y(i), (4 << 32) | (fm_w(i) / 4), (AT_SLD_L0 << 8) | sld_layout(cur))
  end
  i = fm_at(1)
  if fm_w(i) != 0
    sld_strip(fm_x(i), fm_y(i) + 20, fm_h(i) - 30)
  end
  ; the slide being worked on, and its notes under it
  i = fm_at(2)
  ax = fm_x(i) + 12
  aw = imax(fm_w(i) - 36, 60)
  sy = fm_y(i) + 20
  low = fm_y(i) + fm_h(i)
  sw = imax(imin(aw, (low - sy - 114) * 16 / 9), 60)
  sh = sw * 9 / 16
  sx = ax + (aw - sw) / 2
  rrect(sx + 2, sy + 3, sw, sh, pk(0, 0x30121a, 50))
  sld_render(cur, sx, sy, sw, 1)
  split = sld_split(sld_layout(cur)) * sw / 1280
  hit(5, sx, sy, sw, split)
  hit(6, sx, sy + split, sw, sh - split)
  cur_area(sx, sy, sw, sh, CU_TEXT)
  ny = sy + sh + 14
  nh = imax(low - 12 - ny, 30)
  on = 0
  if sld_g(SLD_FOCUS) == 3
    on = 1
    rrect(sx, ny, sw, nh, pk(8, th_soft(), 256))
    rrect(sx + 2, ny + 2, sw - 4, nh - 4, pk(6, th_field(), 256))
  else
    edged(sx, ny, sw, nh, 8)
  end
  sheet_clip(sx, ny, sw, nh)
  sld_s(SLD_BFU, tt_pick(sld_g(SLD_FAM), 0) | TT_U8)
  sld_s(SLD_BSC, 1280)
  sld_s(SLD_BBUL, 0)
  sld_s(SLD_BACC, th_ink())
  sld_s(SLD_BMAIN, 1)
  sld_pen(((sx + 14) << 32) | (sw - 28), ny + 8, 15, 0, th_ink())
  if sld_flen(cur, 2) == 0
    if on == 0
      sld_hint(AT_SLD_H_NOTES, th_muted())
    end
  end
  sld_s(SLD_BCAR, 0 - 1)
  if on != 0
    sld_s(SLD_BCAR, sld_g(SLD_CAR))
  end
  sld_block(cur, 2)
  sld_s(SLD_BCAR, 0 - 1)
  sheet_clip(0, 0, 0, 0)
  hit(7, sx, ny, sw, nh)
  cur_area(sx, ny, sw, nh, CU_TEXT)
  i = fm_at(3)
  fy = fm_y(i) + 7
  if fm_w(i) == 0
    fy = y + h
  end
  ; the foot
  mut = th_muted()
  tx = x + 16
  tx += dk(F_SMALL, tx, fy, AT_SLD_SLIDE, mut) + 5
  tx += dnum(F_SMALL, tx, fy, cur + 1, mut) + 5
  tx += dk(F_SMALL, tx, fy, AT_SLD_OF, mut) + 5
  tx += dnum(F_SMALL, tx, fy, sld_g(SLD_N), mut) + 20
  n = sld_g(SLD_NAMEN)
  if n == 0
    tx += dk(F_SMALL, tx, fy, AT_SLD_UNTITLED, mut)
  else
    s = slice nm 0 n
    tx += dtf(F_SMALL, tx, fy, s, fit(260, mut))
  end
  if sld_g(SLD_DIRTY) != 0
    tx += 8
    dk(F_SMALL, tx, fy, AT_SLD_CHANGED, mut)
  end
  k = sld_g(SLD_MSG)
  if k != 0
    dkr(F_SMALL, x + w - 16, fy, k, th_ink())
  end
  m = sld_g(SLD_MODE)
  if m == 1
    sld_over_open(x, y, w, h)
  end
  if m == 2
    sld_over_save(x, y, w, h)
  end
  if m == 3
    sld_over_ask(x, y, w, h)
  end
endfn

; ---------------------------------------------------------------- the mouse
fn sld_focus f:i64
  sld_s(SLD_FOCUS, f)
  if f != 0
    sld_s(SLD_CAR, sld_flen(sld_g(SLD_CUR), f - 1))
  end
  sld_s(SLD_TYPING, 0)
endfn

fn sld_goto i:i64
  i = clamp(i, 0, sld_g(SLD_N) - 1)
  sld_s(SLD_CUR, i)
  sld_s(SLD_FOCUS, 0)
  sld_s(SLD_TYPING, 0)
endfn

fn sld_click_tool hit:i64
  cur = sld_g(SLD_CUR)
  n = sld_g(SLD_N)
  if hit == 10
    sld_then(1)
  end
  if hit == 11
    sld_then(2)
  end
  if hit == 12
    sld_save()
  end
  if hit == 13
    sld_s(SLD_MODE, 2)
    sld_s(SLD_OVER, 0)
    sld_s(SLD_INO, 0)
  end
  if hit == 14
    sld_undo()
  end
  if hit == 15
    sld_redo()
  end
  if hit == 16
    sld_s(SLD_PLAY, 1)
    sld_s(SLD_FOCUS, 0)
  end
  if hit == 20
    sld_mark()
    k = sld_add(cur, 1)
    if k >= 0
      sld_goto(k)
      sld_focus(1)
    else
      sld_s(SLD_MSG, AT_SLD_M_MAX)
    end
  end
  if hit == 21
    sld_mark()
    k = sld_add(cur, 0)
    if k >= 0
      sld_copy(cur, k)
      sld_goto(k)
    else
      sld_s(SLD_MSG, AT_SLD_M_MAX)
    end
  end
  if hit == 22
    if n > 1
      sld_mark()
      sld_remove(cur)
      sld_s(SLD_FOCUS, 0)
    end
  end
  if hit == 23
    if cur > 0
      sld_mark()
      sld_swap(cur, cur - 1)
      sld_goto(cur - 1)
    end
  end
  if hit == 24
    if cur < n - 1
      sld_mark()
      sld_swap(cur, cur + 1)
      sld_goto(cur + 1)
    end
  end
  if hit == 25
    sld_mark()
    sld_s(SLD_THEME, (sld_g(SLD_THEME) + 1) % 6)
  end
  if hit >= 30
    if hit < 34
      sld_mark()
      sld_set_layout(cur, hit - 30)
    end
  end
endfn

fn sld_click win:i64 hit:i64 x:i64 y:i64
  sld_click2(hit, x, y)
  sld_mirror(win)
endfn

fn sld_click2 hit:i64 x:i64 y:i64
  o = static SLD_OL
  if sld_g(SLD_READY) != 1
    ret
  end
  if sld_g(SLD_PLAY) != 0
    ; a click goes on to the next slide; after the last the show is over
    if sld_g(SLD_CUR) >= sld_g(SLD_N) - 1
      sld_s(SLD_PLAY, 0)
    else
      sld_s(SLD_CUR, sld_g(SLD_CUR) + 1)
    end
    ret
  end
  mode = sld_g(SLD_MODE)
  if hit == 99
    ret
  end
  if mode == 1
    if hit >= 200
      if hit < 300
        i = sld_g(SLD_OTOP) + hit - 200
        if i < sld_g(SLD_NOPEN)
          sld_load(o.u64[i])
        end
        ret
      end
    end
    sld_s(SLD_MODE, 0)
    ret
  end
  if mode == 2
    if hit == 61
      ret
    end
    if hit == 62
      sld_save_named()
      ret
    end
    sld_s(SLD_MODE, 0)
    sld_s(SLD_NEXT, 0)
    ret
  end
  if mode == 3
    if hit == 64
      sld_s(SLD_MODE, 0)
      sld_s(SLD_DIRTY, 0)
      sld_after()
      ret
    end
    if hit == 65
      sld_s(SLD_MODE, 0)
      sld_save()
      ret
    end
    sld_s(SLD_MODE, 0)
    sld_s(SLD_NEXT, 0)
    ret
  end
  sld_s(SLD_MSG, 0)
  if hit == 0
    sld_s(SLD_FOCUS, 0)
    ret
  end
  if hit >= 5
    if hit <= 7
      sld_focus(hit - 4)
      ret
    end
  end
  if hit >= 300
    sld_goto(sld_g(SLD_TTOP) + hit - 300)
    ret
  end
  sld_click_tool(hit)
endfn

; ---------------------------------------------------------------- the keys
; the start of the line that holds place p of the field
fn sld_line_start i:i64 f:i64 p:i64 -> i64
  d = static SLD_D
  o = i * SLD_REC + sld_foff(f)
  while p > 0
    if d[o + p - 1] == 10
      break
    end
    p -= 1
  end
  ret p
endfn

fn sld_line_end i:i64 f:i64 p:i64 -> i64
  d = static SLD_D
  o = i * SLD_REC + sld_foff(f)
  n = sld_flen(i, f)
  while p < n
    if d[o + p] == 10
      break
    end
    p += 1
  end
  ret p
endfn

; a key that is the text's (apps/line.p) for field f of slide i; the title is one line
fn sld_type i:i64 f:i64 c:i64
  d = static SLD_D
  o = i * SLD_REC + sld_foff(f)
  cap = sld_fmax(f)
  s = slice d o cap
  n = sld_flen(i, f)
  if sld_changes(c) != 0
    sld_mark_typing()
  end
  if f == 0
    n = ln_edit(s, n, sld_fmax(f), c)
  else
    n = ln_area(s, n, sld_fmax(f), c)
  end
  d.u64[i * 256 + 1 + f] = n
  sld_s(SLD_CAR, ln(1))
endfn
; 0 for a key that only moves the caret, selects or copies
fn sld_changes c:i64 -> i64
  if c >= 200
    if c < 256
      ret 0
    end
  end
  if ln(0) & 4 != 0
    if c == 97
      ret 0
    end
    if c == 99
      ret 0
    end
  end
  ret 1
endfn

; a key while a field of the slide takes them
fn sld_key_field c:i64 mods:i64
  d = static SLD_D
  i = sld_g(SLD_CUR)
  f = sld_g(SLD_FOCUS) - 1
  car = imin(sld_g(SLD_CAR), sld_flen(i, f))
  o = i * SLD_REC + sld_foff(f)
  if c == 27
    sld_s(SLD_FOCUS, 0)
    ret
  end
  cap = sld_fmax(f)
  s = slice d o cap
  n = sld_flen(i, f)
  ln_join(s, n, car)
  if c == 13
    if f != 0
      if ln_sel() != 0
        sld_type(i, f, 8)
        car = ln(1)
      end
    end
  end
  if c != 208
    if ln_takes(c) != 0
      sld_type(i, f, c)
      ret
    end
  end
  if c == 202
    ; to the start of the line, then to the end of the line before
    ls = sld_line_start(i, f, car)
    if car == ls
      car = imax(ls - 1, 0)
    else
      car = ls
    end
  end
  if c == 203
    le2 = sld_line_end(i, f, car)
    if car == le2
      car = sld_line_end(i, f, imin(le2 + 1, sld_flen(i, f)))
    else
      car = le2
    end
  end
  if c == 208
    car = sld_line_start(i, f, car)
  end
  if c == 13
    if f == 0
      ; the title is one line: Enter goes on to the text
      sld_focus(2)
      ret
    end
    sld_mark_typing()
    ; a new point starts as deep as the one before
    ls = sld_line_start(i, f, car)
    deep = 0
    if f == 1
      if d[o + ls] == 9
        if ls < sld_flen(i, f)
          deep = 1
        end
      end
    end
    if sld_ins(i, f, car, 10) != 0
      car += 1
      if deep != 0
        if sld_ins(i, f, car, 9) != 0
          car += 1
        end
      end
    end
  end
  if c == 9
    if f == 1
      ; Tab puts the line one step in, Shift and Tab takes it back out
      sld_mark_typing()
      ls = sld_line_start(i, f, car)
      has = 0
      if ls < sld_flen(i, f)
        if d[o + ls] == 9
          has = 1
        end
      end
      if mods & 8 != 0
        if has != 0
          sld_del(i, f, ls)
          car = imax(car - 1, ls)
        end
      else
        if has == 0
          if sld_ins(i, f, ls, 9) != 0
            car += 1
          end
        end
      end
    end
  end
  sld_s(SLD_CAR, car)
  ln_go(s, sld_flen(i, f), car)
endfn

fn sld_key_ctrl c:i64
  if c < 128
    c = tt_low(c)
  end
  if c == 122
    sld_undo()
  end
  if c == 121
    sld_redo()
  end
  if c == 115
    sld_save()
  end
  if c == 111
    sld_then(2)
  end
  if c == 110
    sld_then(1)
  end
  if c == 109
    sld_click_tool(20)
  end
  if c == 100
    sld_click_tool(21)
  end
  if c == 112
    sld_click_tool(16)
  end
  if c == 116
    sld_click_tool(25)
  end
  if c == 202
    sld_click_tool(23)
  end
  if c == 203
    sld_click_tool(24)
  end
endfn

fn sld_key_over mode:i64 c:i64
  o = static SLD_OL
  nm = static SLD_NM
  if c == 27
    sld_s(SLD_MODE, 0)
    sld_s(SLD_NEXT, 0)
    ret
  end
  if mode == 1
    n = sld_g(SLD_NOPEN)
    sel = sld_g(SLD_OSEL)
    if c == 202
      sel = imax(sel - 1, 0)
    end
    if c == 203
      sel = imin(sel + 1, imax(n - 1, 0))
    end
    sld_s(SLD_OSEL, sel)
    top = sld_g(SLD_OTOP)
    if sel < top
      top = sel
    end
    if sel > top + 9
      top = sel - 9
    end
    sld_s(SLD_OTOP, top)
    if c == 13
      if sel < n
        sld_load(o.u64[sel])
      end
    end
  end
  if mode == 2
    if c == 13
      sld_save_named()
      ret
    end
    sld_s(SLD_OVER, 0)
    sld_field(nm, SLD_NAMEN, c, 80)
  end
  if mode == 3
    if c == 13
      sld_s(SLD_MODE, 0)
      sld_save()
    end
  end
endfn

fn sld_key win:i64 c:i64 mods:i64
  sld_key2(c, mods)
  sld_mirror(win)
endfn

fn sld_key2 c:i64 mods:i64
  if sld_g(SLD_READY) != 1
    ret
  end
  cur = sld_g(SLD_CUR)
  n = sld_g(SLD_N)
  if sld_g(SLD_PLAY) != 0
    fwd = 0
    if c == 201
      fwd = 1
    end
    if c == 203
      fwd = 1
    end
    if c == 32
      fwd = 1
    end
    if c == 13
      fwd = 1
    end
    if fwd != 0
      if cur >= n - 1
        sld_s(SLD_PLAY, 0)
      else
        sld_s(SLD_CUR, cur + 1)
      end
    end
    if c == 200
      sld_s(SLD_CUR, imax(cur - 1, 0))
    end
    if c == 202
      sld_s(SLD_CUR, imax(cur - 1, 0))
    end
    if c == 208
      sld_s(SLD_CUR, 0)
    end
    if c == 27
      sld_s(SLD_PLAY, 0)
    end
    ret
  end
  mode = sld_g(SLD_MODE)
  if mode != 0
    sld_key_over(mode, c)
    ret
  end
  sld_s(SLD_MSG, 0)
  if sld_g(SLD_FOCUS) != 0
    if mods & 4 != 0
      if ln_takes(c) != 0
        sld_key_field(c, mods)
        ret
      end
    end
  end
  if mods & 4 != 0
    sld_key_ctrl(c)
    ret
  end
  if sld_g(SLD_FOCUS) != 0
    sld_key_field(c, mods)
    ret
  end
  if c == 202
    sld_goto(cur - 1)
  end
  if c == 200
    sld_goto(cur - 1)
  end
  if c == 203
    sld_goto(cur + 1)
  end
  if c == 201
    sld_goto(cur + 1)
  end
  if c == 208
    sld_goto(0)
  end
  if c == 13
    sld_focus(1)
  end
  if c == 9
    sld_focus(2)
  end
endfn

; ---------------------------------------------------------------- the window's life
fn sld_init win:i64
  x = static SLD_X
  b = static SLD_B
  for i 0 128
    x.u64[i] = 0
  end
  tt_load_all()
  if tt_families() == 0
    ret
  end
  s = slice b 0 0
  sld_s(SLD_FAM, tt_fam_like(s))
  for i 0 5
    b[i] = SLD_P_SERIF(i)
  end
  s = slice b 0 5
  sld_s(SLD_FAM + 1, tt_fam_like(s))
  for i 0 4
    b[i] = SLD_P_MONO(i)
  end
  s = slice b 0 4
  sld_s(SLD_FAM + 2, tt_fam_like(s))
  sld_fresh()
  sld_s(SLD_BCAR, 0 - 1)
  sld_s(SLD_READY, 1)
  sld_mirror(win)
endfn

; a file handed over by Files or the Terminal: when there is work that is not saved, ask first
fn sld_open win:i64 ino:i64
  if sld_g(SLD_READY) != 1
    ret
  end
  if vfs_kind(ino) == VKIND_FILE
    sld_then(5 | (ino << 8))
  end
  sld_mirror(win)
endfn

fn sld_unsaved win:i64 -> i64
  ret sld_g(SLD_DIRTY)
endfn

fn sld_may_close win:i64 -> i64
  if sld_g(SLD_DIRTY) == 0
    ret 1
  end
  sld_s(SLD_NEXT, 4)
  sld_s(SLD_MODE, 3)
  sld_s(SLD_PLAY, 0)
  ret 0
endfn

; what is there again when it is opened the next time (apps/keep.p): the deck as its file is now, or, when it was not saved, every slide; and
; the slide that was worked on. What can be undone is not
fn sld_kept win:i64
  if sld_g(SLD_READY) != 1
    kp_none()
    ret
  end
  if kp_ver(1) == 0
    ret
  end
  e = static SLD_D
  nm = static SLD_NM
  d = kp_in(sld_g(SLD_DIRTY), 0, 1)
  ino = kp_file(sld_g(SLD_INO))
  cur = kp_in(sld_g(SLD_CUR), 0, SLD_MAXN - 1)
  fo = kp_in(sld_g(SLD_FOCUS), 0, 2)
  car = kp_word(sld_g(SLD_CAR))
  if d == 0
    if kp_back() == 0
      if ino == 0
        kp_none()
      end
      ret
    end
    if ino == 0
      ret
    end
    sld_load(ino)
  else
    if kp_back() != 0
      sld_fresh()
    end
    th = kp_in(sld_g(SLD_THEME), 0, 5)
    s = slice nm 0 90
    nn = kp_bytes(s, sld_g(SLD_NAMEN))
    n = kp_in(sld_g(SLD_N), 1, SLD_MAXN)
    kp_sparse(e, n * 256)
    if kp_back() == 0
      ret
    end
    if kp_isbad() != 0
      sld_fresh()
      ret
    end
    sld_s(SLD_N, n)
    sld_s(SLD_THEME, th)
    sld_s(SLD_NAMEN, nn)
    sld_s(SLD_INO, ino)
    sld_s(SLD_DIRTY, 1)
  end
  sld_s(SLD_CUR, clamp(cur, 0, sld_g(SLD_N) - 1))
  sld_s(SLD_FOCUS, fo)
  sld_s(SLD_CAR, clamp(car, 0, sld_flen(sld_g(SLD_CUR), fo)))
  sld_mirror(win)
endfn
