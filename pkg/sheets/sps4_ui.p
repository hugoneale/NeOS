; pkg/sheets: the window. Tools, the line the cell is typed in, the grid, a line of facts; lists, questions and the chart lie over it.
static SPS_NM 96
static SPS_OL 4096
static SPS_LS 16384
static SPS_B 512
static SPS_ED 256
static SPS_CL 16384
static SPS_W 256
bytes SPS_P_HOME "/home/neo"
bytes SPS_P_DOCS "Documents"
const SPS_TOP 34
const SPS_LEFT 35
const SPS_EDIT 36
const SPS_EN 37
const SPS_MODE 38
const SPS_NEXT 39
const SPS_NOPEN 40
const SPS_OSEL 41
const SPS_OTOP 42
const SPS_OVER 43
const SPS_CHART 44
const SPS_CHR 45
const SPS_GX 46
const SPS_GY 47
const SPS_GW 48
const SPS_GH 49
const SPS_CLICKT 50
const SPS_CLICKC 51
const SPS_READY 52
const SPS_CLIPN 53
const SPS_CLIPR 54
const SPS_STALE 55
const SPS_MENU 56
const SPS_FU 57
const SPS_FUB 58
const SPS_ROWH 26
const SPS_HEADH 24
const SPS_HEADW 46

; ---------------------------------------------------------------- files
; what file i is by its name: 1 a table (.csv, .tsv), 0 not
fn sps_fkind i:i64 -> i64
  b = static SPS_B
  if vfs_kind(i) != VKIND_FILE
    ret 0
  end
  t = slice b 128 96
  n = vfs_name(i, t)
  if n < 5
    ret 0
  end
  if b[128 + n - 4] != 46
    ret 0
  end
  e = (tt_low(b[128 + n - 3]) << 16) | (tt_low(b[128 + n - 2]) << 8) | tt_low(b[128 + n - 1])
  if e == 0x637376
    ret 1
  end
  if e == 0x747376
    ret 1
  end
  ret 0
endfn

fn sps_load ino:i64
  f = static SPS_F
  b = static SPS_NM
  n = afs_size(ino)
  if n > 524000
    sps_s(SPS_MSG, AT_SPS_M_BIG)
    ret
  end
  if afs_read(ino, 0, f, n) != n
    sps_s(SPS_MSG, AT_SPS_M_BIG)
    ret
  end
  sps_empty()
  sps_read(n, 0, 0)
  t = slice b 0 90
  m = vfs_name(ino, t)
  sps_s(SPS_NAMEN, m)
  sps_s(SPS_INO, ino)
  sps_s(SPS_MSG, 0)
  sps_s(SPS_MODE, 0)
  sps_s(SPS_TOP, 0)
  sps_s(SPS_LEFT, 0)
  sps_s(SPS_CHART, 0)
  sps_s(SPS_STALE, 1)
  sps_s(SPS_DIRTY, 0)
endfn

fn sps_store ino:i64
  f = static SPS_F
  sps_recalc()
  ur = imax(sps_g(SPS_USEDR), 1)
  uc = imax(sps_g(SPS_USEDC), 1)
  n = sps_write(((ur - 1) << 32) | ((uc - 1) << 48), 44)
  if afs_put(ino, f, n) == 0
    sps_s(SPS_MSG, AT_SPS_M_FULL)
    ret
  end
  sps_s(SPS_INO, ino)
  sps_s(SPS_DIRTY, 0)
  sps_s(SPS_MSG, AT_SPS_M_SAVED)
  sps_s(SPS_MODE, 0)
  sps_after()
endfn

fn sps_after
  nx = sps_g(SPS_NEXT)
  sps_s(SPS_NEXT, 0)
  if nx == 1
    sps_empty()
    sps_s(SPS_MSG, 0)
    sps_s(SPS_TOP, 0)
    sps_s(SPS_LEFT, 0)
    sps_s(SPS_CHART, 0)
    sps_s(SPS_STALE, 1)
  end
  if nx == 2
    sps_find_docs()
    sps_s(SPS_MODE, 1)
  end
  if nx == 4
    sps_s(SPS_DIRTY, 0)
    wm_close(cw())
  end
  if nx & 255 == 5
    sps_load(nx >> 8)
  end
endfn

fn sps_save
  sps_commit()
  if sps_g(SPS_INO) == 0
    sps_s(SPS_MODE, 2)
    sps_s(SPS_OVER, 0)
    ret
  end
  sps_store(sps_g(SPS_INO))
endfn

; ---------------------------------------------------------------- files
; the folder new documents go to: /home/neo/Documents
fn sps_docs -> i64
  b = static SPS_B
  n = SPS_P_HOME.len
  for i 0 n
    b[i] = SPS_P_HOME(i)
  end
  s = slice b 0 n
  home = afs_resolve(1, s)
  if home == 0
    ret 0
  end
  n = SPS_P_DOCS.len
  for i 0 n
    b[i] = SPS_P_DOCS(i)
  end
  s = slice b 0 n
  d = vfs_find(home, s)
  if d == 0
    d = vfs_make(home, s, VKIND_DIR)
  end
  ret d
endfn

fn sps_scan d:i64
  l = static SPS_LS
  o = static SPS_OL
  n = imin(vfs_list(d, l), 2000)
  k = sps_g(SPS_NOPEN)
  for i 0 n
    f = l.u64[i]
    if sps_fkind(f) != 0
      if k < 200
        o.u64[k] = f
        k += 1
      end
    end
  end
  sps_s(SPS_NOPEN, k)
endfn

; every document in the home folder and the folders in it
fn sps_find_docs
  l = static SPS_LS
  o = static SPS_OL
  sps_s(SPS_NOPEN, 0)
  d = sps_docs()
  if d == 0
    ret
  end
  home = vfs_parent(d)
  sps_scan(d)
  sps_scan(home)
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
    sps_scan(o.u64[220 + i])
  end
  sps_s(SPS_OTOP, 0)
  sps_s(SPS_OSEL, 0)
endfn

