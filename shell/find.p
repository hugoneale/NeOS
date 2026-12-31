; find.p: the panel over the dock. While nothing is typed it holds every app, by what they are for or from A to Z; what is typed turns
; it into the search: apps, settings (a switch can be changed right there), files by their names and by what is in them, and
; VEGA for the rest. Compact P-Type (lowered by `p op`).
const G_DSEL 55
const G_DAZ 56
; 1: what is listed has to be worked out again
const G_DSTALE 57
const UX_DROW 365
const UX_DGO 380
const UX_DAZ 382
const UX_DPG 384
static DRF 128
static DRFN 8
static DRN 64
static DRT 128

fn sp_w -> i64
  ret imin(1160, gget(G_W) - 2 * BARX)
endfn
fn sp_h -> i64
  ret imin(856, gget(G_H) - TOPH - TASKBAND - 20)
endfn
fn sp_x -> i64
  ret (gget(G_W) - sp_w()) / 2
endfn
fn sp_y -> i64
  ret gget(G_H) - TASKBAND - sp_h() - 10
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
; the small pictures of files, and of windows (shell/switch.p): one sheet 1080 x 1024
static THB 4423680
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

; the four apps used last since the start, the latest first, twelve bits each. It is not kept: what somebody opens is written
; down only when they have asked for that (apps/habits.p)
static DRU 8
fn dr_used a:i64
  if app_has(a) == 0
    ret
  end
  u = static DRU
  v = u.u64[0]
  r = a
  n = 1
  for i 0 4
    b = (v >> (i * 12)) & 4095
    if b != 0
      if b != a
        if n < 4
          r = r | (b << (n * 12))
          n += 1
        end
      end
    end
  end
  u.u64[0] = r
endfn
; the app of card i: one used last, or one of the usual four
fn dr_card i:i64 -> i64
  u = static DRU
  v = u.u64[0]
  b = (v >> (i * 12)) & 4095
  if b != 0
    ret b
  end
  n = i
  while n > 0
    if (v >> ((n - 1) * 12)) & 4095 != 0
      break
    end
    n -= 1
  end
  ; the usual ones that are not among the used ones, in their order
  want = i - n
  for j 0 5
    c = A_FILES
    if j == 1
      c = A_BROWSER
    end
    if j == 2
      c = A_VEGA
    end
    if j == 3
      c = A_NOTE
    end
    if j == 4
      c = A_CALC
    end
    have = 0
    for q 0 n
      if (v >> (q * 12)) & 4095 == c
        have = 1
      end
    end
    if have == 0
      if want == 0
        ret c
      end
      want -= 1
    end
  end
  ret A_CAL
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

; the pages: rows of tiles under headings go down the panel; a row that no longer fits begins the next page.
; DRPG: 0 the page on screen 1 the page being filled 2 y 3 the column 4 the first y 5 the last y 6 x 7 columns 8 how wide one is
static DRPG 128
fn dr_room h:i64
  s = static DRPG
  if s.u64[2] + h > s.u64[5]
    s.u64[1] = s.u64[1] + 1
    s.u64[2] = s.u64[4]
  end
endfn
fn dr_endrow
  s = static DRPG
  if s.u64[3] != 0
    s.u64[3] = 0
    s.u64[2] = s.u64[2] + 94
  end
endfn
fn dr_shows -> i64
  s = static DRPG
  if s.u64[0] == s.u64[1]
    ret 1
  end
  ret 0
endfn
fn dr_title k:i64
  s = static DRPG
  dr_endrow()
  dr_room(124)
  if dr_shows() != 0
    dk(F_BTN, s.u64[6], s.u64[2], k, th_ink())
  end
  s.u64[2] = s.u64[2] + 32
