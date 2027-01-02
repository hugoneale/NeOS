; shell/snipcard.p: what is left of a screenshot on the desktop (shell/snip.p): the small card in the corner that says it was copied, the
; pictures that are kept on top of the windows, and the line that counts the seconds down. Compact P-Type (lowered by `p op`).
const UX_SNC 3630           ; + 0 the picture, 1 mark up, 2 keep on top, 3 save, 4 delete
const UX_SNF 3640           ; + 4 for each picture on top: + 1 mark up, 2 copy, 3 close
const CD_W 400
const CD_TW 376
const CD_TH 200
const CD_TICKS 200
; the pictures on top: 8 words each. 0 its slot in the sheet, 1 and 2 where it stands, 3 and 4 how large it is shown, 5 and 6 how large it is,
; 7 where it begins behind SCG_F. Behind the three: what privacy mode left to be seen in each (pm_mark)
const PIN_MAX 3
static PINT 256
; 0 how many, 1 the one in the hand plus 1, 2 and 3 where it was taken hold of, 4 1 while the button is down on something of this file,
; 5 a number for each picture that was taken, so that what was drawn stays with its own
static PINF 64
fn pins k:i64 -> i64
  s = static PINF
  ret s.u64[k]
endfn
fn pins_set k:i64 v:i64
  s = static PINF
  s.u64[k] = v
endfn
fn pint i:i64 k:i64 -> i64
  t = static PINT
  ret t.u64[i * 8 + k]
endfn
fn pint_set i:i64 k:i64 v:i64
  t = static PINT
  t.u64[i * 8 + k] = v
endfn
; w x h made to fit mw x mh, never larger than it is: width << 16 | height
fn scd_fit w:i64 h:i64 mw:i64 mh:i64 -> i64
  dw = w
  dh = h
  if dw > mw
    dh = imax(h * mw / w, 1)
    dw = mw
  end
  if dh > mh
    dw = imax(w * mh / h, 1)
    dh = mh
  end
  ret (dw << 16) | dh
endfn
; a w x h picture at SNA[at ..] in a slot of the sheet, dw x dh there; 0 when there is no place
fn scd_slot at:i64 wh:i64 d:i64 -> i64
  sl = pxa_alloc(0x534e, d >> 16, d & 65535)
  if sl == 0
    ret 0
  end
  v = static VIMG
  scg_scale(v, pix_at(sl), (PIX_W << 32) | d, at, ((wh >> 16) << 32) | wh)
  pix_touch(sl, 0, d & 65535)
  ret sl
endfn

; ---------------------------------------------------------------- the card
fn scg_card
  pins_set(5, pins(5) + 1)
  pxa_free(scgs(SCG_TH))
  w = scgs(SCG_CW)
  h = scgs(SCG_CH)
  scgs_set(SCG_TH, scd_slot(SCG_C, (w << 16) | h, scd_fit(w, h, CD_TW, CD_TH)))
  scd_show()
endfn
fn scd_show
  scgs_set(SCG_SAID, 0)
  scgs_set(SCG_CARD, mo_real() + 1)
  scgs_set(SCG_TILL, gget(G_TICK) + CD_TICKS)
endfn
fn scd_close
  rs_news()
  scgs_set(SCG_CARD, 0)
endfn
fn scd_high -> i64
  ret imax(pix_h(scgs(SCG_TH)), 72) + 130
endfn
fn scd_x -> i64
  ret gget(G_W) - CD_W - 10
endfn
fn scd_y -> i64
  h = gget(G_H)
  ; beside the dock when it leaves that much room, above it when it does not
  if dkg(0) + dkg(2) > scd_x() - 8
    ret imin(h, dock_head()) - 10 - scd_high()
  end
  if tab_on() != 0
    ret imin(h, dock_head()) - 10 - scd_high()
  end
  ret h - 10 - scd_high()
endfn
fn scd_on x:i64 y:i64 -> i64
  if scgs(SCG_CARD) == 0
    ret 0
  end
  if x - scd_x() u< CD_W
    if y - scd_y() u< scd_high()
      ret 1
    end
  end
  ret 0
endfn
fn scd_button id:i64 x:i64 y:i64 w:i64 ki:i64
  edged(x, y, w, 36, 10)
  if ki & 65535 == 65535
    ic(ki >> 16, x + (w - 18) / 2, y + 9, 18, th_ink())
  else
    tx = x + (w - 24 - dkw(F_BTN, ki & 65535)) / 2
    ic(ki >> 16, tx, y + 9, 18, th_ink())
    r = dk(F_BTN, tx + 24, y + 7, ki & 65535, th_ink())
  end
  ux_hit(id, x, y, w, 36)
