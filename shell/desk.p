; desk.p: the desktop's four bars and the app drawer. The panels they open are in apps/panels.p.
; Two floating bars, as in the Milestone 2 pictures. Every control registers a hit region (ux.p) and does
; something real; what cannot work yet is dimmed and says why. Compact P-Type (lowered by `p op`).
const UX_HIVE 200
const UX_RES 222
const UX_CTL 223
const UX_WCLOSE 250
const UX_TVB 253
const UX_SHOWD 254
const UX_WMAX 251
const UX_WMIN 252
const PINS 6
const UX_SCR 260
const UX_KEEP 270
const UX_PANELB 274
const UX_DTAB 280
const UX_DFILE 290
; the drawer's row that hands what was typed to the browser
const UX_DWEB 285
; what the drawer hands to the browser: word 0 how many bytes, the text from byte 8 (an address, or words to look for).
; Written in one place, dr_web, when the person presses that row or Enter on it; read once by the browser (shell/deskcalls.p)
static DRWEB 256
const UX_DSET 300
; which tab of the app drawer shows
const G_DTAB 50
; which page of the drawer's grid of apps shows
const G_DPAGE 54
; the dots under the grid, one for each page
const UX_DPG 2600
const BARX 19
static DRF 128
static DRN 64
static DRT 128
const UX_BACK 271
static DKS 32
const UX_NOTE 310
const UX_BELL 320
const UX_NET 321
const UX_BATT 322
const UX_ACCT 323
const UX_GEAR 324
const UX_QACT 325
const UX_VOL 340
const UX_VSL 341
const UX_VMUTE 342
const UX_VMIX 343

fn desk_card x:i64 y:i64 w:i64 h:i64 r:i64
  fb = static FB
  sty(r, th_ink(), 18)
  flat(fb, x, y, w, h)
endfn
fn desk_box x:i64 y:i64 w:i64 h:i64 col:i64 r:i64
  fb = static FB
  sty(r, col, 256)
  flat(fb, x, y, w, h)
endfn
; a sheet of light frosted glass (dark in dark mode)
fn desk_panel x:i64 y:i64 w:i64 h:i64 a:i64
  fb = static FB
  raise(x, y, w, h, 14, 4)
  fxset(FX_STR, 420)
  material(ui_glass(), a, 3, 2, 14)
  fx_rect(x, y, w, h, 14)
  glass(fb, x, y, w, h)
  sheet_depth(x, y, w, h, a)
endfn

; the bars: smoky glass that lets the lava through, with white writing on it. Marble keeps its stone and dark writing
fn bar_ink -> i64
  if th_soda() != 0
    if lk(LK_BAR) < 0
      if ss_get(S_CONTRAST) == 0
        ret th_ink()
      end
    end
  end
  if ss_get(S_THEME) == TH_MARBLE
    if gget(G_STAGE) == ST_DESK
      ret th_ink()
    end
  end
  ret 0xffffff
endfn
fn desk_bar x:i64 y:i64 w:i64 h:i64
  fb = static FB
  tint = lc_tint(0xa8868f)
  a = 150
  if ss_get(S_THEME) == TH_CLEAN
    tint = lc_tint(0x6a4a52)
  end
  ; Soda Fluid: pale frost, about two thirds solid, with dark writing
  if th_soda() != 0
    tint = lc_tint(0xfff6f5)
    a = 176
  end
  ; Soda Fluid at night: the bars are the same dark glass as the windows and menus, a little clearer so the soda glows through
  night = 0
  if ss_get(S_DARK) != 0
    if ss_get(S_THEME) == TH_SODA
      tint = ui_glass()
      a = 172
      night = 1
    end
  end
  ; a grown look tints the bars with its own hue, dark enough for their white writing on any background
  if lk(LK_BAR) >= 0
    tint = lk(LK_BAR)
    a = 215
  end
  if ss_get(S_CONTRAST) != 0
    tint = lc_tint(0x3a1a24)
  end
  raise(x, y, w, h, 14, 3)
  material(tint, a, 3, 2, 14)
  fx_rect(x, y, w, h, 14)
  glass(fb, x, y, w, h)
  ; darker towards the bottom, so the white writing keeps its contrast when bright lava drifts behind it
  if night != 0
    if lk(LK_BAR) < 0
      veil(x, y, w, h, 14, 20 << 40 | 0xffffff)
      ret
    end
  end
  if bar_ink() == 0xffffff
    veil(x, y, w, h, 14, 24 << 40 | 84 << 24 | lc_tint(0x2a0c16))
  else
    veil(x, y, w, h, 14, 60 << 40 | 0xffffff)
  end
endfn
; a text button; hot = filled with the accent
fn desk_btn id:i64 x:i64 y:i64 w:i64 k:i64
  s = static DKS
  hot = s.u64[0]
  s.u64[0] = 0
  if hot == 1
    desk_box(x, y, w, 30, th_acc(), 8)
    utc(F_SMALL, F_SMALL_ASC, x + w / 2, y + 7, k, 0xffffff)
  else
    desk_card(x, y, w, 30, 8)
    utc(F_SMALL, F_SMALL_ASC, x + w / 2, y + 7, k, th_ink())
  end
  ; the pressable area is 32 px even where the button is drawn a little smaller
  ux_hit(id, x, y - 1, w, 32)
endfn
fn desk_hot v:i64
  s = static DKS
  s.u64[0] = v
endfn

; by the clock: light by day, dark by night
fn desk_tick
  if gget(G_TICK) % 6 == 0
    mode_follow()
  end
endfn

; ---------------------------------------------------------------- the top bar: the app and its menus; the Hive and the system's state
const BARY0 10
; the top bar's place: a film may hold it a little above (shell/flow.p)
fn bary -> i64
  ret BARY0 - fl_bar_dy()
