; apps/share.p: the one way a program gets to see the screen (docs/SHARE.md): a call, a lesson, a recording. Compact P-Type.
; The program asks; NeOS's own sheet asks the person what may be seen, and whether privacy mode covers what is private. A red line lies
; round what is seen for as long as it is, with a button to stop, and Super+Esc stops it from anywhere. The program gets one picture
; for each time it asks for the next, at most SH_W x SH_H, and it is made after the covers of privacy mode are on.
;   share_ask(pid, win, kind)   program pid, in window win, wants to show (0) or record (1) the screen
;   share_state(pid)            state | width << 8 | height << 24 | number of the picture << 40
;   share_next(pid)             the next picture, please
;   share_end(how)              it is over
const SH_ASK 1
const SH_ON 2
const SH_NO 3        ; the person said no
const SH_STOP 4      ; the person stopped it
const SH_LEFT 5      ; the program did, or its window is gone
const SH_W 1280
const SH_H 720
const UX_SHW 3558    ; the whole screen, + window: that one
const UX_SHYES 3574  ; with privacy mode
const UX_SHALL 3575  ; everything
const UX_SHNO 3576
const UX_SHEND 3577
const UX_SHKEEP 3578
const UX_SHOPEN 3579
const UX_SHBODY 3580 ; what lies between them
const SH_PW 560
; 0 state, 1 process, 2 its window, 3 what is seen (0 the screen, else a window), 4 and 5 size of the picture, 6 its number, 7 the next one
; is wanted, 8 when the sheet opened or it began (ms), 9 to show or to record, 10 the sheet that asks before privacy mode goes off,
; 11 frames since it began, 12 when the person last said no
static SSHS 128
static SSHB 3686400

fn shg k:i64 -> i64
  s = static SSHS
  ret s.u64[k]
endfn
fn shs k:i64 v:i64
  s = static SSHS
  s.u64[k] = v
endfn
; 1 when a is b
fn sh_is a:i64 b:i64 -> i64
  if a == b
    ret 1
  end
  ret 0
endfn
fn share_pid -> i64
  ret shg(1)
endfn
fn share_on -> i64
  if shg(0) == SH_ON
    ret 1
  end
  ret 0
endfn
; 1 while the processor has to paint, because the whole screen is seen: what a graphics card paints cannot be read back
fn share_cpu -> i64
  if share_on() * sh_is(shg(3), 0) != 0
    ret 1
  end
  ret 0
endfn
fn share_clear
  b = static SSHB
  n = len(b) / 8
  for i 0 n
    b.u64[i] = 0
  end
endfn
fn share_ask pid:i64 win:i64 kind:i64 -> i64
  if shg(0) == SH_ASK
    ret 0
  end
  if share_on() != 0
    ret 0
  end
  ; only the program the person is using, and not again at once after a no
  if gget(G_FOCUS) != win
    ret 0
  end
  if gget(G_STAGE) != ST_DESK
    ret 0
  end
  if shg(12) != 0
    if mo_real() - shg(12) < 3000
      ret 0
    end
  end
  share_clear()
  for i 0 12
    shs(i, 0)
  end
  shs(1, pid)
  shs(2, win)
  shs(8, mo_real())
  shs(9, kind)
  shs(0, SH_ASK)
  ret 1
endfn
fn share_state pid:i64 -> i64
  if shg(1) != pid
    ret 0
  end
  ret shg(0) | (shg(4) << 8) | (shg(5) << 24) | (shg(6) << 40)
endfn
fn share_next pid:i64 -> i64
  if shg(1) != pid
    ret 0
  end
  shs(7, 1)
  ret share_on()
endfn
fn share_end how:i64
  if shg(0) == 0
    ret
  end
  if shg(0) > SH_ON
    ret
  end
  shs(0, how)
  shs(10, 0)
  if how == SH_NO
    shs(12, mo_real())
  end
  share_clear()
endfn
fn share_begin cover:i64
  if pm_on() != cover
    pm_set(cover)
  end
  shs(8, mo_real())
  shs(11, 0)
  shs(0, SH_ON)
endfn
; privacy mode is about to go off while others see the screen: 1 when the person is asked first
fn share_holds -> i64
  if share_on() == 0
    ret 0
  end
  shs(10, 1)
  shs(8, mo_real())
  ret 1