; ---------------------------------------------------------------- what lies over the pages
fn sps_card x:i64 y:i64 w:i64 h:i64
  rrect(x, y + 3, w, h, pk(14, 0x30121a, 60))
  rrect(x, y, w, h, pk(14, th_card(), 256))
  hit(99, x, y, w, h)
endfn

fn sps_over_open x:i64 y:i64 w:i64 h:i64
  b = static SPS_B
  o = static SPS_OL
  cw2 = imin(w - 80, 720)
  cx = x + (w - cw2) / 2
  cy = y + 150
  ch = h - 200
  sps_card(cx, cy, cw2, ch)
  dk(F_ROWT, cx + 24, cy + 20, AT_SPS_OPENT, th_ink())
  dk(F_SMALL, cx + 24, cy + 54, AT_SPS_OPENH, th_muted())
  n = sps_g(SPS_NOPEN)
  if n == 0
    dk(F_BODY, cx + 24, cy + 100, AT_SPS_NONE, th_muted())
  end
  rows = (ch - 150) / 40
  top = sps_g(SPS_OTOP)
  sel = sps_g(SPS_OSEL)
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
  btn(60, cx + cw2 - 120, cy + ch - 52, 96, AT_SPS_CANCEL)
endfn

fn sps_over_save x:i64 y:i64 w:i64 h:i64
  b = static SPS_NM
  cx = x + (w - 520) / 2
  cy = y + 190
  sps_card(cx, cy, 520, 210)
  dk(F_ROWT, cx + 24, cy + 20, AT_SPS_SAVET, th_ink())
  dk(F_SMALL, cx + 24, cy + 54, AT_SPS_SAVEH, th_muted())
  n = sps_g(SPS_NAMEN)
  s = slice b 0 n
  tfield(cx + 24, cy + 90, 472, s, 1)
  hit(61, cx + 24, cy + 90, 472, 36)
  btn(63, cx + 296, cy + 150, 96, AT_SPS_CANCEL)
  hot_set(1)
  btn(62, cx + 400, cy + 150, 96, AT_SPS_SAVE)
endfn

fn sps_over_ask x:i64 y:i64 w:i64 h:i64
  cx = x + (w - 520) / 2
  cy = y + 190
  sps_card(cx, cy, 520, 170)
  dk(F_ROWT, cx + 24, cy + 20, AT_SPS_ASKT, th_ink())
  dk(F_SMALL, cx + 24, cy + 54, AT_SPS_ASKH, th_muted())
  btn(66, cx + 152, cy + 110, 96, AT_SPS_CANCEL)
  btn(64, cx + 256, cy + 110, 136, AT_SPS_DONT)
  hot_set(1)
  btn(65, cx + 400, cy + 110, 96, AT_SPS_SAVE)
endfn

; ---------------------------------------------------------------- the keys
; a key for a one-line field of at most max letters: text in b, its length in cell k
fn sps_field b:buf k:i64 c:i64 max:i64
  sps_s(k, ln_without(b, ln_edit(b, sps_g(k), max, c), 47))
endfn

; do nx (see sps_after), asking first when there is work to lose
fn sps_then nx:i64
  sps_s(SPS_NEXT, nx)
  if sps_g(SPS_DIRTY) != 0
    sps_s(SPS_MODE, 3)
    ret
  end
  sps_after()
endfn

; save under the name in the field
fn sps_save_named
  b = static SPS_NM
  n = sps_g(SPS_NAMEN)
  if n == 0
    sps_s(SPS_MSG, AT_SPS_M_NAME)
    ret
  end
  ; .csv unless the name ends so
  has = 0
  if n > 4
    if b[n - 4] == 46
      if tt_low(b[n - 3]) == 99
        if tt_low(b[n - 2]) == 115
          if tt_low(b[n - 1]) == 118
            has = 1
          end
        end
      end
    end
  end
  if has == 0
    if n > 80
      n = 80
    end
    b[n] = 46
    b[n + 1] = 99
    b[n + 2] = 115
    b[n + 3] = 118
    n += 4
    sps_s(SPS_NAMEN, n)
  end
  d = sps_docs()
  if d == 0
    sps_s(SPS_MSG, AT_SPS_M_FULL)
    ret
  end
  s = slice b 0 n
  ino = vfs_find(d, s)
  if ino != 0
    if ino != sps_g(SPS_INO)
      if sps_g(SPS_OVER) != ino
        sps_s(SPS_OVER, ino)
        sps_s(SPS_MSG, AT_SPS_M_EXISTS)
        ret
      end
    end
  else
    ino = vfs_make(d, s, VKIND_FILE)
    if ino == 0
      sps_s(SPS_MSG, AT_SPS_M_FULL)
      ret
    end
  end
  sps_s(SPS_OVER, 0)
  sps_store(ino)
endfn

; ---------------------------------------------------------------- typing into a cell
; start typing into the cursor's cell: from nothing, or (keep = 1) from what it holds
fn sps_begin keep:i64
  e = static SPS_ED
  n = 0
  if keep != 0
    t = slice e 0 250
    n = sps_text(sps_g(SPS_CUR), t)
  end
  sps_s(SPS_EN, n)
  sps_s(SPS_EDIT, 1)
  sps_s(SPS_ANC, sps_g(SPS_CUR))
endfn

; what was typed goes into the cell
fn sps_commit
  e = static SPS_ED
  if sps_g(SPS_EDIT) == 0
    ret
  end
  n = sps_g(SPS_EN)
  if sps_g(SPS_EDIT) == 2
    sps_s(SPS_EDIT, 0)
    sps_goto(n)
    ret
  end
  sps_s(SPS_EDIT, 0)
  s = slice e 0 n
  sps_act()
  sps_change(sps_g(SPS_CUR), s)
  sps_s(SPS_STALE, 1)
endfn