endfn
fn dr_tile a:i64
  s = static DRPG
  if s.u64[3] == 0
    dr_room(92)
  end
  cw = s.u64[8]
  if dr_shows() != 0
    x = s.u64[6] + s.u64[3] * cw
    y = s.u64[2]
    app_tile(a, x + (cw - 48) / 2, y + 4, 48)
    utc(F_TINY, F_TINY_ASC, x + cw / 2, y + 60, app_short(a), th_ink())
    ux_hit(UX_PIN + a, x + 2, y - 2, cw - 4, 84)
  end
  s.u64[3] = s.u64[3] + 1
  if s.u64[3] >= s.u64[7]
    dr_endrow()
  end
endfn
; another page: d is -1 or 1 (the arrow keys while nothing is typed)
fn dr_turn d:i64
  s = static DRPG
  gset(G_DPAGE, clamp(gget(G_DPAGE) + d, 0, s.u64[1]))
endfn
fn dr_cards x:i64 y:i64 w:i64
  u = static DRU
  if u.u64[0] == 0
    r = utx(F_SMALL, F_SMALL_ASC, x, y, T_PINNED, th_muted())
  else
    dk(F_SMALL, x, y, AT_DS_USED, th_muted())
  end
  cw = (w - 36) / 4
  for i 0 4
    a = dr_card(i)
    cx = x + i * (cw + 12)
    edged(cx, y + 26, cw, 62, 10)
    app_tile(a, cx + 12, y + 36, 42)
    r = utx(F_BTN, F_BTN_ASC, cx + 66, y + 47, app_short(a), th_ink())
    ux_hit(UX_PIN + a, cx, y + 26, cw, 62)
  end
endfn
fn dr_all x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  g = gget(G_DTAB)
  ; the groups at the left
  yy = y + 14
  for i 0 6
    n = dr_count(i)
    if n != 0
      col = ink
      if i == g
        ds_on(x + 14, yy, 184 << 32 | 38, 8)
        col = th_acc_text()
      end
      dk(F_BODY, x + 26, yy + 8, AT_DG_0 + i, col)
      dnumr(x + 186, yy + 8, n, col)
      ux_hit(UX_DTAB + i, x + 14, yy, 184, 38)
      yy += 42
    end
  end
  rrect(x + 211, y, 1, h, pk(0, th_line(), 256))
  rx = x + 236
  rw = w - 236 - 24
  s = static DRPG
  s.u64[0] = gget(G_DPAGE)
  s.u64[1] = 0
  s.u64[3] = 0
  s.u64[4] = y + 16
  s.u64[2] = y + 16
  s.u64[5] = y + h - 32
  s.u64[6] = rx
  s.u64[7] = rw / 108
  s.u64[8] = rw / s.u64[7]
  az = gget(G_DAZ)
  if g == 0
    if az == 0
      if gget(G_DPAGE) == 0
        dr_cards(rx, y + 16, rw)
      end
      s.u64[2] = y + 122
    end
  end
  if az != 0
    z = static DRZ
    zn = static DRZN
    dr_title(AT_DS_AZ)
    for i 0 zn.u64[0]
      a = z.u64[i]
      if g == 0
        dr_tile(a)
      else
        if app_group(a) == g
          dr_tile(a)
        end
      end
    end
  else
    for q 1 6
      show = 0
      if g == 0
        show = dr_count(q)
      end
      if g == q
        show = 1
      end
      if show != 0
        dr_title(AT_DG_0 + q)
        for a 1 NAPPS
          if app_has(a) != 0
            if app_group(a) == q
              dr_tile(a)
            end
          end
        end
      end
    end
  end
  ; the last row may have ended a page exactly
  pages = s.u64[1] + 1
  if pages > 1
    ; a dot is small, what takes the press around it is 32 x 32, as every control is at least
    dx = rx + rw / 2 - pages * 16
    dots = imin(pages, 16)
    for i 0 dots
      al = 70
      if i == gget(G_DPAGE)
        al = 256
      end
      rrect(dx + i * 32 + 12, y + h - 20, 8, 8, pk(4, ink, al))
      ux_hit(UX_DPG + i, dx + i * 32, y + h - 32, 32, 32)
    end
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
    rrect(x, y, wh >> 32, wh & 0xffff, pk(r, th_sel(), 256))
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
  launch(A_BROWSER)