endfn

; ---------------------------------------------------------------- the picture
; w x h pixels of the screen from x y on, made small enough
fn share_copy x:i64 y:i64 w:i64 h:i64
  fb = static FB
  b = static SSHB
  W = gget(G_W)
  H = gget(G_H)
  x = imax(x, 0)
  y = imax(y, 0)
  w = imin(w, W - x)
  h = imin(h, H - y)
  if w < 2
    ret
  end
  if h < 2
    ret
  end
  tw = w
  th = h
  if tw > SH_W
    th = h * SH_W / w
    tw = SH_W
  end
  if th > SH_H
    tw = tw * SH_H / th
    th = SH_H
  end
  ; an even width: two pixels are one word for the kernel
  tw = imax(tw & 0xfffffe, 2)
  th = imax(th, 1)
  for py 0 th
    y0 = (y + py * h / th) * W + x
    y1 = (y + imin((2 * py + 1) * h / (2 * th), h - 1)) * W + x
    o = py * tw
    if tw == w
      for px 0 tw
        b.u32[o + px] = fb.u32[y0 + px] & 0xffffff
      end
    else
      for px 0 tw
        x0 = px * w / tw
        x1 = imin((2 * px + 1) * w / (2 * tw), w - 1)
        b.u32[o + px] = mix(mix(fb.u32[y0 + x0], fb.u32[y0 + x1], 128), mix(fb.u32[y1 + x0], fb.u32[y1 + x1], 128), 128) & 0xffffff
      end
    end
  end
  shs(4, tw)
  shs(5, th)
  shs(6, (shg(6) + 1) & 0x3fffff)
  shs(7, 0)
endfn
; 1 when a picture is due: one is asked for, the covers are on the screen, and it is the desktop that shows
fn share_due -> i64
  if share_on() == 0
    ret 0
  end
  if shg(7) == 0
    ret 0
  end
  if shg(11) < 2
    ret 0
  end
  if gget(G_STAGE) != ST_DESK
    ret 0
  end
  ret 1
endfn
; before a frame is painted: the window that is seen, by itself, so nothing that lies over it gets into the picture (shell/switch.p)
fn share_win
  if share_on() == 0
    ret
  end
  w = shg(2)
  if wget(w, W_USED) == 0
    share_end(SH_LEFT)
    ret
  end
  w = shg(3)
  if w == 0
    ret
  end
  if wget(w, W_USED) == 0
    share_end(SH_LEFT)
    ret
  end
  if share_due() == 0
    ret
  end
  if wm_dying(w) != 0
    ret
  end
  g = gq_on()
  gq_set(0, 0)
  n = ux_mark()
  gsel = gget(G_SEL)
  xy = th_alone(w)
  share_copy(xy >> 48, (xy >> 32) & 65535, (xy >> 16) & 65535, xy & 65535)
  ux_forget(n)
  gset(G_SEL, gsel)
  gq_set(0, g)
endfn
; after a frame is painted: the whole screen
fn share_frame
  if share_on() == 0
    ret
  end
  if shg(3) == 0
    if share_due() * sh_is(gq_on(), 0) != 0
      share_copy(0, 0, gget(G_W), gget(G_H))
    end
  end
  shs(11, imin(shg(11) + 1, 1000))
endfn

; ---------------------------------------------------------------- what the person sees of it
fn share_line x:i64 y:i64 w:i64 h:i64
  c = 0xd92d3a
  rrect(x, y, w, 3, pk(1, c, 256))
  rrect(x, y + h - 3, w, 3, pk(1, c, 256))
  rrect(x, y + 3, 3, h - 6, pk(1, c, 256))
  rrect(x + w - 3, y + 3, 3, h - 6, pk(1, c, 256))
endfn
fn share_name -> i64
  ret app_tk(wget(shg(2), W_APP))
