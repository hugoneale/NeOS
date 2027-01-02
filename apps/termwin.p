; apps/termwin.p (compact P-Type): the window of the Terminal: its two parts side by side, its tabs and the page of styles. What is said and
; typed in a part is apps/terminal.p, the colours and sizes are apps/termlook.p
const TNH_GRIP 3
const TNH_X 4        ; closes the left part, 5 the right one
const TNH_STYLE 10   ; the two buttons in the title bar send these too (shell/tabrow.p)
const TNH_SPLIT 11
const TNH_CLASSIC 12
const TNH_VIEW 20
const TNH_SIZE 22
const TNH_SEE 23
const TNH_CUR 24
const TNH_CARD 30
const TNH_CHANGE 50
const TNH_SAVE 51
const TNH_DEL 52
const TNH_BACK 53
const TNH_HUE 54
const TNH_SW 60
const TNH_PAGE 999
const TN_HEAD 28
; the part that has the keys
fn tn_at win:i64 -> i64
  ret win + as_get(win, TN_ACT) * 16
endfn
fn tn_left win:i64 w:i64 -> i64
  if as_get(win, TN_ON) == 0
    ret w
  end
  ret clamp(w * as_get(win, TN_POS) / 1000, imin(220, w / 2), imax(w - 220, w / 2))
endfn

; ---------------------------------------------------------------- one Terminal as bytes: how many, its cells, what is typed, its history, its lines
const TN_FIX 1824
fn tn_put win:i64 o:buf at:i64 -> i64
  a = at + 8
  for k 0 18
    o.u64[a / 8 + k] = tq_get(win, k)
  end
  a += 144
  in = static ATIN
  for i 0 128
    o[a + i] = in[win * 128 + i]
  end
  a += 128
  h = static THIST
  for i 0 1536
    o[a + i] = h[win * 1536 + i]
  end
  a += 1536
  l = static TLINES
  cnt = tq_get(win, T_CNT)
  from = imax(cnt - TROWS, 0)
  for i from cnt
    b = (win * TROWS + i % TROWS) * TERM_STRIDE
    n = l[b + 1]
    o[a] = l[b]
    o[a + 1] = n
    o[a + 2] = l[b + TL_PATH]
    o[a + 3] = l[b + TL_END]
    a += 4
    for q 0 n
      o[a + q] = l[b + 2 + q]
    end
    a += n
  end
  a = (a + 7) / 8 * 8
  o.u64[at / 8] = a - at
  ret a
endfn
; and back; where the next one begins, 0 when it is not one
fn tn_take win:i64 s:buf at:i64 -> i64
  if at + TN_FIX > len(s)
    ret 0
  end
  end_ = s.u64[at / 8]
  if end_ < TN_FIX - 8
    ret 0
  end
  if end_ > len(s) - at
    ret 0
  end
  end_ += at
  a = at + 8
  for k 0 18
    tq_set(win, k, s.u64[a / 8 + k])
  end
  tq_set(win, T_ILEN, clamp(tq_get(win, T_ILEN), 0, 120))
  tq_set(win, T_HN, imax(tq_get(win, T_HN), 0))
  if tk_drove() != 0
    if tq_get(win, T_CWD) == 0
      tq_set(win, T_CWD, files_path(AT_P_HOME))
    end
  end
  a += 144
  in = static ATIN
  for i 0 128
    in[win * 128 + i] = s[a + i]
  end
  a += 128
  h = static THIST
  for i 0 1536
    h[win * 1536 + i] = s[a + i]
  end
  a += 1536
  l = static TLINES
  cnt = imax(tq_get(win, T_CNT), 0)
  from = imax(cnt - TROWS, 0)
  for i from cnt
    b = (win * TROWS + i % TROWS) * TERM_STRIDE
    l[b] = 0
    l[b + 1] = 0
    if a + 4 <= end_
      n = imin(s[a + 1], TCOLS)
      if a + 4 + n <= end_
        l[b] = s[a]
        l[b + 1] = n
        l[b + TL_PATH] = imin(s[a + 2], n)
        l[b + TL_END] = s[a + 3]
        a += 4
        for q 0 n
          l[b + 2 + q] = s[a + q]
        end
        a += n
      end
    end
  end
  tq_set(win, T_CNT, cnt)
  ret end_