endfn
; candidates of the four kinds, eight each, and how many of each there are in all
static DSC 256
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
  ret dr_has(s)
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
  ret clamp((sp_h() - 64 - 44 - 5 * 26 - 12) / 56, 4, DS_MOST)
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
    ret
  end
  for a 1 NAPPS
    if app_has(a) != 0
      if app_matches(a, ql) != 0
        ds_more(0, DS_APP | (a << 8))
      end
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
  n.u64[2] = cn.u64[0]
  ds_inside()
  ; a few of each kind first, then the rest of the room in the same order
  web = 0
  if app_has(A_BROWSER) != 0
    web = 1
  end
  room = ds_room() - 1 - web
  c = static DSC
  got = static DSG
  for k 0 4
    got.u64[k] = 0
  end
  for round 0 8
    for k 0 4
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
  r = 0
  for k 0 4
    for i 0 got.u64[k]
      l.u64[r] = c.u64[k * 8 + i]
      r += 1
    end
  end
  l.u64[r] = DS_ASK
  r += 1
  if web != 0
    l.u64[r] = DS_WEB
    r += 1
  end
  n.u64[5] = r
endfn
static DSG 32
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
static DSQ 64
fn ds_ask
  q = static QB
  t = static DSQ
  n = imin(gget(G_QLEN), 40)
  for i 0 n
    t[i] = q[i]
  end
  launch(A_VEGA)
  id = gget(G_FOCUS)
  if id == 0
    ret
  end
  for i 0 n
    apps_key(id, t[i], 0)
  end
  apps_key(id, 13, 0)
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
endfn
; Enter
fn dr_go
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
  ret x + w + 7 + dk(F_SMALL, x + w + 7, y, what, th_muted()) + 18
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
  dt(F_SMALL, cx, y, s, th_ink())
  cx += mw
  p += ql
  l2 = e - p
  if l2 > 0
    s = slice b p l2
    dtf(F_SMALL, cx, y, s, fit(imax(x + w - cx, 8), mut))
  end
endfn
; the folder a file is in, right-aligned at rx
fn ds_folder ino:i64 rx:i64 y:i64 -> i64
  n = crumb_name(vfs_parent(ino))
  if n < 0
    w = dkw(F_SMALL, 0 - 1 - n)
    dk(F_SMALL, rx - w, y, 0 - 1 - n, th_muted())
    ret w
  end
  t = static FTMP
  s = slice t 0 n
  w = dtw(F_SMALL, s)
  dt(F_SMALL, rx - w, y, s, th_muted())
  ret w
endfn

; row i of the list
fn ds_row i:i64 v:i64 x:i64 y:i64 w:i64
  ink = th_ink()
  mut = th_muted()
  k = v & 255
  a = (v >> 8) & 0xffffff
  if i == gget(G_DSEL)
    ds_on(x, y, w << 32 | 54, 9)
  end
  ux_hit(UX_DROW + i, x, y, w, 54)
  tx = x + 66
  if k == DS_APP
    app_tile(a, x + 12, y + 7, 40)
    r = utx(F_BTN, F_BTN_ASC, tx, y + 16, app_tk(a), ink)
    if wm_find(a) != 0
      dkr(F_SMALL, x + w - 14, y + 18, AT_DS_RUN, mut)
    end
    ret
  end
  if k == DS_SW
    ic(dsw_get(a, 4), x + 21, y + 16, 22, pu_ink(PU_BLUE))
    dk(F_BTN, tx, y + 6, dsw_get(a, 0), ink)
    dk(F_SMALL, tx, y + 28, AT_DS_NOW, mut)
    ds_switch(x + w - 62, y + 14, ss_get(dsw_get(a, 2)))
    ret
  end
  if k == DS_SET
    ic(set_glyph(a), x + 21, y + 16, 22, pu_ink(PU_SLATE))
    sm_draw(F_BTN, tx, y + 16, set_name(a), fit(w - 80, ink))
    ret
  end
  if k == DS_ASK
    app_tile(A_VEGA, x + 12, y + 7, 40)
    n = dk(F_BTN, tx, y + 6, AT_DS_ASK, ink)
    q = static QB
    ql = gget(G_QLEN)
    s = slice q 0 ql
    dtf(F_BTN, tx + n, y + 6, s, fit(w - n - 150, ink))
    dk(F_SMALL, tx, y + 28, AT_DS_ASKD, mut)
    n = ds_chip(x + w - 50, y + 17, AT_DS_KTAB, 0)
    ret
  end
  if k == DS_WEB
    app_tile(A_BROWSER, x + 12, y + 7, 40)
    n = dk(F_BTN, tx, y + 6, AT_DS_WEB, ink)
    q = static QB
    ql = gget(G_QLEN)
    s = slice q 0 ql
    dtf(F_BTN, tx + n, y + 6, s, fit(w - n - 90, ink))
    dk(F_SMALL, tx, y + 28, AT_DS_WEBD, mut)
    ret
  end
  files_pic(a, x + 14, y + 9, 36)
  fw = ds_folder(a, x + w - 14, y + 18)
  t = static FTMP
  n = vfs_name(a, t)
  s = slice t 0 n
  room = w - 66 - fw - 34
  if k == DS_NAME
    dtf(F_BTN, tx, y + 16, s, fit(room, ink))
    ret
  end
  dtf(F_BTN, tx, y + 6, s, fit(room, ink))
  ds_line(a, v >> 32, tx, y + 28, room)
