; pkg/fontbook: the typefaces on this computer. On the left every family, written in itself; on the right the chosen one in four
; styles and five sizes, with the user's own words if they type some. A .ttf file from the home folder can be added (it is copied
; to /home/neo/Fonts) and one that was added can be removed. The files that come with NeOS (/system/fonts) stay.
; The drawing of letters is type/tt.p. Every name starts with fnt_ or FNT_.
const FNT_SEL 0
const FNT_STYLE 1
const FNT_VIEW 2
const FNT_TOP 3
const FNT_MSG 4
const FNT_FOCUS 5
const FNT_SLEN 6
const FNT_SIZE 7
const FNT_NADD 8
const FNT_ASK 9
const FNT_FACES 10
const FNT_ROWS 11
; the user's own words
static FNT_S 64
; the files that could be added
static FNT_C 512
static FNT_L 2048
static FNT_B 96

fn fnt_load win:i64
  tt_load_all()
  as_set(win, FNT_FACES, tt_faces())
  if as_get(win, FNT_SEL) >= tt_families()
    as_set(win, FNT_SEL, 0)
  end
endfn

fn fnt_init win:i64
  for k 0 16
    as_set(win, k, 0)
  end
  as_set(win, FNT_SIZE, 2)
  fnt_load(win)
endfn

; 1 when family k was added by the user: its first file lies in /home/neo/Fonts
fn fnt_yours k:i64 -> i64
  d = tt_user_dir(0)
  if d == 0
    ret 0
  end
  f = tt_pick(k, 0) & 255
  if vfs_parent(tt_f(f, TT_F_INO)) == d
    ret 1
  end
  ret 0
endfn

; how many faces family k has
fn fnt_styles k:i64 -> i64
  n = 0
  nf = tt_faces()
  for f 0 nf
    if tt_f(f, TT_F_FAM) == k
      n += 1
    end
  end
  ret n
endfn

; an app string in the typeface: xy = x << 16 | line
fn fnt_k fu:i64 size:i64 xy:i64 k:i64 wc:i64 -> i64
  b = static ATB
  n = atext(k)
  s = slice b 0 n
  n = tt_cut(fu, size, s, wc >> 24)
  s = slice b 0 n
  ret tt_text(fu, size, xy, s, wc & 0xffffff)
endfn

; the files called .ttf in folder d that are not in Fonts, added to the list
fn fnt_scan d:i64 win:i64
  l = static FNT_L
  c = static FNT_C
  n = vfs_list(d, l)
  k = as_get(win, FNT_NADD)
  for i 0 n
    f = l.u64[i]
    if tt_is_ttf(f) != 0
      if k < 50
        c.u64[k] = f
        k += 1
      end
    end
  end
  as_set(win, FNT_NADD, k)
endfn

; every typeface file in the home folder and the folders in it, but not the ones in Fonts
fn fnt_find win:i64
  l = static FNT_L
  c = static FNT_C
  as_set(win, FNT_NADD, 0)
  fd = tt_user_dir(1)
  if fd == 0
    ret
  end
  home = vfs_parent(fd)
  fnt_scan(home, win)
  ; the folders are noted behind the files: scanning one uses the same list
  n = vfs_list(home, l)
  m = 0
  for i 0 n
    f = l.u64[i]
    if vfs_kind(f) == VKIND_DIR
      if f != fd
        if m < 8
          c.u64[52 + m] = f
          m += 1
        end
      end
    end
  end
  for i 0 m
    fnt_scan(c.u64[52 + i], win)
  end
endfn