endfn
fn share_bar
  w = shg(3)
  if w == 0
    share_line(0, 0, gget(G_W), gget(G_H))
  else
    if win_visible(w) != 0
      share_line(mo_px(mo.win_x + w) - 3, mo_px(mo.win_y + w) - 3, mo_px(mo.win_w + w) + 6, mo_px(mo.win_h + w) + 6)
    end
  end
  k = AT_SH_SEES
  if shg(9) != 0
    k = AT_SH_RECS
  end
  k2 = AT_SH_SCREEN
  if w != 0
    k2 = AT_SH_WINDOW
  end
  nw = utw(F_BODY, share_name())
  tw = nw + 6 + dkw(F_BODY, k) + 6 + dkw(F_BODY, k2)
  bw = dkw(F_BTN, AT_SH_STOP) + 32
  pw = 42 + tw + 16 + bw + 8
  x = (gget(G_W) - pw) / 2
  y = bar_foot() + 8
  desk_panel(x, y, pw, 48, 250)
  ux_hit(UX_SHBODY, x, y, pw, 48)
  rrect(x + 18, y + 19, 10, 10, pk(5, 0xd92d3a, 256))
  ink = th_ink()
  cx = x + 42
  cx += t_body(cx, y + 14, share_name(), ink) + 6
  cx += dk(F_BODY, cx, y + 14, k, ink) + 6
  cx += dk(F_BODY, cx, y + 14, k2, ink)
  btn(UX_SHEND, x + pw - bw - 8, y + 8, bw, AT_SH_STOP)
endfn
fn share_veil
  ux_hit(UX_SHBODY, 0, 0, gget(G_W), gget(G_H))
  rrect(0, 0, gget(G_W), gget(G_H), pk(0, 0x140a0e, 120))
endfn
fn share_row k:i64 x:i64 y:i64 w:i64
  on = 0
  if shg(3) == k
    on = 1
  end
  a = 10
  if on != 0
    a = 30
  end
  rrect(x, y, w, 44, pk(10, th_ink(), a))
  if on != 0
    rrect(x + w - 30, y + 14, 16, 16, pk(8, th_acc(), 256))
    rrect(x + w - 25, y + 19, 6, 6, pk(3, 0xffffff, 256))
  else
    rrect(x + w - 30, y + 14, 16, 16, pk(8, th_ink(), 60))
    rrect(x + w - 28, y + 16, 12, 12, pk(6, th_card(), 256))
  end
  if k == 0
    ic(27, x + 14, y + 12, 20, th_ink())
    dk(F_BODY, x + 48, y + 12, AT_SH_SCREEN1, th_ink())
  else
    ap = wget(k, W_APP)
    app_tile(ap, x + 11, y + 9, 26)
    r = t_body(x + 48, y + 12, app_tk(ap), th_ink())
  end
  ux_hit(UX_SHW + k, x, y, w, 44)
  cur_area(x, y, w, 44, CU_HAND)
endfn
fn share_rows -> i64
  n = 1
  for i 1 WMAXW
    if wget(i, W_USED) != 0
      if i != shg(2)
        n += 1
      end
    end
  end
  ret imin(n, 7)
endfn
fn share_sheet
  n = share_rows()
  h = 314 + n * 50
  x = (gget(G_W) - SH_PW) / 2
  y = imax((gget(G_H) - h) / 2, 0)
  share_veil()
  desk_panel(x, y, SH_PW, h, 256)
  ink = th_ink()
  mut = th_muted()
  app_tile(wget(shg(2), W_APP), x + 24, y + 24, 44)
  cx = x + 84
  cx += t_btn(cx, y + 24, share_name(), ink) + 6
  k = AT_SH_WSEE
  if shg(9) != 0
    k = AT_SH_WREC
  end
  dk(F_BTN, cx, y + 24, k, ink)
  dk(F_SMALL, x + 84, y + 48, AT_SH_WHY, mut)
  yy = y + 88
  share_row(0, x + 24, yy, SH_PW - 48)
  yy += 50
  n -= 1
  for i 1 WMAXW
    if n > 0
      if wget(i, W_USED) * (1 - sh_is(i, shg(2))) != 0
        share_row(i, x + 24, yy, SH_PW - 48)
        yy += 50
        n -= 1
      end
    end
  end
  yy += 12
  w = SH_PW - 48
  hot_set(1)
  btn(UX_SHYES, x + 24, yy, w, AT_SH_YES + shg(9))
  dkc(F_SMALL, x + 24, w, yy + 42, AT_SH_YESH, mut)
  btn(UX_SHALL, x + 24, yy + 72, w, AT_SH_ALL + shg(9))
  dkc(F_SMALL, x + 24, w, yy + 112, AT_SH_ALLH, mut)
  btn(UX_SHNO, x + 24, yy + 142, w, AT_SH_NO)