endfn
const BARH 48
fn desk_topleft
  fb = static FB
  ink = bar_ink()
  f = gget(G_FOCUS)
  k = T_NEOS
  full = 0
  if f != 0
    k = app_tk(wget(f, W_APP))
    if wget(f, W_MODE) == M_MAX
      if wget(f, W_MIN) == 0
        full = 1
      end
    end
  end
  W = gget(G_W)
  desk_bar(BARX, bary(), W - 2 * BARX, BARH)
  mx = static MX
  brand(BARX + 18, bary() + 7, 0)
  ux_hit(UX_MENUT, BARX, bary(), 72, BARH)
  mx.u64[0] = BARX
  r = t_btn(BARX + 80, bary() + 12, k, ink)
  x = BARX + 80 + utw(F_BTN, k) + 11
  open = gget(G_MENU)
  for m 1 6
    nm = menu_name(m)
    mw = utw(F_BODY, nm) + 24
    mx.u64[m] = x
    if open == m + 1
      rrect(x, bary() + 7, mw, 34, pk(8, ink, 50))
    end
    r = t_body(x + 12, bary() + 12, nm, ink)
    ux_hit(UX_MENUT + m, x, bary() + 4, mw, 40)
    x += mw
  end
  ; the virtual screens show once a second one is in use: Window > Next screen, or Super+Ctrl with an arrow
  now = wm_screen_now()
  many = now
  count = scr_count()
  for n 1 count
    many += wm_screen_used(n)
  end
  if many != 0
    x += 10
    for n 0 count
      bx = x + n * 34
      if n == now
        rrect(bx + 3, bary() + 10, 26, 28, pk(8, ink, 235))
        v = dnum(F_SMALL, bx + 12, bary() + 15, n + 1, 0x4a2a34)
      else
        rrect(bx + 3, bary() + 10, 26, 28, pk(8, ink, 40))
        v = dnum(F_SMALL, bx + 12, bary() + 15, n + 1, ink)
        if wm_screen_used(n) != 0
          rrect(bx + 12, bary() + 41, 8, 3, pk(1, ink, 235))
        end
        ux_hit(UX_SCR + n, bx, bary() + 8, 32, 34)
      end
    end
    x += count * 34 + 4
  end
  ; a full-screen window has no title bar of its own: its buttons are here
  if full == 1
    rrect(x, bary() + 6, 150, 36, pk(10, th_card(), 200))
    draw_winbtns(fb, x, bary() + 5, 140)
    ux_hit(UX_WMIN, x + 10, bary() + 7, 42, 34)
    ux_hit(UX_WMAX, x + 56, bary() + 7, 42, 34)
    ux_hit(UX_WCLOSE, x + 100, bary() + 7, 40, 34)
  end
endfn

; one round place of the right-hand row, 40 px wide, lit while what it opens is open
fn bar_spot id:i64 cx:i64 on:i64
  if on != 0
    rrect(cx - 18, bary() + 6, 36, 36, pk(10, bar_ink(), 56))
  end
  ux_hit(id, cx - 20, bary() + 4, 40, 40)
endfn

; what needs the person now, in the order in which it is urgent: 0 when there is no i-th thing. The bell shows these, nothing is
; stored: a line goes when its cause is gone. Kind 8 is a reminder, an alarm or a timer that is due while its app is closed
; (shell/due.p): its words are shown on the desktop alone, never before somebody is signed in. Kind 9 is a screenshot that was
; just saved, or could not be (shell/shot.p)
const NOTE_N 10
fn note_kind k:i64 -> i64
  if k == 8
    if gget(G_STAGE) == ST_DESK
      if due_count() != 0
        ret 1
      end
    end
    ret 0
  end
  if k == 0
    if agx_pending() != 0
      ret 1
    end
  end
  if k == 1
    if dv_state() == DV_COMPARE
      ret 1
    end
  end
  if k == 2
    if dv_offer() != 0
      ret 1
    end
  end
  ; something did not get onto the drive (SYS_SAVE, shell/persist.p): because it is full (3), or for another reason (4)
  sv = sys_get(SYS_SAVE)
  if k == 3
    if sv & 4 != 0
      ret 1
    end
  end
  if k == 4
    if sv != 0
      if sv & 4 == 0
        ret 1
      end
    end
  end
  ; a start that was asked to put the files back from the snapshot says what came of it, until the note is clicked
  if k == 7
    if sys_get(SYS_SNAPBACK) != 0
      ret 1
    end
  end
  if sys_get(SYS_OK) != 0
    if k == 5
      ; said already, and more to the point, by "The drive is full"
      if sv & 4 == 0
        if sys_get(SYS_DISK) > 0
          if sys_get(SYS_DISKFREE) * 20 < sys_get(SYS_DISK)
            ret 1
          end
        end
      end
    end
    if k == 6
      if sys_get(SYS_RAMUSED) * 10 > sys_get(SYS_RAM) * 9
        ret 1
      end
    end
  end
  ; a screenshot was just saved, or could not be (shell/shot.p)
  if k == 9
    if shot_note() != 0
      ret 1
    end
  end
  ret 0
endfn
fn note_count -> i64
  n = 0
  for k 0 NOTE_N
    n += note_kind(k)
  end
  ret n
endfn
; the lines under a note's first: what it means for the person and what to do. 0 when the first line says it all
fn note_more k:i64 -> i64
  if k == 3
    ret 2
  end
  if k == 4
    ret 1
  end
  if k == 8
    ret 1
  end
  if k == 7
    ret 1
  end
  ret 0
endfn
fn note_h k:i64 -> i64
  ret 48 + note_more(k) * 18
endfn
fn note_open k:i64
  gset(G_MENU, 0)
  if k == 8
    due_open()
    ret
  end
  if k == 9
    shot_show()
    ret
  end
  if k == 3
    ; where the drive's room is, and what takes it
    id = wm_find(A_DISK)
    if id == 0
      id = wm_open(A_DISK)
    else
      wm_restore(id)
    end
    ret
  end
  if k == 7
    sys_set(SYS_SNAPBACK, 0)
    ret
  end
  a = A_RES
  if k == 0
    a = A_HIVE
  end
  if k == 1
    a = A_DEV
  end
  if k == 2
    a = A_DEV
  end
  if pn_shown(a) == 0
    pn_toggle(a)
  end
