; apps/priv.p: privacy mode (docs/PRIVACY.md). One button beside the one for Edit layout covers what is private: on the person's own screen, and so
; in every picture made of it, because the cover is there before the words are drawn. Compact P-Type.
;   pm_on()            1 while it is on
;   pm_kind(k)         1 while things of kind k (PK_MSG ...) are covered
;   pm_level(win)      how much of a window: 0 nothing, 1 all words that are not NeOS's own, and pictures, 2 the whole window
;   pm_cover(v)        what is drawn from here on is (1) or is not (0) covered (apps/sdk.p); returns what it was
; What each app holds is said in its pkg/<name>/app.txt (`private`) or in tools/genapps.py for the desktop's own: app_priv. An app that says
; nothing is covered whole.
const PK_MSG 1       ; messages
const PK_FILE 2      ; names of files, photos, documents
const PK_OWN 3       ; calendar, notes, contacts, reminders
const PK_COPY 4      ; what was copied, and what a search found
const PK_WEB 5       ; web pages, conversations, and programs NeOS does not know
const PK_N 5
const PK_END 6
const PM_MARK 4096
const PM_W 404
const UX_PM 868      ; the button in the top bar
const UX_PMT 870     ; its list: on and off, then the five kinds
const UX_PMSHOW 3526 ; + window: show it after all
const UX_PMHIDE 3542 ; + window: cover it again
const IC_EYEOFF 184
const G_MENU_PM 11
static PMW 128       ; 1 for a window that is shown although privacy mode is on

fn pm_bits -> i64
  v = ss_get(S_PRIV)
  if v >> 12 != 1
    ret 0
  end
  ret v & 255
endfn
fn pm_on -> i64
  ret pm_bits() & 1
endfn
fn pm_kind k:i64 -> i64
  v = pm_bits()
  if v & 1 == 0
    ret 0
  end
  ret 1 - ((v >> k) & 1)
endfn
fn pm_set on:i64
  ss_put(S_PRIV, PM_MARK | (pm_bits() & 254) | on)
  w = static PMW
  for i 0 16
    w.u64[i] = 0
  end
  pm_changed()
endfn
; the button and the keys. While others see the screen it does not go off without a question (apps/share.p)
fn pm_flip
  on = pm_on()
  if on != 0
    if share_holds() != 0
      ret
    end
  end
  pm_set(1 - on)
endfn
fn pm_shown win:i64 -> i64
  w = static PMW
  ret w.u64[win & 15]
endfn
fn pm_show win:i64 v:i64
  w = static PMW
  w.u64[win & 15] = v
  pm_changed()
endfn
fn pm_level win:i64 -> i64
  if pm_on() == 0
    ret 0
  end
  if pm_shown(win) != 0
    ret 0
  end
  p = app_priv(wget(win, W_APP))
  if pm_kind(p >> 4) == 0
    ret 0
  end
  ret p & 15
endfn

; A picture of the screen holds what was seen when it was taken. pm_mark() goes with it: which kinds were not covered then, all of them
; when privacy mode was off or a window was shown after all. pm_hides(mark): 1 when that picture shows something that is covered now
fn pm_mark -> i64
  v = pm_bits()
  if v & 1 == 0
    ret 62
  end
  if pm_rows() != 0
    ret 62
  end
  ret v & 62
endfn
fn pm_hides mark:i64 -> i64
  v = pm_bits()
  if v & 1 == 0
    ret 0
  end
  if mark & 62 & (254 ^ v) != 0
    ret 1
  end
  ret 0
endfn
; what stands in the place of such a picture
fn pm_blank x:i64 y:i64 w:i64 h:i64 r:i64
  rrect(x, y, w, h, pk(r, mix(th_card(), th_ink(), 40), 256))
  s = clamp(imin(w, h) / 3, 12, 32)
  ic(IC_EYEOFF, x + (w - s) / 2, y + (h - s) / 2, s, th_ink())
endfn

; the names on a window's tabs: files, pages
fn pm_names win:i64 -> i64
  ret imin(pm_level(win), 1)
endfn
; something was covered or uncovered: the small pictures of windows are taken anew (shell/switch.p)
fn pm_changed
  ov_set(10, 1)
endfn