; a cell's name in SPS_ED from place p on: the cell << 8 | the place behind the name, or -1
fn sps_goto_one p:i64 n:i64 -> i64
  e = static SPS_ED
  if p >= n
    ret 0 - 1
  end
  col = (e[p] & 0xdf) - 65
  if col u>= 26
    ret 0 - 1
  end
  p += 1
  row = 0
  nd = 0
  while p < n
    d = e[p]
    if d < 48
      break
    end
    if d > 57
      break
    end
    row = row * 10 + d - 48
    nd += 1
    p += 1
  end
  if nd == 0
    ret 0 - 1
  end
  if row < 1
    ret 0 - 1
  end
  if row > SPS_ROWS
    ret 0 - 1
  end
  ret (((row - 1) * SPS_COLS + col) << 8) | p
endfn

; go to the cell or block whose name was typed into the name box (B7, or A1:D5)
fn sps_goto n:i64
  e = static SPS_ED
  a = sps_goto_one(0, n)
  if a < 0
    ret
  end
  p = a & 255
  b = a
  if p < n
    if e[p] == 58
      b = sps_goto_one(p + 1, n)
      if b < 0
        ret
      end
    end
  end
  sps_s(SPS_ANC, a >> 8)
  sps_s(SPS_CUR, b >> 8)
endfn

; the cursor goes dr rows down and dc columns right; with Shift what lies between stays chosen
fn sps_move dr:i64 dc:i64 mods:i64
  cur = sps_g(SPS_CUR)
  r = clamp(cur / SPS_COLS + dr, 0, SPS_ROWS - 1)
  c = clamp(cur % SPS_COLS + dc, 0, SPS_COLS - 1)
  cur = r * SPS_COLS + c
  sps_s(SPS_CUR, cur)
  if mods & 8 == 0
    sps_s(SPS_ANC, cur)
  end
endfn

; the name of cell into dst at o; returns the place behind it
fn sps_name cell:i64 dst:buf o:i64 -> i64
  dst[o] = 65 + cell % SPS_COLS
  ret sps_digits(dst, o + 1, cell / SPS_COLS + 1, 0)
endfn

; ---------------------------------------------------------------- copy and paste
fn sps_copy cut:i64
  f = static SPS_F
  c = static SPS_CL
  r = sps_range()
  n = imin(sps_write(r, 9), 16384)
  for i 0 n
    c[i] = f[i]
  end
  sps_s(SPS_CLIPN, n)
  sps_s(SPS_CLIPR, r + 1)
  s = slice c 0 n
  clip_set(s)
  if cut != 0
    sps_s(SPS_CLIPR, 0)
    sps_clear_sel()
    sps_s(SPS_STALE, 1)
  end
endfn

; paste at the cursor: cells copied here come with their formulas moved; anything else is read as text with tabs or commas
fn sps_paste
  f = static SPS_F
  c = static SPS_CL
  k = static CLIP
  n = clip_len()
  if n == 0
    ret
  end
  same = 0
  if n == sps_g(SPS_CLIPN)
    if sps_g(SPS_CLIPR) != 0
      same = 1
      for i 0 n
        if k[i] != c[i]
          same = 0
        end
      end
    end
  end
  sps_act()
  cur = sps_g(SPS_CUR)
  if same != 0
    r = sps_g(SPS_CLIPR) - 1
    r0 = r & 65535
    c0 = (r >> 16) & 65535
    r1 = ((r >> 32) & 65535) + 1
    c1 = ((r >> 48) & 65535) + 1
    tr = cur / SPS_COLS
    tc = cur % SPS_COLS
    ; from the far corner when the target lies below or right of the source, so that an overlap copies what was there
    for i r0 r1
      for j c0 c1
        rr = i
        cc = j
        if tr > r0
          rr = r1 - 1 - (i - r0)
        end
        if tc > c0
          cc = c1 - 1 - (j - c0)
        end
        dr = tr + rr - r0
        dc = tc + cc - c0
        if dr < SPS_ROWS
          if dc < SPS_COLS
            sps_copy_cell(rr * SPS_COLS + cc, dr * SPS_COLS + dc)
          end
        end
      end
    end
  else
    for i 0 n
      f[i] = k[i]
    end
    sps_read(n, cur, 1)
  end
  sps_s(SPS_STALE, 1)
endfn

; ---------------------------------------------------------------- how cells look
; the look of every chosen cell: the bits in mask become val
fn sps_look_sel mask:i64 val:i64
  r = sps_range()
  r0 = r & 65535
  c0 = (r >> 16) & 65535
  r1 = ((r >> 32) & 65535) + 1
  c1 = ((r >> 48) & 65535) + 1
  sps_act()
  for rr r0 r1
    for cc c0 c1
      sps_relook(rr * SPS_COLS + cc, mask, val)
    end
  end
endfn

fn sps_colw c:i64 -> i64
  w = static SPS_W
  ret w[c] * 2
endfn

; ---------------------------------------------------------------- drawing
; what cell shows, into dst; returns its length
fn sps_shown cell:i64 dst:buf -> i64
  w = sps_c(cell, 2)
  k = w & 15
  if k == SPS_K_NONE
    ret 0
  end
  if k == SPS_K_TEXT
    ret sps_text(cell, dst)
  end
  if k == SPS_K_ERR
    n = atext(AT_SPS_E_DIV + sps_c(cell, 1) - 1)
    a = static ATB
    for i 0 n
      dst[i] = a[i]
    end
    ret n
  end
  ret sps_fmt(sps_c(cell, 1), (w >> 4) & 15, dst)
endfn

