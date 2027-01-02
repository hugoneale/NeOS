; find.p: Start. It is the bottom bar grown tall (desk_bottom in shell/desk.p): both sides move out, the search line that is always
; there stays where it was, and the sheet rises from it as high as what it holds. While nothing is typed it shows the tiles
; (shell/tiles.p) or all apps; what is typed turns it into the search, whose best answer stands right above the line and the others
; above that: apps, settings (a switch can be changed right there), files by their names and by what is in them, and VEGA for the
; rest. Compact P-Type (lowered by `p op`).
const G_DSEL 55
; what Start shows while nothing is typed: 0 the tiles, 1 all apps. It opens as it was left
const G_DVIEW 56
; 1: what is listed has to be worked out again
const G_DSTALE 57
const UX_DROW 365
const UX_DGO 380
const UX_DVIEW 382
const UX_DPG 384
const UX_DEDIT 2280
const UX_DRECENT 2281
static DRF 128
static DRFN 8
static DRN 64
static DRT 128

; Start as it is on the screen now, its bar included
fn sp_w -> i64
  ret dkg(2)
endfn
fn sp_h -> i64
  ret dkg(3)
endfn
fn sp_x -> i64
  ret dkg(0)
endfn
fn sp_y -> i64
  ret dkg(1)
endfn
; how wide it is when it is open: never narrower than the bar it grows from
fn st_wide -> i64
  ret imin(imax(904, dkg(4)), gget(G_W) - 2 * BARX)
endfn
; the most it may hold above its bar
fn st_most -> i64
  ret imin(700, dock_y() - toph() - 26)
endfn
; the side of one cell of the tiles' grid, ten across with 12 between them
fn st_cell -> i64
  ret imin((st_wide() - 156) / 10, 80)
endfn
; all apps: how many go side by side, and how many rows of them there are
fn dr_cols -> i64
  ret (st_wide() - 48) / 106
endfn
fn dr_rows -> i64
  n = dr_count(gget(G_DTAB))
  c = dr_cols()
  ret clamp((n + c - 1) / c, 1, imax((st_most() - 92) / 84, 1))
endfn
; how high what it shows now is, above its bar
fn st_body -> i64
  if tl_edit() == 2
    ret 262
  end
  if tl_edit() == 0
    if gget(G_QLEN) != 0
      ret imin(imax(ds_high(), 384), st_most())
    end
    if gget(G_DVIEW) != 0
      ret 92 + dr_rows() * 84
    end
  end
  ret imin(60 + tl_rows() * (st_cell() + 12) + 52, st_most())
endfn

; Start opens and closes, and the search line reaches out while something is typed. Once a frame, before the bars are drawn
fn start_anim
  now = mo_clock()
  tg = mo_target(mo.st_g)
  if gget(G_START) != 0
    if gget(G_DSTALE) != 0
      ds_build()
    end
    if tg < 16777216
      anim_start_show(now)
      mo_set(mo.st_h, st_body() + dock_h())
    end
    mo_follow(mo.st_h, st_body() + dock_h(), 420, 40, now)
  else
    if tg > 0
      anim_start_hide(now)
    end
    if tl_edit() != 0
      tl_edit_set(0)
    end
  end
  f = 0
  if gget(G_START) * gget(G_QLEN) != 0
    f = 256
  end
  mo_follow(mo.st_f, f, 420, 40, now)
endfn

; the sheet of Start behind the bar whose lower edge is yb, x and w as they are now, g of 256 grown. What is in it stands where it
; will be from the first frame; the sheet uncovers it as it grows
fn st_sheet x:i64 yb:i64 w:i64 g:i64
  g = imin(g, 262)
  h = dock_h() + (mo_px(mo.st_h) - dock_h()) * g / 256
  y = yb - h
  dkg_set(0, x)
  dkg_set(1, y)
  dkg_set(2, w)
  dkg_set(3, h)
  desk_panel(x, y, w, h, 170 + imin(g, 256) * 74 / 256)
  ux_hit(UX_BLOCK, x, y, w, h)
  fw = st_wide()
  fx = (gget(G_W) - fw) / 2
  fh = st_body() + dock_h()
  fy = imax(yb - fh, 0)
  a = mo_px(mo.st_a)
  still = 1
  if a < 255
    still = 0
  end
  if iabs(h - fh) > 1
    still = 0
  end
  if iabs(w - fw) > 1
    still = 0
  end
  ; a dock that hides brings it from below the screen: only what is on the screen is kept and mixed
  ye = imin(yb, gget(G_H))
  if still == 0
    snap_rect(fx, fy, fw, ye - fy)
  end
  nh = ux_mark()
  draw_start(fx, fy, fw, yb - dock_h() - fy)
  if gget(G_START) == 0
    ; on its way out it is only a picture: it takes no presses and no focus
    ux_forget(nh)
  end
  if still == 0
    a += a >> 7
    top = imax(y + 2, fy)
    if top > fy
      blend_rect(fx, fy, fw, top - fy, 0)
    end
    if x > fx
      blend_rect(fx, top, x + 2 - fx, ye - top, 0)
      blend_rect(x + w - 2, top, fx + fw - x - w + 2, ye - top, 0)
    end
    x0 = imax(x + 2, fx)
    x1 = imin(x + w - 2, fx + fw)
    if a < 256
      blend_rect(x0, top, x1 - x0, ye - top, a)
    end
  end
endfn

fn dr_low c:i64 -> i64
  if c >= 65
    if c <= 90
      ret c + 32
    end
  end
  ret c
endfn


; 1 when the search text stands somewhere in s
fn dr_has s:buf -> i64
  q = static QB
  ql = gget(G_QLEN)
  n = len(s)
  at = 0
  while at + ql <= n
    good = 1
    for k 0 ql
      if dr_low(s[at + k]) != dr_low(q[k])
        good = 0
      end
    end
    if good != 0
      ret 1
    end
    at += 1
  end
  ret 0
endfn


; the files that match, or the ones used last, into DRF; at most mx, returns how many. DRFN: how many there are in all
fn dr_files mx:i64 -> i64
  f = static DRF
  nb = static DRN
  cn = static DRFN
  cn.u64[0] = 0
  bin = files_path(AT_P_BIN)
  home = files_path(AT_P_HOME)
  ql = gget(G_QLEN)
  n = 0
  for i 2 VMAXINO
    ok = 0
    if vfs_kind(i) == VKIND_FILE
      ok = 1
      ; only what is the user's own: the system's files are found in Files
      ok = vfs_is_under(i, home)
      if ok * ql != 0
        nl = vfs_name(i, nb)
        s = slice nb 0 nl
        ok = dr_has(s)
        if ok == 0
          ok = iq_name(s)
        end
      end
      if ok != 0
        if bin != 0
          if vfs_is_under(i, bin) != 0
            ok = 0
          end
        end
      end
    end
    if ok != 0
      cn.u64[0] = cn.u64[0] + 1
      ; newest first
      p = n
      while p > 0
        if vfs_time(f.u64[p - 1]) >= vfs_time(i)
          break
        end
        if p < mx
          f.u64[p] = f.u64[p - 1]
        end
        p -= 1
      end
      if p < mx
        f.u64[p] = i
        n = imin(n + 1, mx)
      end
    end
  end
  ret n