endfn
; the right part becomes the left one, through this
static TNB 24576

; ---------------------------------------------------------------- two parts
fn tn_split win:i64
  if as_get(win, TN_ON) != 0
    tn_close(win, 1)
    ret
  end
  term_new(win + 16)
  tq_set(win + 16, T_CNT, 0)
  tq_set(win + 16, T_CWD, tq_get(win, T_CWD))
  as_set(win, TN_ON, 1)
  as_set(win, TN_ACT, 1)
  as_set(win, TN_POS, 500)
endfn
; part k leaves, the other has the window to itself
fn tn_close win:i64 k:i64
  if as_get(win, TN_ON) == 0
    ret
  end
  if k == 0
    b = static TNB
    n = tn_put(win + 16, b, 0)
    s = slice b 0 n
    n = tn_take(win, s, 0)
  end
  term_new(win + 16)
  as_set(win, TN_ON, 0)
  as_set(win, TN_ACT, 0)
endfn

; ---------------------------------------------------------------- its tabs (apps/tabs.p)
fn term_pack win:i64 o:buf -> i64
  if len(o) < 39000
    ret 0 - 1
  end
  o.u64[0] = 1
  o.u64[1] = as_get(win, TN_ON)
  o.u64[2] = as_get(win, TN_ACT)
  o.u64[3] = as_get(win, TN_POS)
  at = tn_put(win, o, 32)
  if as_get(win, TN_ON) != 0
    at = tn_put(win + 16, o, at)
  end
  ret at
endfn
fn term_unpack win:i64 s:buf
  term_clean(win)
  if len(s) < 32 + TN_FIX
    ret
  end
  at = tn_take(win, s, 32)
  if at == 0
    term_new(win)
    ret
  end
  if s.u64[1] == 1
    if tn_take(win + 16, s, at) != 0
      as_set(win, TN_ON, 1)
      as_set(win, TN_ACT, s.u64[2] & 1)
      as_set(win, TN_POS, clamp(s.u64[3], 100, 900))
    end
  end
endfn
; what is kept after a restart (apps/tabs.p): all of it. What it waited for, the compiler or the transfer drive, does not go on
fn term_keep win:i64 b:buf -> i64
  b.u64[5 + T_PC] = 0
  b.u64[5 + T_XF] = 0
  k = term_part2(b)
  if k != 0
    b.u64[k + T_PC] = 0
    b.u64[k + T_XF] = 0
  end
  ret len(b)
endfn
; where the cells of the second part begin, in words, 0 when there is none
fn term_part2 b:buf -> i64
  if b.u64[1] != 1
    ret 0
  end
  k = 4 + b.u64[4] / 8 + 1
  if (k + 18) * 8 > len(b)
    ret 0
  end
  ret k
endfn
fn term_file b:buf k:i64 -> i64
  if k == 0
    ret 5 + T_CWD
  end
  if k == 1
    i = term_part2(b)
    if i != 0
      ret i + T_CWD
    end
  end
  ret 0 - 1
endfn
; an empty tab stays in the folder of the one before it
fn term_fresh win:i64
  d = tq_get(tn_at(win), T_CWD)
  term_clean(win)
  if d > 0
    as_set(win, T_CWD, d)
  end
endfn
fn tn_name win:i64 o:buf at:i64 -> i64
  n = crumb_name(tq_get(win, T_CWD))
  if n < 0
    b = static ATB
    n = atext(0 - 1 - n)
    for i 0 n
      o[at + i] = b[i]
    end
    ret at + n
  end
  t = static FTMP
  for i 0 n
    o[at + i] = t[i]
  end
  ret at + n