endfn
static DUE_T 96
fn desk_notes
  if gget(G_MENU) != 9
    ret
  end
  n = note_count()
  h = 56
  for k 0 NOTE_N
    if note_kind(k) != 0
      h += note_h(k) + 8
    end
  end
  if n == 0
    h += 56
  end
  x = gget(G_W) - BARX - 360
  y = TOPH + 6
  desk_panel(x, y, 360, h, 240)
  ux_hit(UX_BLOCK, x, y, 360, h)
  dk(F_BTN, x + 18, y + 16, AT_NT_TITLE, th_ink())
  yy = y + 48
  if n == 0
    dk(F_SMALL, x + 18, yy + 8, AT_NT_NONE, th_muted())
  end
  for k 0 NOTE_N
    if note_kind(k) != 0
      hu = PU_ROSE
      if k > 0
        hu = PU_BLUE
      end
      if k > 2
        hu = PU_ROSE
      end
      if k > 4
        hu = PU_AMBER
      end
      if k == 7
        hu = PU_BLUE
      end
      ch = note_h(k)
      pn_card(x + 10, yy, 340, ch, hu)
      if k == 8
        ; the reminder's own words, then whose it is and how many more wait
        db = static DUE_T
        dn = due_first(db)
        ds = slice db 0 dn
        dtf(F_SMALL, x + 24, yy + 15, ds, fit(300, th_ink()))
        da = dk(F_SMALL, x + 24, yy + 33, AT_DUE_R + due_first_kind() - 1, th_muted())
        if due_count() > 1
          da += dk(F_SMALL, x + 24 + da, yy + 33, AT_DUE_MORE, th_muted())
          dnum(F_SMALL, x + 24 + da, yy + 33, due_count() - 1, th_muted())
        end
      else
        t = AT_NT_0 + k
        if k == 7
          if sys_get(SYS_SNAPBACK) < 0
            t = AT_NT_7N
          end
          dk(F_SMALL, x + 24, yy + 33, AT_NT_7H, th_muted())
        end
        if k == 9
          t = shot_text()
        end
        dk(F_SMALL, x + 24, yy + 15, t, th_ink())
      end
      if k == 3
        t = AT_NT_3F
        if sys_get(SYS_SAVE) & 2 != 0
          t = AT_NT_3S
        end
        dk(F_SMALL, x + 24, yy + 33, t, th_muted())
        t = AT_NT_3H
        if sys_get(SYS_SAVEHELD) != 0
          t = AT_NT_3P
        end
        dk(F_SMALL, x + 24, yy + 51, t, th_muted())
      end
      if k == 4
        dk(F_SMALL, x + 24, yy + 33, AT_NT_4H, th_muted())
      end
      ux_hit(UX_NOTE + k, x + 10, yy, 340, ch)
      yy += ch + 8
    end
  end
endfn

fn bar_bell x:i64 y:i64 col:i64
  ic_at(x, y, 22, col)
  ic_l(6, 16, 6, 10)
  ic_l(6, 10, 9, 6)
  ic_l(9, 6, 15, 6)
  ic_l(15, 6, 18, 10)
  ic_l(18, 10, 18, 16)
  ic_l(4, 17, 20, 17)
  ic_l(12, 4, 12, 5)
  ic_l(11, 20, 13, 20)
endfn
fn bar_bolt x:i64 y:i64 col:i64
  ic_at(x, y, 16, col)
  ic_l(14, 4, 8, 13)
  ic_l(8, 13, 16, 12)
  ic_l(16, 12, 10, 21)
endfn

; the speaker: no arcs when silent, a stroke through it when muted
fn bar_speaker x:i64 y:i64 col:i64
  ic_at(x, y, 22, col)
  ic_l(4, 9, 8, 9)
  ic_l(8, 9, 13, 5)
  ic_l(13, 5, 13, 19)
  ic_l(13, 19, 8, 15)
  ic_l(8, 15, 4, 15)
  ic_l(4, 15, 4, 9)
  if ss_get(S_MUTE) != 0
    ic_l(16, 9, 21, 15)
    ic_l(21, 9, 16, 15)
    ret
  end
  v = ss_get(S_VOL)
  if v > 0
    ic_l(16, 9, 17, 12)
    ic_l(17, 12, 16, 15)
  end
  if v > 50
    ic_l(19, 7, 21, 12)
    ic_l(21, 12, 19, 17)
  end
endfn

; what the speaker opens: the volume, silence, and the way to the Audio Mixer
fn vol_x -> i64
  ret gget(G_W) - BARX - 300
endfn
fn desk_vol
  x = vol_x()
  y = TOPH + 6
  desk_panel(x, y, 300, 206, 240)
  ux_hit(UX_BLOCK, x, y, 300, 206)
  was = cw()
  cw_set(0)
  ink = th_ink()
  v = ss_get(S_VOL)
  dk(F_BTN, x + 18, y + 16, AT_MX_MAIN, ink)
  s = static DRN
  n = put_pct(s, v)
  sl = slice s 0 n
  dt(F_BTN, x + 282 - dtw(F_BTN, sl), y + 16, sl, ink)
  slider(UX_VSL, x + 24, y + 48, 252, v)
  sep(x + 18, y + 90, 264)
  dk(F_BODY, x + 18, y + 106, AT_MX_MUTE, ink)
  toggle(UX_VMUTE, x + 236, y + 104, ss_get(S_MUTE))
  if sys_get(SYS_SND) == 0
    ux_off(x + 14, y + 42, 272, 34, T_W_AUDIO)
    ux_off(x + 230, y + 98, 58, 38, T_W_AUDIO)
  end
  btni(UX_VMIX, x + 18, y + 152, 264, 11 << 16 | AT_VOL_MIX)
  cw_set(was)
endfn
fn put_pct s:buf v:i64 -> i64
  n = 0
  if v > 99
    s[n] = 49
    n += 1
    v -= 100
    s[n] = 48
    n += 1
  else
    if v > 9
      s[n] = 48 + v / 10
      n += 1
    end
  end
  s[n] = 48 + v % 10
  s[n + 1] = 37
  ret n + 2
endfn
; 1 when the press was on the volume panel and it stays open
fn vol_click id:i64 x:i64 -> i64
  if id == UX_VSL
    ss_put(S_VOL, slider_val(vol_x() + 24, 252, x))
    ret 1
  end
  if id == UX_VMUTE
    set_flip(S_MUTE)
    ret 1
  end
  if id == UX_VMIX
    gset(G_MENU, 0)
    launch(A_MIX)
    ret 1
  end
  ret 0