; copy file ino to Fonts and read the typefaces again; says what happened
fn fnt_add win:i64 ino:i64
  b = static FNT_B
  d = tt_user_dir(1)
  if d == 0
    as_set(win, FNT_MSG, AT_FNT_FULL)
    ret
  end
  n = vfs_name(ino, b)
  s = slice b 0 n
  if vfs_find(d, s) != 0
    as_set(win, FNT_MSG, AT_FNT_ADDED)
    ret
  end
  j = vfs_copy(ino, d, s)
  if j == 0
    as_set(win, FNT_MSG, AT_FNT_FULL)
    ret
  end
  before = tt_families()
  faces = tt_faces()
  r = tt_open(j)
  if r < 0
    vfs_remove(j)
    if r == 0 - 2
      as_set(win, FNT_MSG, AT_FNT_BAD)
    else
      as_set(win, FNT_MSG, AT_FNT_FULL)
    end
    ret
  end
  as_set(win, FNT_FACES, tt_faces())
  as_set(win, FNT_SEL, tt_f(r, TT_F_FAM))
  as_set(win, FNT_STYLE, 0)
  as_set(win, FNT_VIEW, 0)
  as_set(win, FNT_MSG, AT_FNT_ADDED)
endfn

; delete the files of family k that lie in Fonts
fn fnt_remove win:i64 k:i64
  d = tt_user_dir(0)
  nf = tt_faces()
  for f 0 nf
    if tt_f(f, TT_F_FAM) == k
      i = tt_f(f, TT_F_INO)
      if vfs_parent(i) == d
        vfs_remove(i)
      end
    end
  end
  as_set(win, FNT_SEL, 0)
  as_set(win, FNT_STYLE, 0)
  fnt_load(win)
  as_set(win, FNT_MSG, AT_FNT_GONE)
endfn

; the list of files that can be added
fn fnt_draw_add win:i64 x:i64 y:i64 w:i64 h:i64
  b = static FNT_B
  c = static FNT_C
  ink = th_ink()
  mut = th_muted()
  btn(3, x + 24, y + 60, 96, AT_FNT_BACK)
  dk(F_ROWT, x + 140, y + 64, AT_FNT_ADDT, ink)
  dk(F_SMALL, x + 24, y + 112, AT_FNT_ADDH, mut)
  n = as_get(win, FNT_NADD)
  if n == 0
    dk(F_BODY, x + 24, y + 160, AT_FNT_NONE, mut)
  end
  rows = (h - 220) / 44
  for i 0 n
    if i < rows
      ry = y + 150 + i * 44
      f = c.u64[i]
      file_icon(x + 28, ry + 8, IC_FILE)
      m = vfs_name(f, b)
      s = slice b 0 m
      dtf(F_BODY, x + 64, ry + 10, s, fit(w - 400, ink))
      t = slice b 48 48
      m = vfs_path(vfs_parent(f), t)
      t = slice b 48 m
      dtf(F_SMALL, x + w - 330, ry + 11, t, fit(200, mut))
      btn(200 + i, x + w - 120, ry + 2, 96, AT_FNT_ADDIT)
    end
  end
  k = as_get(win, FNT_MSG)
  if k != 0
    dk(F_SMALL, x + 24, y + h - 36, k, mut)
  end
endfn

fn fnt_families win:i64 x:i64 y:i64 sw:i64 h:i64
  b = static FNT_B
  ink = th_ink()
  mut = th_muted()
  dk(F_SMALL, x + 24, y + 58, AT_FNT_LIST, mut)
  nf = tt_families()
  sel = as_get(win, FNT_SEL)
  rows = (h - 160) / 40
  as_set(win, FNT_ROWS, rows)
  top = as_get(win, FNT_TOP)
  for i 0 rows
    k = top + i
    if k < nf
      ry = y + 84 + i * 40
      on = 0
      if k == sel
        on = 1
      end
      row_bg(x + 16, ry, sw - 33, 36, on)
      n = tt_fam_name(k, b)
      s = slice b 0 n
      fu = tt_pick(k, 0)
      n = tt_cut(fu, 18, s, sw - 57)
      s = slice b 0 n
      tt_text(fu, 18, ((x + 28) << 16) | (ry + 24), s, ink)
      hit(100 + k, x + 16, ry, sw - 33, 36)
    end
  end
  btn(1, x + 16, y + h - 56, sw - 33, AT_FNT_ADD)
  rrect(x + sw - 1, y + 56, 1, h - 72, pk(0, th_line(), 256))