endfn
fn term_tabname win:i64 o:buf -> i64
  n = tn_name(win, o, 0)
  if as_get(win, TN_ON) != 0
    o[n] = 32
    o[n + 1] = 43
    o[n + 2] = 32
    n = tn_name(win + 16, o, n + 3)
  end
  o[n] = 0
  n += 1
  b = static TKN
  m = vfs_path(tq_get(tn_at(win), T_CWD), b)
  for i 0 m
    o[n + i] = b[i]
  end
  ret n + m
endfn
; a tab that does not show may wait for the compiler, the transfer drive or a job of its own (wait, every, timer): then it is fetched for a moment, hears the answer and goes back,
; with a green or a red point on it. 1 when one was
static TNW 8
fn tn_behind win:i64 -> i64
  c = static TNW
  c.u64[0] = c.u64[0] + 1
  if c.u64[0] % 3 != 0
    ret 0
  end
  cur = tk_cur(win)
  if cur < 0
    ret 0
  end
  b = static TKS
  for s 0 32
    if s != cur
      n = tk_rec(win, s, 1) - 8
      if n >= 32 + TN_FIX
        a = (tk_rec(win, s, 0) + 8) / 8
        wait = b.u64[a + 5 + T_PC] + b.u64[a + 5 + T_XF] + nsh_due(b.u64[a + 5 + T_JB])
        if b.u64[a + 1] == 1
          k = a + 4 + b.u64[a + 4] / 8
          wait += b.u64[k + 1 + T_PC] + b.u64[k + 1 + T_XF] + nsh_due(b.u64[k + 1 + T_JB])
        end
        if wait != 0
          if tabs_out(win) == 0
            ret 0
          end
          tabs_in(win, s)
          was = tq_get(win, T_CNT) + tq_get(win + 16, T_CNT)
          ok = tn_done(win) * tn_done(win + 16)
          done = 0
          if tq_get(win, T_PC) + tq_get(win, T_XF) + tq_get(win + 16, T_PC) + tq_get(win + 16, T_XF) == 0
            done = 1
          end
          if done != 0
            o = static TKB
            m = term_tabname(win, o)
            t = slice o 0 m
            f = 32
            if ok == 0
              f = 64
            end
            tk_say(win, s, f, t)
          end
          r = tabs_out(win)
          tabs_in(win, cur)
          ret 1
        end
      end
    end
  end
  ret 0
endfn
; one part hears what it waits for; 0 when that was an error
fn tn_done win:i64 -> i64
  at = tq_get(win, T_CNT)
  term_tick(win)
  cnt = tq_get(win, T_CNT)
  l = static TLINES
  for i at cnt
    if l[(win * TROWS + i % TROWS) * TERM_STRIDE] == 2
      ret 0
    end
  end
  ret 1
endfn
; the tab in slot s comes in beside this one: its Terminal on the right (side 1) or on the left
fn tn_join win:i64
  v = as_get(win, TN_JOIN) - 1
  if v < 0
    ret
  end
  s = v >> 1
  cur = tk_cur(win)
  ok = 1
  if s == cur
    ok = 0
  end
  if cur < 0
    ok = 0
  end
  if as_get(win, TN_ON) != 0
    ok = 0
  end
  if ok == 0
    as_set(win, TN_JOIN, 0)
    ret
  end
  n = tk_rec(win, s, 1) - 8
  if n < 32 + TN_FIX
    ; its bytes are still on their way
    ret
  end
  as_set(win, TN_JOIN, 0)
  b = static TKS
  a = tk_rec(win, s, 0) + 8
  if b.u64[a / 8 + 1] != 0
    ; it has two parts of its own
    ret
  end
  t = slice b a n
  if v & 1 == 0
    c = static TNB
    m = tn_put(win, c, 0)
    u = slice c 0 m
    m = tn_take(win + 16, u, 0)
    m = tn_take(win, t, 32)
  else
    m = tn_take(win + 16, t, 32)
  end
  as_set(win, TN_ON, 1)
  as_set(win, TN_ACT, v & 1)
  as_set(win, TN_POS, 500)
  tk_free(win, s)
  tk_gone(win, s)