endfn

; the right half: the Hive, the account, VEGA, power supply, network, volume, messages, power
fn desk_topright
  ink = bar_ink()
  fb = static FB
  W = gget(G_W)
  cy = bary() + BARH / 2
  om = gget(G_MENU)
  r0 = W - BARX
  mx = static MX
  mx.u64[6] = r0 - 260
  ; One row of line icons, all 22 px in the bar's ink and 38 px apart, from the right: power, the account, a hairline, then
  ; messages, sound, network and the quick settings. The Hive's pill stands at the left end, where it can grow.
  ; A battery stands left of the quick settings only where one is read (docs/DESIGN.md: numbers are measured or not shown)
  dim = mix(ink, th_card(), 130)
  on = 0
  if om == 7
    on = 1
  end
  cx = r0 - 32
  bar_spot(UX_MENUT + 6, cx, on)
  ic(18, cx - 11, cy - 11, 22, ink)
  ; the account: its first letter on a violet disc
  cx = r0 - 72
  bar_spot(UX_ACCT, cx, 0)
  rrect(cx - 14, cy - 14, 28, 28, pk(14, pu_tint(PU_VIOLET), 256))
  un = static NB
  if gget(G_NAMELEN) == 0
    ; nobody gave a name: N, as on the sign-in screen
    un[0] = 78
  end
  if un[0] != 0
    un = static DRN
    nm = static NB
    un[0] = nm[0]
    if un[0] >= 97
      if un[0] <= 122
        un[0] = un[0] - 32
      end
    end
    s = slice un 0 1
    lw = dtw(F_SMALL, s)
    dt(F_SMALL, cx - lw / 2, cy - 10, s, pu_ink(PU_VIOLET))
  end
  rrect(r0 - 98, cy - 11, 1, 22, pk(0, ink, 50))
  ; messages
  on = 0
  if om == 9
    on = 1
  end
  cx = r0 - 124
  bar_spot(UX_BELL, cx, on)
  bar_bell(cx - 11, cy - 11, ink)
  if note_count() != 0
    rrect(cx + 3, cy - 12, 9, 9, pk(4, th_acc(), 256))
  end
  ; the volume
  on = 0
  if om == 10
    on = 1
  end
  cx = r0 - 162
  bar_spot(UX_VOL, cx, on)
  col = ink
  if sys_get(SYS_SND) == 0
    col = dim
  end
  bar_speaker(cx - 11, cy - 11, col)
  ; the network: paler while nothing is connected
  cx = r0 - 200
  bar_spot(UX_NET, cx, 0)
  col = ink
  if clamp(gget(G_NET), 0, 3) == 0
    col = dim
  end
  ic(10, cx - 11, cy - 12, 22, col)
  ; quick settings: two sliders. It stood in the taskbar as four signal bars
  cx = r0 - 238
  bar_spot(UX_CTL, cx, pn_shown(A_CTL))
  ic_at(cx - 11, cy - 11, 22, ink)
  ic_l(4, 8, 20, 8)
  ic_l(4, 16, 20, 16)
  ic_dot(9, 8, 5)
  ic_dot(15, 16, 5)
  ; the battery, only where one is read: filled as far as it is charged, red when nearly empty, the bolt while on mains
  bx = 0
  bst = sys_get(SYS_BATST)
  if bst & 16 != 0
    bx = 38
    cx = r0 - 276
    bar_spot(UX_BATT, cx, 0)
    back = mix(ink, th_card(), 200)
    rrect(cx - 13, cy - 7, 24, 14, pk(4, ink, 256))
    rrect(cx - 11, cy - 5, 20, 10, pk(2, back, 256))
    rrect(cx + 12, cy - 3, 2, 6, pk(1, ink, 230))
    bp = clamp(sys_get(SYS_BATT), 0, 100)
    bw = (bp * 18 + 50) / 100
    col = ink
    if bp <= 15
      if bst & 10 == 0
        col = 0xe0566a
      end
    end
    if bw > 0
      rrect(cx - 10, cy - 4, bw, 8, pk(1, col, 256))
    end
    if bst & 10 != 0
      ; the bolt is pale where it lies on the charge
      col = back
      if bw < 10
        col = ink
      end
      bar_bolt(cx - 9, cy - 8, col)
    end
  end
  ; the Hive: one button for the agents and VEGA. Beside its name a word only when there is something to say,
  ; and filled with the accent only when an agent waits for an answer
  hw = hive_word()
  st = 0
  if hw == 1
    st = T_HIVE_ON
  end
  if hw == 2
    st = T_HIVE_ASK1
  end
  if hw == 3
    st = T_HIVE_OFF
  end
  pw = utw(F_BODY, T_HIVE) + 50
  if st != 0
    pw += utw(F_BODY, st) + 8
  end
  px = r0 - 268 - bx - pw
  al = 128
  if pn_shown(A_HIVE) != 0
    al = 220
  end
  hk = 0x2a1016
  hc = 0x7b5bd6
  if hw == 2
    rrect(px, cy - 15, pw, 30, pk(15, th_acc(), 256))
    hk = 0xffffff
    hc = 0xffffff
  else
    if ss_get(S_DARK) != 0
      ; on dark glass the pill is a lighter pane of the same glass, with pale writing
      al = al / 5
      hk = th_ink()
      hc = th_muted()
    end
    rrect(px, cy - 15, pw, 30, pk(15, 0xffffff, al))
    rrect(px, cy - 15, pw, 30, pk(15, 0xffffff, 20))
    if hw == 3
      if ss_get(S_DARK) == 0
        hc = 0x8a5a66
      end
    end
  end
  ; a hexagon, one cell of the hive, in place of the robot
  ic_at(px + 10, cy - 9, 18, hc)
  ic_l(12, 3, 20, 8)
  ic_l(20, 8, 20, 16)
  ic_l(20, 16, 12, 21)
  ic_l(12, 21, 4, 16)
  ic_l(4, 16, 4, 8)
  ic_l(4, 8, 12, 3)
  r = t_body(px + 34, cy - 12, T_HIVE, hk)
  if st != 0
    sk = hk
    if hw != 2
      if ss_get(S_DARK) == 0
        sk = 0x664850
      end
    end
    r = t_body(px + 42 + utw(F_BODY, T_HIVE), cy - 12, st, sk)
  end
  ux_hit(UX_HIVE, px, cy - 18, pw, 36)