; one cell's contents in its box
fn sps_draw_cell cell:i64 x:i64 y:i64 cw:i64
  b = static SPS_B
  t = slice b 0 256
  n = sps_shown(cell, t)
  if n == 0
    ret
  end
  w = sps_c(cell, 2)
  fu = sps_g(SPS_FU)
  if w & 0x100 != 0
    fu = sps_g(SPS_FUB)
  end
  s = slice b 0 n
  tw = tt_width(fu, 14, s)
  al = (w >> 9) & 3
  if al == 0
    al = 1
    if w & 15 != SPS_K_TEXT
      al = 3
    end
  end
  col = 0x1a1a1a
  if w & 15 == SPS_K_ERR
    col = 0xc8102e
  end
  if tw > cw - 8
    if w & 15 != SPS_K_TEXT
      ; a number that does not fit is not cut short: it would read as another number
      for i 0 6
        b[i] = 35
      end
      s = slice b 0 6
      tw = tt_width(fu, 14, s)
    end
  end
  tx = x + 5
  if al == 2
    tx = x + (cw - tw) / 2
  end
  if al == 3
    tx = x + cw - 5 - tw
  end
  if tx < x + 3
    tx = x + 3
  end
  ; an emoji is not cut by the edge of the cell, so a text with one ends before it
  for i 0 n
    if b[i] >= 0xc2
      n = tt_cut(fu, 14, s, cw - 6)
      s = slice b 0 n
      break
    end
  end
  sheet_clip(x + 1, y, cw - 2, SPS_ROWH)
  tt_text(fu, 14, (tx << 16) | (y + 18), s, col)
endfn

fn sps_grid x:i64 y:i64 w:i64 h:i64
  b = static SPS_B
  sps_s(SPS_GX, x)
  sps_s(SPS_GY, y)
  sps_s(SPS_GW, w)
  sps_s(SPS_GH, h)
  rows = (h - SPS_HEADH) / SPS_ROWH
  top = sps_g(SPS_TOP)
  left = sps_g(SPS_LEFT)
  cur = sps_g(SPS_CUR)
  r = sps_range()
  line = pk(0, 0xd9d4d6, 256)
  rrect(x, y, w, h, pk(0, 0xffffff, 256))
  rrect(x, y, w, SPS_HEADH, pk(0, 0xf1ecee, 256))
  rrect(x, y, SPS_HEADW, h, pk(0, 0xf1ecee, 256))
  ; what is chosen, under the lines
  cx = x + SPS_HEADW
  for c left SPS_COLS
    cw2 = sps_colw(c)
    if cx < x + w
      insel = 0
      if c >= (r >> 16) & 65535
        if c <= (r >> 48) & 65535
          insel = 1
        end
      end
      if insel != 0
        r0 = imax(r & 65535, top)
        r1 = imin((r >> 32) & 65535, top + rows - 1)
        if r1 >= r0
          vw = imin(cw2, x + w - cx)
          rrect(cx, y + SPS_HEADH + (r0 - top) * SPS_ROWH, vw, (r1 - r0 + 1) * SPS_ROWH, pk(0, th_acc(), 36))
          rrect(cx, y, vw, SPS_HEADH, pk(0, th_acc(), 50))
        end
      end
      b[0] = 65 + c
      s = slice b 0 1
      if cx + cw2 <= x + w
        dsc(F_SMALL, cx, y + 4, s, fit(cw2, th_muted()))
      end
      if cx + cw2 <= x + w
        rrect(cx + cw2 - 1, y, 1, h, line)
      end
    end
    cx += cw2
  end
  for i 0 rows
    ry = y + SPS_HEADH + i * SPS_ROWH
    n = sps_digits(b, 0, top + i + 1, 0)
    s = slice b 0 n
    dsc(F_SMALL, x, ry + 5, s, fit(SPS_HEADW, th_muted()))
    rrect(x, ry + SPS_ROWH - 1, w, 1, line)
  end
  rrect(x, y + SPS_HEADH - 1, w, 1, line)
  rrect(x + SPS_HEADW - 1, y, 1, h, line)
  ; the cells
  cx = x + SPS_HEADW
  for c left SPS_COLS
    cw2 = sps_colw(c)
    if cx + 12 < x + w
      vw = imin(cw2, x + w - cx)
      for i 0 rows
        cell = (top + i) * SPS_COLS + c
        ry = y + SPS_HEADH + i * SPS_ROWH
        if sps_g(SPS_EDIT) == 1
          if cell == cur
            ; the cell being typed into shows what is typed so far
            cell = 0 - 1
          end
        end
        if cell >= 0
          if sps_c(cell, 0) != 0
            sps_draw_cell(cell, cx, ry, vw)
          end
        end
        if (top + i) * SPS_COLS + c == cur
          a = pk(0, th_acc(), 256)
          rrect(cx - 1, ry - 1, vw + 1, 2, a)
          rrect(cx - 1, ry + SPS_ROWH - 2, vw + 1, 2, a)
          rrect(cx - 1, ry - 1, 2, SPS_ROWH + 1, a)
          rrect(cx + vw - 2, ry - 1, 2, SPS_ROWH + 1, a)
        end
      end
    end
    cx += cw2
  end
  sheet_clip(0, 0, 0, 0)
  hit(1, x + SPS_HEADW, y + SPS_HEADH, w - SPS_HEADW, h - SPS_HEADH)
  hit(2, x + SPS_HEADW, y, w - SPS_HEADW, SPS_HEADH)
  hit(3, x, y + SPS_HEADH, SPS_HEADW, h - SPS_HEADH)
endfn

; keep the cursor's cell in view
fn sps_show
  cur = sps_g(SPS_CUR)
  r = cur / SPS_COLS
  c = cur % SPS_COLS
  rows = imax((sps_g(SPS_GH) - SPS_HEADH) / SPS_ROWH, 1)
  top = sps_g(SPS_TOP)
  if r < top
    top = r
  end
  if r >= top + rows
    top = r - rows + 1
  end
  sps_s(SPS_TOP, top)
  left = sps_g(SPS_LEFT)
  if c < left
    left = c
  end
  loop
    wsum = 0
    e = c + 1
    for k left e
      wsum += sps_colw(k)
    end
    if wsum <= sps_g(SPS_GW) - SPS_HEADW
      break
    end
    if left >= c
      break
    end
    left += 1
  end
  sps_s(SPS_LEFT, left)
endfn

