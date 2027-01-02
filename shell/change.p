; change.p: "Change this", the last entry of every menu of the right button: a panel that names the part that was pointed at, takes a wish
; in words, and shows the change on the real desktop at once (apps/bywords.p). Keep it, or it goes back; nothing leaves this computer.
; The panel is no overlay: while a change is on trial the desktop under it can be used, to see how it feels. Only with the
; keys in its line does it take what is typed. Compact P-Type (lowered by `p op`).
; CHGS cells: 0 it shows, 1 the part (PT_, apps/bywords.p), 2 the wish is for everything, 3 letters typed, 4 the line has the keys,
; 5 what it says (a string, or 0), 6 the window pointed at, 7 a trial of its own is on, 8 the part the next menu is for + 1, 9 that window,
; 10 light or dark before the wish
static CHGS 128
static CHGB 128
static CHGL 128
const CHG_MAX 100
const CHG_W 680
const CHG_H 222
const CHG_CHIPS 4
const UX_CHG 860      ; the line
const UX_CHGX 861
const UX_CHGT 862     ; 862 only this, 863 everything
const UX_CHGK 864
const UX_CHGU 865
const UX_CHGC 866     ; the ready wishes

fn chg k:i64 -> i64
  s = static CHGS
  ret s.u64[k]
endfn
fn chg_set k:i64 v:i64
  s = static CHGS
  s.u64[k] = v
endfn
fn chg_shown -> i64
  ret chg(0)
endfn
fn chg_x -> i64
  ret (gget(G_W) - chg_w()) / 2
endfn
fn chg_w -> i64
  ret imin(CHG_W, gget(G_W) - 24)
endfn
; over the dock, whatever the dock's height
fn chg_y -> i64
  ret gget(G_H) - taskband() - CHG_H - 12
endfn
; is x, y on the panel?
fn chg_at x:i64 y:i64 -> i64
  if chg(0) == 0
    ret 0
  end
  if gget(G_START) != 0
    ret 0
  end
  x -= chg_x()
  y -= chg_y()
  if x < 0
    ret 0
  end
  if y < 0
    ret 0
  end
  if x >= chg_w()
    ret 0
  end
  if y >= CHG_H
    ret 0
  end
  ret 1
endfn

; the menu that opens next is for part p, in window w. -1: a menu that is not about a place
fn chg_aim p:i64 w:i64
  chg_set(8, p + 1)
  chg_set(9, w)
endfn
; its entry, at the end of the menu that is being made (shell/ctx.p)
fn chg_entry
  if chg(8) == 0
    ret
  end
  ctx_sep()
  ; what Lattice lays out can also be changed by hand (shell/latui.p)
  p = chg(8) - 1
  lay = 1
  if p == PT_WIN
    ; a window: on its title bar, or what its app has laid out
    lay = 0
    if chg(9) != 0
      if wget(chg(9), W_APP) == A_START
        lay = 1
      end
      if wm_docked(chg(9)) == 0
        if wm_hit(gget(G_MX), gget(G_MY)) == chg(9) << 8 | H_TITLE
          lay = 1
        end
      end
    end
  end
  if tab_on() != 0
    lay = 0
  end
  if lay != 0
    ctx_deed(AT_LT_ENTRY, 48, CK_DO, 22)
  end
  ctx_deed(AT_BW_ENTRY, 28, CK_DO, 16)
endfn
fn chg_open
  if chg(7) != 0
    chg_back()
  end
  chg_set(0, 1)
  chg_set(1, imax(chg(8) - 1, 0))
  chg_set(2, 0)
  chg_set(3, 0)
  chg_set(4, 1)
  chg_set(5, 0)
  chg_set(6, chg(9))
  gset(G_START, 0)
  gset(G_MENU, 0)
  gset(G_KF, 0)
endfn
fn chg_back
  if lk_trial() != 0
    r = lk_undo()
  end
  chg_set(7, 0)
endfn
fn chg_close
  if chg(7) != 0
    chg_back()
  end
  chg_set(0, 0)
  chg_set(4, 0)
endfn

fn chg_part -> i64
  if chg(2) != 0
    ret PT_ALL
  end
  ret chg(1)
endfn