endfn
; the desktop's word that slot s is to stand beside what shows (shell/tabhand.p), t: 1 on the right; 7 and 8 are the title bar's buttons
fn term_tab win:i64 op:i64 s:i64 t:i64
  if op == 7
    term_click(win, TNH_SPLIT, 0, 0)
    ret
  end
  if op == 8
    term_click(win, TNH_STYLE, 0, 0)
    ret
  end
  if op == 9
    as_set(win, TN_JOIN, (s << 1 | (t & 1)) + 1)
    tn_join(win)
    ret
  end
  tabs_ev(win, op, s, t)
  tn_join(win)
endfn

; ---------------------------------------------------------------- what is pressed
fn term_ticks win:i64
  tms_sync()
  term_tick(win)
  if as_get(win, TN_ON) != 0
    term_tick(win + 16)
  end
  tn_join(win)
  r = tn_behind(win)
endfn
fn term_keys win:i64 c:i64 mods:i64
  if as_get(win, TN_POP) != 0
    if c == 27
      as_set(win, TN_POP, as_get(win, TN_POP) - 1)
      ret
    end
  end
  if mods & 15 == 12
    if c | 32 == 100
      tn_split(win)
      ret
    end
  end
  if mods & 15 == 2
    if as_get(win, TN_ON) != 0
      if either(c, 200, 201) != 0
        as_set(win, TN_ACT, c - 200)
        ret
      end
    end
  end
  nsh_key(tn_at(win), c, mods)
endfn
; a style of one's own to change: the one in use when it is one, else a copy
fn tn_change win:i64
  s = tms(TMS_STYLE)
  if s < TMS_OWN
    for k 0 9
      tms_own_put(TMS_DRAFT, k, tms_col(s, k))
    end
    tms_put(TMS_STYLE, TMS_DRAFT)
  end
  as_set(win, TN_POP, 2)
  tms_put(TMS_SWATCH, 0)
  tms_split(tmc(0))
endfn
fn term_click win:i64 hit_:i64 x:i64 y:i64
  id = hit_ & 4095
  ph = hit_ >> 12
  if id == TNH_GRIP
    as_set(win, TN_GRIP, either(ph, 1, 2))
    w = as_get(win, TN_WW)
    if w > 0
      as_set(win, TN_POS, clamp((x - as_get(win, TN_WX)) * 1000 / w, 100, 900))
    end
    ret
  end
  if either(id, 1, 2) != 0
    if ph == 1
      as_set(win, TN_POP, 0)
      as_set(win, TN_ACT, (id - 1) & as_get(win, TN_ON))
    end
    term_press(win + (id - 1) * 16, hit_, x, y)
    ret
  end
  if either(id, TNH_X, TNH_X + 1) != 0
    tn_close(win, id - TNH_X)
  end
  if id == TNH_STYLE
    v = 1
    if as_get(win, TN_POP) != 0
      v = 0
    end
    as_set(win, TN_POP, v)
  end
  if id == TNH_SPLIT
    tn_split(win)
  end
  if id == TNH_CLASSIC
    tms_put(TMS_CLASSIC, 1 - tms(TMS_CLASSIC))
  end
  if id - TNH_VIEW u< 2
    tms_put(TMS_CLASSIC, id - TNH_VIEW)
  end
  v = slider_val(as_get(win, TN_PX), imax(as_get(win, TN_PW), 1), x)
  if id == TNH_SIZE
    tms_put(TMS_SIZE, (v * 3 + 50) / 100)
  end
  if id == TNH_SEE
    tms_put(TMS_SEE, v * 40 / 100)
  end
  if id - TNH_CUR u< 3
    tms_put(TMS_CUR + tms(TMS_CLASSIC), id - TNH_CUR)
  end
  if id - TNH_CARD u< TMS_N
    if tms_has(id - TNH_CARD) != 0
      tms_put(TMS_STYLE, id - TNH_CARD)
    end
  end
  if id == TNH_CHANGE
    tn_change(win)
  end
  if id == TNH_BACK
    as_set(win, TN_POP, 1)
  end
  if id == TNH_SAVE
    s = tms_free()
    if s >= 0
      for k 0 9
        tms_own_put(s, k, tmc(k))
      end
      tms_own_put(TMS_DRAFT, 0, 0 - 1)
      tms_put(TMS_STYLE, s)
      as_set(win, TN_POP, 1)
    end
  end
  if id == TNH_DEL
    s = tms(TMS_STYLE)
    if s >= TMS_OWN
      tms_put(TMS_STYLE, 0)
      tms_own_put(s, 0, 0 - 1)
      as_set(win, TN_POP, 1)
    end
  end
  if tms(TMS_STYLE) < TMS_OWN
    ret
  end
  if id - TNH_SW u< 9
    tms_put(TMS_SWATCH, id - TNH_SW)
    tms_split(tmc(id - TNH_SW))
  end
  if id - TNH_HUE u< 3
    if id == TNH_HUE
      tms_put(TMS_H, v * 359 / 100)
    end
    if id == TNH_HUE + 1
      tms_put(TMS_S, v)
    end
    if id == TNH_HUE + 2
      tms_put(TMS_L, v)
    end
    tms_own_put(tms(TMS_STYLE), tms(TMS_SWATCH), tms_hsl(tms(TMS_H), tms(TMS_S), tms(TMS_L)))
  end