endfn


; what was typed stays until the drawer is opened again (start_toggle), so that it fades as it stood and not as All apps
fn dr_open_file ino:i64
  gset(G_START, 0)
  ; a .zip goes to Zip, as from Files (files_open)
  if name_ext(ino, 122, 105, 112) != 0
    app_open_file(A_ZIP, ino)
    ret
  end
  ; an app that claims the file's ending opens it; a program by what is in it is looked at, never run (Program Check)
  a = file_app(ino)
  if a == A_EDIT
    if file_is_prog(ino) != 0
      a = A_CHECK
    end
  end
  app_open_file(a, ino)
endfn


; the small picture of the file that is chosen, 116 x 104, kept until another file takes the place.
; THK: 3 words each: file, its time, 1 when there is a picture in THB
; the small pictures of files, and of windows (shell/switch.p), and below row 1024 the picture of the Photos tile (shell/tiles.p): one
; sheet 1080 x 1376. gpu/exec.p gt_h and gpu/shaders.py have the same number
static THB 5944320
static THK 96
static THR 24576
fn thumb_make i:i64 ino:i64 -> i64
  k = static THK
  o = i * 3
  if k.u64[o] == ino
    if k.u64[o + 1] == vfs_time(ino)
      ret k.u64[o + 2]
    end
  end
  k.u64[o] = ino
  k.u64[o + 1] = vfs_time(ino)
  k.u64[o + 2] = 0
  r = static THR
  hd = slice r 0 8
  if afs_read(ino, 0, hd, 8) != 8
    ret 0
  end
  if r[0] != 78
    ret 0
  end
  if r[3] != 49
    ret 0
  end
  iw = r[4] | (r[5] << 8)
  ih = r[6] | (r[7] << 8)
  if iw < 1
    ret 0
  end
  if ih < 1
    ret 0
  end
  if iw > 8000
    ret 0
  end
  b = static THB
  n = iw * 3
  line = slice r 0 n
  ; the middle of the picture, as large as fills the frame
  s = imin(iw * 256 / 116, ih * 256 / 104)
  x0 = (iw - s * 116 / 256) / 2
  y0 = (ih - s * 104 / 256) / 2
  for y 0 104
    ry = imin(y0 + y * s / 256, ih - 1)
    v = afs_read(ino, 8 + ry * n, line, n)
    for x 0 116
      p = imin(x0 + x * s / 256, iw - 1) * 3
      b.u32[(i * 104 + y) * 1080 + x] = (r[p] << 16) | (r[p + 1] << 8) | r[p + 2]
    end
  end
  k.u64[o + 2] = 1
  gq_thumb_new(i)
  ret 1
endfn

; thumb i at x y, its corners rounded
fn thumb_draw i:i64 x:i64 y:i64 -> i64
  if pm_now() != 0
    rrect(x, y, 116, 104, pk(8, mix(th_card(), th_ink(), 40), 256))
    ic(IC_EYEOFF, x + 46, y + 40, 24, th_ink())
    ret 1
  end
  fx_rect(x, y, 116, 104, 8)
  if gq_on() != 0
    gq_thumb(i)
    ret 1
  end
  fb = static FB
  b = static THB
  W = gget(G_W)
  H = gget(G_H)
  for py 0 104
    if y + py >= 0
      if y + py < H
        for px 0 116
          if x + px < W
            cv = cover(sdf(x + px, y + py))
            if cv > 0
              o = (y + py) * W + x + px
              fb.u32[o] = mix(fb.u32[o], b.u32[(i * 104 + py) * 1080 + px], imin(cv, 256))
            end
          end
        end
      end
    end
  end
  ret 1
endfn

; an app's name where there is little room
fn app_short a:i64 -> i64
  if a == A_RES
    ret T_SHRES
  end
  if a == A_JEPA
    ret T_SHJEPA
  end
  if a >= APP_FIRST_PKG
    ret T_PKG0 + 256 + a
  end
  ret T_APP0 + a
endfn


; ---------------------------------------------------------------- every app
; what an app is for: 1 every day, 2 work, 3 make, 4 play, 5 the system
fn app_group a:i64 -> i64
  if a >= APP_FIRST_PKG
    ret pkg_group(a)
  end
  if a <= A_BROWSER
    ret 1
  end
  if a == A_CALC
    ret 1
  end
  if a == A_NOTE
    ret 1
  end
  if a == A_CAL
    ret 1
  end
  if a == A_EDIT
    ret 2
  end
  if a == A_TERM
    ret 3
  end
  if a == A_IMG
    ret 3
  end
  if a == A_STUDIO
    ret 3
  end
  ret 5
endfn
; how many apps group g has; 0 = all
fn dr_count g:i64 -> i64
  n = 0
  for a 1 NAPPS
    if app_has(a) != 0
      if g == 0
        n += 1
      else
        if app_group(a) == g
          n += 1
        end
      end
    end
  end
  ret n
endfn

; the apps from A to Z: DRZ, worked out when the panel opens
static DRZ 2048
static DRZN 8
fn dr_before a:i64 b:i64 -> i64
  t = static TXT
  d = static DRT
  n = text(app_tk(a))
  n = imin(n, 127)
  for i 0 n
    d[i] = dr_low(t[i])
  end
  m = text(app_tk(b))
  l = imin(n, m)
  for i 0 l
    c = dr_low(t[i])
    if d[i] != c
      if d[i] < c
        ret 1
      end
      ret 0
    end
  end
  if n < m
    ret 1
  end
  ret 0
endfn
fn dr_sort
  z = static DRZ
  zn = static DRZN
  n = 0
  for a 1 NAPPS
    if app_has(a) != 0
      if n < 256
        p = n
        while p > 0
          if dr_before(a, z.u64[p - 1]) == 0
            break
          end
          z.u64[p] = z.u64[p - 1]
          p -= 1
        end
        z.u64[p] = a
        n += 1
      end
    end
  end
  zn.u64[0] = n
endfn

; ---------------------------------------------------------------- the head of the sheet: tiles or all apps
fn st_tab i:i64 x:i64 y:i64 k:i64 on:i64 -> i64
  w = dkw(F_BTN, k) + 32
  if on != 0
    pill(x + 3, y + 3, w - 6, 30, 7)
  end
  dkc(F_BTN, x, w, y + 8, k, th_ink())
  ux_hit(UX_DVIEW + i, x, y, w, 36)
  ret w