endfn
fn ds_group v:i64 -> i64
  k = v & 255
  if k <= DS_SET
    ret k - 1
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
; what the chosen row is, large, and what can be done with it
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
  yy = y + 214
  if file != 0
    b2 = AT_DS_SHOWF
    done = 0
    if file_kind(a) == 2
      if thumb_make(0, a) != 0
        edged(x, y, w, 196, 10)
        done = thumb_draw(0, x + (w - 116) / 2, y + 46)
      end
    end
    if done == 0
      file_view(a, x, y, w, 196)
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
    edged(x, y, w, 196, 10)
    if k == DS_APP
      app_tile(a, x + w / 2 - 40, y + 58, 80)
      r = utx(F_ROWT, F_ROWT_ASC, x, yy, app_tk(a), ink)
      if wm_find(a) != 0
        sub = AT_DS_RUN
        b1 = AT_CX_GOTO
      else
        sub = AT_DG_0 + app_group(a)
      end
    end
    if k == DS_ASK
      app_tile(A_VEGA, x + w / 2 - 40, y + 58, 80)
      r = utx(F_ROWT, F_ROWT_ASC, x, yy, app_tk(A_VEGA), ink)
      sub = AT_DS_ASKD
      b1 = AT_DS_ASKB
    end
    if k == DS_WEB
      app_tile(A_BROWSER, x + w / 2 - 40, y + 58, 80)
      r = utx(F_ROWT, F_ROWT_ASC, x, yy, app_tk(A_BROWSER), ink)
      sub = AT_DS_WEBD
      b1 = AT_DS_WEBB
    end
    if k == DS_SET
      app_tile(A_SET, x + w / 2 - 40, y + 58, 80)
      sm_draw(F_ROWT, x, yy, set_name(a), fit(w, ink))
      sub = AT_DS_PAGE
    end
    if k == DS_SW
      ic(dsw_get(a, 4), x + w / 2 - 24, y + 48, 48, pu_ink(PU_BLUE))
      on = ss_get(dsw_get(a, 2))
      ds_switch(x + w / 2 - 23, y + 126, on)
      dk(F_ROWT, x, yy, dsw_get(a, 0), ink)
      sub = dsw_get(a, 1)
      b1 = AT_DS_ON + on
      b2 = AT_DS_OPENS
    end
    if sub != 0
      dk(F_SMALL, x, yy + 30, sub, mut)
    end
  end
  yy += 66
  ds_btn(UX_DGO, x, yy, w, b1, 1)
  if b2 != 0
    ds_btn(UX_DGO + 1, x, yy + 50, w, b2, 0)
  end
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
    if my < y + 54
      gset(G_DSEL, i)
    end
  end