endfn

; ---------------------------------------------------------------- the page of styles
; a style as it will look: a command, a folder, an answer and the line that is typed
fn tn_mini s:i64 x:i64 y:i64 w:i64 h:i64
  rrect(x, y, w, h, pk(7, th_edge(), 256))
  rrect(x + 1, y + 1, w - 2, h - 2, pk(6, tms_col(s, TC_BG), 256))
  if tms(TMS_CLASSIC) != 0
    dk(F_TERM13, x + 8, y + 5, AT_TST_M0, tms_col(s, TC_CMD))
    dk(F_TERM13, x + 31, y + 5, AT_TST_M4, tms_col(s, TC_INK))
    dk(F_TERM13, x + 8, y + 22, AT_TST_M1, tms_col(s, TC_DIR))
    dk(F_TERM13, x + 8, y + 39, AT_TST_M0, tms_col(s, TC_CMD))
    rrect(x + 32, y + 41, 7, 14, pk(0, tms_col(s, TC_INK), 256))
    ret
  end
  rrect(x + 5, y + 5, w - 10, 16, pk(4, tms_col(s, TC_BAR), 256))
  dk(F_TERM13, x + 11, y + 4, AT_TST_M2, tms_col(s, TC_CMD))
  dk(F_TERM13, x + 11, y + 22, AT_TST_M1, tms_col(s, TC_DIR))
  rrect(x + 5, y + 41, w - 10, 17, pk(4, tms_col(s, TC_ACC), 256))
  rrect(x + 6, y + 42, w - 12, 15, pk(3, tms_col(s, TC_FLD), 256))
  dk(F_TERM13, x + 11, y + 40, AT_TST_M3, tms_col(s, TC_CMD))
endfn
fn tn_num v:i64 x:i64 y:i64
  o = static TONE
  n = uw_utoa(o, 0, v)
  s = slice o 0 n
  dt(F_BODY, x - dtw(F_BODY, s), y, s, th_muted())