endfn

; ---------------------------------------------------------------- the bottom bar: pinned apps, search, system
; its side margin: as in the picture on a wide screen, less on a small one
fn dock_mx -> i64
  ret clamp((gget(G_W) - 1240) / 7, 10, 100)
endfn
; pinned: Files, Browser, Terminal, Settings, Editor, VEGA
fn desk_bottom
  fb = static FB
  ink = bar_ink()
  mut = th_muted()
  W = gget(G_W)
  H = gget(G_H)
  y = H - TASKBAND + 3 + fl_bar_dy()
  mx0 = dock_mx()
  desk_bar(mx0, y, W - 2 * mx0, 58)
  mxp = gget(G_MX)
  myp = gget(G_MY)
  f = gget(G_FOCUS)
  for i 0 PINS
    a = i + 1
    ix = mx0 + 13 + i * 55
    id = wm_find(a)
    if id != 0
      ; running: a light frame, stronger round the one in front
      al = 50
      if id == f
        al = 120
      end
      rrect(ix - 4, y + 6, 46, 46, pk(12, 0xffffff, al))
    end
    app_tile(a, ix, y + 10, 38)
    ux_hit(UX_DOCK + a, ix - 6, y + 4, 50, 50)
    if myp >= y
      if mxp >= ix - 6
        if mxp < ix + 44
          if ov(0) != OV_PEEK
            dock_tip(ix + 19, y, app_tk(a))
          end
        end
      end
    end
  end
  gx = mx0 + 13 + PINS * 55
  ; Task View: two sheets, one behind the other
  tvx = gx + 66
  if ov(0) == OV_TASK
    rrect(tvx - 4, y + 9, 40, 40, pk(10, ink, 56))
  end
  rrect(tvx + 8, y + 18, 20, 15, pk(3, ink, 130))
  rrect(tvx + 3, y + 24, 20, 15, pk(3, ink, 250))
  ux_hit(UX_TVB, tvx - 4, y + 8, 40, 42)
  ; the last sliver of the bar shows the desktop
  rrect(W - mx0 - 16, y + 9, 1, 40, pk(0, ink, 120))
  ux_hit(UX_SHOWD, W - mx0 - 33, y + 9, 32, 40)
  rrect(gx + 1, y + 11, 1, 36, pk(0, ink, 90))
  ; every app: the same drawer as the search field
  for i 0 9
    rrect(gx + 22 + i % 3 * 10, y + 16 + i / 3 * 10, 6, 6, pk(3, ink, 250))
  end
  ux_hit(UX_START, gx + 14, y + 8, 42, 42)
  ; search
  sx = sb_x()
  bw = sb_w()
  drawer = gget(G_START)
  if drawer != 0
    halo(sx, y + 9, bw, 40, (20 << 16) | 9, (170 << 24) | 0xe8f0ff)
    grad(sx - 2, y + 7, bw + 4, 44, (22 << 16) | 256, (0xffb4bc << 24) | 0xa8cbff)
  end
  rrect(sx, y + 9, bw, 40, pk(20, th_card(), 236))
  rrect(sx, y + 9, bw, 40, pk(20, th_ink(), 30))
  ic(19, sx + 14, y + 19, 20, mut)
  ql = gget(G_QLEN)
  if ql == 0
    if drawer != 0
      rrect(sx + 42, y + 18, 2, 22, pk(0, th_ink(), 256))
    end
    k = T_SEARCH
    if utw(F_BODY, k) > bw - 60
      ; a small screen: the short form
      k = T_M_SEARCH
    end
    r = t_body(sx + 46, y + 17, k, mut)
  else
    q = static QB
    s = slice q 0 ql
    v = dtf(F_BODY, sx + 46, y + 17, s, fit(bw - 70, th_ink()))
    rrect(sx + 48 + v, y + 18, 2, 22, pk(0, th_ink(), 256))
  end
  ux_hit(UX_SEARCH, sx, y + 9, bw, 40)
  cur_area(sx, y + 9, bw, 40, CU_TEXT)
  ; the clock
  cn = clock_str()
  b = static TBC
  sl = slice b 0 cn
  cwid = tbuf_w(F_ROWT, sl)
  rx = W - mx0 - 42
  udyn(F_ROWT, rx - cwid, y + 14 + F_ROWT_ASC, sl, ink)
  ux_hit(UX_CLOCK, rx - cwid - 8, y + 9, cwid + 18, 40)
  ; load and memory at a glance: the line is the processor, the wash under it the memory
  lx = rx - 90 - 122
  if pn_shown(A_RES) != 0
    rrect(lx - 8, y + 5, 134, 48, pk(10, ink, 56))
  end
  r = utx(F_TINY, F_TINY_ASC, lx, y + 9, T_LOAD, ink)
  mx1 = lx + 118 - utw(F_TINY, T_MEM)
  if sys_get(SYS_OK) != 0
    ; with their numbers, in percent
    r = dnum(F_TINY, lx + utw(F_TINY, T_LOAD) + 5, y + 9, clamp(sys_get(SYS_LOAD), 0, 100), ink)
    mx1 -= 20
    r = dnum(F_TINY, lx + 102, y + 9, clamp(sys_get(SYS_RAMUSED) * 100 / imax(sys_get(SYS_RAM), 1), 0, 99), ink)
  end
  r = utx(F_TINY, F_TINY_ASC, mx1, y + 9, T_MEM, ink)
  if sys_get(SYS_OK) != 0
    mem = sys_get(SYS_RAMUSED) * 20 / imax(sys_get(SYS_RAM), 1)
    rrect(lx, y + 50 - mem, 118, mem + 1, pk(0, ink, 60))
  end
  bar_curve(lx, y + 30, (118 << 16) | 20)
  ux_hit(UX_RES, lx - 8, y + 5, 134, 48)
  ; settings
  gx = lx - 32
  sh = 0
  if wm_find(A_SET) != 0
    sh = 1
  end
  if sh != 0
    rrect(gx - 18, y + 11, 36, 36, pk(10, ink, 56))
  end
  ic(app_glyph(A_SET), gx - 13, y + 16, 26, ink)
  ux_hit(UX_GEAR, gx - 20, y + 9, 40, 40)