endfn
fn st_head x:i64 y:i64 w:i64
  v = gget(G_DVIEW)
  w0 = dkw(F_BTN, AT_TL_TILES) + dkw(F_BTN, AT_TL_ALL) + 64
  track(x + 24, y + 14, w0, 36, 9)
  a = st_tab(0, x + 24, y + 14, AT_TL_TILES, 1 - v)
  a = st_tab(1, x + 24 + a, y + 14, AT_TL_ALL, v)
endfn
; a quiet button with a picture: words alone until it is pointed at. Its right edge at rx; returns its width
fn st_quiet id:i64 rx:i64 y:i64 g:i64 k:i64 -> i64
  w = dkw(F_BTN, k) + 50
  ic(g, rx - w + 14, y + 9, 18, th_muted())
  dk(F_BTN, rx - w + 38, y + 8, k, th_ink())
  ux_hit(id, rx - w, y, w, 36)
  ret w
endfn

; ---------------------------------------------------------------- all apps
; app a in its cell: the picture, and its name cut to what fits
fn dr_tile a:i64 x:i64 y:i64 cw:i64
  app_tile(a, x + (cw - 52) / 2, y + 2, 52)
  t = static TXT
  n = text(app_short(a))
  s = slice t 0 n
  ; what is too long ends in dots
  while dtw(F_TINY, s) > cw
    n -= 1
    t[n - 1] = 133
    s = slice t 0 n
  end
  dsc(F_TINY, x, y + 60, s, fit(cw + 2, th_ink()))
  ux_hit(UX_PIN + a, x + 2, y - 4, cw - 4, 82)
endfn
; how many pages there are, and another page: d is -1 or 1 (the arrow keys while nothing is typed)
fn dr_pages -> i64
  per = dr_cols() * dr_rows()
  ret (dr_count(gget(G_DTAB)) + per - 1) / per
endfn
fn dr_turn d:i64
  if gget(G_DVIEW) == 0
    ret
  end
  gset(G_DPAGE, clamp(gget(G_DPAGE) + d, 0, imax(dr_pages() - 1, 0)))
endfn
fn dr_all x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  g = gget(G_DTAB)
  ; what they are for, at the right of the head
  rx = x + w - 24
  i = 5
  while i >= 0
    if dr_count(i) != 0
      cw = dkw(F_SMALL, AT_DG_0 + i) + 24
      rx -= cw
      col = ink
      if i == g
        ds_on(rx, y + 16, cw << 32 | 32, 16)
        col = th_acc_text()
      end
      dk(F_SMALL, rx + 12, y + 22, AT_DG_0 + i, col)
      ux_hit(UX_DTAB + i, rx, y + 16, cw, 32)
      rx -= 4
    end
    i -= 1
  end
  ; the apps from A to Z
  z = static DRZ
  zn = static DRZN
  cols = dr_cols()
  cw = (w - 48) / cols
  per = cols * dr_rows()
  at = 0
  from = gget(G_DPAGE) * per
  for i 0 zn.u64[0]
    a = z.u64[i]
    ok = 1
    if g != 0
      if app_group(a) != g
        ok = 0
      end
    end
    if ok != 0
      p = at - from
      if p >= 0
        if p < per
          dr_tile(a, x + 24 + p % cols * cw, y + 68 + p / cols * 84, cw)
        end
      end
      at += 1
    end
  end
  pages = imin(dr_pages(), 16)
  if pages > 1
    ; a dot is small, what takes the press around it is 32 x 32, as every control is at least
    dx = x + w / 2 - pages * 16
    for i 0 pages
      al = 70
      if i == gget(G_DPAGE)
        al = 256
      end
      rrect(dx + i * 32 + 12, y + h - 18, 8, 8, pk(4, ink, al))
      ux_hit(UX_DPG + i, dx + i * 32, y + h - 30, 32, 32)
    end
  end
endfn

; the files used last, to carry on with: the person's own, not what NeOS writes down for itself. DSR: how many, then which
static DSR 40
fn dr_recent
  r = static DSR
  bin = files_path(AT_P_BIN)
  n = 0
  for i 2 VMAXINO
    ok = 0
    if vfs_kind(i) == VKIND_FILE
      for k 0 4
        d = files_path(AT_P_DOCS + k)
        if d != 0
          if vfs_is_under(i, d) != 0
            ok = 1
          end
        end
      end
      if ok * bin != 0
        if vfs_is_under(i, bin) != 0
          ok = 0
        end
      end
    end
    if ok != 0
      p = n
      while p > 0
        if vfs_time(r.u64[p]) >= vfs_time(i)
          break
        end
        if p < 4
          r.u64[p + 1] = r.u64[p]
        end
        p -= 1
      end
      if p < 4
        r.u64[p + 1] = i
        n = imin(n + 1, 4)
      end
    end
  end
  r.u64[0] = n
endfn
fn dr_carry x:i64 y:i64 w:i64
  r = static DSR
  n = r.u64[0]
  if n == 0
    ret
  end
  rx = x + w - 24
  cx = x + 24 + dk(F_SMALL, x + 24, y + 13, AT_TL_CARRY, th_muted()) + 12
  t = static FTMP
  for i 0 n
    ino = r.u64[i + 1]
    m = vfs_name(ino, t)
    ; without its ending
    e = m
    for j 1 m
      if t[j] == 46
        e = j
      end
    end
    s = slice t 0 e
    cw = imin(dtw(F_SMALL, s), 170) + 50
    if cx + cw > rx
      break
    end
    edged(cx, y + 5, cw, 36, 18)
    files_pic(ino, cx + 12, y + 12, 22)
    m = vfs_name(ino, t)
    s = slice t 0 e
    dtf(F_SMALL, cx + 40, y + 14, s, fit(cw - 50, th_ink()))
    ux_hit(UX_DRECENT + i, cx, y + 5, cw, 36)
    cx += cw + 8
  end
endfn
fn dnumr rx:i64 y:i64 v:i64 col:i64
  b = static DRN
  n = uw_utoa(b, 0, v)
  s = slice b 0 n
  dt(F_BODY, rx - dtw(F_BODY, s), y, s, col)
endfn

; what is chosen here, the group or the row, wh its width << 32 and height: the accent let through, in the dark a lighter layer
fn ds_on x:i64 y:i64 wh:i64 r:i64
  if ss_get(S_DARK) != 0
    rrect(x, y, wh >> 32, wh & 0xffff, pk(r, th_sel(), 176))
  else
    rrect(x, y, wh >> 32, wh & 0xffff, pk(r, th_acc(), 40))
  end