endfn
fn tn_page win:i64 x:i64 y:i64 w:i64 h:i64
  pw = imin(w - 24, 524)
  n = 0
  for s 0 TMS_N
    n += tms_has(s)
  end
  cols = 4
  if pw < 440
    cols = 2
  end
  rows = (n + cols - 1) / cols
  ch = 96
  fix = 18 + 46 + 24 + 3 * 42 + 10 + 36 + 16
  if fix + rows * (ch + 6) > h - 16
    ; no room for the pictures: names with a dot of the colour, three side by side
    ch = 34
    cols = imin(cols, 3)
    rows = (n + cols - 1) / cols
  end
  two = 0
  if as_get(win, TN_POP) == 2
    two = 1
  end
  ph = fix + rows * (ch + 6)
  if two != 0
    ph = 18 + 46 + 3 * 46 + 8 + 3 * 42 + 34 + 36 + 16
  end
  px = x + w - pw - 12
  py = y + 8
  for i 0 4
    rrect(px - 2 - i * 3, py + 2 - i, pw + 4 + i * 6, ph + 2 + i * 4, pk(16 + i * 2, 0x30121a, 10))
  end
  rrect(px - 1, py - 1, pw + 2, ph + 2, pk(15, th_edge(), 256))
  rrect(px, py, pw, ph, pk(14, th_card(), 256))
  hit(TNH_PAGE, px, py, pw, ph)
  cur_area(px, py, pw, ph, CU_ARROW)
  ix = px + 18
  iw = pw - 36
  cy = py + 14
  sx = ix + 112
  sw = iw - 112 - 50
  if two != 0
    dk(F_ROWT, ix, cy + 4, AT_TST_CHANGE, th_ink())
    cy += 48
    cw3 = iw / 3
    for k 0 9
      bx = ix + k % 3 * cw3
      by = cy + k / 3 * 46
      if k == tms(TMS_SWATCH)
        rrect(bx, by, cw3 - 6, 40, pk(9, th_ink(), 20))
      end
      rrect(bx + 7, by + 7, 26, 26, pk(13, th_ink(), 90))
      rrect(bx + 8, by + 8, 24, 24, pk(12, tmc(k), 256))
      ab = static ATB
      m = atext(AT_TST_W0 + k)
      t = slice ab 0 m
      dtf(F_SMALL, bx + 42, by + 10, t, fit(cw3 - 50, th_ink()))
      hit(TNH_SW + k, bx, by, cw3 - 6, 40)
    end
    cy += 3 * 46 + 8
    as_set(win, TN_PX, sx)
    as_set(win, TN_PW, sw)
    for k 0 3
      dk(F_BTN, ix, cy + 1, AT_TST_HUE0 + k, th_ink())
      v = tms(TMS_H + k)
      if k == 0
        v = v * 100 / 359
      end
      slider(TNH_HUE + k, sx, cy, sw, v)
      tn_num(tms(TMS_H + k), ix + iw, cy + 1)
      cy += 42
    end
    ; words that are hard to read are said to be so; the three grounds are no words
    k = tms(TMS_SWATCH)
    poor = 0
    if either(k, TC_BG, TC_FLD) + either(k, TC_BAR, TC_BAR) == 0
      if tms_read(tmc(k), tmc(TC_BG)) < 45
        poor = 1
      end
    end
    if k == TC_BG
      if tms_read(tmc(TC_INK), tmc(TC_BG)) < 45
        poor = 1
      end
    end
    if poor != 0
      dk(F_SMALL, ix, cy + 2, AT_TST_POOR, pu_ink(PU_ROSE))
    end
    cy += 34
    bw = (iw - 10) / 2
    hot_set(1)
    btn(TNH_BACK, ix, cy, bw, AT_TST_BACK)
    tn_keep(win, ix + bw + 10, cy, bw)
    ret
  end
  segw = imin(104, (iw - 140) / 2)
  dk(F_ROWT, ix, cy + 5, AT_TST_TITLE, th_ink())
  segs(TNH_VIEW, ix + iw - segw * 2, cy, 2 << 32 | segw, AT_TST_NEW << 8 | tms(TMS_CLASSIC))
  cy += 50
  dk(F_SMALL, ix, cy, AT_TST_COLOURS, th_muted())
  cy += 24
  gw = (iw - (cols - 1) * 8) / cols
  i = 0
  ab = static ATB
  for s 0 TMS_N
    if tms_has(s) != 0
      bx = ix + i % cols * (gw + 8)
      by = cy + i / cols * (ch + 6)
      on = 0
      if s == tms(TMS_STYLE)
        on = 1
      end
      if ch > 40
        if on != 0
          rrect(bx - 3, by - 3, gw + 6, 70, pk(10, th_acc(), 256))
          rrect(bx - 1, by - 1, gw + 2, 66, pk(8, th_card(), 256))
        end
        tn_mini(s, bx, by, gw, 64)
        m = atext(AT_TST_S0 + s)
        t = slice ab 0 m
        dtf(F_SMALL, bx + 2, by + 69, t, fit(gw - 4, th_ink()))
      else
        if on != 0
          rrect(bx, by, gw, ch, pk(8, th_acc(), 256))
          rrect(bx + 2, by + 2, gw - 4, ch - 4, pk(6, th_card(), 256))
        else
          edged(bx, by, gw, ch, 8)
        end
        rrect(bx + 8, by + 8, 18, 18, pk(5, th_edge(), 256))
        rrect(bx + 9, by + 9, 16, 16, pk(4, tms_col(s, TC_BG), 256))
        rrect(bx + 13, by + 15, 8, 3, pk(1, tms_col(s, TC_INK), 256))
        m = atext(AT_TST_S0 + s)
        t = slice ab 0 m
        dtf(F_SMALL, bx + 32, by + 7, t, fit(gw - 38, th_ink()))
      end
      hit(TNH_CARD + s, bx, by, gw, ch)
      i += 1
    end
  end
  cy += rows * (ch + 6) + 4
  as_set(win, TN_PX, sx)
  as_set(win, TN_PW, sw)
  dk(F_BTN, ix, cy + 1, AT_TST_SIZE, th_ink())
  slider(TNH_SIZE, sx, cy, sw, tms(TMS_SIZE) * 100 / 3)
  tn_num(tms_px(), ix + iw, cy + 1)
  cy += 42
  dk(F_BTN, ix, cy + 1, AT_TST_SEE, th_ink())
  slider(TNH_SEE, sx, cy, sw, tms(TMS_SEE) * 100 / 40)
  tn_num(tms(TMS_SEE), ix + iw, cy + 1)
  cy += 42
  dk(F_BTN, ix, cy + 8, AT_TST_CURSOR, th_ink())
  segw = (iw - 112) / 3
  segs(TNH_CUR, sx, cy, 3 << 32 | segw, AT_TST_CU0 << 8 | tms_cursor())
  cy += 48
  s = tms(TMS_STYLE)
  if s < TMS_OWN
    btn(TNH_CHANGE, ix, cy, iw, AT_TST_CHANGE)
    ret
  end
  bw = (iw - 10) / 2
  btn(TNH_CHANGE, ix, cy, bw, AT_TST_CHANGE)
  tn_keep(win, ix + bw + 10, cy, bw)