endfn

; the processor's last minute as a white line; flat while nothing measures
fn bar_curve x:i64 y:i64 wh:i64
  ink = bar_ink()
  w = wh >> 16
  h = wh & 65535
  if sys_get(SYS_OK) == 0
    rrect(x, y + h - 3, w, 2, pk(1, ink, 200))
    ret
  end
  pn_line(x, y, wh, 0, ink)
endfn

; the name of a pinned app, above it
fn dock_tip cx:i64 y:i64 k:i64
  lw = utw(F_SMALL, k) + 24
  lx = imax(cx - lw / 2, 4)
  rrect(lx, y - 36, lw, 28, pk(8, 0x240a10, 225))
  utc(F_SMALL, F_SMALL_ASC, lx + lw / 2, y - 30, k, 0xffffff)
endfn

; ---------------------------------------------------------------- the app drawer, above the search field
; what each tab holds: 0 all, 1 apps, 2 files, 3 settings, 4 web: what was typed goes to the browser
fn dr_web
  q = static QB
  d = static DRWEB
  n = imin(gget(G_QLEN), 120)
  for i 0 n
    d[8 + i] = q[i]
  end
  d.u64[0] = n
  gset(G_START, 0)
  gset(G_QLEN, 0)
  launch(2)
endfn
fn sp_x -> i64
  ; a little right of the middle, as in the picture, where there is room
  sp = (gget(G_W) - SP_W) / 2
  ret sp + clamp((gget(G_W) - 1400) / 8, 0, 60)
endfn
fn sp_y -> i64
  ret gget(G_H) - TASKBAND - SP_H - 4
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

; the files the drawer shows, into DRF: those that match, or the ones used last; at most mx, returns how many
fn dr_files mx:i64 -> i64
  f = static DRF
  nb = static DRN
  bin = files_path(AT_P_BIN)
  ql = gget(G_QLEN)
  n = 0
  for i 2 VMAXINO
    ok = 0
    if vfs_kind(i) == VKIND_FILE
      ok = 1
      if ql != 0
        nl = vfs_name(i, nb)
        s = slice nb 0 nl
        ok = dr_has(s)
      else
        ; without a search only what is the user's own
        ok = vfs_is_under(i, files_path(AT_P_HOME))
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

fn dr_set_has i:i64 -> i64
  if gget(G_QLEN) == 0
    ret 1
  end
  b = static ATB
  n = atext(AT_ST_SYSTEM + i)
  s = slice b 0 n
  ret dr_has(s)
endfn

fn dr_open_file ino:i64
  gset(G_START, 0)
  gset(G_QLEN, 0)
  ; an app that claims the file's ending opens it; a program by what is in it is looked at, never run (Program Check)
  a = file_app(ino)
  if a == A_EDIT
    if file_is_prog(ino) != 0
      a = A_CHECK
    end
  end
  app_open_file(a, ino)
endfn

; Enter: the first thing on the list
fn dr_go
  ql = gget(G_QLEN)
  tab = gget(G_DTAB)
  if tab == 4
    if ql != 0
      dr_web()
    else
      launch(2)
    end
    ret
  end
  if tab < 2
    for a 1 NAPPS
      if app_has(a) != 0
        if app_matches(a, ql) != 0
          launch(a)
          ret
        end
      end
    end
  end
  if tab != 1
    if tab != 2
      for i 0 9
        if dr_set_has(i) != 0
          settings_open(i)
          ret
        end
      end
    end
    if tab != 3
      if dr_files(1) != 0
        f = static DRF
        dr_open_file(f.u64[0])
        ret
      end
    end
  end
  ; nothing on this machine has that name: Enter stops here. What was typed may be a question for VEGA or a file's name, and it
  ; leaves the machine only when the person says so: by the web row, or on the Web tab (rule 7)
endfn

; a row of results: the first one is what Enter opens
fn dr_row id:i64 x:i64 y:i64 first:i64
  if first == 0
    rrect(x, y, 580, 44, pk(8, th_acc(), 40))
    rrect(x, y + 10, 3, 24, pk(1, th_acc(), 256))
  end
  ux_hit(id, x, y, 580, 44)
endfn

; small pictures of the four files the drawer shows, 116 x 104, kept until another file takes the place.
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

; a file as a small sheet of lined paper with its first lines on it, or a picture as itself
fn dr_file i:i64 x:i64 y:i64
  f = static DRF
  ino = f.u64[i]
  nb = static DRN
  fx_rect(x, y, 116, 104, 8)
  fb = static FB
  glass_shadow(fb, 3, 8, 50)
  k = file_kind(ino)
  done = 0
  if k == 2
    if thumb_make(i, ino) != 0
      done = thumb_draw(i, x, y)
    end
    if done == 0
      rrect(x, y, 116, 104, pk(8, hue_pale(PU_ROSE), 256))
      ic(8, x + 40, y + 34, 36, hue_deep(PU_ROSE))
    end
  else
    rrect(x, y, 116, 104, pk(8, 0xfdf6e0, 256))
    for ln 0 4
      rrect(x + 8, y + 26 + ln * 19, 100, 1, pk(0, 0xd8c08a, 120))
    end
    tb = static DRT
    n = afs_read(ino, 0, tb, 120)
    a = 0
    for ln 0 4
      e = a
      while e < n
        if tb[e] == 10
          break
        end
        e += 1
      end
      m = imin(e - a, 40)
      if m > 0
        s = slice tb a m
        dtf(F_TINY, x + 8, y + 9 + ln * 19, s, fit(100, 0x3a2a20))
      end
      a = imin(e + 1, n)
    end
  end
  nl = vfs_name(ino, nb)
  s = slice nb 0 nl
  tw = imin(dtw(F_SMALL, s), 124)
  dtf(F_SMALL, x + (116 - tw) / 2, y + 109, s, fit(126, th_ink()))
  ux_hit(UX_DFILE + i, x, y, 116, 128)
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