; the cell at a place in the window, or -1
fn sps_cell_at x:i64 y:i64 -> i64
  gx = sps_g(SPS_GX) + SPS_HEADW
  gy = sps_g(SPS_GY) + SPS_HEADH
  r = sps_g(SPS_TOP)
  if y >= gy
    r += (y - gy) / SPS_ROWH
  end
  r = imin(r, SPS_ROWS - 1)
  c = sps_g(SPS_LEFT)
  cx = gx
  loop
    cx += sps_colw(c)
    if x < cx
      break
    end
    if c >= SPS_COLS - 1
      break
    end
    c += 1
  end
  ret r * SPS_COLS + c
endfn

; where everything is (apps/frame.p): two rows of tools, 1 the line a cell is typed in, 2 the cells, 3 the foot
fn sps_tree
  lw = sps_c(sps_g(SPS_CUR), 2)
  fm_begin()
  r = el_open(EK_COL, 255)
  el_pad(r, 0, 0, 0)
  i = el_open(EK_COL, 4)
  el_pad(i, 4, 1, 2)
  el(i, EC_GROW, 1)
  i = fm_tools()
  el_pad(i, 0, 0, 1)
  i = fm_word_tool(10, 64, 5 << 16 | AT_SPS_NEW, 0)
  i = fm_word_tool(11, 68, 1 << 16 | AT_SPS_OPEN, 0)
  i = fm_word_tool(12, 64, 34 << 16 | AT_SPS_SAVE, 0)
  i = fm_word_tool(13, 88, 206 << 16 | AT_SPS_SAVEAS, 0)
  el(i, EC_RANK, 6)
  fm_gap(1)
  i = fm_word_tool(14, 68, 192 << 16 | AT_SPS_UNDO, 0)
  el(i, EC_RANK, 2)
  i = fm_word_tool(15, 68, 170 << 16 | AT_SPS_REDO, 0)
  el(i, EC_RANK, 2)
  fm_gap(2)
  i = fm_word_tool(16, 96, 82 << 16 | AT_SPS_SORTA, 0)
  i = fm_word_tool(17, 96, 82 << 16 | AT_SPS_SORTZ, 0)
  el(i, EC_RANK, 5)
  fm_gap(3)
  i = fm_word_tool(18, 76, 201 << 16 | AT_SPS_CHART, sel_flag(1, imin(sps_g(SPS_CHART), 1)))
  el(i, EC_RANK, 3)
  el_close()
  i = fm_tools()
  el_pad(i, 0, 0, 1)
  for k 0 5
    i = fm_word_tool(20 + k, 84, AT_SPS_F0 + k, sel_flag((lw >> 4) & 15, k))
    el(i, EC_SW, 74)
    el(i, EC_RANK, k & 3)
  end
  fm_gap(4)
  i = fm_word_tool(26, 36, AT_SPS_BB, (lw >> 8) & 1)
  fm_gap(5)
  for k 0 3
    i = fm_word_tool(27 + k, 64, (195 + k) << 16 | AT_SPS_AL + k, sel_flag((lw >> 9) & 3, k + 1))
    el(i, EC_RANK, 4)
  end
  fm_gap(6)
  i = fm_word_tool(30, 84, 204 << 16 | AT_SPS_NARROW, 0)
  el(i, EC_RANK, 5)
  i = fm_word_tool(31, 76, 205 << 16 | AT_SPS_WIDE, 0)
  el(i, EC_RANK, 5)
  fm_gap(7)
  i = fm_word_tool(32, 88, 202 << 16 | AT_SPS_FILLD, 0)
  el(i, EC_RANK, 6)
  i = fm_word_tool(33, 88, 203 << 16 | AT_SPS_FILLR, 0)
  el(i, EC_RANK, 6)
  el_close()
  i = fm_part(1, 200, 600, 36)
  el(i, EC_GROW, 1)
  el_close()
  i = fm_part(2, 200, 600, 60)
  el(i, EC_GROW, 1)
  el(i, EC_GROWY, 1)
  i = fm_part(3, 200, 600, 30)
  el(i, EC_GROW, 1)
  el_close()
endfn

; the line the cell is typed in
fn sps_bar x:i64 y:i64 w:i64
  b = static SPS_B
  e = static SPS_ED
  n = sps_name(sps_g(SPS_ANC), b, 0)
  if sps_g(SPS_CUR) != sps_g(SPS_ANC)
    b[n] = 58
    n = sps_name(sps_g(SPS_CUR), b, n + 1)
  end
  s = slice b 0 n
  if sps_g(SPS_EDIT) == 2
    n = sps_g(SPS_EN)
    s = slice e 0 n
    tfield(x, y, 96, s, 1)
  else
    edged(x, y, 96, 36, 8)
    dsc(F_BTN, x, y + 8, s, fit(96, th_ink()))
  end
  hit(5, x, y, 96, 36)
  if sps_g(SPS_EDIT) == 1
    n = sps_g(SPS_EN)
    s = slice e 0 n
    tfield(x + 104, y, w - 104, s, 1)
  else
    t = slice b 64 256
    n = sps_text(sps_g(SPS_CUR), t)
    s = slice b 64 n
    tfield(x + 104, y, w - 104, s, 0)
  end
  hit(4, x + 104, y, w - 104, 36)
endfn