endfn
; the button that keeps the colours that were changed, or throws a kept style away
fn tn_keep win:i64 x:i64 y:i64 w:i64
  if tms(TMS_STYLE) == TMS_DRAFT
    if tms_free() >= 0
      btn(TNH_SAVE, x, y, w, AT_TST_SAVE)
    else
      ab = static ATB
      m = atext(AT_TST_FULL)
      t = slice ab 0 m
      dtf(F_SMALL, x, y + 9, t, fit(w, th_muted()))
    end
    ret
  end
  btn(TNH_DEL, x, y, w, AT_TST_DEL)
endfn

; ---------------------------------------------------------------- the window
fn tn_head win:i64 x:i64 y:i64 w:i64 k:i64
  ; the part in use has a line of the accent over it and its name in full ink; the other one is paler
  on = 0
  if as_get(win, TN_ACT) == k
    on = 1
  end
  c = tmc(TC_MUT)
  if on != 0
    c = tmc(TC_INK)
    rrect(x, y, w, TN_HEAD, pk(0, tmc(TC_ACC), 26))
    rrect(x, y, w, 2, pk(0, tmc(TC_ACC), 256))
  else
    rrect(x, y, w, TN_HEAD, pk(0, tmc(TC_INK), 12))
  end
  o = static TOUT
  n = imin(tn_name(win + k * 16, o, 0), 120)
  s = slice o 0 n
  ic(3, x + 14, y + 7, 14, c)
  dtf(F_SMALL, x + 36, y + 4, s, fit(imax(w - 76, 1), c))
  ic(54, x + w - 26, y + 8, 12, c)
  hit(TNH_X + k, x + w - 34, y + 1, 28, TN_HEAD - 2)