; does app a stand in the grid of the drawer's tab (the first tab has four favourites above it)
fn dr_in_grid a:i64 tab:i64 -> i64
  if app_has(a) == 0
    ret 0
  end
  if tab == 0
    if a == A_VEGA
      ret 0
    end
    if a == 2
      ret 0
    end
    if a == A_TERM
      ret 0
    end
    if a == A_FILES
      ret 0
    end
  end
  ret 1
endfn

; how many apps one page of the grid holds: six in a row, three rows under the favourites, four without them
fn dr_per tab:i64 -> i64
  if tab == 0
    ret 18
  end
  ret 24
endfn

; how many pages the grid has
fn dr_pages tab:i64 -> i64
  n = 0
  for a 1 NAPPS
    n += dr_in_grid(a, tab)
  end
  per = dr_per(tab)
  ret imax((n + per - 1) / per, 1)
endfn

; another page of the grid: d is -1 or 1 (the arrow keys while nothing is typed)
fn dr_turn d:i64
  if gget(G_QLEN) != 0
    ret
  end
  tab = gget(G_DTAB)
  if tab >= 2
    ret
  end
  gset(G_DPAGE, clamp(gget(G_DPAGE) + d, 0, dr_pages(tab) - 1))
endfn

fn dr_app a:i64 x:i64 y:i64
  app_tile(a, x + 27, y, 44)
  utc(F_TINY, F_TINY_ASC, x + 49, y + 51, app_short(a), th_ink())
  ux_hit(UX_PIN + a, x + 1, y - 6, 97, 80)
endfn

fn draw_start fb:buf
  ink = th_ink()
  mut = th_muted()
  x = sp_x()
  y = sp_y() + mo_px(mo.st_oy)
  desk_panel(x, y, SP_W, SP_H, 240)
  ux_hit(UX_BLOCK, x, y, SP_W, SP_H)
  ql = gget(G_QLEN)
  tab = gget(G_DTAB)
  bx = x + 24
  r = utx(F_ROWT, F_ROWT_ASC, bx, y + 14, T_DRAWER, ink)
  k = AT_DR_SUB
  if ql != 0
    k = AT_DR_SUB2
  end
  dk(F_SMALL, bx, y + 39, k, mut)
  tx = x + SP_W - 20 - 340
  rrect(tx, y + 20, 340, 36, pk(18, ink, 26))
  for i 0 5
    if i == tab
      rrect(tx + i * 68 + 2, y + 22, 64, 32, pk(16, th_card(), 250))
    end
    dkc(F_BODY, tx + i * 68, 68, y + 28, AT_DR_T0 + i, ink)
    ux_hit(UX_DTAB + i, tx + i * 68, y + 20, 68, 36)
  end
  rrect(x + 1, y + 73, SP_W - 2, 1, pk(0, th_line(), 256))
  top = y + 86
  grid = 0
  if ql == 0
    if tab < 2
      grid = 1
    end
  end
  if grid != 0
    gy = top
    if tab == 0
      r = t_btn(bx, top, T_PINNED, ink)
      for i 0 4
        a = A_VEGA
        if i == 1
          a = 2
        end
        if i == 2
          a = A_TERM
        end
        if i == 3
          a = A_FILES
        end
        cx = bx + i * 148
        lifted(cx, top + 30, 136, 90, 10)
        rrect(cx + 1, top + 31, 134, 88, pk(9, th_card(), 170))
        app_tile(a, cx + 45, top + 40, 46)
        utc(F_SMALL, F_SMALL_ASC, cx + 68, top + 94, app_short(a), ink)
        ux_hit(UX_PIN + a, cx, top + 30, 136, 90)
      end
      gy = top + 134
    end
    r = t_btn(bx, gy, T_ALLAPPS, ink)
    ; a page of them; more apps than that stand on further pages, one dot for each
    per = dr_per(tab)
    pages = dr_pages(tab)
    pg = clamp(gget(G_DPAGE), 0, pages - 1)
    n = 0
    for a 1 NAPPS
      if dr_in_grid(a, tab) != 0
        if n / per == pg
          m = n - pg * per
          dr_app(a, bx - 6 + m % 6 * 99, gy + 32 + m / 6 * 90)
        end
        n += 1
      end
    end
    if pages > 1
      dx = bx + 291 - pages * 9
      for i 0 pages
        al = 70
        if i == pg
          al = 256
        end
        rrect(dx + i * 18 + 5, y + SP_H - 22, 8, 8, pk(4, ink, al))
        ux_hit(UX_DPG + i, dx + i * 18, y + SP_H - 28, 18, 20)
      end
    end
  else
    n = 0
    if tab < 2
      for a 1 NAPPS
        if app_has(a) * app_matches(a, ql) != 0
          if n < 9
            iy = top + n * 48
            dr_row(UX_PIN + a, bx, iy, n)
            app_tile(a, bx + 12, iy + 6, 32)
            r = t_body(bx + 60, iy + 12, app_tk(a), ink)
            n += 1
          end
        end
      end
    end
    want = 0
    if tab == 0
      want = 1
    end
    if tab == 3
      want = 1
    end
    if want != 0
      for i 0 9
        if dr_set_has(i) != 0
          if n < 9
            iy = top + n * 48
            dr_row(UX_DSET + i, bx, iy, n)
            ic(set_glyph(i), bx + 16, iy + 10, 24, hue_deep(PU_BLUE))
            dk(F_BODY, bx + 60, iy + 12, AT_ST_SYSTEM + i, ink)
            dkr(F_TINY, bx + 566, iy + 15, AT_DR_INSET, mut)
            n += 1
          end
        end
      end
    end
    if tab == 2
      n = dr_files(9)
      f = static DRF
      nb = static DRN
      for i 0 n
        iy = top + i * 48
        dr_row(UX_DFILE + i, bx, iy, i)
        ino = f.u64[i]
        ic(5, bx + 16, iy + 10, 24, hue_deep(PU_AMBER))
        nl = vfs_name(ino, nb)
        s = slice nb 0 nl
        dtf(F_BODY, bx + 60, iy + 12, s, fit(300, ink))
        pl = vfs_name(vfs_parent(ino), nb)
        s = slice nb 0 pl
        dsr(F_TINY, bx + 566, iy + 15, s, mut)
      end
    end
    ; the web: what was typed goes to the browser, as an address or as words to look for
    want = 0
    if tab == 0
      want = 1
    end
    if tab == 4
      want = 1
    end
    if want != 0
      if n < 9
        iy = top + n * 48
        if ql != 0
          ; marked as what Enter opens only on the Web tab, because only there it is
          if tab == 4
            dr_row(UX_DWEB, bx, iy, n)
          else
            dr_row(UX_DWEB, bx, iy, 1)
          end
          app_tile(2, bx + 12, iy + 6, 32)
          r = t_body(bx + 60, iy + 12, T_WEBQ, ink)
          qb = static QB
          s = slice qb 0 ql
          dtf(F_BODY, bx + 68 + utw(F_BODY, T_WEBQ), iy + 12, s, fit(300, th_acc()))
        else
          dr_row(UX_PIN + 2, bx, iy, n)
          app_tile(2, bx + 12, iy + 6, 32)
          r = t_body(bx + 60, iy + 12, app_tk(2), ink)
        end
        n += 1
      end
    end
    if n == 0
      k = AT_DR_NONE
      if tab != 2
        if dr_files(4) != 0
          k = AT_DR_NOAPP
        end
      end
      dk(F_BODY, bx, top + 12, k, mut)
    end
  end
  ; the right column: files, and what the power button also offers
  rx = x + 646
  rrect(rx - 19, y + 74, 1, SP_H - 88, pk(0, th_line(), 256))
  if tab != 2
    dk(F_BTN, rx, top, AT_DR_RECENT, ink)
    n = dr_files(4)
    for i 0 n
      dr_file(i, rx + i % 2 * 132, top + 30 + i / 2 * 141)
    end
    if n == 0
      dk(F_SMALL, rx, top + 34, AT_DR_NOFILE, mut)
    end
  end
  qy = y + 404
  rrect(rx, qy, 248, 1, pk(0, th_line(), 256))
  dk(F_BTN, rx, qy + 10, AT_DR_QUICK, ink)
  for i 0 3
    cx = rx + 39 + i * 85
    hu = PU_AMBER
    g = 21
    if i == 1
      hu = PU_GREEN
      g = 51
    end
    if i == 2
      hu = PU_ROSE
      g = 18
    end
    tile(g, cx - 19, qy + 42, 38, hu)
    utc(F_SMALL, F_SMALL_ASC, cx, qy + 86, T_M_LOCK + i, ink)
    ux_hit(UX_QACT + i, cx - 40, qy + 36, 80, 72)
  end