endfn
; ---------------------------------------------------------------- the search
; one thing found: its kind, and << 8 which one it is, and << 32 where in the file the words stand
const DS_APP 1
const DS_SET 2
const DS_SW 3
const DS_NAME 4
const DS_IN 5
const DS_ASK 6
; the row that hands what was typed to the browser. It is the last row and never the one Enter takes by itself: what is typed
; may be a question for VEGA or a file's name, and it leaves the machine only when the person chooses this row (rule 7)
const DS_WEB 7
; from shell/smart.p: a contact; what was typed as something to do; what has just been done
const DS_WHO 10
const DS_ACT 11
const DS_DONE 12
; an app or a page of Settings found by what it is for, not by its name: this bit on top of DS_APP or DS_SET
const DS_MEANT 0x100000000
; what the search hands to the browser: word 0 how many bytes, the text from byte 8 (an address, or words to look for).
; Written in one place, dr_web, when the person chooses that row; read once by the browser (shell/deskcalls.p)
static DRWEB 256
fn dr_web
  q = static QB
  d = static DRWEB
  n = imin(gget(G_QLEN), 120)
  for i 0 n
    d[8 + i] = q[i]
  end
  d.u64[0] = n
  gset(G_START, 0)
  w = launch(A_BROWSER)
  se_aside(w)
endfn
; candidates of the four kinds, eight each, and how many of each there are in all
static DSC 512
static DSN 64
; the rows on screen
static DSL 128
const DS_MOST 14
const DSW_N 7
; the switches that can be changed here: their name, a line about them, their cell, the page of Settings they are on, their icon
fn dsw_get i:i64 f:i64 -> i64
  k = AT_DS_DARK
  d = AT_DS_DARK_D
  c = S_DARK
  p = SP_COLOURS
  g = 14
  if i == 1
    k = AT_DS_AUTO
    d = AT_DS_AUTO_D
    c = S_AUTO
    g = 24
  end
  if i == 2
    k = AT_ST_NIGHT
    d = AT_ST_NIGHT_D
    c = S_NIGHT
    p = SP_DISPLAY
    g = 12
  end
  if i == 3
    k = AT_ST_REDUCE
    d = AT_ST_REDUCE_D
    c = S_REDUCE
    p = SP_CALM
    g = 26
  end
  if i == 4
    k = AT_ST_CONTRAST
    d = AT_ST_CONTRAST_D
    c = S_CONTRAST
    p = SP_VISION
    g = 26
  end
  if i == 5
    k = AT_ST_CLOCK24
    d = AT_ST_CLOCK24_D
    c = S_CLOCK24
    p = SP_CLOCK
    g = 24
  end
  if i == 6
    k = AT_DS_MUTE
    d = AT_DS_MUTE_D
    c = S_MUTE
    p = SP_SOUND
    g = 36
  end
  if f == 0
    ret k
  end
  if f == 1
    ret d
  end
  if f == 2
    ret c
  end
  if f == 3
    ret p
  end
  ret g
endfn
fn dsw_flip i:i64
  c = dsw_get(i, 2)
  if c == S_DARK
    ss_put(S_AUTO, 0)
  end
  ss_put(c, 1 - ss_get(c))
  if c == S_REDUCE
    mo_speed_set(1 + ss_get(S_REDUCE) * 11)
  end
  if c == S_AUTO
    mode_follow()
  end
endfn

fn ds_key_has k:i64 -> i64
  b = static ATB
  n = atext(k)
  s = slice b 0 n
  ret dr_has(s)
endfn
; is what was typed in the name of this place or page of Settings
fn ds_page_has i:i64 -> i64
  if i == 15
    ret 0
  end
  t = set_name(i)
  o = t >> 16
  n = t & 65535
  b = static SMR
  s = slice b o n
  if dr_has(s) != 0
    ret 1
  end
  ret iq_name(s)
endfn
; one more of kind k
fn ds_more k:i64 v:i64
  c = static DSC
  n = static DSN
  if n.u64[k] < 8
    c.u64[k * 8 + n.u64[k]] = v
  end
  n.u64[k] = n.u64[k] + 1
endfn

; the texts of the home folder that hold what is typed (three letters or more). A file over 64 KB and what goes past half a megabyte
; in all is left out, so that typing never waits
static DSB 4200
fn ds_inside
  ql = gget(G_QLEN)
  if ql < 3
    ret
  end
  b = static DSB
  q = static QB
  q0 = dr_low(q[0])
  bin = files_path(AT_P_BIN)
  home = files_path(AT_P_HOME)
  ; the contacts' file is passed over when its people stand in the list themselves
  vcf = 0
  if iq_people() != 0
    vcf = iq_file(AT_IQ_VCF)
  end
  left = 524288
  for i 2 VMAXINO
    ok = 0
    z = 0
    if vfs_kind(i) == VKIND_FILE
      z = afs_size(i)
      if z <= 65536
        if z <= left
          ok = 1
        end
      end
    end
    if ok != 0
      if file_kind(i) == 2
        ok = 0
      end
      if i == vcf
        ok = 0
      end
      if vfs_is_under(i, home) == 0
        ok = 0
      end
      if bin != 0
        if vfs_is_under(i, bin) != 0
          ok = 0
        end
      end
    end
    if ok != 0
      left -= z
      at = 0
      hit = 0 - 1
      while at < z
        n = imin(z - at, 4096)
        part = slice b 0 n
        n = afs_read(i, at, part, n)
        if n <= 0
          break
        end
        last = n - ql + 1
        p = 0
        while p < last
          c = b[p]
          if c == 0
            ; not a text
            p = last
            at = z
          else
            if dr_low(c) == q0
              good = 1
              for k 1 ql
                if dr_low(b[p + k]) != dr_low(q[k])
                  good = 0
                  break
                end
              end
              if good != 0
                hit = at + p
                break
              end
            end
            p += 1
          end
        end
        if hit >= 0
          break
        end
        if n < 4096
          break
        end
        at += n - ql + 1
      end
      if hit >= 0
        ds_more(3, DS_IN | (i << 8) | (hit << 32))
      end
    end
  end
endfn

; how many rows the list has room for beside the five headings
fn ds_room -> i64
  ret clamp((st_most() - 240) / 48, 4, DS_MOST)
endfn
; the kinds in the order they stand: apps, people, settings, by meaning, files, inside files. "anna's number": people first
fn ds_order j:i64 -> i64
  if j < 2
    if iq(15) != 0
      j = 1 - j
    end
  end
  ; two words and more that stand in a file just as they are typed say more than what they mean
  o = 0x326140
  n = static DSN
  if iq(0) > 1
    if n.u64[3] != 0
      o = 0x632140
    end
  end
  ; the whole name of a file, with its ending: that file, before everything the words only touch
  if n.u64[7] != 0
    o = 0x361402
  end
  ret (o >> (j * 4)) & 15
endfn
; the first of the files found whose whole name was typed, ending and all, is moved to the front of them; 1 when there is one
fn ds_exact -> i64
  ql = gget(G_QLEN)
  n = static DSN
  c = static DSC
  nb = static DRN
  dot = 0
  q = static QB
  for i 1 ql
    if q[i] == 46
      dot = 1
    end
  end
  if dot == 0
    ret 0
  end
  mx = n.u64[2]
  for i 0 mx
    v = c.u64[16 + i]
    m = vfs_name(v >> 8, nb)
    if m == ql
      t = slice nb 0 m
      if dr_has(t) != 0
        while i > 0
          c.u64[16 + i] = c.u64[15 + i]
          i -= 1
        end
        c.u64[16] = v
        ret 1
      end
    end
  end
  ret 0