endfn
fn fnt_draw win:i64 x:i64 y:i64 w:i64 h:i64
  b = static FNT_B
  u = static FNT_S
  tt_frame()
  ink = th_ink()
  mut = th_muted()
  if as_get(win, FNT_VIEW) == 1
    fnt_draw_add(win, x, y, w, h)
    ret
  end
  ; the families, each written in itself
  fm_beside(A_FONTBOOK << 16 | 269, win, x, y, w, h)
  i = fm_at(1)
  sw = fm_w(i)
  if sw != 0
    fnt_families(win, fm_x(i), y, sw, h)
  end
  nf = tt_families()
  sel = as_get(win, FNT_SEL)
  if nf == 0
    ret
  end
  ; the chosen family
  i = fm_at(2)
  rx = fm_x(i) + 27
  rw = fm_w(i) - 55
  if rw <= 0
    ret
  end
  x = fm_x(i)
  w = fm_w(i)
  st = as_get(win, FNT_STYLE)
  fu = tt_pick(sel, st)
  n = tt_fam_name(sel, b)
  s = slice b 0 n
  n = tt_cut(fu, 40, s, rw)
  s = slice b 0 n
  tt_text(fu, 40, (rx << 16) | (y + 98), s, ink)
  k = AT_FNT_OURS
  yours = fnt_yours(sel)
  if yours != 0
    k = AT_FNT_YOURS
  end
  tw = dk(F_SMALL, rx, y + 114, k, mut)
  segs(10, rx, y + 146, (4 << 32) | imin(112, rw / 4), (AT_FNT_REG << 8) | st)
  if fu >> 8 != 0
    dk(F_SMALL, rx, y + 190, AT_FNT_MADE, mut)
  end
  n = as_get(win, FNT_SLEN)
  s = slice u 0 n
  focus = as_get(win, FNT_FOCUS)
  tfield(rx, y + 218, rw - 208, s, focus)
  btn(5, rx + rw - 200, y + 218, 96, AT_FNT_SMALLER)
  btn(6, rx + rw - 96, y + 218, 96, AT_FNT_LARGER)
  if as_get(win, FNT_SLEN) == 0
    if focus == 0
      dk(F_SMALL, rx + 12, y + 227, AT_FNT_TRY, mut)
    end
  end
  hit(4, rx, y + 218, rw - 208, 36)
  fnt_sample(win, rx, y + 270, rw, ((y + h - 64) << 16) | (fu & 0xffff))
  if as_get(win, FNT_ASK) != 0
    dk(F_SMALL, rx, y + h - 46, AT_FNT_ASK, ink)
    hot_set(1)
    btn(7, x + w - 252, y + h - 56, 116, AT_FNT_YES)
    btn(8, x + w - 128, y + h - 56, 104, AT_FNT_NO)
    ret
  end
  k = as_get(win, FNT_MSG)
  if tt_plain() != 0
    k = AT_FNT_PLAIN
  end
  if k != 0
    dk(F_SMALL, rx, y + h - 46, k, mut)
  end
  if yours != 0
    btn(2, x + w - 128, y + h - 56, 104, AT_FNT_REMOVE)
  end
endfn

; the sample: the user's words or the fox in rising sizes, then the letters and the digits. bu = the lowest line << 16 | use
fn fnt_sample win:i64 rx:i64 y:i64 rw:i64 bu:i64
  u = static FNT_S
  fu = bu & 0xffff
  bot = bu >> 16
  ink = th_ink()
  sheet_clip(rx, y - 10, rw, bot - y + 10)
  n = as_get(win, FNT_SLEN)
  big = as_get(win, FNT_SIZE)
  size = 12 + big * 2
  for i 0 5
    ln = tt_line_h(fu, size)
    y += ln
    if y < bot
      if n != 0
        s = slice u 0 n
        m = tt_cut(fu, size, s, rw)
        s = slice u 0 m
        tt_text(fu, size, (rx << 16) | y, s, ink)
      else
        fnt_k(fu, size, (rx << 16) | y, AT_FNT_FOX, fit(rw, ink))
      end
    end
    y += size / 5
    size = size * 7 / 5
  end
  y += 14
  for i 0 3
    y += 30
    if y < bot
      fnt_k(fu, 20, (rx << 16) | y, AT_FNT_UP + i, fit(rw, th_muted()))
    end
  end
  sheet_clip(0, 0, 0, 0)