endfn
fn scd_draw_card
  if scgs(SCG_CARD) == 0
    ret
  end
  t = mo_real() + 1 - scgs(SCG_CARD)
  x = scd_x()
  y = scd_y()
  h = scd_high()
  if ss_get(S_REDUCE) == 0
    if t < 180
      ; it comes up out of the corner
      t = 180 - t
      y += 40 * t / 180 * t / 180
    end
  end
  desk_panel(x, y, CD_W, h, 250)
  ux_hit(UX_BLOCK, x, y, CD_W, h)
  cur_area(x, y, CD_W, h, CU_ARROW)
  sl = scgs(SCG_TH)
  bh = imax(pix_h(sl), 72)
  ; the picture
  x += 12
  y += 12
  rrect(x - 1, y - 1, CD_TW + 2, bh + 2, pk(9, th_edge(), 256))
  rrect(x, y, CD_TW, bh, pk(8, mix(th_card(), th_ink(), 18), 256))
  if sl != 0
    px = x + (CD_TW - pix_w(sl)) / 2
    py = y + (bh - pix_h(sl)) / 2
    r = 0
    if pix_w(sl) > 300
      r = 8
    end
    if pm_hides(scgs(SCG_CMARK)) != 0
      pm_blank(px, py, pix_w(sl), pix_h(sl), r)
    else
      pix_paint(sl | (r << 18), px, py, (px << 48) | (py << 32) | (pix_w(sl) << 16) | pix_h(sl), 0)
    end
  end
  ux_hit(UX_SNC, x, y, CD_TW, bh)
  y += bh + 12
  ; what became of it
  s = scgs(SCG_SAID)
  good = 0x1f7a40
  k = 52
  if either(s, 2, 3) != 0
    good = 0xb4471f
    k = 60
  end
  rrect(x, y + 2, 32, 32, pk(16, good, 40))
  c = mix(good, th_ink(), 60)
  if th_dark() != 0
    c = mix(good, 0xffffff, 130)
  end
  ic(k, x + 7, y + 9, 18, c)
  r = dk(F_BTN, x + 42, y - 2, AT_SN_SAID + s * 2, th_ink())
  r = dk(F_SMALL, x + 42, y + 17, AT_SN_SAID + s * 2 + 1, th_muted())
  y += 46
  scd_button(UX_SNC + 1, x, y, 106, 182 << 16 | AT_SN_MARK)
  scd_button(UX_SNC + 2, x + 112, y, 132, 40 << 16 | AT_SN_KEEP)
  scd_button(UX_SNC + 3, x + 250, y, 82, 55 << 16 | AT_SN_SAVE)
  scd_button(UX_SNC + 4, x + 338, y, 38, 31 << 16 | 65535)
endfn
fn scd_press i:i64
  if i < 2
    scd_close()
    scg_ask(SNK_MARK)
    ret
  end
  if i == 2
    if pin_add() != 0
      scd_close()
    else
      scgs_set(SCG_SAID, 4)
      scgs_set(SCG_TILL, gget(G_TICK) + CD_TICKS)
    end
    ret
  end
  scg_flush()
  if i == 3
    if scgs(SCG_SAID) == 1
      ret
    end
    scgs_set(SCG_SAID, 2 - shot_keep(scgs(SCG_NO)))
    scgs_set(SCG_TILL, gget(G_TICK) + CD_TICKS)
    ret
  end
  clip_pic_drop(scgs(SCG_NO))
  scgs_set(SCG_NO, 0)
  scd_close()
endfn

; ---------------------------------------------------------------- pictures on top
; the picture that was taken stays on top of the windows: 1, or 0 when there is no place for it
fn pin_add -> i64
  w = scgs(SCG_CW)
  h = scgs(SCG_CH)
  n = pins(0)
  ; the oldest makes room
  while n > 0
    used = pint(n - 1, 7) + pint(n - 1, 5) * pint(n - 1, 6)
    if n < PIN_MAX
      if used + w * h <= SCG_PX
        break
      end
    end
    pin_drop(0)
    n = pins(0)
  end
  at = 0
  if n > 0
    at = pint(n - 1, 7) + pint(n - 1, 5) * pint(n - 1, 6)
  end
  d = scd_fit(w, h, 640, 480)
  sl = scd_slot(SCG_C, (w << 16) | h, d)
  if sl == 0
    ret 0
  end
  a = static SNA
  k = w * h
  for i 0 k
    a.u32[SCG_F + at + i] = a.u32[SCG_C + i]
  end
  dw = d >> 16
  dh = d & 65535
  pint_set(n, 0, sl)
  ; where it was on the screen; its middle there when it is shown smaller
  x = scgs(SCG_KX) + (scgs(SCG_KW) - dw) / 2
  y = scgs(SCG_KY) + (scgs(SCG_KH) - dh) / 2
  if scgs(SCG_KW) == 0
    x = (gget(G_W) - dw) / 2
    y = (gget(G_H) - dh) / 2
  end
  pint_set(n, 3, dw)
  pint_set(n, 4, dh)
  pint_set(n, 5, w)
  pint_set(n, 6, h)
  pint_set(n, 7, at)
  pint_set(PIN_MAX, n, scgs(SCG_CMARK))
  pins_set(0, n + 1)
  pin_put(n, x, y)
  ret 1