endfn
; the app whose whole name was typed ("Quick settings" is a name, not a question), or 0
fn ds_isapp ql:i64 -> i64
  nb = static DRN
  for a 1 NAPPS
    if app_has(a) != 0
      m = app_name(a, nb)
      if m == ql
        t = slice nb 0 m
        if dr_has(t) != 0
          ret a
        end
      end
    end
  end
  ret 0
endfn
; what is typed has changed: look everything up again
fn ds_build
  gset(G_DSTALE, 0)
  n = static DSN
  for k 0 8
    n.u64[k] = 0
  end
  ql = gget(G_QLEN)
  l = static DSL
  if ql == 0
    dr_sort()
    dr_recent()
    ret
  end
  iq_read()
  if iq_done() != 0
    l.u64[0] = DS_DONE
    n.u64[5] = 1
    ret
  end
  named = ds_isapp(ql)
  if named != 0
    ds_more(0, DS_APP | (named << 8))
  end
  for a 1 NAPPS
    if app_has(a) != 0
      r = app_matches(a, ql)
      if r == 0
        r = iq_app(a)
      end
      if a == named
        r = 0
      end
      if r != 0
        ds_more(0, DS_APP | (a << 8))
      end
    end
  end
  m = iq_people()
  for i 0 m
    if i < 8
      ds_more(4, DS_WHO | (iq_person(i) << 8))
    end
  end
  for i 0 DSW_N
    if ds_key_has(dsw_get(i, 0)) != 0
      ds_more(1, DS_SW | (i << 8))
    end
  end
  ; the places and pages of Settings (15 is no page, 0 is its Home)
  for i 1 16+SM_PAGES
    if ds_page_has(i) != 0
      ds_more(1, DS_SET | (i << 8))
    end
  end
  m = dr_files(8)
  f = static DRF
  for i 0 m
    ds_more(2, DS_NAME | (f.u64[i] << 8))
  end
  cn = static DRFN
  n.u64[7] = ds_exact()
  n.u64[2] = cn.u64[0]
  ds_inside()
  ; by meaning: what the names did not find already
  c = static DSC
  m = iq_hits()
  for i 0 m
    v = iq_hit(i)
    for k 0 16
      if c.u64[k] == v
        if k % 8 < n.u64[k / 8]
          v = 0
        end
      end
    end
    ; a line that is something to do, or a person: only the app it belongs to stands beside it, not everything the words touch
    if n.u64[4] != 0
      v = 0
    end
    if iq_act() != 0
      if v != DS_APP | (iq_act_app() << 8)
        v = 0
      end
    end
    if v != 0
      ds_more(6, v | DS_MEANT)
    end
  end
  ; a few of each kind first, then the rest of the room in the same order
  web = 0
  if app_has(A_BROWSER) != 0
    web = 1
  end
  room = ds_room() - 1 - web
  r = 0
  ; first what was clearly asked for: something to do, or a question
  act = iq_act()
  ask = iq_asks()
  if ask == 1
    ask = 0
    if n.u64[0] + n.u64[4] + n.u64[6] == 0
      ask = 2
    end
  end
  ; "who is anna": the card is here
  if n.u64[4] + named != 0
    ask = 0
  end
  late = 0
  if act == IA_JOB
    if iq_job_first() == 0
      late = 1
    end
  end
  if act != 0
    if late == 0
      l.u64[r] = DS_ACT
      r += 1
      room -= 1
    end
  end
  if ask != 0
    l.u64[r] = DS_ASK
    r += 1
  end
  if late != 0
    l.u64[r] = DS_ACT
    r += 1
    room -= 1
  end
  got = static DSG
  for k 0 8
    got.u64[k] = 0
  end
  for round 0 8
    for j 0 6
      k = ds_order(j)
      if got.u64[k] == round
        if round < imin(n.u64[k], 8)
          if room > 0
            got.u64[k] = round + 1
            room -= 1
          end
        end
      end
    end
  end
  for j 0 6
    k = ds_order(j)
    for i 0 got.u64[k]
      l.u64[r] = c.u64[k * 8 + i]
      r += 1
    end
  end
  if ask == 0
    l.u64[r] = DS_ASK
    r += 1
  end
  if web != 0
    l.u64[r] = DS_WEB
    r += 1
  end
  n.u64[5] = r
endfn
static DSG 64
fn ds_rows -> i64
  n = static DSN
  if gget(G_DSTALE) != 0
    ds_build()
  end
  ret n.u64[5]
endfn
fn ds_at i:i64 -> i64
  l = static DSL
  ret l.u64[i]
endfn
fn ds_move d:i64
  gset(G_DSEL, clamp(gget(G_DSEL) + d, 0, imax(ds_rows() - 1, 0)))
endfn

; hand what is typed to VEGA: her panel opens and the words go there as if they were typed in it
static DSQ 128
fn ds_ask
  q = static QB
  t = static DSQ
  n = imin(gget(G_QLEN), 100)
  for i 0 n
    t[i] = q[i]
  end
  ; no room for one more window: what was typed goes nowhere, not into the window in front
  id = launch(A_VEGA)
  if id == 0
    ret
  end
  for i 0 n
    apps_key(id, t[i], 0)
  end
  apps_key(id, 13, 0)
endfn

; Contacts, with this person looked for in it. Were it open already, the keys could land in a line that is being changed: then it
; only comes to the front
fn ds_who i:i64
  t = static DSQ
  n = iq_who(i, 0)
  x = static IQS
  for j 0 n
    t[j] = x[j]
  end
  was = wm_find(IQ_PEOPLE_APP)
  launch(IQ_PEOPLE_APP)
  if was != 0
    ret
  end
  id = wm_find(IQ_PEOPLE_APP)
  if id == 0
    ret
  end
  for j 0 n
    apps_key(id, t[j], 0)
  end
endfn
; IQS as it was filled last, n bytes, in the middle of x..x+w or from x on
fn ds_iqs f:i64 x:i64 y:i64 n:i64 wc:i64
  b = static IQS
  s = slice b 0 n
  dtf(f, x, y, s, wc)
endfn
fn ds_iqsc f:i64 x:i64 w:i64 y:i64 n:i64 col:i64
  b = static IQS
  s = slice b 0 n
  dtf(f, x + imax(w - dtw(f, s), 0) / 2, y, s, fit(w, col))
endfn
; the two lines of a row of shell/smart.p, into IQS: f 0 the first, 1 the second
fn ds_line2 k:i64 a:i64 f:i64 -> i64
  if k == DS_WHO
    ret iq_who(a, f)
  end
  if k == DS_ACT
    ret iq_say(f)
  end
  ret iq_said(f)