endfn

; a look on trial: keep it, or it goes back by itself (apps/look.p)
fn desk_trial
  left = lk_trial()
  if left == 0
    ret
  end
  x = (gget(G_W) - 520) / 2
  y = TOPH + 12
  desk_panel(x, y, 520, 56, 240)
  ux_hit(UX_BLOCK, x, y, 520, 56)
  a = dk(F_SMALL, x + 20, y + 19, AT_PN_TRIAL, th_ink())
  b = dnum(F_SMALL, x + 20 + a, y + 19, left, th_ink())
  dk(F_SMALL, x + 20 + a + b, y + 19, AT_PN_TSEC, th_ink())
  desk_hot(1)
  desk_btn(UX_KEEP, x + 316, y + 13, 90, T_KEEP)
  desk_btn(UX_BACK, x + 414, y + 13, 90, T_UNDO)
endfn

; ---------------------------------------------------------------- what the controls do
; a click on a shell control; 1 if it was one of ours. Called before anything else on the desktop.
fn desk_click id:i64 x:i64 y:i64 -> i64
  if id == UX_KEEP
    r = lk_keep()
    ret 1
  end
  if id == UX_BACK
    r = lk_undo()
    ret 1
  end
  if id == UX_HIVE
    pn_toggle(A_HIVE)
    ret 1
  end
  a = id - UX_AGENT
  if a >= 0
    if a < 5
      pn_toggle(A_HIVE)
      ret 1
    end
  end
  if id == UX_CTL
    pn_toggle(A_CTL)
    ret 1
  end
  if id == UX_BELL
    gset(G_START, 0)
    gset(G_MENU, 9)
    ret 1
  end
  if id == UX_VOL
    gset(G_START, 0)
    gset(G_MENU, 10)
    ret 1
  end
  if id == UX_NET
    settings_open(2)
    ret 1
  end
  if id == UX_BATT
    settings_open(0)
    ret 1
  end
  if id == UX_ACCT
    settings_open(7)
    ret 1
  end
  if id == UX_GEAR
    launch(A_SET)
    ret 1
  end
  a = id - UX_QACT
  if a >= 0
    if a < 3
      gset(G_START, 0)
      menu_do(6, a)
      ret 1
    end
  end
  if id == UX_RES
    pn_toggle(A_RES)
    ret 1
  end
  a = id - UX_SCR
  if a >= 0
    if a < scr_count()
      wm_screen(a)
      ret 1
    end
  end
  a = id - UX_PANELB
  if a >= 0
    if a < 4
      if a == 0
        pn_toggle(A_VEGA)
      else
        pn_toggle(A_JEPA + a - 1)
      end
      ret 1
    end
  end
  if gget(G_START) != 0
    if id == UX_DWEB
      dr_web()
      ret 1
    end
    a = id - UX_DTAB
    if a >= 0
      if a < 5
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
    a = id - UX_DFILE
    if a >= 0
      if a < 9
        fl = static DRF
        dr_open_file(fl.u64[a])
        ret 1
      end
    end
    a = id - UX_DSET
    if a >= 0
      if a < 9
        gset(G_START, 0)
        settings_open(a)
        ret 1
      end
    end
  end
  if id == UX_TVB
    tv_toggle()
    ret 1
  end
  if id == UX_SHOWD
    show_desktop()
    ret 1
  end
  f = gget(G_FOCUS)
  if id == UX_WCLOSE
    wm_close(f)
    ret 1
  end
  if id == UX_WMAX
    wm_toggle_max(f)
    ret 1
  end
  if id == UX_WMIN
    wm_minimise(f)
    ret 1
  end
  ret 0
endfn