endfn
fn pin_put i:i64 x:i64 y:i64
  pint_set(i, 1, clamp(x, 8, imax(gget(G_W) - pint(i, 3) - 8, 8)))
  pint_set(i, 2, clamp(y, 8, imax(gget(G_H) - pint(i, 4) - 8, 8)))
endfn
fn pin_drop i:i64
  n = pins(0)
  pxa_free(pint(i, 0))
  a = static SNA
  to = pint(i, 7)
  j = i + 1
  while j < n
    from = pint(j, 7)
    k = pint(j, 5) * pint(j, 6)
    for p 0 k
      a.u32[SCG_F + to + p] = a.u32[SCG_F + from + p]
    end
    for c 0 7
      pint_set(j - 1, c, pint(j, c))
    end
    pint_set(j - 1, 7, to)
    pint_set(PIN_MAX, j - 1, pint(PIN_MAX, j))
    to += k
    j += 1
  end
  pins_set(0, n - 1)
endfn
; picture i is the one that was taken last again: to draw on it, or to copy it
fn pin_take i:i64
  scg_flush()
  a = static SNA
  w = pint(i, 5)
  h = pint(i, 6)
  n = w * h
  at = SCG_F + pint(i, 7)
  for p 0 n
    a.u32[SCG_C + p] = a.u32[at + p]
  end
  scgs_set(SCG_CW, w)
  scgs_set(SCG_CH, h)
  scgs_set(SCG_CMARK, pint(PIN_MAX, i))
endfn
; the picture on top under a point plus 1, or 0
fn pin_at x:i64 y:i64 -> i64
  if mds_cur() + gf_win() != 0
    ret 0
  end
  i = pins(0)
  while i > 0
    i -= 1
    if x - pint(i, 1) + 6 u< pint(i, 3) + 12
      if y - pint(i, 2) + 6 u< pint(i, 4) + 12
        ret i + 1
      end
    end
  end
  ret 0
endfn
fn pin_draw
  if mds_cur() + gf_win() != 0
    ret
  end
  over = pin_at(gget(G_MX), gget(G_MY))
  n = pins(0)
  for i 0 n
    ; also when the screen has become smaller
    pin_put(i, pint(i, 1), pint(i, 2))
    x = pint(i, 1)
    y = pint(i, 2)
    w = pint(i, 3)
    h = pint(i, 4)
    raise(x - 6, y - 6, w + 12, h + 12, 12, 4)
    rrect(x - 6, y - 6, w + 12, h + 12, pk(12, th_edge(), 256))
    rrect(x - 5, y - 5, w + 10, h + 10, pk(11, th_card(), 256))
    if pm_hides(pint(PIN_MAX, i)) != 0
      pm_blank(x, y, w, h, 7)
    else
      pix_paint(pint(i, 0) | (7 << 18), x, y, (x << 48) | (y << 32) | (w << 16) | h, 0)
    end
    ux_hit(UX_BLOCK, x - 6, y - 6, w + 12, h + 12)
    cur_area(x - 6, y - 6, w + 12, h + 12, CU_ARROW)
    if i + 1 == over
      if pins(1) == 0
        bx = imax(x + w - 126, x - 2)
        by = y + 8
        rrect(bx, by, 118, 42, pk(12, 0x300f12, 244))
        for k 0 3
          g = 182
          if k == 1
            g = 57
          end
          if k == 2
            g = 54
          end
          ic(g, bx + 5 + k * 36 + 9, by + 12, 18, 0xffffff)
          ux_hit(UX_SNF + i * 4 + 1 + k, bx + 5 + k * 36, by + 3, 36, 36)
        end
      end
    end
  end
endfn
fn pin_press i:i64 k:i64
  if k == 3
    pin_drop(i)
    ret
  end
  pin_take(i)
  scgs_set(SCG_KW, 0)
  if k == 1
    pins_set(5, pins(5) + 1)
    scg_ask(SNK_MARK)
    ret
  end
  scg_kept()