endfn
; and its picture, s px
fn ds_pic k:i64 x:i64 y:i64 s:i64
  a = IQ_PEOPLE_APP
  g = 0
  if k != DS_WHO
    a = iq_act_app()
    j = iq_act()
    if j == IA_SWITCH
      g = dsw_get(iq(2), 4)
    end
    if j == IA_VOL
      g = 36
    end
    if j == IA_BRIGHT
      g = 14
    end
    if j == IA_POWER
      g = 26
    end
  end
  if a != 0
    app_tile(a, x, y, s)
  else
    i = 22
    if s > 60
      i = 48
    end
    ic(g, x + (s - i) / 2, y + (s - i) / 2, i, pu_ink(PU_BLUE))
  end
endfn

; do what row i is for
fn ds_do i:i64
  if i >= ds_rows()
    ret
  end
  v = ds_at(i)
  k = v & 255
  a = (v >> 8) & 0xffffff
  if k == DS_APP
    launch(a)
  end
  if k == DS_SET
    settings_open(a)
  end
  if k == DS_SW
    gset(G_DSEL, i)
    dsw_flip(a)
  end
  if k == DS_NAME
    dr_open_file(a)
  end
  if k == DS_IN
    dr_open_file(a)
  end
  if k == DS_ASK
    ds_ask()
  end
  if k == DS_WHO
    ds_who(a)
  end
  if k == DS_ACT
    iq_do()
    gset(G_DSEL, 0)
    gset(G_DSTALE, 1)
  end
  if k == DS_DONE
    iq_do()
  end
  if k == DS_WEB
    dr_web()
  end
endfn
; the second button of the pane: the page of a switch, the folder of a file
fn ds_also
  i = gget(G_DSEL)
  if i >= ds_rows()
    ret
  end
  v = ds_at(i)
  k = v & 255
  a = (v >> 8) & 0xffffff
  if k == DS_SW
    settings_open(dsw_get(a, 3))
  end
  if k == DS_NAME
    k = DS_IN
  end
  if k == DS_IN
    gset(G_START, 0)
    app_open_file(A_FILES, vfs_parent(a))
  end
  if k == DS_WHO
    n = iq_who(a, 1)
    x = static IQS
    s = slice x 0 n
    clip_set(s)
    gset(G_START, 0)
    gset(G_QLEN, 0)
  end
  if k == DS_DONE
    iq_undo()
    gset(G_DSTALE, 1)
  end
endfn
; Enter
fn dr_go
  if tl_edit() != 0
    tl_tray_add(0)
    ret
  end
  if gget(G_QLEN) == 0
    ret
  end
  ds_do(gget(G_DSEL))
endfn

fn ds_switch x:i64 y:i64 on:i64
  if on != 0
    rrect(x, y, 46, 26, pk(13, th_acc(), 256))
    rrect(x + 22, y + 3, 20, 20, pk(10, 0xffffff, 256))
  else
    rrect(x, y, 46, 26, pk(13, th_muted(), 120))
    rrect(x + 4, y + 3, 20, 20, pk(10, 0xffffff, 256))
  end
endfn
; a key as it stands on the keyboard, and what it does; returns where the next begins
fn ds_chip x:i64 y:i64 k:i64 what:i64 -> i64
  w = dkw(F_TINY, k) + 14
  rrect(x, y, w, 20, pk(6, th_ink(), 24))
  dk(F_TINY, x + 7, y + 2, k, th_ink())
  if what == 0
    ret x + w + 5
  end
  ret x + w + 7 + dk(F_SMALL, x + w + 7, y + 1, what, th_muted()) + 18
endfn
; the words of a file around the place where the search text stands, that marked
fn ds_line ino:i64 at:i64 x:i64 y:i64 w:i64
  b = static DSB
  ql = gget(G_QLEN)
  a = imax(at - 22, 0)
  part = slice b 0 120
  n = afs_read(ino, a, part, 120)
  if n <= 0
    ret
  end
  p = at - a
  ; from the beginning of a word, and only this line
  f = 0
  for i 0 p
    c = b[i]
    if c == 10
      f = i + 1
    end
  end
  if f == 0
    if a > 0
      while f < p
        f += 1
        if b[f - 1] == 32
          break
        end
      end
    end
  end
  e = p + ql
  while e < n
    if b[e] < 32
      break
    end
    e += 1
  end
  mut = th_muted()
  l1 = p - f
  s = slice b f l1
  cx = x + dt(F_SMALL, x, y, s, mut)
  s = slice b p ql
  mw = dtw(F_SMALL, s)
  rrect(cx - 1, y, mw + 2, 20, pk(4, hue_pale(PU_AMBER), 256))
  dt(F_SMALL, cx, y + 1, s, th_ink())
  cx += mw
  p += ql
  l2 = e - p
  if l2 > 0
    s = slice b p l2
    dtf(F_SMALL, cx, y + 1, s, fit(imax(x + w - cx, 8), mut))
  end
endfn
; the folder a file is in, at x
fn ds_folder ino:i64 x:i64 y:i64 -> i64
  n = crumb_name(vfs_parent(ino))
  if n < 0
    w = dkw(F_SMALL, 0 - 1 - n)
    dk(F_SMALL, x, y, 0 - 1 - n, th_muted())
    ret w
  end
  t = static FTMP
  s = slice t 0 n
  w = dtw(F_SMALL, s)
  dt(F_SMALL, x, y, s, th_muted())
  ret w
endfn

; the name s with the letters that were typed marked under it
fn ds_name f:i64 x:i64 y:i64 s:buf wc:i64
  q = static QB
  ql = gget(G_QLEN)
  n = len(s)
  at = 0
  while at + ql <= n
    good = 1
    for k 0 ql
      if dr_low(s[at + k]) != dr_low(q[k])
        good = 0
        break
      end
    end
    if good != 0
      a = slice s 0 at
      m = slice s at ql
      px = dtw(f, a)
      mw = dtw(f, m)
      if px + mw < wc >> 24
        rrect(x + px, y + fasc(f) + 3, mw, 2, pk(1, th_acc(), 200))
      end
      break
    end
    at += 1
  end
  dtf(f, x, y, s, wc)
endfn
fn ds_namek f:i64 x:i64 y:i64 k:i64 wc:i64
  b = static ATB
  n = atext(k)
  s = slice b 0 n
  was = pm_raw(1)
  ds_name(f, x, y, s, wc)
  was = pm_raw(was)
endfn