endfn
fn term_draw win:i64 x:i64 y:i64 w:i64 h:i64
  v = tms_paper()
  if as_get(win, TN_PAPER) != v
    as_set(win, TN_PAPER, v)
    tk_paper(win, v)
  end
  if v == 0
    appcard(x, y, w, h)
  end
  y += TITLEH
  h -= TITLEH
  if as_get(win, TN_ON) == 0
    term_part_draw(win, x, y, w, h)
  else
    l = tn_left(win, w)
    as_set(win, TN_WW, w)
    as_set(win, TN_WX, x)
    hh = h - TN_HEAD
    term_part_draw(win, x, y + TN_HEAD, l, hh)
    term_part_draw(win + 16, x + l, y + TN_HEAD, w - l, hh)
    ; what has not got the keys steps back a little
    if as_get(win, TN_ACT) == 0
      rrect(x + l, y + TN_HEAD, w - l - 1, hh - 8, pk(0, tmc(TC_BG), 70))
    else
      rrect(x + 1, y + TN_HEAD, l - 1, hh - 8, pk(0, tmc(TC_BG), 70))
    end
    tn_head(win, x + 1, y + 1, l - 1, 0)
    tn_head(win, x + l + 1, y + 1, w - l - 2, 1)
    c = mix(tmc(TC_BG), tmc(TC_MUT), 90)
    if as_get(win, TN_GRIP) != 0
      c = tmc(TC_ACC)
    end
    rrect(x + l, y + 1, 1, h - 2, pk(0, c, 256))
    rrect(x + l - 2, y + h / 2 - 22, 5, 44, pk(2, c, 256))
    drag_area(TNH_GRIP, x + l - 5, y + TN_HEAD, 11, hh)
    cur_area(x + l - 5, y + TN_HEAD, 11, hh, CU_EW)
  end
  if as_get(win, TN_POP) != 0
    tn_page(win, x, y, w, h)
  end
endfn

; its part of the File (1), Edit (2) and View (3) menus of the top bar
fn tn_view win:i64
  k = AT_CX_SPLIT
  if as_get(win, TN_ON) != 0
    k = AT_CX_ONE
  end
  ctx_hit(k, 76, TNH_SPLIT, 0)
  k = AT_CX_CLASSIC
  if tms(TMS_CLASSIC) != 0
    k = AT_CX_MODERN
  end
  ctx_hit(k, 3, TNH_CLASSIC, 0)
  ctx_hit(AT_CX_STYLE, 47, TNH_STYLE, 0)
endfn
fn term_bar win:i64 m:i64
  ctx_new()
  if m == 2
    term_edit(tn_at(win))
  end
  if m == 3
    tn_view(win)
    ctx_sep()
    ctx_ctrl(AT_CX_CLEARS, 81, 108, 0)
  end
  ctx_show(win)
endfn
; the right button (apps/sdk.p, ctx_show)
fn term_right win:i64 hit_:i64
  if ctx_bar(hit_) != 0
    term_bar(win, ctx_bar(hit_))
    ret
  end
  if either(hit_ & 4095, 1, 2) != 0
    as_set(win, TN_ACT, ((hit_ & 4095) - 1) & as_get(win, TN_ON))
  end
  ctx_new()
  term_edit(tn_at(win))
  ctx_sep()
  tn_view(win)
  ctx_sep()
  ctx_ctrl(AT_CX_CLEARS, 81, 108, 0)
  ctx_show(win)
endfn