; do what stands in the line
fn chg_run
  n = chg(3)
  b = static CHGB
  l = static CHGL
  for i 0 n
    l[i] = dr_low(b[i])
  end
  a = static ATB
  w = atext(AT_T_KEEP)
  if uw_eq(l, n, a, w) != 0
    chg_keep()
    ret
  end
  w = atext(AT_T_UNDO)
  back = gn_back(l, n)
  if uw_eq(l, n, a, w) != 0
    back = 1
  end
  if back != 0
    chg_undo()
    ret
  end
  for i 0 n
    if l[i] == 63
      ; a question is not a wish
      chg_set(5, AT_BW_NOWORD)
      ret
    end
  end
  if chg_part() == PT_WALL
    if ss_get(S_WALLPIC) != 0
      ; a photo of the person's own covers whatever is drawn
      chg_set(5, AT_BW_PHOTO)
      ret
    end
  end
  chg_set(10, ss_get(S_DARK))
  r = BW_NONE
  if chg_part() == PT_ALL
    ; looks by name are for everything: "windows xp"
    s = slice b 0 n
    r = lk_say(s)
    if r != 1
      r = BW_NONE
    end
  end
  if r == BW_NONE
    r = bw_go(l, n, chg_part())
  end
  if r == BW_NONE
    chg_set(5, AT_BW_NOWORD)
    ret
  end
  if r == BW_SAME
    chg_set(5, AT_BW_SAME)
    ret
  end
  if r == BW_DIM
    chg_set(5, AT_BW_DIM)
    if lk_trial() == 0
      chg_set(7, 0)
    end
    ret
  end
  chg_set(7, 1)
  chg_set(5, 0)
  if gns(13) != 0
    chg_set(5, AT_BW_SOME)
  end
  if ss_get(S_DARK) != chg(10)
    if chg_part() != PT_ALL
      chg_set(5, AT_BW_SHARED)
    end
  end
  chg_set(3, 0)
endfn
fn chg_keep
  if chg(7) == 0
    ret
  end
  r = lk_keep()
  chg_set(7, 0)
  chg_set(3, 0)
  chg_set(5, AT_BW_KEPT)
endfn
fn chg_undo
  r = lk_undo()
  chg_set(7, 0)
  chg_set(3, 0)
  chg_set(5, AT_BW_WENT)
  if r == 0
    chg_set(5, AT_BW_NOUNDO)
  end
endfn
; the words of ready wish i of the part
fn chg_wish i:i64 -> i64
  p = chg_part()
  if p == PT_WIN
    if i == 2
      if ss_get(S_DARK) != 0
        ret AT_BW_C9
      end
    end
  end
  ret AT_BW_C0 + p * CHG_CHIPS + i
endfn
; ready wish i, typed and done
fn chg_chip i:i64
  a = static ATB
  b = static CHGB
  n = atext(chg_wish(i))
  for j 0 n
    b[j] = a[j]
  end
  chg_set(3, n)
  chg_run()
endfn

; a press anywhere on the desktop: 1 when it was on the panel
fn chg_click id:i64 x:i64 y:i64 -> i64
  if chg(0) == 0
    ret 0
  end
  if chg_at(x, y) == 0
    ; beside it: it waits while a change is on trial, else it goes
    chg_set(4, 0)
    if chg(7) == 0
      chg_set(0, 0)
    end
    ret 0
  end
  chg_set(4, 1)
  if id == UX_CHGX
    chg_close()
  end
  if id == UX_CHGT
    chg_set(2, 0)
    chg_set(5, 0)
  end
  if id == UX_CHGT + 1
    chg_set(2, 1)
    chg_set(5, 0)
  end
  if id == UX_CHGK
    chg_keep()
  end
  if id == UX_CHGU
    chg_undo()
  end
  i = id - UX_CHGC
  if i >= 0
    if i < CHG_CHIPS
      chg_chip(i)
    end
  end
  ret 1
endfn

; a key while the panel has the keys: 1 when it was used
fn chg_key c:i64 mods:i64 -> i64
  if chg(0) == 0
    ret 0
  end
  if chg(4) == 0
    ret 0
  end
  if gget(G_START) + gget(G_MENU) + ov(0) != 0
    ret 0
  end
  if mods & 3 != 0
    ret 0
  end
  if lk_trial() != 0
    ; whoever types is still looking: the time starts again
    lks_set(1, lk_now() + LK_TRIAL)
  end
  b = static CHGB
  n = chg(3)
  if c == 27
    chg_close()
    ret 1
  end
  if c == 9
    if mods & 8 != 0
      ux_prev()
    else
      ux_next()
    end
    ret 1
  end
  if mods & 4 != 0
    if ln_takes(c) == 0
      ret 0
    end
  end
  go = 0
  if c == 10
    go = 1
  end
  if c == 13
    go = 1
  end
  if go != 0
    if gget(G_KF) != 0
      ret 0
    end
    if n != 0
      chg_run()
    else
      chg_keep()
    end
    ret 1
  end
  if ln_takes(c) == 0
    ret 0
  end
  gset(G_KF, 0)
  chg_set(3, ln_edit(b, n, CHG_MAX, c))
  ret 1