; row i of the list. The first is the best match: taller, its name larger
fn ds_row i:i64 v:i64 x:i64 y:i64 w:i64
  ink = th_ink()
  mut = th_muted()
  k = v & 255
  a = (v >> 8) & 0xffffff
  h = 46
  f = F_BTN
  y2 = y + 25
  y1 = y + 4
  ym = y + 13
  s0 = 32
  if i == 0
    h = 64
    f = F_ROWT
    y1 = y + 7
    y2 = y + 36
    ym = y + 18
    s0 = 44
  end
  if i == gget(G_DSEL)
    ds_on(x, y, w << 32 | h, 10)
    kw = dkw(F_TINY, AT_DS_KENTER) + 14
    if k != DS_SW
      rrect(x + w - kw - 12, y + h / 2 - 10, kw, 20, pk(6, th_ink(), 24))
      dk(F_TINY, x + w - kw - 5, y + h / 2 - 8, AT_DS_KENTER, ink)
      w -= kw + 12
    end
  end
  tx = x + 66
  ix = x + 34 - s0 / 2
  iy = y + (h - s0) / 2
  room = w - 66 - 14
  if k >= DS_WHO
    ds_pic(k, ix, iy, s0)
    n = ds_line2(k, a, 0)
    m = n
    ds_iqs(f, tx, y1, n, fit(room, ink))
    n = ds_line2(k, a, 1)
    if n == 0
      if k == DS_WHO
        dk(F_SMALL, tx, y2, AT_IQ_NONUM, mut)
      end
    else
      ds_iqs(F_SMALL, tx, y2, n, fit(room, mut))
    end
    ret
  end
  if k == DS_APP
    app_tile(a, ix, iy, s0)
    t = static TXT
    n = text(app_tk(a))
    s = slice t 0 n
    sub = 0
    if wm_find(a) != 0
      sub = AT_DS_RUN
    else
      if i == 0
        sub = AT_DG_0 + app_group(a)
      end
    end
    was = pm_raw(1)
    if sub == 0
      ds_name(f, tx, ym, s, fit(room, ink))
    else
      ds_name(f, tx, y1, s, fit(room, ink))
      dk(F_SMALL, tx, y2, sub, mut)
    end
    was = pm_raw(was)
    ret
  end
  if k == DS_SW
    ic(dsw_get(a, 4), x + 23, y + h / 2 - 11, 22, pu_ink(PU_BLUE))
    ds_namek(f, tx, ym, dsw_get(a, 0), fit(room - 60, ink))
    ds_switch(x + w - 60, y + h / 2 - 13, ss_get(dsw_get(a, 2)))
    ret
  end
  if k == DS_SET
    ic(set_glyph(a), x + 23, y + h / 2 - 11, 22, pu_ink(PU_SLATE))
    sm_draw(f, tx, ym, set_name(a), fit(room, ink))
    ret
  end
  ask = 0
  ap = 0
  sub = 0
  if k == DS_ASK
    ask = AT_DS_ASK
    ap = A_VEGA
    sub = AT_DS_ASKD
  end
  if k == DS_WEB
    ask = AT_DS_WEB
    ap = A_BROWSER
    sub = AT_DS_WEBD
  end
  if ask != 0
    app_tile(ap, ix, iy, s0)
    n = dk(f, tx, y1, ask, ink)
    q = static QB
    ql = gget(G_QLEN)
    s = slice q 0 ql
    dtf(f, tx + n, y1, s, fit(imax(room - n, 8), ink))
    dk(F_SMALL, tx, y2, sub, mut)
    ret
  end
  files_pic(a, ix, iy, s0)
  t = static FTMP
  n = vfs_name(a, t)
  s = slice t 0 n
  ds_name(f, tx, y1, s, fit(room, ink))
  if k == DS_NAME
    z = ds_folder(a, tx, y2)
    ret
  end
  ds_line(a, v >> 32, tx, y2, room)
endfn
; a press anywhere on it
fn ds_rowhit i:i64 x:i64 y:i64 w:i64
  h = 46
  if i == 0
    h = 64
  end
  ux_hit(UX_DROW + i, x, y, w, h)
endfn
fn ds_group v:i64 -> i64
  k = v & 255
  if k <= DS_SET
    if v >= DS_MEANT
      ret 6
    end
    ret k - 1
  end
  if k >= DS_WHO
    if k == DS_WHO
      ret 5
    end
    ret 7
  end
  if k == DS_WEB
    ; under the same heading as VEGA
    ret DS_ASK - 2
  end
  ret k - 2
endfn

fn ds_btn id:i64 x:i64 y:i64 w:i64 k:i64 hot:i64
  btn_box(x, y, w, 40, hot)
  col = th_ink()
  if hot != 0
    col = 0xffffff
  end
  dkc(F_BTN, x, w, y + 9, k, col)
  ux_hit(id, x, y, w, 40)
endfn
; what the chosen row is, large, and what can be done with it: an app that has a tile shows it live (shell/tiles.p)
fn ds_pane x:i64 y:i64 w:i64
  ink = th_ink()
  mut = th_muted()
  v = ds_at(gget(G_DSEL))
  k = v & 255
  a = (v >> 8) & 0xffffff
  file = 0
  if k == DS_NAME
    file = 1
  end
  if k == DS_IN
    file = 1
  end
  b1 = AT_CX_OPEN
  b2 = 0
  sub = 0
  yy = y + 246
  if file != 0
    b2 = AT_DS_SHOWF
    done = 0
    if file_kind(a) == 2
      if thumb_make(0, a) != 0
        edged(x, y, w, 230, 12)
        done = thumb_draw(0, x + (w - 116) / 2, y + 63)
      end
    end
    if done == 0
      file_view(a, x, y, w, 230)
    end
    t = static FTMP
    n = vfs_name(a, t)
    s = slice t 0 n
    dtf(F_ROWT, x, yy, s, fit(w, ink))
    n = dk(F_SMALL, x, yy + 30, files_kind_word(a), mut)
    z = static FSZ
    m = fsize(afs_size(a), z)
    s = slice z 0 m
    dt(F_SMALL, x + n + 14, yy + 30, s, mut)
  else
    tk = 0
    if k == DS_APP
      tk = tl_of(a)
      if wm_find(a) != 0
        b1 = AT_CX_GOTO
      end
    end
    if tk != 0
      tl_tile(tk, TL_L, TL_IPANE, x, y, w)
    else
      edged(x, y, w, w, 16)
      mid = x + w / 2
      if k >= DS_WHO
        ds_pic(k, mid - 40, y + 84, 80)
        n = ds_line2(k, a, 0)
        ds_iqsc(F_ROWT, x + 10, w - 20, y + 196, n, ink)
        n = ds_line2(k, a, 1)
        if n > 0
          ds_iqsc(F_SMALL, x + 10, w - 20, y + 226, n, mut)
        end
        if k == DS_WHO
          n = iq_who(a, 2)
          if n > 0
            ds_iqsc(F_SMALL, x + 10, w - 20, y + 250, n, mut)
          end
          m = iq_who(a, 1)
          if m > 0
            b2 = AT_IQ_COPYN
            t = static IQS
            for j 0 m
              if t[j] == 64
                b2 = AT_IQ_COPYM
              end
            end
          end
        end
        if k == DS_ACT
          b1 = AT_IQ_DOIT
        end
        if k == DS_DONE
          b1 = AT_IQ_CLOSE
          if iq_can_undo() != 0
            b2 = AT_IQ_UNDO
          end
        end
      end
      if k == DS_APP
        app_tile(a, mid - 40, y + 84, 80)
        utc(F_ROWT, F_ROWT_ASC, mid, y + 196, app_tk(a), ink)
        sub = AT_DG_0 + app_group(a)
        if wm_find(a) != 0
          sub = AT_DS_RUN
        end
      end
      if k == DS_ASK
        app_tile(A_VEGA, mid - 40, y + 84, 80)
        utc(F_ROWT, F_ROWT_ASC, mid, y + 196, app_tk(A_VEGA), ink)
        sub = AT_DS_ASKD
        b1 = AT_DS_ASKB
      end
      if k == DS_WEB
        app_tile(A_BROWSER, mid - 40, y + 84, 80)
        utc(F_ROWT, F_ROWT_ASC, mid, y + 196, app_tk(A_BROWSER), ink)
        sub = AT_DS_WEBD
        b1 = AT_DS_WEBB
      end
      if k == DS_SET
        app_tile(A_SET, mid - 40, y + 84, 80)
        n = sm_w(F_ROWT, set_name(a))
        sm_draw(F_ROWT, mid - n / 2, y + 196, set_name(a), fit(w, ink))
        sub = AT_DS_PAGE
      end
      if k == DS_SW
        ic(dsw_get(a, 4), mid - 24, y + 70, 48, pu_ink(PU_BLUE))
        on = ss_get(dsw_get(a, 2))
        ds_switch(mid - 23, y + 146, on)
        dkc(F_ROWT, x, w, y + 196, dsw_get(a, 0), ink)
        sub = dsw_get(a, 1)
        b1 = AT_DS_ON + on
        b2 = AT_DS_OPENS
      end
      if sub != 0
        dkc(F_SMALL, x, w, y + 226, sub, mut)
      end
    end
  end
  yy = y + w + 12
  bw = w
  if b2 != 0
    bw = (w - 10) / 2
    ds_btn(UX_DGO + 1, x + bw + 10, yy, bw, b2, 0)
  end
  ds_btn(UX_DGO, x, yy, bw, b1, 1)