; the cover of a whole window, with the way to take it off
fn pm_sheet win:i64 x:i64 y:i64 w:i64 h:i64
  was = pm_cover(0)
  top = TITLEH
  if mds_of(wget(win, W_APP)) != 0
    top = 0
  end
  appcard(x, y, w, h)
  rrect(x + 1, y + top, w - 2, h - top - 1, pk(14, mix(th_card(), th_ink(), 26), 256))
  cy = y + top + (h - top) / 2
  ic(IC_EYEOFF, x + w / 2 - 16, cy - 88, 32, th_ink())
  dkc(F_H2, x, w, cy - 44, AT_PM_COVER, th_ink())
  dkc(F_BODY, x, w, cy - 8, AT_PM_WHY, th_muted())
  bw = imax(dkw(F_BTN, AT_PM_SHOW) + 62, 180)
  was2 = cw()
  cw_set(0)
  btni(UX_PMSHOW + win, x + (w - bw) / 2, cy + 32, bw, 150 << 16 | AT_PM_SHOW)
  cw_set(was2)
  was = pm_cover(was)
endfn
; what is asked before an app draws: 1 when its window is covered and there is nothing more to draw
fn pm_before win:i64 x:i64 y:i64 w:i64 h:i64 -> i64
  l = pm_level(win)
  if l == 2
    pm_sheet(win, x, y, w, h)
    ret 1
  end
  was = pm_cover(l)
  ret 0
endfn

; ---------------------------------------------------------------- the button, right of the one for Edit layout
fn pm_btnw -> i64
  if pm_on() == 0
    ret 34
  end
  ret 48 + dkw(F_BTN, AT_PM_ON)
endfn
fn pm_btn x:i64 ink:i64
  on = pm_on()
  w = pm_btnw()
  a = ani(AK_ONE | (4096 + UX_PM), on * 256, 160)
  g = 150
  if on != 0
    g = IC_EYEOFF
    rrect(x, bary() + 6, w, 36, pk(10, th_acc(), a))
    ink = 0xffffff
    dk(F_BTN, x + 34, bary() + 12, AT_PM_ON, ink)
  end
  ic(g, x + 8, bary() + 14, 20, ink)
  ux_hit(UX_PM, x, bary() + 4, w, 40)
endfn

; ---------------------------------------------------------------- its list, behind the right button
fn pm_rows -> i64
  n = 0
  for i 1 WMAXW
    if wget(i, W_USED) != 0
      n += pm_shown(i)
    end
  end
  ret n
endfn
fn pm_list
  n = imin(pm_rows(), 6)
  h = 342
  if n != 0
    h += 40 + n * 44
  end
  x = BARX + 60
  y = bar_foot() + 6
  desk_panel(x, y, PM_W, h, 250)
  ux_hit(UX_BLOCK, x, y, PM_W, h)
  was = cw()
  cw_set(0)
  ink = th_ink()
  mut = th_muted()
  dk(F_ROWT, x + 20, y + 14, AT_PM_NAME, ink)
  dk(F_SMALL, x + 20, y + 42, AT_PM_HERE, mut)
  toggle(UX_PMT, x + PM_W - 68, y + 24, pm_on())
  sep(x + 20, y + 76, PM_W - 40)
  for k 1 PK_END
    yy = y + 46 + k * 42
    dk(F_BODY, x + 20, yy, AT_PM_K1 + k - 1, ink)
    toggle(UX_PMT + k, x + PM_W - 68, yy - 3, 1 - ((pm_bits() >> k) & 1))
  end
  yy = y + 300
  dk(F_BODY, x + 20, yy, AT_PM_PASS, ink)
  dkr(F_SMALL, x + PM_W - 22, yy + 1, AT_PM_ALWAYS, mut)
  if n != 0
    sep(x + 20, y + 334, PM_W - 40)
    dk(F_SMALL, x + 20, y + 346, AT_PM_SHOWN, mut)
    yy = y + 372
    for i 1 WMAXW
      if n > 0
        if wget(i, W_USED) * pm_shown(i) != 0
          a = wget(i, W_APP)
          icon(app_glyph(a), x + 20, yy + 5, 26, app_purpose(a))
          r = t_body(x + 58, yy + 8, app_tk(a), ink)
          btn(UX_PMHIDE + i, x + PM_W - 152, yy, 132, AT_PM_AGAIN)
          yy += 44
          n -= 1
        end
      end
    end
  end
  cw_set(was)
endfn
; a press on one of these; 1 when it was one
fn pm_click id:i64 -> i64
  if id == UX_PM
    pm_flip()
    ret 1
  end
  k = id - UX_PMT
  if k == 0
    pm_flip()
    ret 1
  end
  if k u<= PK_N
    ss_put(S_PRIV, PM_MARK | (pm_bits() ^ (1 << k)))
    pm_changed()
    ret 1
  end
  k = id - UX_PMSHOW
  if k u< 16
    pm_show(k, 1)
    ret 1
  end
  k = id - UX_PMHIDE
  if k u< 16
    pm_show(k, 0)
    ret 1
  end
  ret 0
endfn