endfn

; ---------------------------------------------------------------- drawing
; a line round what the change is for
fn chg_ring
  W = gget(G_W)
  H = gget(G_H)
  p = chg_part()
  x = 3
  y = 3
  w = W - 6
  h = H - 6
  if p == PT_TOP
    x = BARX - 5
    y = bary() - 5
    w = W - 2 * BARX + 10
    h = BARH + 10
  end
  if p == PT_DOCK
    s = static DKS
    x = s.u64[4] - 5
    y = s.u64[5] - 5
    w = s.u64[6] + 10
    h = s.u64[7] + 10
  end
  if p == PT_WIN
    id = chg(6)
    if id != 0
      if win_here(id) != 0
        x = wget(id, W_X) - 5
        y = wget(id, W_Y) - 5
        w = wget(id, W_W) + 10
        h = wget(id, W_H) + 10
      end
    end
  end
  ; pale and dark side by side, so that it shows on any picture
  ux_ring(x - 2, y - 2, w + 4, h + 4, 0xffffff)
  ux_ring(x, y, w, h, th_acc())
endfn
; what the panel says at its foot
fn chg_says x:i64 y:i64
  k = chg(5)
  left = lk_trial()
  col = th_muted()
  if chg(7) != 0
    if k == 0
      y += 9
    end
    a = dk(F_SMALL, x, y, AT_BW_BACKIN, th_ink())
    b = dnum(F_SMALL, x + a, y, left, th_ink())
    dk(F_SMALL, x + a + b, y, AT_BW_SEC, th_ink())
    if k != 0
      dk(F_SMALL, x, y + 20, k, col)
    end
    ret
  end
  if k == 0
    k = AT_BW_LOCAL
  end
  dk(F_SMALL, x, y + 9, k, col)
endfn
fn chg_draw
  if chg(0) == 0
    ret
  end
  ; the time ran out by itself
  if chg(7) != 0
    if lk_trial() == 0
      chg_set(7, 0)
      chg_set(5, AT_BW_WENT)
    end
  end
  if gget(G_START) != 0
    ret
  end
  was = cw()
  cw_set(0)
  chg_ring()
  x = chg_x()
  y = chg_y()
  w = chg_w()
  desk_panel(x, y, w, CHG_H, 248)
  ux_hit(UX_BLOCK, x, y, w, CHG_H)
  p = chg_part()
  ink = th_ink()
  ic(28, x + 20, y + 19, 20, ink)
  dk(F_BTN, x + 50, y + 18, AT_BW_N0 + p, ink)
  segs(UX_CHGT, x + w - 20 - 44 - 220, y + 12, 2 << 32 | 110, AT_BW_THIS << 8 | chg(2))
  ic(54, x + w - 46, y + 20, 20, ink)
  ux_hit(UX_CHGX, x + w - 54, y + 12, 36, 36)
  dk(F_SMALL, x + 20, y + 54, AT_BW_A0 + p, th_muted())
  ; the line
  f = chg(4)
  b = static CHGB
  n = chg(3)
  s = slice b 0 n
  tfield(x + 20, y + 80, w - 40, s, f)
  if n == 0
    dk(F_BODY, x + 41, y + 88, AT_BW_HINT, th_muted())
  end
  ux_hit(UX_CHG, x + 20, y + 80, w - 40, 36)
  ; ready wishes
  cwid = (w - 40 - 3 * 8) / CHG_CHIPS
  for i 0 CHG_CHIPS
    btn(UX_CHGC + i, x + 20 + i * (cwid + 8), y + 126, cwid, chg_wish(i))
  end
  chg_says(x + 20, y + 174)
  if chg(7) != 0
    btn(UX_CHGU, x + w - 20 - 228, y + 174, 110, AT_CX_UNDO)
    hot_set(1)
    btn(UX_CHGK, x + w - 20 - 110, y + 174, 110, AT_BW_KEEP)
  else
    if lk_can_undo() != 0
      btn(UX_CHGU, x + w - 20 - 110, y + 174, 110, AT_CX_UNDO)
    end
  end
  cw_set(was)
endfn