endfn
fn ds_list x:i64 y:i64 w:i64 h:i64
  mut = th_muted()
  lw = w - 400
  n = ds_rows()
  yy = y + 12
  was = 0 - 1
  for i 0 n
    v = ds_at(i)
    g = ds_group(v)
    if g != was
      yy += 26
      was = g
    end
    ds_point(x + 14, yy, lw - 28, i)
    yy += 56
  end
  yy = y + 12
  was = 0 - 1
  for i 0 n
    v = ds_at(i)
    g = ds_group(v)
    if g != was
      dk(F_SMALL, x + 26, yy + 3, AT_DS_S0 + g, mut)
      yy += 26
      was = g
    end
    ds_row(i, v, x + 14, yy, lw - 28)
    yy += 56
  end
  rrect(x + lw, y, 1, h - 44, pk(0, th_line(), 256))
  ds_pane(x + lw + 24, y + 20, 400 - 48)
  ; the keys
  fy = y + h - 44
  rrect(x + 1, fy, w - 2, 1, pk(0, th_line(), 256))
  c = ds_chip(x + 26, fy + 12, AT_DS_KUP, 0)
  c = ds_chip(c, fy + 12, AT_DS_KDOWN, AT_DS_KMOVE)
  c = ds_chip(c, fy + 12, AT_DS_KENTER, AT_DS_KDO)
  c = ds_chip(c, fy + 12, AT_DS_KTAB, AT_ST_ASKV)
  c = ds_chip(c, fy + 12, AT_DS_KESC, AT_DS_KCLOSE)
endfn

fn draw_start fb:buf
  ink = th_ink()
  mut = th_muted()
  x = sp_x()
  y = sp_y() + mo_px(mo.st_oy)
  w = sp_w()
  h = sp_h()
  desk_panel(x, y, w, h, 244)
  ux_hit(UX_BLOCK, x, y, w, h)
  if gget(G_DSTALE) != 0
    ds_build()
  end
  ; the line that is typed in
  ic(19, x + 26, y + 21, 22, ink)
  ql = gget(G_QLEN)
  if ql == 0
    rrect(x + 63, y + 19, 2, 26, pk(0, th_acc(), 256))
    dk(F_ROWT, x + 68, y + 18, AT_DS_HINT, mut)
    ; by what they are for, or from A to Z: the button names the other way
    k = AT_DS_AZ
    g = 82
    if gget(G_DAZ) != 0
      k = AT_DS_GROUPS
      g = 22
    end
    bw = dkw(F_BTN, k) + 50
    bx = x + w - 24 - bw
    btn_box(bx, y + 14, bw, 36, 0)
    ic(g, bx + 14, y + 23, 18, ink)
    dk(F_BTN, bx + 38, y + 21, k, ink)
    ux_hit(UX_DAZ, bx, y + 14, bw, 36)
  else
    q = static QB
    s = slice q 0 ql
    v = dtf(F_ROWT, x + 64, y + 18, s, fit(w - 380, ink))
    rrect(x + 67 + v, y + 19, 2, 26, pk(0, th_acc(), 256))
    c = static DSN
    n = c.u64[0] + c.u64[1] + c.u64[2] + c.u64[3]
    tw = dkw(F_BODY, AT_DS_FOUND)
    dk(F_BODY, x + w - 26 - tw, y + 21, AT_DS_FOUND, mut)
    dnumr(x + w - 26 - tw, y + 21, n, mut)
  end
  cur_area(x + 20, y + 10, w - 240, 44, CU_TEXT)
  rrect(x + 1, y + 63, w - 2, 1, pk(0, th_line(), 256))
  if ql == 0
    dr_all(x, y + 64, w, h - 64)
  else
    ds_list(x, y + 64, w, h - 64)
  end
  m = static DSM
  m.u32[0] = gget(G_MX)
  m.u32[1] = gget(G_MY)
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
  if id == UX_DAZ
    gset(G_DAZ, 1 - gget(G_DAZ))
    gset(G_DPAGE, 0)
    ret 1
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