; sum, average and count of the numbers that are chosen
fn sps_foot x:i64 y:i64 w:i64
  b = static SPS_B
  nm = static SPS_NM
  mut = th_muted()
  tx = x + 16
  n = sps_g(SPS_NAMEN)
  if n == 0
    tx += dk(F_SMALL, tx, y, AT_SPS_UNTITLED, mut)
  else
    s = slice nm 0 n
    tx += dtf(F_SMALL, tx, y, s, fit(260, mut))
  end
  if sps_g(SPS_DIRTY) != 0
    tx += 8
    tx += dk(F_SMALL, tx, y, AT_SPS_CHANGED, mut)
  end
  k = sps_g(SPS_MSG)
  if k != 0
    dk(F_SMALL, tx + 24, y, k, th_ink())
  end
  if sps_g(SPS_CUR) == sps_g(SPS_ANC)
    ret
  end
  r = sps_range()
  r0 = r & 65535
  c0 = (r >> 16) & 65535
  r1 = imin(((r >> 32) & 65535) + 1, sps_g(SPS_USEDR))
  c1 = ((r >> 48) & 65535) + 1
  sum = 0
  cnt = 0
  for rr r0 r1
    for cc c0 c1
      cell = rr * SPS_COLS + cc
      kk = sps_kind(cell)
      if kk == SPS_K_NUM
        sum += sps_c(cell, 1)
        cnt += 1
      end
      if kk == SPS_K_FORM
        sum += sps_c(cell, 1)
        cnt += 1
      end
    end
  end
  if cnt == 0
    ret
  end
  rx = x + w - 16
  s = slice b 0 64
  n = sps_fmt(sum, 0, s)
  s = slice b 0 n
  rx -= dtw(F_SMALL, s)
  dt(F_SMALL, rx, y, s, th_ink())
  rx -= dkw(F_SMALL, AT_SPS_SUM) + 6
  dk(F_SMALL, rx, y, AT_SPS_SUM, mut)
  s = slice b 0 64
  n = sps_fmt(sum / cnt, 0, s)
  s = slice b 0 n
  rx -= dtw(F_SMALL, s) + 20
  dt(F_SMALL, rx, y, s, th_ink())
  rx -= dkw(F_SMALL, AT_SPS_AVG) + 6
  dk(F_SMALL, rx, y, AT_SPS_AVG, mut)
  n = sps_digits(b, 0, cnt, 0)
  s = slice b 0 n
  rx -= dtw(F_SMALL, s) + 20
  dt(F_SMALL, rx, y, s, th_ink())
  rx -= dkw(F_SMALL, AT_SPS_COUNT) + 6
  dk(F_SMALL, rx, y, AT_SPS_COUNT, mut)
endfn

; what the tests look at
fn sps_mirror win:i64
  if sps_g(SPS_READY) != 1
    ret
  end
  if sps_g(SPS_STALE) != 0
    sps_s(SPS_STALE, 0)
    sps_recalc()
  end
  cur = sps_g(SPS_CUR)
  as_set(win, 0, cur)
  as_set(win, 1, sps_g(SPS_ANC))
  as_set(win, 2, sps_c(cur, 1))
  as_set(win, 3, sps_c(cur, 2) & 0xffff)
  as_set(win, 4, sps_g(SPS_EDIT))
  as_set(win, 5, sps_g(SPS_DIRTY))
  as_set(win, 6, sps_g(SPS_MODE))
  as_set(win, 7, sps_g(SPS_USEDR))
  as_set(win, 8, sps_g(SPS_USEDC))
  as_set(win, 9, sps_g(SPS_CHART))
  as_set(win, 10, sps_g(SPS_INO))
  as_set(win, 11, sps_g(SPS_NOPEN))
endfn

fn sps_draw win:i64 x:i64 y:i64 w:i64 h:i64
  tt_frame()
  if sps_g(SPS_READY) != 1
    dk(F_BODY, x + 24, y + 70, AT_SPS_M_NOFONT, th_ink())
    ret
  end
  sps_mirror(win)
  sps_tree()
  fm_solve(A_SHEETS, x, y + TITLEH, w, h - TITLEH)
  i = fm_at(2)
  if fm_w(i) != 0
    sps_grid(fm_x(i), fm_y(i) + 4, fm_w(i), imax(fm_h(i) - 4, 60))
  end
  fm_draw(A_SHEETS, win)
  i = fm_at(1)
  if fm_w(i) != 0
    sps_bar(fm_x(i), fm_y(i), fm_w(i))
  end
  i = fm_at(3)
  if fm_w(i) != 0
    sps_foot(fm_x(i), fm_y(i) + 7, fm_w(i))
  end
  if sps_g(SPS_CHART) != 0
    sps_chart(x + w - 520, y + h - 30 - 350, 500, 330)
  end
  m = sps_g(SPS_MODE)
  if m == 1
    sps_over_open(x, y, w, h)
  end
  if m == 2
    sps_over_save(x, y, w, h)
  end
  if m == 3
    sps_over_ask(x, y, w, h)
  end
endfn

; ---------------------------------------------------------------- the mouse
fn sps_click_cell x:i64 y:i64
  e = static SPS_ED
  cell = sps_cell_at(x, y)
  if sps_g(SPS_EDIT) == 2
    sps_s(SPS_EDIT, 0)
  end
  if sps_g(SPS_EDIT) != 0
    ; while a formula is being typed, a click on a cell writes its name where a name can stand
    n = sps_g(SPS_EN)
    if n > 0
      if e[0] == 61
        c = e[n - 1]
        ok = 0
        if c == 61
          ok = 1
        end
        if c == 40
          ok = 1
        end
        if c == 44
          ok = 1
        end
        if c == 58
          ok = 1
        end
        if c == 43
          ok = 1
        end
        if c == 45
          ok = 1
        end
        if c == 42
          ok = 1
        end
        if c == 47
          ok = 1
        end
        if c == 60
          ok = 1
        end
        if c == 62
          ok = 1
        end
        if ok != 0
          if n < 240
            sps_s(SPS_EN, sps_name(cell, e, n))
          end
          ret
        end
      end
    end
    sps_commit()
  end
  now = gget(G_TICK)
  again = 0
  if sps_g(SPS_CLICKC) == cell + 1
    if now - sps_g(SPS_CLICKT) < 14
      again = 1
    end
  end
  sps_s(SPS_CLICKC, cell + 1)
  sps_s(SPS_CLICKT, now)
  sps_s(SPS_CUR, cell)
  sps_s(SPS_ANC, cell)
  if again != 0
    sps_begin(1)
  end
endfn