endfn
fn share_sure
  h = 190
  x = (gget(G_W) - SH_PW) / 2
  y = (gget(G_H) - h) / 2
  share_veil()
  desk_panel(x, y, SH_PW, h, 256)
  dk(F_H2, x + 24, y + 22, AT_SH_SURE, th_ink())
  dk(F_BODY, x + 24, y + 62, AT_SH_SUREH, th_muted())
  w = (SH_PW - 60) / 2
  hot_set(1)
  btn(UX_SHKEEP, x + 24, y + 126, w, AT_SH_KEEP)
  btn(UX_SHOPEN, x + 36 + w, y + 126, w, AT_SH_OPEN)
endfn
; over everything of the desktop (shell/ui.p)
fn share_draw
  if gget(G_STAGE) != ST_DESK
    ret
  end
  s = shg(0)
  if s == 0
    ret
  end
  if s > SH_ON
    ret
  end
  if wget(shg(2), W_USED) == 0
    share_end(SH_LEFT)
    ret
  end
  was = cw()
  cw_set(0)
  pmw = pm_cover(0)
  if s == SH_ASK
    share_sheet()
  else
    share_bar()
    if shg(10) != 0
      share_sure()
    end
  end
  pmw = pm_cover(pmw)
  cw_set(was)
endfn

; ---------------------------------------------------------------- what the person does
; a sheet is open and has been long enough to be seen: nothing that was meant for what it covers answers it
fn share_open -> i64
  if shg(0) == SH_ASK
    ret 1
  end
  ret share_on() * shg(10)
endfn
; 1 when a press at control `key` of the screen is not for the desktop or a window: a sheet is open, or it is the bar that says who looks
fn share_mine key:i64 -> i64
  if share_open() != 0
    ret 1
  end
  ret sh_is(imin(imax(key, UX_SHW), UX_SHBODY), key)
endfn
fn share_seen -> i64
  if mo_real() - shg(8) < 400
    ret 0
  end
  ret 1
endfn
fn share_do id:i64
  if share_seen() == 0
    ret
  end
  if id == UX_SHYES
    share_begin(1)
  end
  if id == UX_SHALL
    share_begin(0)
  end
  if id == UX_SHNO
    share_end(SH_NO)
  end
  if id == UX_SHKEEP
    shs(10, 0)
  end
  if id == UX_SHOPEN
    shs(10, 0)
    pm_set(0)
  end
endfn
; a press on one of these; 1 when it was one
fn share_click id:i64 -> i64
  if id < UX_SHW
    ret 0
  end
  if id > UX_SHBODY
    ret 0
  end
  if id < UX_SHYES
    if shg(0) == SH_ASK
      shs(3, id - UX_SHW)
    end
    ret 1
  end
  if id == UX_SHEND
    share_end(SH_STOP)
    ret 1
  end
  if share_open() != 0
    share_do(id)
  end
  ret 1
endfn
; a key; 1 when it is not for anyone else. While a sheet is open no other key does anything
fn share_key c:i64 mods:i64 -> i64
  if c == 27
    if (mods & 1) * share_on() != 0
      share_end(SH_STOP)
      ret 1
    end
  end
  if share_open() == 0
    ret 0
  end
  if c == 27
    if shg(0) == SH_ASK
      share_do(UX_SHNO)
    else
      share_do(UX_SHKEEP)
    end
  end
  if sh_is(c, 13) + sh_is(c, 10) != 0
    if shg(0) == SH_ASK
      share_do(UX_SHYES)
    else
      share_do(UX_SHKEEP)
    end
  end
  ret 1
endfn

; ---------------------------------------------------------------- what an app calls (prog/sdk.p has these for programs outside the kernel)
fn see_ask win:i64 kind:i64 -> i64
  ret share_ask(win, win, kind)
endfn
fn see_state -> i64
  ret share_state(shg(1))
endfn
fn see_next
  r = share_next(shg(1))
endfn
fn see_stop
  share_end(SH_LEFT)
endfn
fn see_rows o:buf off:i64 -> i64
  b = static SSHB
  n = len(o)
  if off + n > len(b)
    ret 0
  end
  for i 0 n
    o[i] = b[off + i]
  end
  ret 1
endfn
