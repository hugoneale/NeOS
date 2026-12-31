; apps/mixer.p: Audio Mixer. The volumes of the sound card and of the sounds NeOS makes, and one switch that silences both.
; The kernel's mixer (kernel/mixer.p) does the work: shell/persist.p hands it the settings on every tick and says which card it found.
const M_SX 0
const M_SW 1

fn mx_click win:i64 hit:i64 x:i64
  v = 0
  if hit == 1
    v = slider_val(as_get(win, M_SX), as_get(win, M_SW), x)
    ss_put(S_VOL, v)
  end
  if hit == 2
    ss_put(S_SYSVOL, slider_val(as_get(win, M_SX), as_get(win, M_SW), x))
  end
  if hit == 3
    ss_put(S_MUTE, 1 - ss_get(S_MUTE))
  end
  if hit == 4
    sys_set(SYS_SNDGO, 1)
  end
endfn

fn mx_row win:i64 id:i64 x:i64 y:i64 w:i64 k:i64
  ink = th_ink()
  edged(x, y, w, 66, 10)
  v = ss_get(S_VOL)
  g = 11
  if id == 2
    v = ss_get(S_SYSVOL)
    g = 15
  end
  ic(g, x + 16, y + 22, 22, pu_ink(PU_VIOLET))
  dk(F_BODY, x + 52, y + 21, k, ink)
  sx = x + 190
  sw = w - 260
  as_set(win, M_SX, sx)
  as_set(win, M_SW, sw)
  slider(id, sx, y + 21, sw, v)
  b = static NB2
  n = uw_itoa(b, 0, v)
  s = slice b 0 n
  dsr(F_BODY, x + w - 20, y + 21, s, th_muted())
endfn

fn mx_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  ink = th_ink()
  mut = th_muted()
  bx = x + 24
  bw = w - 48
  yy = y + TITLEH + 18
  card = sys_get(SYS_SND)
  tile(67, bx, yy, 44, PU_VIOLET)
  k = AT_MX_NONE
  if card == 1
    k = AT_MX_HDA
  end
  if card == 2
    k = AT_MX_AC97
  end
  dk(F_ROWT, bx + 58, yy, k, ink)
  d = AT_MX_NONE2
  if card != 0
    n = sys_get(SYS_SNDN)
    d = AT_MX_QUIET
    if n == 1
      d = AT_MX_ONE
    end
    if n > 1
      d = AT_MX_MANY
    end
  end
  dk(F_SMALL, bx + 58, yy + 26, d, mut)
  tip_area(1, bx, yy, bw, 48)
  yy += 64
  mx_row(win, 1, bx, yy, bw, AT_MX_MAIN)
  mx_row(win, 2, bx, yy + 76, bw, AT_MX_SYS)
  if card == 0
    ux_off(bx, yy, bw, 66, T_W_AUDIO)
    ux_off(bx, yy + 76, bw, 66, T_W_AUDIO)
  end
  yy += 160
  srow(bx, yy, AT_MX_MUTE, AT_MX_MUTE_D)
  toggle(3, bx + bw - 46, yy + 8, ss_get(S_MUTE))
  yy += 62
  btni(4, bx, yy, 210, 11 << 16 | AT_MX_TEST)
  if card == 0
    ux_off(bx + bw - 54, yy - 58, 60, 40, T_W_AUDIO)
    ux_off(bx, yy, 210, 36, T_W_AUDIO)
  else
    if ss_get(S_MUTE) != 0
      ux_off(bx, yy, 210, 36, T_W_MUTED)
    end
  end
endfn