fn sps_click_tool hit:i64
  w = static SPS_W
  cur = sps_g(SPS_CUR)
  if hit == 10
    sps_then(1)
  end
  if hit == 11
    sps_then(2)
  end
  if hit == 12
    sps_save()
  end
  if hit == 13
    sps_s(SPS_MODE, 2)
    sps_s(SPS_OVER, 0)
    sps_s(SPS_INO, 0)
  end
  if hit == 14
    sps_back(0)
  end
  if hit == 15
    sps_back(1)
  end
  if hit == 16
    sps_sort(0)
  end
  if hit == 17
    sps_sort(1)
  end
  if hit == 18
    ; the chart of what is chosen: bars, lines, parts of a whole, then away again
    k = sps_g(SPS_CHART)
    if k == 0
      sps_s(SPS_CHR, sps_range())
    end
    sps_s(SPS_CHART, (k + 1) & 3)
  end
  if hit >= 20
    if hit < 25
      sps_look_sel(0xf0, (hit - 20) << 4)
    end
  end
  if hit == 26
    sps_look_sel(0x100, 0x100 ^ (sps_c(cur, 2) & 0x100))
  end
  if hit >= 27
    if hit < 30
      al = hit - 26
      if (sps_c(cur, 2) >> 9) & 3 == al
        al = 0
      end
      sps_look_sel(0x600, al << 9)
    end
  end
  if hit == 30
    c = cur % SPS_COLS
    w[c] = imax(w[c] - 8, 20)
  end
  if hit == 31
    c = cur % SPS_COLS
    w[c] = imin(w[c] + 8, 200)
  end
  if hit == 32
    sps_fill(1)
  end
  if hit == 33
    sps_fill(0)
  end
  if hit == 40
    sps_s(SPS_CHART, 0)
  end
  if hit >= 41
    if hit < 44
      sps_s(SPS_CHART, hit - 40)
    end
  end
  sps_s(SPS_STALE, 1)
endfn

fn sps_click win:i64 hit:i64 x:i64 y:i64
  sps_click2(hit, x, y)
  sps_mirror(win)
endfn

fn sps_click2 hit:i64 x:i64 y:i64
  o = static SPS_OL
  if sps_g(SPS_READY) != 1
    ret
  end
  mode = sps_g(SPS_MODE)
  if hit == 99
    ret
  end
  if mode == 1
    if hit >= 200
      i = sps_g(SPS_OTOP) + hit - 200
      if i < sps_g(SPS_NOPEN)
        sps_load(o.u64[i])
      end
      ret
    end
    sps_s(SPS_MODE, 0)
    ret
  end
  if mode == 2
    if hit == 61
      ret
    end
    if hit == 62
      sps_save_named()
      ret
    end
    sps_s(SPS_MODE, 0)
    sps_s(SPS_NEXT, 0)
    ret
  end
  if mode == 3
    if hit == 64
      sps_s(SPS_MODE, 0)
      sps_s(SPS_DIRTY, 0)
      sps_after()
      ret
    end
    if hit == 65
      sps_s(SPS_MODE, 0)
      sps_save()
      ret
    end
    sps_s(SPS_MODE, 0)
    sps_s(SPS_NEXT, 0)
    ret
  end
  sps_s(SPS_MSG, 0)
  if hit == 1
    sps_click_cell(x, y)
    ret
  end
  if hit == 4
    if sps_g(SPS_EDIT) != 1
      sps_s(SPS_EDIT, 0)
      sps_begin(1)
    end
    ret
  end
  if hit == 5
    ; the name box: type a cell's name or a block's and press Enter
    sps_commit()
    sps_s(SPS_EN, 0)
    sps_s(SPS_EDIT, 2)
    ret
  end
  sps_commit()
  if hit == 2
    ; a column's letter: the whole column
    c = sps_cell_at(x, sps_g(SPS_GY) + SPS_HEADH) % SPS_COLS
    sps_s(SPS_ANC, c)
    sps_s(SPS_CUR, imax(sps_g(SPS_USEDR) - 1, 0) * SPS_COLS + c)
    ret
  end
  if hit == 3
    r = sps_cell_at(sps_g(SPS_GX) + SPS_HEADW, y) / SPS_COLS
    sps_s(SPS_ANC, r * SPS_COLS)
    sps_s(SPS_CUR, r * SPS_COLS + imax(sps_g(SPS_USEDC) - 1, 0))
    ret
  end
  if hit >= 10
    sps_click_tool(hit)
  end
endfn

; ---------------------------------------------------------------- the keys
fn sps_key_ctrl c:i64
  c = tt_low(c)
  if c == 122
    sps_back(0)
  end
  if c == 121
    sps_back(1)
  end
  if c == 99
    sps_copy(0)
  end
  if c == 120
    sps_copy(1)
  end
  if c == 118
    sps_paste()
  end
  if c == 115
    sps_save()
  end
  if c == 111
    sps_then(2)
  end
  if c == 110
    sps_then(1)
  end
  if c == 98
    sps_click_tool(26)
  end
  if c == 100
    sps_fill(1)
  end
  if c == 114
    sps_fill(0)
  end
  if c == 103
    sps_s(SPS_EN, 0)
    sps_s(SPS_EDIT, 2)
  end
  if c == 97
    sps_s(SPS_ANC, 0)
    sps_s(SPS_CUR, imax(sps_g(SPS_USEDR) - 1, 0) * SPS_COLS + imax(sps_g(SPS_USEDC) - 1, 0))
  end
  sps_s(SPS_STALE, 1)
endfn

fn sps_key_over mode:i64 c:i64
  o = static SPS_OL
  nm = static SPS_NM
  if c == 27
    sps_s(SPS_MODE, 0)
    sps_s(SPS_NEXT, 0)
    ret
  end
  if mode == 1
    n = sps_g(SPS_NOPEN)
    sel = sps_g(SPS_OSEL)
    if c == 202
      sel = imax(sel - 1, 0)
    end
    if c == 203
      sel = imin(sel + 1, imax(n - 1, 0))
    end
    sps_s(SPS_OSEL, sel)
    top = sps_g(SPS_OTOP)
    if sel < top
      top = sel
    end
    if sel > top + 9
      top = sel - 9
    end
    sps_s(SPS_OTOP, top)
    if c == 13
      if sel < n
        sps_load(o.u64[sel])
      end
    end
  end
  if mode == 2
    if c == 13
      sps_save_named()
      ret
    end
    sps_s(SPS_OVER, 0)
    sps_field(nm, SPS_NAMEN, c, 80)
  end
  if mode == 3
    if c == 13
      sps_s(SPS_MODE, 0)
      sps_save()
    end
  end