endfn

fn fnt_click win:i64 hit:i64 x:i64 y:i64
  c = static FNT_C
  as_set(win, FNT_FOCUS, 0)
  if hit != 7
    as_set(win, FNT_ASK, 0)
  end
  if hit == 0
    ret
  end
  as_set(win, FNT_MSG, 0)
  if hit == 1
    fnt_find(win)
    as_set(win, FNT_VIEW, 1)
  end
  if hit == 2
    as_set(win, FNT_ASK, 1)
  end
  if hit == 3
    as_set(win, FNT_VIEW, 0)
  end
  if hit == 4
    as_set(win, FNT_FOCUS, 1)
  end
  if hit == 5
    as_set(win, FNT_SIZE, imax(as_get(win, FNT_SIZE) - 1, 0))
  end
  if hit == 6
    as_set(win, FNT_SIZE, imin(as_get(win, FNT_SIZE) + 1, 5))
  end
  if hit == 7
    as_set(win, FNT_ASK, 0)
    if fnt_yours(as_get(win, FNT_SEL)) != 0
      fnt_remove(win, as_get(win, FNT_SEL))
    else
      as_set(win, FNT_MSG, AT_FNT_KEEP)
    end
  end
  if hit >= 10
    if hit < 14
      as_set(win, FNT_STYLE, hit - 10)
    end
  end
  if hit >= 100
    if hit < 100 + tt_families()
      as_set(win, FNT_SEL, hit - 100)
    end
  end
  if hit >= 200
    if hit < 200 + as_get(win, FNT_NADD)
      fnt_add(win, c.u64[hit - 200])
    end
  end
endfn

; in the field: letters, backspace. Elsewhere: up and down choose the family, left and right the style, Esc goes back
fn fnt_key win:i64 c:i64 mods:i64
  u = static FNT_S
  if as_get(win, FNT_FOCUS) != 0
    n = as_get(win, FNT_SLEN)
    if c == 27
      as_set(win, FNT_FOCUS, 0)
      ret
    end
    if c == 13
      as_set(win, FNT_FOCUS, 0)
      ret
    end
    as_set(win, FNT_SLEN, ln_edit(u, n, 60, c))
    ret
  end
  if c == 27
    as_set(win, FNT_VIEW, 0)
    as_set(win, FNT_ASK, 0)
  end
  if as_get(win, FNT_VIEW) != 0
    ret
  end
  sel = as_get(win, FNT_SEL)
  if c == 202
    sel = imax(sel - 1, 0)
  end
  if c == 203
    sel = imin(sel + 1, imax(tt_families() - 1, 0))
  end
  as_set(win, FNT_SEL, sel)
  top = as_get(win, FNT_TOP)
  rows = imax(as_get(win, FNT_ROWS), 1)
  if sel < top
    top = sel
  end
  if sel >= top + rows
    top = sel - rows + 1
  end
  as_set(win, FNT_TOP, top)
  if c == 200
    as_set(win, FNT_STYLE, imax(as_get(win, FNT_STYLE) - 1, 0))
  end
  if c == 201
    as_set(win, FNT_STYLE, imin(as_get(win, FNT_STYLE) + 1, 3))
  end
endfn

; a typeface file opened from Files: show the list to add from, with what it says about that file
fn fnt_open win:i64 ino:i64
  if tt_is_ttf(ino) != 0
    fnt_add(win, ino)
  end
endfn

; what is there again when it is opened the next time (apps/keep.p): the font, how it is shown and the words typed
fn fnt_kept win:i64
  if kp_ver(1) == 0
    ret
  end
  kp_cell(win, FNT_SEL, 0, imax(tt_families() - 1, 0))
  kp_cell(win, FNT_VIEW, 0, 1)
  kp_cell(win, FNT_SIZE, 0, 5)
  b = static FNT_S
  as_set(win, FNT_SLEN, kp_bytes(b, as_get(win, FNT_SLEN)))
endfn