endfn

; ---------------------------------------------------------------- all of it over the desktop
fn scd_draw
  if gget(G_STAGE) != ST_DESK
    ret
  end
  was = cw()
  cw_set(0)
  pin_draw()
  ; the frame that is about to be taken has neither the card nor the line at the top in it
  if scgs(SCG_ASK) == 0
    scd_draw_card()
    scd_pill()
  end
  cw_set(was)
endfn
fn scd_pill
  W = gget(G_W)
  y = toph() + 14
  t = scgs(SCG_WAIT)
  if t != 0
    b = static SCGB
    n = imax((t - tick_real() + 29) / 30, 1)
    m = uw_utoa(b, 0, n)
    s = slice b 0 m
    w = dkw(F_SMALL, AT_SN_WAIT) + 74
    x = (W - w) / 2
    raise(x, y, w, 42, 21, 3)
    rrect(x, y, w, 42, pk(21, th_card(), 256))
    rrect(x + 6, y + 6, 30, 30, pk(15, th_acc(), 256))
    dsc(F_BTN, x + 6, y + 9, s, fit(30, 0xffffff))
    r = dk(F_SMALL, x + 48, y + 11, AT_SN_WAIT, th_ink())
    ret
  end
  k = scgs(SCG_PILL)
  if k == 2
    scg_hint(W / 2, y, AT_SN_NOROOM)
  end
  if k == 1
    w = 74 + 8 + dkw(F_SMALL, AT_SN_PICKED) + 62
    x = (W - w) / 2
    raise(x, y, w, 42, 21, 3)
    rrect(x, y, w, 42, pk(21, th_card(), 256))
    rrect(x + 11, y + 11, 20, 20, pk(6, th_edge(), 256))
    rrect(x + 12, y + 12, 18, 18, pk(5, scgs(SCG_COL), 256))
    b = static SCGB
    scg_hex(b, scgs(SCG_COL))
    s = slice b 0 7
    r = dt(F_BTN, x + 42, y + 10, s, th_ink())
    r = dk(F_SMALL, x + 42 + dtw(F_BTN, s) + 8, y + 11, AT_SN_PICKED, th_muted())
  end
endfn
; an event while the desktop is in use: 1 when it was for the card or for a picture on top
fn scd_event kind:i64 x:i64 y:i64 -> i64
  f = pins(1)
  if f != 0
    gset(G_MX, x)
    gset(G_MY, y)
    if kind == 1
      pin_put(f - 1, x - pins(2), y - pins(3))
    end
    if kind == 3
      pins_set(1, 0)
      pins_set(4, 0)
      gset(G_BTN, 0)
    end
    ret 1
  end
  if kind == 3
    if pins(4) == 0
      ret 0
    end
    pins_set(4, 0)
    k = gget(G_PRESS)
    gset(G_PRESS, 0)
    gset(G_BTN, 0)
    if k == ux_at(x, y)
      if k - UX_SNC u< 5
        scd_press(k - UX_SNC)
      end
      if k - UX_SNF u< 12
        pin_press((k - UX_SNF) / 4, (k - UX_SNF) & 3)
      end
    end
    ret 1
  end
  if kind == 1
    if pins(4) != 0
      gset(G_MX, x)
      gset(G_MY, y)
    end
    ret pins(4)
  end
  if kind == 7
    x = gget(G_MX)
    y = gget(G_MY)
  end
  f = pin_at(x, y)
  c = scd_on(x, y)
  if f + c == 0
    ret 0
  end
  if kind != 2
    ret 1
  end
  tip_away()
  gset(G_MX, x)
  gset(G_MY, y)
  k = ux_at(x, y)
  gset(G_PRESS, k)
  gset(G_BTN, 1)
  pins_set(4, 1)
  if c == 0
    if k == UX_BLOCK
      pins_set(1, f)
      pins_set(2, x - pint(f - 1, 1))
      pins_set(3, y - pint(f - 1, 2))
    end
  end
  ret 1
endfn
fn scd_tick
  if scgs(SCG_CARD) == 0
    if scgs(SCG_TH) != 0
      if scgs(SCG_MODE) + scgs(SCG_ASK) == 0
        pxa_free(scgs(SCG_TH))
        scgs_set(SCG_TH, 0)
      end
    end
    ret
  end
  t = gget(G_TICK)
  if scd_on(gget(G_MX), gget(G_MY)) != 0
    scgs_set(SCG_TILL, imax(scgs(SCG_TILL), t + 90))
  end
  if t > scgs(SCG_TILL)
    scd_close()
  end
endfn