endfn

fn sps_key win:i64 c:i64 mods:i64
  sps_key2(c, mods)
  sps_show()
  sps_mirror(win)
endfn

fn sps_key2 c:i64 mods:i64
  e = static SPS_ED
  if sps_g(SPS_READY) != 1
    ret
  end
  mode = sps_g(SPS_MODE)
  if mode != 0
    sps_key_over(mode, c)
    ret
  end
  sps_s(SPS_CLICKC, 0)
  sps_s(SPS_MSG, 0)
  if mods & 4 != 0
    if sps_g(SPS_EDIT) * ln_takes(c) == 0
      sps_commit()
      sps_key_ctrl(c)
      ret
    end
  end
  if sps_g(SPS_EDIT) != 0
    n = sps_g(SPS_EN)
    if c == 27
      sps_s(SPS_EDIT, 0)
      ret
    end
    ; left and right go on to the next cell, as in every table, unless Shift or Ctrl says that they are meant for the text
    own = ln_takes(c)
    if either(c, 200, 201) != 0
      if mods & 12 == 0
        own = 0
      end
    end
    if own != 0
      sps_s(SPS_EN, ln_edit(e, n, 250, c))
      ret
    end
    was = sps_g(SPS_EDIT)
    sps_commit()
    if was == 2
      ret
    end
    ; Enter and the arrows go on from the cell just written
    if c == 13
      sps_move(1, 0, 0)
      ret
    end
    if c == 9
      sps_move(0, 1, 0)
      ret
    end
  end
  if c == 200
    sps_move(0, 0 - 1, mods)
  end
  if c == 201
    sps_move(0, 1, mods)
  end
  if c == 202
    sps_move(0 - 1, 0, mods)
  end
  if c == 203
    sps_move(1, 0, mods)
  end
  if c == 9
    sps_move(0, 1, 0)
  end
  if c == 13
    sps_begin(1)
  end
  if c == 208
    sps_move(0, 0 - 26, mods)
  end
  if c == 8
    sps_clear_sel()
    sps_s(SPS_STALE, 1)
  end
  if c == 127
    sps_clear_sel()
    sps_s(SPS_STALE, 1)
  end
  if c >= 32
    if c < 127
      sps_begin(0)
      e[0] = c
      sps_s(SPS_EN, 1)
    end
  end
  if c >= LN_CHAR
    sps_begin(0)
    sps_s(SPS_EN, ln_edit(e, 0, 250, c))
  end
endfn

; ---------------------------------------------------------------- the window's life
fn sps_init win:i64
  x = static SPS_X
  w = static SPS_W
  b = static SPS_B
  for i 0 256
    x.u64[i] = 0
  end
  for i 0 26
    w[i] = 48
  end
  tt_load_all()
  if tt_families() == 0
    ret
  end
  s = slice b 0 0
  fam = tt_fam_like(s)
  sps_s(SPS_FU, tt_pick(fam, 0) | TT_U8)
  sps_s(SPS_FUB, tt_pick(fam, 1) | TT_U8)
  sps_empty()
  sps_s(SPS_GW, 1100)
  sps_s(SPS_GH, 550)
  sps_s(SPS_READY, 1)
  sps_mirror(win)
endfn

; a file handed over by Files or the Terminal: when there is work that is not saved, ask first
fn sps_open win:i64 ino:i64
  if sps_g(SPS_READY) != 1
    ret
  end
  if vfs_kind(ino) == VKIND_FILE
    sps_then(5 | (ino << 8))
  end
  sps_mirror(win)
endfn

fn sps_unsaved win:i64 -> i64
  ret sps_g(SPS_DIRTY)
endfn

fn sps_may_close win:i64 -> i64
  if sps_g(SPS_DIRTY) == 0
    ret 1
  end
  sps_s(SPS_NEXT, 4)
  sps_s(SPS_MODE, 3)
  ret 0
endfn

; what is there again when it is opened the next time (apps/keep.p): the table as its file is now, or, when it was not saved, every cell with
; its looks; and the chosen cell. What can be undone is not
fn sps_kept win:i64
  if sps_g(SPS_READY) != 1
    kp_none()
    ret
  end
  if kp_ver(1) == 0
    ret
  end
  c = static SPS_C
  h = static SPS_H
  nm = static SPS_NM
  d = kp_in(sps_g(SPS_DIRTY), 0, 1)
  ino = kp_file(sps_g(SPS_INO))
  cur = kp_in(sps_g(SPS_CUR), 0, SPS_N - 1)
  top = kp_in(sps_g(SPS_TOP), 0, SPS_ROWS - 1)
  left = kp_in(sps_g(SPS_LEFT), 0, SPS_COLS - 1)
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
    sps_load(ino)
  else
    if kp_back() != 0
      sps_empty()
    end
    s = slice nm 0 90
    nn = kp_bytes(s, sps_g(SPS_NAMEN))
    s = slice h 0 SPS_HMAX
    n = kp_bytes(s, sps_g(SPS_HTOP))
    kp_sparse(c, 41600)
    if kp_back() == 0
      ret
    end
    bad = kp_isbad()
    for i 0 SPS_N
      if (c.u64[i * 4] & 0xffffffff) + (c.u64[i * 4] >> 32) > n
        bad = 1
      end
    end
    if bad != 0
      sps_empty()
      ret
    end
    sps_s(SPS_HTOP, n)
    sps_s(SPS_NAMEN, nn)
    sps_s(SPS_INO, ino)
    sps_s(SPS_DIRTY, 1)
  end
  sps_s(SPS_CUR, cur)
  sps_s(SPS_ANC, cur)
  sps_s(SPS_TOP, top)
  sps_s(SPS_LEFT, left)
  sps_s(SPS_STALE, 1)
  sps_mirror(win)
endfn