endfn

; the row under the pointer is chosen when the pointer moves, so that the keys keep theirs while it rests
static DSM 16
fn ds_point x:i64 y:i64 w:i64 i:i64
  m = static DSM
  mx = gget(G_MX)
  my = gget(G_MY)
  if m.u32[0] == mx
    if m.u32[1] == my
      ret
    end
  end
  if mx < x
    ret
  end
  if mx >= x + w
    ret
  end
  if my >= y
    h = 46
    if i == 0
      h = 64
    end
    if my < y + h
      gset(G_DSEL, i)
    end
  end
endfn
; how high the list is. From the bottom up: the best match, then each kind with its heading above it
fn ds_high -> i64
  n = ds_rows()
  h = 12 + 64 + 34 + 8
  was = 0 - 1
  for i 1 n
    g = ds_group(ds_at(i))
    if g != was
      h += 34
      was = g
    end
    h += 48
  end
  ret h
endfn
; k 0 looks where the pointer is, 1 draws
fn ds_walk x:i64 yb:i64 w:i64 k:i64
  mut = th_muted()
  n = ds_rows()
  y = yb - 12
  was = 0 - 1
  for i 0 n
    v = ds_at(i)
    if i == 0
      y -= 64
    else
      y -= 48
    end
    if k == 0
      ds_point(x, y, w, i)
    else
      ds_row(i, v, x, y, w)
      ds_rowhit(i, x, y, w)
    end
    ; its heading, when the next one up is of another kind
    last = 1
    if i > 0
      if i + 1 < n
        if ds_group(ds_at(i + 1)) == ds_group(v)
          last = 0
        end
      end
    end
    if last != 0
      if i == 0
        ; more above a heading than below it: it belongs to what stands under it
        y -= 34
        if k != 0
          dk(F_SMALL, x + 12, y + 11, AT_TL_BEST, mut)
        end
      else
        ; more above a heading than below it: it belongs to what stands under it
        y -= 34
        if k != 0
          dk(F_SMALL, x + 12, y + 11, AT_DS_S0 + ds_group(v), mut)
        end
      end
    end
  end
endfn
fn ds_list x:i64 y:i64 w:i64 h:i64
  pw = 306
  lw = w - pw - 24 - 14 - 20
  ; over the Tablet's keyboard on a small screen there is room for the list alone
  low = 0
  if h < 384
    low = 1
    lw = w - 28
  end
  ds_walk(x + 14, y + h, lw, 0)
  ds_walk(x + 14, y + h, lw, 1)
  if low == 0
    ds_pane(x + w - 24 - pw, y + h - 14 - 40 - 12 - pw, pw)
  end
endfn

; what is in Start above its bar, x y w h
fn draw_start x:i64 y:i64 w:i64 h:i64
  was = pm_cover(pm_kind(PK_FILE) | pm_kind(PK_COPY))
  ds_paint(x, y, w, h)
  was = pm_cover(was)
endfn
fn ds_paint x:i64 y:i64 w:i64 h:i64
  rrect(x + 1, y + h, w - 2, 1, pk(0, th_line(), 256))
  if tl_edit() == 2
    tl_tray(x, y, w)
    ret
  end
  if tl_edit() == 0
    if gget(G_QLEN) != 0
      ds_list(x, y, w, h)
      m = static DSM
      m.u32[0] = gget(G_MX)
      m.u32[1] = gget(G_MY)
      ret
    end
  end
  if tl_edit() == 1
    tl_start(x, y, w, h)
    ret
  end
  st_head(x, y, w)
  if gget(G_DVIEW) != 0
    dr_all(x, y, w, h)
    ret
  end
  a = st_quiet(UX_DEDIT, x + w - 18, y + 14, 5, AT_TL_CHANGE)
  tl_start(x, y, w, h)
  dr_carry(x, y + h - 54, w)
endfn

; a press on control id of the panel; 1 when it was one
fn dr_click id:i64 -> i64
  a = id - UX_DTAB
  if a >= 0
    if a < 6
      gset(G_DTAB, a)
      gset(G_DPAGE, 0)
      ret 1
    end
  end
  a = id - UX_DPG
  if a >= 0
    if a < 16
      gset(G_DPAGE, a)
      ret 1
    end
  end
  a = id - UX_DVIEW
  if a >= 0
    if a < 2
      gset(G_DVIEW, a)
      gset(G_DPAGE, 0)
      ret 1
    end
  end
  if id == UX_DEDIT
    tl_edit_set(1)
    ret 1
  end
  a = id - UX_DRECENT
  if a >= 0
    if a < 4
      r = static DSR
      dr_open_file(r.u64[a + 1])
      ret 1
    end
  end
  a = id - UX_DROW
  if a >= 0
    if a < DS_MOST
      ds_do(a)
      ret 1
    end
  end
  if id == UX_DGO
    dr_go()
    ret 1
  end
  if id == UX_DGO + 1
    ds_also()
    ret 1
  end
  ret 0
endfn
