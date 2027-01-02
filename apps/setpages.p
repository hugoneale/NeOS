; apps/setpages.p: the frame of Settings. Fourteen categories at the left, a list of pages in each, and the settings on every page:
; those that work, and those that wait for something, greyed out with what they wait for. All of it comes from apps/settings.map
; (packed by apps/gensettings.py into build/setmap.p), so a page is a few lines of the map and a new setting is one line there
; and one case in sp_live. apps/settings.p has what the settings do; this file has what they look like and where they stand.
;
; ---------------------------------------------------------------- the map
; A node is 8 bytes and four texts, each ending in 0. Byte 0 says what it is; the others are in apps/gensettings.py, `node`.
const SN_CAT 1
const SN_PAGE 2
const SN_GROUP 3
const SN_ROW 4
const SN_SUB 5
const SN_HERO 6
const SN_WAIT 7
const SN_PLACE 8
const SN_THEMES 9
const SN_SCREENS 10
const SN_AGENTS 11
; how a setting stands (byte 1 of a row)
const SR_LIVE 1
const SR_ELSE 2
const SR_SOON 3
const SR_FIXED 4
; its control (byte 2)
const SK_SW 1
const SK_SL 2
const SK_DD 3
const SK_SEG 4
const SK_BTN 5
const SK_VAL 6
const SK_GO 7
const SK_SWATCH 8
; the map unpacked, where each node starts, and which node is each category, page, reason and place
static SMR SM_LEN
static SMI 8192
static SMC 128
static SMG 1024
static SMW 1024
static SMV 256
; pairs while unpacking: for each byte the two it stands for, + 1; and what is still to be taken apart
static SMD 2048
static SMT 512

; which page a window shows (SS_SEC, apps/settings.p): 0 Home, 1 to 14 a category, 16 on a page, 120 on a page of its own
const SF_FIRST 120
const SF_SIGNPW 120
const SF_DRIVEPW 121
const SF_RKEY 122
const SF_ERASE 123
const SF_APPS 124
; more cells of the window: the first line shown, how much is typed in the search field, the setting whose own settings are open + 1,
; the last first line there is, where the scroll bar stands, the page before a page of its own, the setting that was looked for
const SS_TOP 8
const SS_QN 9
const SS_OPEN 10
const SS_LAST 11
const SS_BARY 12
const SS_BARH 13
const SS_FROM 14
const SS_FOUND 15
; the search field has the keys
const SF_FIELD 9
static SQB 40
; the lines of what is shown: how many, then what each is << 32 | node or page, and its height | the room under it << 32. First as the page
; has them, then as Lattice laid them out (sy_lines), which is also where its element and the card it stands on are
static SLN 1024
static SLH 1024
static SLE 1024
static SLW 1024
const SL_MAX 120
const SLK_GROUP 1
const SLK_ROW 2
const SLK_SUB 3
const SLK_PAGE 4
const SLK_HERO 5
const SLK_THEMES 6
const SLK_SCREENS 7
const SLK_AGENTS 8
const SLK_WAITS 9
const SLK_FOUND 10
const SLK_HEAD 11
const SLK_SOON 12
const SLK_SAYIT 13
const SLK_NONE 14
const SLK_FORM 15
const SLK_NAME 16
static STB 256

fn sm_fill
  r = static SMR
  p = static SMPK
  d = static SMD
  s = static SMT
  if r[0] != 0
    ret
  end
  sm_packed()
  for i 0 SM_PAIRS
    d.u64[p[i * 3]] = (p[i * 3 + 1] | (p[i * 3 + 2] << 8)) + 1
  end
  n = 0
  i = SM_PAIRS * 3
  while i < SM_PACK
    s[0] = p[i]
    i += 1
    k = 1
    while k > 0
      k -= 1
      v = s[k]
      q = d.u64[v]
      if q == 0
        r[n] = v
        n += 1
      else
        q -= 1
        s[k] = q >> 8
        s[k + 1] = q & 255
        k += 2
      end
    end
  end
  sm_index()
endfn

fn sm_index
  r = static SMR
  x = static SMI
  c = static SMC
  g = static SMG
  w = static SMW
  v = static SMV
  o = 0
  nc = 0
  ng = 0
  nw = 0
  nv = 0
  for i 0 SM_NODES
    x.u64[i] = o
    t = r[o]
    if t == SN_CAT
      c.u64[nc] = i
      nc += 1
    end
    if t == SN_PAGE
      g.u64[ng] = i
      ng += 1
    end
    if t == SN_WAIT
      w.u64[nw] = i
      nw += 1
    end
    if t == SN_PLACE
      v.u64[nv] = i
      nv += 1
    end
    o += 8
    for k 0 4
      while r[o] != 0
        o += 1
      end
      o += 1
    end
  end
endfn

; byte k of node n; past the end there is nothing (0)
fn sm n:i64 k:i64 -> i64
  if n >= SM_NODES
    ret 0
  end
  r = static SMR
  x = static SMI
  ret r[x.u64[n] + k]
endfn
; text k of node n (0 its name, 1 what it is, 2 the words of its control, 3 what it is when its row does not say it): where it starts << 16 | its length
fn sm_t n:i64 k:i64 -> i64
  r = static SMR
  x = static SMI
  o = x.u64[n] + 8
  for i 0 k
    while r[o] != 0
      o += 1
    end
    o += 1
  end
  m = 0
  while r[o + m] != 0
    m += 1
  end
  ret (o << 16) | m
endfn
; draws text t (sm_t) at most wc >> 24 wide
fn sm_draw f:i64 x:i64 y:i64 t:i64 wc:i64
  m = t & 65535
  if m == 0
    ret
  end
  r = static SMR
  o = t >> 16
  s = slice r o m
  was = dtfk(f, x, y, s, wc)
endfn
fn sm_w f:i64 t:i64 -> i64
  m = t & 65535
  if m == 0
    ret 0
  end
  r = static SMR
  o = t >> 16
  s = slice r o m
  ret dtw(f, s)
endfn
; choice i of the choices in text t
fn sm_choice t:i64 i:i64 -> i64
  r = static SMR
  o = t >> 16
  e = o + (t & 65535)
  k = 0
  a = o
  while o < e
    if r[o] == 1
      if k == i
        break
      end
      k += 1
      a = o + 1
    end
    o += 1
  end
  ret (a << 16) | (o - a)
endfn
fn sm_choices t:i64 -> i64
  r = static SMR
  o = t >> 16
  m = t & 65535
  n = 1
  for i 0 m
    if r[o + i] == 1
      n += 1
    end
  end
  ret n
endfn
fn sm_page p:i64 -> i64
  g = static SMG
  ret g.u64[p]
endfn
fn sm_cat c:i64 -> i64
  t = static SMC
  ret t.u64[c]
endfn
; the name of category or page s, for whoever lists them (the drawer, shell/desk.p)
fn set_name s:i64 -> i64
  sm_fill()
  if s < 16
    ret sm_t(sm_cat(s), 0)
  end
  ret sm_t(sm_page(s - 16), 0)
endfn
fn set_glyph s:i64 -> i64
  sm_fill()
  if s < 16
    ret sm(sm_cat(s), 7)
  end
  ret sm(sm_page(s - 16), 7)
endfn

; the text typed so far stands somewhere in text t
fn sq_in win:i64 t:i64 -> i64
  r = static SMR
  q = static SQB
  n = as_get(win, SS_QN)
  o = t >> 16
  m = (t & 65535) - n
  i = 0
  while i <= m
    k = 0
    while k < n
      a = r[o + i + k]
      if a >= 65
        if a <= 90
          a += 32
        end
      end
      b = q[k]
      if b >= 65
        if b <= 90
          b += 32
        end
      end
      if a != b
        break
      end
      k += 1
    end
    if k == n
      ret 1
    end
    i += 1
  end
  ret 0
endfn

; ---------------------------------------------------------------- what is on the page, line by line
fn sl_n -> i64
  l = static SLN
  ret l.u64[0]
endfn
fn sl_put k:i64 node:i64 h:i64
  l = static SLN
  e = static SLH
  n = l.u64[0]
  if n >= SL_MAX
    ret
  end
  l.u64[n + 1] = (k << 32) | node
  e.u64[n + 1] = h
  l.u64[0] = n + 1
endfn
fn sl_k i:i64 -> i64
  l = static SLN
  if i >= l.u64[0]
    ret 0
  end
  ret l.u64[i + 1] >> 32
endfn
fn sl_node i:i64 -> i64
  l = static SLN
  ret l.u64[i + 1] & 0xffffffff
endfn
fn sl_h i:i64 -> i64
  e = static SLH
  if i >= sl_n()
    ret 0
  end
  ret e.u64[i + 1] & 0xffffffff
endfn
; the room under it
fn sl_gap i:i64 -> i64
  e = static SLH
  if i >= sl_n()
    ret 0
  end
  ret e.u64[i + 1] >> 32
endfn
; 1 when line kind k stands on a card with its neighbours of the same card
fn sl_card k:i64 -> i64
  if k == SLK_ROW
    ret 1
  end
  if k == SLK_SUB
    ret 1
  end
  if k == SLK_PAGE
    ret 2
  end
  if k == SLK_FOUND
    ret 2
  end
  ret 0
endfn

; a setting that waits is shown unless the switch on Home hides them; one that works somewhere else always is
fn sr_show n:i64 -> i64
  if ss_get(S_SOON) != 0
    ret 1
  end
  s = sm(n, 1)
  if s == 0
    ret 0
  end
  if s == SR_SOON
    ret 0
  end
  ret 1
endfn
fn sp_show p:i64 -> i64
  if ss_get(S_SOON) != 0
    ret 1
  end
  n = sm_page(p)
  ret sel_flag(sel_flag(sm(n, 4) + sm(n, 5) + (sm(n, 2) >> 7), 0), 0)
endfn
fn sc_show c:i64 -> i64
  if c == 0
    ret 1
  end
  n = sm_cat(c)
  a = sm(n, 2)
  m = sm(n, 1)
  for i 0 m
    if sp_show(a + i) != 0
      ret 1
    end
  end
  ret 0
endfn

; how wide the choices of a setting are together: each as wide as the widest needs
fn seg_w t:i64 -> i64
  n = sm_choices(t)
  w = 0
  for i 0 n
    w = imax(w, sm_w(F_BTN, sm_choice(t, i)))
  end
  ret n * (w + 26)
endfn
; it says itself how it stands
fn sr_says n:i64 -> i64
  s = sm(n, 1)
  if s == SR_LIVE
    ret 0
  end
  if s == SR_FIXED
    ret 0
  end
  if sm(n, 5) & 1 != 0
    ret 0
  end
  ret 1
endfn
fn sr_put n:i64
  k = SLK_ROW
  if sm(n, 0) == SN_SUB
    k = SLK_SUB
  end
  sl_put(k, n, 0)
endfn

; the pictures and cards at the top of a category or page: node n and on; returns the node after them
fn sl_tops n:i64 cw:i64 room:i64 -> i64
  loop
    t = sm(n, 0)
    if t == SN_HERO
      sl_put(SLK_HERO, n, 84)
    else
      if t == SN_THEMES
        sl_put(SLK_THEMES, big_themes(cw, room), 52 + big_themes(cw, room) * (LOOK_PH + 6))
      else
        if t == SN_SCREENS
          sl_put(SLK_SCREENS, n, 146)
        else
          if t == SN_AGENTS
            sl_put(SLK_AGENTS, n, 116)
          else
            break
          end
        end
      end
    end
    n += 1
  end
  ret n
endfn
fn big_themes cw:i64 room:i64 -> i64
  if cw < 3 * (LOOK_PW + 12) + 32
    ret 0
  end
  if room < LOOK_PH + 60 + 4 * 60
    ret 0
  end
  ret 1
endfn

; the first setting with control b
fn sb_node b:i64 -> i64
  for n 0 SM_NODES
    t = sm(n, 0)
    if t == SN_ROW
      if sm(n, 1) == SR_LIVE
        if sm(n, 3) == b
          ret n
        end
      end
    end
  end
  ret 0
endfn

fn sl_build win:i64 cw:i64 room:i64
  l = static SLN
  l.u64[0] = 0
  if as_get(win, SS_QN) != 0
    sl_search(win)
    ret
  end
  sec = as_get(win, SS_SEC)
  if sec >= SF_FIRST
    sl_put(SLK_FORM, sec, imin(room, 420))
    ret
  end
  if sec >= 16
    sl_page(win, sm_page(sec - 16), cw, room)
    ret
  end
  if sec == 0
    sl_put(SLK_NAME, 0, 84)
    sl_put(SLK_PAGE, SP_UPDATE - 16, 60)
    sl_put(SLK_PAGE, SP_DRIVEKEY - 16, 60)
    sl_put(SLK_HEAD, AT_ST_QUICK, 24)
    sr_put(sb_node(SB_MODE))
    sr_put(sb_node(SB_VOL))
    sr_put(sb_node(SB_BRIGHT))
    sl_put(SLK_SOON, 0, 86)
    sl_put(SLK_SAYIT, 0, 56)
    ret
  end
  n = sm_cat(sec)
  sl_tops(n + 1, cw, room)
  a = sm(n, 2)
  m = sm(n, 1)
  for i 0 m
    if sp_show(a + i) != 0
      sl_put(SLK_PAGE, a + i, 60)
    end
  end
endfn

fn sl_page win:i64 page:i64 cw:i64 room:i64
  if sm(page, 1) != 0
    sl_put(SLK_WAITS, page, 44)
  end
  n = sl_tops(page + 1, cw, room)
  open = as_get(win, SS_OPEN) - 1
  par = 0
  head = 0
  loop
    t = sm(n, 0)
    if t == SN_GROUP
      head = n
    else
      if t == SN_ROW
        par = n
        if sr_show(n) != 0
          if head != 0
            sl_put(SLK_GROUP, head, 24)
            head = 0
          end
          sr_put(n)
        end
      else
        if t != SN_SUB
          break
        end
        if par == open
          if sr_show(n) != 0
            sr_put(n)
          end
        end
      end
    end
    n += 1
  end
endfn

; pages by their name first, then settings by their name and by what they do
fn sl_search win:i64
  for p 0 SM_PAGES
    n = sm_page(p)
    if sp_show(p) != 0
      if sq_in(win, sm_t(n, 0)) + sq_in(win, sm_t(n, 1)) != 0
        sl_put(SLK_FOUND, n, 60)
      end
    end
  end
  for n 0 SM_NODES
    t = sm(n, 0)
    if t == SN_ROW
      t = SN_SUB
    end
    if t == SN_SUB
      if sr_show(n) != 0
        if sq_in(win, sm_t(n, 0)) + sq_in(win, sm_t(n, 1)) != 0
          sl_put(SLK_FOUND, n, 60)
        end
      end
    end
  end
  if sl_n() == 0
    sl_put(SLK_NONE, 0, 60)
  end
endfn
; the page a node stands on, as a node
fn sm_on n:i64 -> i64
  while sm(n, 0) != SN_PAGE
    n -= 1
  end
  ret n
endfn
fn sm_pageno n:i64 -> i64
  g = static SMG
  for p 0 SM_PAGES
    if g.u64[p] == n
      ret p
    end
  end
  ret 0
endfn

; ---------------------------------------------------------------- words put together: into STB, returning the new length
fn sj_k n:i64 k:i64 -> i64
  m = atext(k)
  a = static ATB
  b = static STB
  for i 0 m
    b[n + i] = a[i]
  end
  ret n + m
endfn
fn sj_t n:i64 t:i64 -> i64
  r = static SMR
  b = static STB
  o = t >> 16
  m = t & 65535
  for i 0 m
    b[n + i] = r[o + i]
  end
  ret n + m
endfn
fn sj_n n:i64 v:i64 -> i64
  b = static STB
  ret uw_utoa(b, n, v)
endfn
fn sj_draw f:i64 x:i64 y:i64 n:i64 wc:i64
  b = static STB
  s = slice b 0 n
  dtf(f, x, y, s, wc)
endfn
fn sj_right f:i64 rx:i64 y:i64 n:i64 col:i64 -> i64
  b = static STB
  s = slice b 0 n
  dsr(f, rx, y, s, col)
  ret dtw(f, s)
endfn

; why = 1 + a reason, or 128 + a place: "Waits for ...", "Works in ... today"; 0: built, for a coming release
fn sj_why why:i64 -> i64
  if why == 0
    ret sj_k(0, AT_ST_SOONER)
  end
  if why >= 128
    v = static SMV
    n = sj_t(sj_k(0, AT_ST_WORKSIN), sm_t(v.u64[why - 128], 0))
    ret sj_k(n, AT_ST_TODAY)
  end
  w = static SMW
  ret sj_t(sj_k(0, AT_ST_WAITSFOR), sm_t(w.u64[why - 1], 0))
endfn
fn why_glyph why:i64 -> i64
  if why == 0
    ret 52
  end
  if why >= 128
    ret 154
  end
  ret 140
endfn
fn why_col why:i64 -> i64
  if why == 0
    ret pu_ink(PU_BLUE)
  end
  if why >= 128
    ret pu_ink(PU_GREEN)
  end
  ret th_muted()
endfn

; ---------------------------------------------------------------- controls that wait: what will stand there, in grey, and nothing to press
fn off_ink -> i64
  ret mix(th_muted(), th_field(), 72)
endfn
fn off_box x:i64 y:i64 w:i64
  rrect(x, y, w, 36, pk(8, th_edge(), 150))
  rrect(x + 1, y + 1, w - 2, 34, pk(7, th_field(), 256))
endfn
; the control of node n, its right edge at rx, in the middle of a row at cy
fn ctl_off n:i64 rx:i64 cy:i64
  k = sm(n, 2)
  v = sm(n, 4)
  t = sm_t(n, 2)
  c = off_ink()
  w = sm_w(F_BTN, t)
  if k == SK_SW
    rrect(rx - 46, cy - 13, 46, 26, pk(13, th_muted(), 70))
    rrect(rx - 42 + 19 * v, cy - 10, 20, 20, pk(10, th_field(), 256))
  end
  if k == SK_SL
    if t & 65535 != 0
      a = sm_choice(t, 1)
      sm_draw(F_SMALL, rx - sm_w(F_SMALL, a), cy - 10, a, fit(90, c))
      rx -= sm_w(F_SMALL, a) + 18
    end
    rrect(rx - 200, cy - 3, 200, 6, pk(3, th_muted(), 60))
    rrect(rx - 200, cy - 3, 2 * v, 6, pk(3, th_muted(), 90))
    rrect(rx - 208 + 2 * v, cy - 8, 16, 16, pk(8, c, 256))
    if t & 65535 != 0
      a = sm_choice(t, 0)
      sm_draw(F_SMALL, rx - 218 - sm_w(F_SMALL, a), cy - 10, a, fit(90, c))
    end
  end
  if k == SK_DD
    w = imax(w + 52, 140)
    off_box(rx - w, cy - 18, w)
    sm_draw(F_BODY, rx - w + 14, cy - 10, t, fit(w - 40, c))
    ic(147, rx - 28, cy - 8, 16, c)
  end
  if k == SK_BTN
    w = imax(w + 32, 88)
    off_box(rx - w, cy - 18, w)
    sm_draw(F_BTN, rx - w + (w - sm_w(F_BTN, t)) / 2, cy - 10, t, fit(w, c))
  end
  if k == SK_VAL
    sm_draw(F_BODY, rx - sm_w(F_BODY, t), cy - 10, t, fit(300, c))
  end
  if k == SK_GO
    ic(129, rx - 16, cy - 8, 16, c)
    sm_draw(F_BODY, rx - 26 - sm_w(F_BODY, t), cy - 10, t, fit(300, c))
  end
  if k == SK_SEG
    segs_t(0, rx - seg_w(t), cy - 18, seg_w(t), (t << 8) | v)
  end
endfn
; how wide that is
fn ctl_w n:i64 -> i64
  k = sm(n, 2)
  t = sm_t(n, 2)
  if k == SK_SW
    ret 46
  end
  if k == SK_SL
    ret 300
  end
  if k == SK_SEG
    ret seg_w(t)
  end
  if k == SK_SWATCH
    ret 500
  end
  if k == SK_DD
    ret imax(sm_w(F_BTN, t) + 52, 140)
  end
  ret imax(sm_w(F_BTN, t) + 32, 88)
endfn
; choices from the map side by side, w wide together; id 0: they wait. tv = text << 8 | the chosen one (255 none)
fn segs_t id:i64 x:i64 y:i64 w:i64 tv:i64
  t = tv >> 8
  n = sm_choices(t)
  w = w / n
  track(x, y, w * n, 36, 9)
  on = tv & 255
  if on < n
    if id == 0
      rrect(x + on * w + 3, y + 3, w - 6, 30, pk(7, th_field(), 200))
    else
      seg_pill(x, y, x + on * w, w)
    end
  end
  for i 0 n
    c = sm_choice(t, i)
    col = th_ink()
    if id == 0
      col = off_ink()
    end
    sm_draw(F_BTN, x + i * w + imax((w - sm_w(F_BTN, c)) / 2, 4), y + 8, c, fit(w - 6, col))
    if id != 0
      hit(id + i, x + i * w, y, w, 36)
    end
  end
endfn

; ---------------------------------------------------------------- controls that work
; b which one, n its node, rx the right edge, cy the middle; for choices the left edge and the width are packed in xw
static STL 128
fn sp_live win:i64 n:i64 rx:i64 cy:i64 xw:i64
  b = sm(n, 3)
  t = sm_t(n, 2) << 8
  sx = xw >> 32
  sw = xw & 0xffffffff
  y = cy - 18
  if b == SB_BRIGHT
    slider(20, rx - 240, cy - 12, 240, ss_get(S_BRIGHT))
  end
  if b == SB_VOL
    slider(22, rx - 240, cy - 12, 240, ss_get(S_VOL))
    if sys_get(SYS_SND) == 0
      ux_off(rx - 250, cy - 16, 260, 32, T_W_AUDIO)
    end
  end
  if b == SB_NIGHT
    toggle(21, rx - 46, cy - 13, ss_get(S_NIGHT))
  end
  if b == SB_REDUCE
    toggle(60, rx - 46, cy - 13, ss_get(S_REDUCE))
  end
  if b == SB_CONTRAST
    toggle(61, rx - 46, cy - 13, ss_get(S_CONTRAST))
  end
  if b == SB_BIGTEXT
    segs_t(122, sx, y, sw, t | (ss_get(S_BIGTEXT) & 1))
  end
  if b == SB_CLOCK24
    toggle(72, rx - 46, cy - 13, ss_get(S_CLOCK24))
  end
  if b == SB_TELEM
    toggle(55, rx - 46, cy - 13, ss_get(S_TELEM))
    ux_off(rx - 52, cy - 17, 58, 34, T_W_SEND)
  end
  if b == SB_VEGA
    toggle(56, rx - 46, cy - 13, ss_get(S_VEGA))
    ux_off(rx - 52, cy - 17, 58, 34, T_W_VEGA)
  end
  ; every app with tabs at once; neither is marked while they differ
  if b == SB_TABSALL
    q = 0
    for i 0 5
      q += imin((ss_get(S_TABSIDE) >> (i * 2)) & 3, 1)
    end
    how = 2
    if q == 0
      how = 0
    end
    if q == 5
      how = 1
    end
    segs_t(120, sx, y, sw, t | how)
  end
  for i 0 5
    q = SB_TABS0
    if i == 1
      q = SB_TABS1
    end
    if i == 2
      q = SB_TABS2
    end
    if i == 3
      q = SB_TABS3
    end
    if i == 4
      q = SB_TABS4
    end
    if b == q
      segs_t(110 + i * 2, sx, y, sw, t | imin((ss_get(S_TABSIDE) >> (i * 2)) & 3, 1))
    end
  end
  if b == SB_PERSIST
    segs_t(122, sx, y, sw, t | imin(ss_get(S_PERSIST), 2))
  end
  if b == SB_RES
    segs_t(23, sx, y, sw, t | ss_get(S_RES))
  end
  if b == SB_LOCK
    segs_t(65, sx, y, sw, t | ss_get(S_LOCK))
  end
  if b == SB_WIPE
    segs_t(50, sx, y, sw, t | ss_get(S_WIPE))
  end
  if b == SB_MODE
    how = ss_get(S_DARK) + 1
    if ss_get(S_AUTO) != 0
      how = 0
    end
    segs_t(29, sx, y, sw, t | how)
    ; the stone is pale: dark mode would put pale text on it
    if ss_get(S_THEME) == 2
      ux_off(sx + sw / 3 * 2 + 2, y + 2, sw / 3 - 4, 32, T_W_MARBLE)
    end
  end
  if b == SB_PULSE
    segs_t(40, sx, y, sw, t | (lk_or(LK_PULSE, LC_PULSE) * 3 + 50) / 100)
    if ss_get(S_REDUCE) != 0
      ux_off(sx, y, sw, 36, T_W_REDUCE)
    end
  end
  if b == SB_COLOUR
    sp_colour(rx, cy - 32)
  end
  if b == SB_CORNER
    slider(45, rx - 300, cy - 12, 240, lk_or(LK_CORNER, 8) * 100 / 24)
    dkr(F_SMALL, rx - 316, cy - 10, AT_ST_SQUARE, th_muted())
    dkr(F_SMALL, rx, cy - 10, AT_ST_ROUND, th_muted())
  end
  ; messages: a bit each of S_NOTIF, and Focus (shell/notes.p, shell/notepop.p)
  nb = ss_get(S_NOTIF)
  if b == SB_NFOCUS
    segs_t(680, sx, y, sw, t | (ss_get(S_FOCUS) & 3))
  end
  if b == SB_NAUTO
    toggle(683, rx - 46, cy - 13, 1 - ((nb >> 7) & 1))
  end
  if b == SB_NLOCK
    toggle(684, rx - 46, cy - 13, (nb >> 2) & 1)
  end
  if b == SB_NSOUND
    toggle(685, rx - 46, cy - 13, 1 - ((nb >> 1) & 1))
  end
  if b == SB_NSTAY
    segs_t(686, sx, y, sw, t | imin((nb >> 3) & 3, 2))
  end
  if b == SB_NAPPS
    btn(689, rx - 100, y, 100, AT_ST_CHOOSE)
  end
  if b == SB_LINK
    k = AT_ST_NET_OFF
    if sys_get(SYS_LINK) != 0
      k = AT_ST_NET_ON
    end
    dkr(F_BODY, rx, cy - 10, k, th_ink())
  end
  ; what the network's driver learned (shell/smartdrv.p); an adapter with fixed settings says so
  st = sys_get(SYS_LEARN) & 15
  if b == SB_LEARN
    toggle(120, rx - 46, cy - 13, 1 - (ss_get(S_LEARN) & 1))
  end
  if b == SB_LEARNUSE
    o = static STL
    m = lrn_text(o, 0)
    if st == 0
      m = lrn_part(o, 0, AT_ST_NOTUSED)
    end
    if st == 4
      m = lrn_part(o, 0, AT_LRN_FIXED)
    end
    s = slice o 0 m
    dsr(F_BODY, rx, cy - 10, s, th_ink())
  end
  if b == SB_LEARNTRY
    o = static STL
    m = lrn_text(o, 1)
    s = slice o 0 m
    dsr(F_BODY, rx, cy - 10, s, th_ink())
  end
  if b == SB_LEARNSND
    o = static STL
    m = lrn_text(o, 2)
    if (sys_get(SYS_LEARNSND) & 15) == 0
      m = lrn_part(o, 0, AT_ST_NOTUSED)
    end
    s = slice o 0 m
    dsr(F_BODY, rx, cy - 10, s, th_ink())
  end
  if b == SB_LEARNFORGET
    btn(121, rx - 100, y, 100, AT_ST_FORGET)
  end
  if b == SB_VERSION
    dkr(F_BODY, rx, cy - 10, AT_ST_VERNAME, th_muted())
  end
  if b == SB_WIPEN
    if ss_get(S_WIPE) == 1
      ms = static STMP
      ms[0] = 142
      mss = slice ms 0 1
      btns(53, rx - 118, y, 36, mss)
      dsn(F_ROWT, rx - 82, cy - 13, ss_get(S_WIPEN), fit(46, th_ink()))
      ms[1] = 43
      pss = slice ms 1 1
      btns(54, rx - 36, y, 36, pss)
    else
      dkr(F_BODY, rx, cy - 10, AT_ST_NOTUSED, off_ink())
    end
  end
  if b == SB_ERASE
    btn(88, rx - 100, y, 100, AT_ST_ERASE1)
  end
  if b == SB_SIGNPW
    btn(84, rx - 100, y, 100, AT_ST_CHANGE)
  end
  if b == SB_DRIVEPW
    btn(85, rx - 100, y, 100, AT_ST_CHANGE)
  end
  if b == SB_RKEY
    btn(86, rx - 100, y, 100, AT_ST_OPEN)
  end
  if b == SB_START
    btn(91, rx - 100, y, 100, AT_ST_OPEN)
  end
  if b == SB_APPS
    btn(89, rx - 100, y, 100, AT_ST_SHOW)
  end
  if b == SB_AISERV
    segs_t(101, sx, y, sw, t | bridge_service())
  end
  if b == SB_AIKEY
    sp_aikey(win, rx, y)
  end
  if b == SB_AIMODEL
    sp_aimodel(win, rx, y)
  end
  if b == 0
    v = sm_t(n, 2)
    sm_draw(F_BODY, rx - sm_w(F_BODY, v), cy - 10, v, fit(400, th_muted()))
  end
endfn
; the key of the online AI service: a field to type or paste it in. One that is there shows as dots, and not how long it is
fn sp_aikey win:i64 rx:i64 y:i64
  sv = bridge_service()
  if sv == 0
    dkr(F_BODY, rx, y + 8, AT_ST_BR_FIRST, off_ink())
    ret
  end
  has = bridge_key_len(sv)
  dots = static STMP
  pl = imin(as_get(win, SS_BK), 22)
  fw = 300
  if has != 0
    if as_get(win, SS_FIELD) != 4
      pl = 12
    end
    fw = 200
  end
  for q 0 pl
    dots[q] = 137
  end
  ds = slice dots 0 pl
  tfield(rx - 300, y, fw, ds, sel_flag(as_get(win, SS_FIELD), 4))
  hit(105, rx - 300, y, fw, 36)
  if as_get(win, SS_MSG) > 0
    dkr(F_SMALL, rx - 316, y + 9, as_get(win, SS_MSG) - 1, th_acc_text())
  end
  if has != 0
    btn(106, rx - 90, y, 90, AT_ST_BR_REMOVE)
  end
endfn
fn sp_aimodel win:i64 rx:i64 y:i64
  sv = bridge_service()
  if sv == 0
    dkr(F_BODY, rx, y + 8, AT_ST_BR_FIRST, off_ink())
    ret
  end
  if as_get(win, SS_FIELD) == 5
    m = static SBM
    n = as_get(win, SS_BM)
    ms = slice m 0 n
    tfield(rx - 300, y, 300, ms, 1)
  else
    nm = static STMP
    ns = slice nm 0 64
    n2 = bridge_model(sv, ns)
    ms2 = slice nm 0 n2
    tfield(rx - 300, y, 300, ms2, 0)
  end
  hit(107, rx - 300, y, 300, 36)
endfn
; number v in the middle of wc
fn dsn f:i64 x:i64 y:i64 v:i64 wc:i64
  b = static STB
  n = uw_utoa(b, 0, v)
  s = slice b 0 n
  dsc(f, x, y, s, wc)
endfn

; six ready colours, and a strip round the whole circle of hues; ry the top of the row
fn sp_colour rx:i64 ry:i64
  for i 0 6
    sw = rx - 264 - 6 * 38 + i * 38
    if ss_get(S_ACC) == i
      rrect(sw - 3, ry + 15, 34, 34, pk(17, th_ink(), 90))
      rrect(sw - 1, ry + 17, 30, 30, pk(15, th_field(), 256))
      rrect(sw + 2, ry + 20, 24, 24, pk(12, accent_col(i), 256))
    else
      rrect(sw, ry + 18, 28, 28, pk(14, accent_col(i), 256))
    end
    hit(32 + i, sw - 3, ry + 15, 34, 34)
  end
  sx = rx - 240
  rrect(sx - 2, ry + 23, 244, 18, pk(9, th_edge(), 256))
  for i 0 60
    r = 0
    if i == 0
      r = 7
    end
    if i == 59
      r = 7
    end
    rrect(sx + i * 4, ry + 25, 4, 14, pk(r, lc_strip(i), 256))
  end
  h = lc_hue()
  if h >= 0
    kx = sx + h * 240 / 360
    rrect(kx - 11, ry + 21, 22, 22, pk(11, th_ink(), 256))
    rrect(kx - 9, ry + 23, 18, 18, pk(9, 0xffffff, 256))
    rrect(kx - 6, ry + 26, 12, 12, pk(6, th_acc0(), 256))
  end
  hit(38, sx - 6, ry + 16, 252, 32)
  ux_slider((cw() << 12) | 38, sx - 6, ry + 16, 252, 32)
endfn

; ---------------------------------------------------------------- the lines, drawn
; what setting n does and what it waits for, for whoever rests on its row (shell/tip.p)
fn sr_tip n:i64 x:i64 y:i64 wh:i64
  b = static STB
  m = sj_t(0, sm_t(n, 0))
  d = sm_t(n, 1)
  if d & 65535 == 0
    d = sm_t(n, 3)
  end
  b[m] = 10
  m += 1
  if d & 65535 != 0
    m = sj_t(m, d)
    b[m] = 32
    m += 1
  end
  s = sm(n, 1)
  if s == SR_FIXED
    m = sj_k(m, AT_ST_TIPFIX)
  end
  if s == SR_SOON
    m = sj_k(m, AT_ST_TIPSOON)
  end
  if s == 0
    w = static SMW
    m = sj_k(m, AT_ST_TIPWAIT)
    m = sj_t(m, sm_t(w.u64[sm(n, 3) - 1], 0))
    b[m] = 46
    m += 1
  end
  if s == SR_ELSE
    v = static SMV
    m = sj_k(m, AT_ST_WORKSIN)
    m = sj_t(m, sm_t(v.u64[sm(n, 3) - 128], 0))
    m = sj_k(m, AT_ST_TODAY)
    b[m] = 46
    m += 1
  end
  if b[m - 1] == 32
    m -= 1
  end
  t = slice b 0 m
  k = n % 400
  tip_area(k, x, y, wh >> 16, wh & 65535)
  tips(TIP_AREA + k, t)
endfn

; a setting: node n, laid out as element e (sy_row), at (x, y), w wide and h high
fn dr_set win:i64 n:i64 e:i64
  x = el_get(e, EC_X)
  y = el_get(e, EC_Y)
  w = el_get(e, EC_W)
  h = el_get(e, EC_H)
  wh = w << 16 | h
  s = sm(n, 1)
  live = 0
  if s == SR_LIVE
    live = 1
  end
  if s == SR_FIXED
    live = 1
  end
  if as_get(win, SS_FOUND) == n + 1
    rrect(x + 4, y + 4, w - 8, h - 8, pk(8, th_acc(), 24))
  end
  sr_tip(n, x, y, wh)
  why = sm(n, 3)
  if s == SR_SOON
    why = 0
  end
  ; its words, and where its control goes
  m = el_count()
  c = 0 - 1
  i = e + 1
  while i < m
    if el_get(i, EC_KEY) >> 16 != 0
      break
    end
    t = el_get(i, EC_TAG)
    bx = el_get(i, EC_X)
    by = el_get(i, EC_Y)
    bw = el_get(i, EC_W)
    bh = el_get(i, EC_H)
    if el_get(i, EC_KIND) == EK_TEXT
      ink = th_muted()
      if (t >> 32) & 0x1ffffff == F_BODY
        if live != 0
          ink = th_ink()
        end
      end
      r = sm_break(t, bw, bx, by, ink)
    end
    if t == SY_WHY
      k = why_col(why)
      ic(why_glyph(why), bx, by + 1, 14, k)
      sj_draw(F_TINY, bx + 19, by, sj_why(why), fit(bw - 20, k))
    end
    if t == SY_ARROW
      g = 147
      if as_get(win, SS_OPEN) == n + 1
        g = 137
      end
      ic(g, bx + 8, by + 8, 18, th_ink())
      hit(600 + (n & 63), bx, by, 34, 34)
    end
    if t == SY_CTL
      c = i
    end
    i += 1
  end
  if c < 0
    ret
  end
  bx = el_get(c, EC_X)
  bw = el_get(c, EC_W)
  rx = bx + bw
  cy = el_get(c, EC_Y) + el_get(c, EC_H) / 2
  if live != 0
    ; where a press on a slider counts from
    if sm(n, 2) == SK_SL
      as_set(win, 100, rx - 240)
    end
    sp_live(win, n, rx, cy, bx << 32 | bw)
    ret
  end
  if s == SR_ELSE
    a = sm_app(why - 128)
    if a != 0
      btn(300 + a, rx - 88, cy - 18, 88, AT_ST_OPEN)
      ret
    end
  end
  if sm(n, 2) == SK_SEG
    segs_t(0, bx, cy - 18, bw, (sm_t(n, 2) << 8) | sm(n, 4))
    ret
  end
  ctl_off(n, rx, cy)
endfn

; a page in a list: its picture, name and what is on it, and how much of it works
fn dr_page p:i64 x:i64 y:i64 w:i64
  n = sm_page(p)
  dr_item(n, x, y, (w << 16) | (130 + p), 0)
  live = sm(n, 4)
  el = sm(n, 5)
  k = 0
  c = th_muted()
  if live > 0
    k = sj_k(sj_n(sj_k(sj_n(0, live), AT_ST_OF), sm(n, 2) & 127), AT_ST_WORK)
    c = pu_ink(PU_GREEN)
  else
    if el > 0
      k = sj_k(sj_n(0, el), AT_ST_ELSE1)
      if el > 1
        k = sj_k(sj_n(0, el), AT_ST_ELSE2)
      end
    else
      if sm(n, 6) > 0
        k = sj_k(0, AT_ST_JOINS)
      else
        k = sj_k(0, AT_ST_WAITING)
      end
    end
  end
  sj_right(F_TINY, x + w - 48, y + 22, k, c)
endfn
; node n as something to open: idw = width << 16 | its region; on != 0: under its name the page it is on
fn dr_item n:i64 x:i64 y:i64 idw:i64 on:i64
  w = idw >> 16
  pg = sm_on(n)
  cat = sm_cat(sm(pg, 3))
  pu = sm(cat, 3)
  rrect(x + 16, y + 11, 38, 38, pk(10, pu_tint(pu), 256))
  ic(sm(pg, 7), x + 25, y + 20, 20, pu_ink(pu))
  sm_draw(F_BODY, x + 70, y + 9, sm_t(n, 0), fit(w - 250, th_ink()))
  if on == 0
    sm_draw(F_SMALL, x + 70, y + 32, sm_t(n, 1), fit(w - 250, th_muted()))
  else
    k = sj_t(0, sm_t(cat, 0))
    if n != pg
      k = sj_t(sj_k(k, AT_ST_ARROW), sm_t(pg, 0))
    end
    sj_draw(F_SMALL, x + 70, y + 32, k, fit(w - 250, th_muted()))
  end
  ic(129, x + w - 36, y + 22, 16, th_muted())
  hit(idw & 65535, x + 4, y + 3, w - 8, 54)
endfn

; the card at the top: a picture, a name and a line
fn dr_hero n:i64 x:i64 y:i64 w:i64
  k = sm(n, 1)
  grp(x, y, w, 84)
  ink = th_ink()
  mut = th_muted()
  if k == 2
    ws_portrait(x + 48, y + 42, 28, F_H1)
    ws_name(F_ROWT, x + 92, y + 18, ink)
  else
    icon(sm(n, 7), x + 22, y + 22, 40, PU_ROSE)
    if k == 3
      dk(F_ROWT, x + 84, y + 16, AT_ST_VERNAME, ink)
    else
      sm_draw(F_ROWT, x + 84, y + 16, sm_t(n, 0), fit(w - 260, ink))
    end
  end
  tx = x + 84
  if k == 2
    tx = x + 92
  end
  if k == 1
    q = AT_ST_NET_OFF
    if sys_get(SYS_LINK) != 0
      q = AT_ST_NET_ON
    end
    dk(F_SMALL, tx, y + 45, q, mut)
  else
    sm_draw(F_SMALL, tx, y + 45, sm_t(n, 1), fit(w - 260, mut))
  end
  b = sm_t(n, 2)
  if b & 65535 != 0
    if k == 4
      btn(300 + A_DEV, x + w - 108, y + 24, 88, AT_ST_OPEN)
    else
      bw = sm_w(F_BTN, b) + 32
      off_box(x + w - 20 - bw, y + 24, bw)
      sm_draw(F_BTN, x + w - 4 - bw, y + 32, b, fit(bw, off_ink()))
    end
  end
endfn

; this screen, and room for a second one
fn dr_screens x:i64 y:i64 w:i64
  grp(x, y, w, 146)
  mx = x + w / 2
  rrect(mx - 152, y + 20, 176, 106, pk(9, th_acc(), 256))
  rrect(mx - 150, y + 22, 172, 102, pk(7, pu_tint(PU_ROSE), 256))
  rrect(mx - 82, y + 56, 36, 34, pk(8, th_field(), 256))
  dsn(F_ROWT, mx - 82, y + 60, 1, fit(36, th_ink()))
  rrect(mx + 34, y + 38, 146, 88, pk(8, th_outline(), 150))
  rrect(mx + 35, y + 39, 144, 86, pk(7, th_field(), 256))
  dkc(F_TINY, mx + 34, 146, y + 73, AT_ST_SCREEN2, th_muted())
endfn

fn dr_agents x:i64 y:i64 w:i64
  rrect(x, y, w, 116, pk(12, pu_tint(PU_VIOLET), 256))
  q = w / 5
  for i 0 5
    agent_sprite(i, 1, x + i * q + (q - 48) / 2, y + 8)
    dkc(F_BTN, x + i * q, q, y + 60, AT_ST_AG0 + i, th_ink())
    dkc(F_TINY, x + i * q, q, y + 84, AT_ST_AGD0 + i, th_muted())
  end
endfn

fn dr_soon x:i64 y:i64 w:i64
  grp(x, y, w, 86)
  dk(F_BODY, x + 20, y + 10, AT_ST_COMING, th_ink())
  k = sj_k(sj_n(sj_k(sj_n(0, SM_LIVE), AT_ST_OF), SM_ALL), AT_ST_COUNT)
  sj_draw(F_SMALL, x + 20, y + 33, k, fit(w - 110, th_muted()))
  rrect(x + 20, y + 63, 420, 6, pk(3, th_muted(), 60))
  rrect(x + 20, y + 63, 420 * SM_LIVE / SM_ALL, 6, pk(3, pu_ink(PU_GREEN), 256))
  toggle(99, x + w - 66, y + 30, ss_get(S_SOON))
endfn

fn dr_sayit x:i64 y:i64 w:i64
  rrect(x, y, w, 56, pk(12, pu_tint(PU_VIOLET), 256))
  icon(app_glyph(A_VEGA), x + 16, y + 13, 30, PU_VIOLET)
  a = static ATB
  n = atext(AT_ST_SAYIT)
  s = slice a 0 n
  dtf(F_BODY, x + 60, y + 17, s, fit(w - 320, th_ink()))
  btn(46, x + w - 248, y + 10, 116, AT_ST_ASKV)
  btn(47, x + w - 122, y + 10, 112, AT_ST_MORE)
endfn

; line i at y
fn dr_line win:i64 i:i64 x:i64 y:i64 w:i64
  q = static SLE
  k = sl_k(i)
  n = sl_node(i)
  if k == SLK_GROUP
    sm_draw(F_BTN, x + 4, y + 2, sm_t(n, 0), fit(w / 2, th_ink()))
    why = sm(n, 1)
    if why != 0
      c = why_col(why)
      tw = sj_right(F_TINY, x + w - 4, y + 4, sj_why(why), c)
      ic(why_glyph(why), x + w - tw - 23, y + 5, 14, c)
    end
  end
  if k == SLK_ROW
    dr_set(win, n, q.u64[i])
  end
  if k == SLK_SUB
    dr_set(win, n, q.u64[i])
  end
  if k == SLK_PAGE
    dr_page(n, x, y, w)
  end
  if k == SLK_FOUND
    dr_item(n, x, y, (w << 16) | (700 + i), 1)
  end
  if k == SLK_HERO
    dr_hero(n, x, y, w)
  end
  if k == SLK_THEMES
    look_cards(x, y, w, n)
  end
  if k == SLK_SCREENS
    dr_screens(x, y, w)
  end
  if k == SLK_AGENTS
    dr_agents(x, y, w)
  end
  if k == SLK_WAITS
    rrect(x, y, w, 44, pk(12, pu_tint(PU_SLATE), 256))
    ic(140, x + 16, y + 13, 18, pu_ink(PU_SLATE))
    m = sj_k(0, AT_ST_PAGEWAITS)
    wt = static SMW
    m = sj_t(m, sm_t(wt.u64[sm(n, 1) - 1], 0))
    sj_draw(F_BODY, x + 44, y + 11, m, fit(w - 60, pu_ink(PU_SLATE)))
  end
  if k == SLK_HEAD
    dk(F_BTN, x + 4, y + 2, n, th_ink())
  end
  if k == SLK_NAME
    grp(x, y, w, 84)
    icon(72, x + 22, y + 22, 40, PU_ROSE)
    dk(F_ROWT, x + 84, y + 16, AT_ST_HOST_V, th_ink())
    dk(F_SMALL, x + 84, y + 45, AT_ST_VERNAME, th_muted())
  end
  if k == SLK_SOON
    dr_soon(x, y, w)
  end
  if k == SLK_SAYIT
    dr_sayit(x, y, w)
  end
  if k == SLK_NONE
    dk(F_BODY, x, y + 8, AT_ST_NOTFOUND, th_muted())
  end
  if k == SLK_FORM
    dr_form(win, n, x, y, w)
  end
endfn

; a page of its own: a password, the recovery key, erasing the drive, the apps
fn dr_form win:i64 f:i64 x:i64 y:i64 w:i64
  if f == SF_APPS
    set_apps(win, x, y, w)
    ret
  end
  ink = th_ink()
  rx = x + w - 20
  grp(x, y, w, 270)
  if f == SF_RKEY
    dk(F_SMALL, x + 20, y + 16, AT_ST_RK_D, th_muted())
    rk_page(win, x + 20, y + 52, w - 40)
    ret
  end
  k = AT_ST_PW_D
  if f == SF_DRIVEPW
    k = AT_ST_DP_D
  end
  n = 3
  if f == SF_ERASE
    k = AT_ST_ERASE_D
    n = 1
  end
  dk(F_SMALL, x + 20, y + 16, k, th_muted())
  fy = y + 52
  for i 0 n
    dk(F_BODY, x + 20, fy + 8, AT_ST_PW_OLD + i, ink)
    pl = sdots(win, i)
    dots = static STMP
    ds = slice dots 0 pl
    tfield(rx - 300, fy, 300, ds, sel_flag(as_get(win, SS_FIELD), i + 1))
    hit(81 + i, rx - 300, fy, 300, 36)
    fy += 48
  end
  if as_get(win, SS_MSG) > 0
    dk(F_BODY, x + 20, fy + 12, as_get(win, SS_MSG) - 1, th_acc_text())
  end
  hot_set(1)
  if f == SF_ERASE
    btn(58, rx - 180, fy + 4, 180, AT_ST_ERASE)
  else
    btn(80, rx - 180, fy + 4, 180, AT_ST_PW_SAVE)
  end
endfn

; ---------------------------------------------------------------- the window
; the first line that still shows everything after it
fn sl_last avail:i64 -> i64
  i = sl_n()
  t = 0
  while i > 0
    t += sl_h(i - 1) + sl_gap(i - 1)
    if t > avail
      break
    end
    i -= 1
  end
  if i >= sl_n()
    ret imax(sl_n() - 1, 0)
  end
  ret i
endfn

; what stands above the page: its name, after the name of what it belongs to
fn dr_ptitle win:i64 cx:i64 y:i64 cw:i64
  sec = as_get(win, SS_SEC)
  ink = th_ink()
  if as_get(win, SS_QN) != 0
    dk(F_H2, cx, y, AT_ST_RESULTS, ink)
    ret
  end
  if sec < 16
    sm_draw(F_H2, cx, y, sm_t(sm_cat(sec), 0), fit(cw, ink))
    if sec == SC_LOOK
      btn(98, cx + cw - 100, y, 100, AT_ST_UNDO)
      if theme_can_undo() == 0
        ux_off(cx + cw - 100, y, 100, 36, T_W_UNDO)
      end
    end
    ret
  end
  p = sec
  if sec >= SF_FIRST
    p = as_get(win, SS_FROM)
  end
  n = sm_page(p - 16)
  up = sm_t(sm_cat(sm(n, 3)), 0)
  if sec >= SF_FIRST
    up = sm_t(n, 0)
  end
  uw = sm_w(F_H2, up)
  sm_draw(F_H2, cx, y, up, fit(cw / 2, th_muted()))
  hit(17, cx - 4, y - 2, uw + 8, 40)
  ic(129, cx + uw + 10, y + 9, 20, th_muted())
  if sec >= SF_FIRST
    dk(F_H2, cx + uw + 40, y, AT_ST_FORM0 + sec - SF_FIRST, ink)
  else
    sm_draw(F_H2, cx + uw + 40, y, sm_t(n, 0), fit(cw - uw - 40, ink))
  end
endfn

; the search and the categories: with their words, or only their pictures in a narrow window
fn dr_side win:i64
  sec = as_get(win, SS_SEC)
  cat = sec
  if sec >= 16
    p = sec
    if sec >= SF_FIRST
      p = as_get(win, SS_FROM)
    end
    cat = sm(sm_page(p - 16), 3)
  end
  if as_get(win, SS_QN) != 0
    cat = 0 - 1
  end
  m = el_count()
  for i 0 m
    if el_get(i, EC_OFF) == 0
      t = el_get(i, EC_TAG)
      x = el_get(i, EC_X)
      y = el_get(i, EC_Y)
      w = el_get(i, EC_W)
      h = el_get(i, EC_H)
      if t == SY_FIND
        hit(16, x, y, w, 36)
        if w < SY_NARROW
          row_bg(x, y, w, 36, sel_flag(as_get(win, SS_FIELD), SF_FIELD))
          ic(19, x + (w - 20) / 2, y + 8, 20, th_ink())
        else
          q = static SQB
          qn = as_get(win, SS_QN)
          s = slice q 0 qn
          sfield(x, y, w, s, sel_flag(as_get(win, SS_FIELD), SF_FIELD))
        end
      end
      if t >= SY_CATS
        if t < SY_CATS + SM_CATS
          k = t - SY_CATS
          n = sm_cat(k)
          row_bg(x, y, w, h - 2, sel_flag(cat, k))
          hit(1 + k, x, y, w, h)
          if w < SY_NARROW
            ic(sm(n, 7), x + (w - 20) / 2, y + (h - 22) / 2, 20, pu_ink(sm(n, 3)))
          else
            ic(sm(n, 7), x + 8, y + (h - 22) / 2, 20, pu_ink(sm(n, 3)))
            sm_draw(F_BODY, x + 40, y + (h - 23) / 2, sm_t(n, 0), fit(w - 44, th_ink()))
          end
        end
      end
    end
  end
endfn

; ---------------------------------------------------------------- Lattice lays it out (shell/lattice.p, docs/LATTICE.md)
; The window is a row: the side with the search and the categories, a line, and the page with its name and its list. In the list stand the
; names of the groups and the cards, in a card its settings, in a setting its words and its control. Each can be moved, resized and hidden
; in Edit layout: a number of its own (EC_KEY) says which it is, and everything inside a setting has one below 65536 and moves with it
const SY_WHY 1
const SY_ARROW 2
const SY_CTL 3
const SY_FIND 4
const SY_TITLE 5
const SY_LINE 6
const SY_CATS 16
const SY_NARROW 120
const SY_LIST 0x10108     ; the number of the list
; text t of the map as an element, in font f: a tag with bit 62 set is one of these
fn sy_text f:i64 t:i64 line:i64 -> i64
  w = sm_w(f, t)
  i = el_text(1, w, line, imin(w, 220))
  el(i, EC_TAG, 1 << 62 | f << 32 | t)
  ret i
endfn
; that text in lines of at most w pixels: how many, drawn when col is a colour
fn sm_break tag:i64 w:i64 x:i64 y:i64 col:i64 -> i64
  f = (tag >> 32) & 0x1ffffff
  o = (tag & 0xffffffff) >> 16
  n = tag & 65535
  r = static SMR
  line = 20
  if f == F_BODY
    line = 22
  end
  a = 0
  lines = 0
  while a < n
    ; e: the end of what fits, at least one word
    e = 0
    i = a
    loop
      while i < n
        if r[o + i] == 32
          break
        end
        i += 1
      end
      m = i - a
      p = o + a
      s = slice r p m
      if dtw(f, s) > w
        if e > 0
          break
        end
      end
      e = i
      if i >= n
        break
      end
      i += 1
    end
    if col >= 0
      m = e - a
      p = o + a
      s = slice r p m
      dtf(f, x, y + lines * line, s, fit(w, col))
    end
    lines += 1
    a = e + 1
  end
  ret imax(lines, 1)
endfn
fn sy_row win:i64 k:i64 n:i64
  e = el_open(EK_ROW, 0x40000 | n)
  el_pad(e, 5, 2, 4)
  el(e, EC_MH, 52)
  el_flag(e, EF_UNIT)
  if sm(n, 2) != SK_SL
    ; no room beside its words: the control stands below. A slider stays, it is pressed by its place
    el_flag(e, EF_STACK)
  end
  if k == SLK_SUB
    i = el_box(2, 8, 8, 1)
  end
  c = el_open(EK_COL, 3)
  el(c, EC_GROW, 1)
  el_flag(c, EF_OWN)
  i = sy_text(F_BODY, sm_t(n, 0), 22)
  if sm_t(n, 1) & 65535 != 0
    i = sy_text(F_SMALL, sm_t(n, 1), 20)
  end
  if sr_says(n) != 0
    i = el_box(4, 180, 300, 18)
    el(i, EC_TAG, SY_WHY)
  end
  el_close()
  w = ctl_w(n)
  if sm(n, 1) == SR_ELSE
    if sm_app(sm(n, 3) - 128) != 0
      w = 88
    end
  end
  i = el_box(5, w, w, 36)
  el(i, EC_MAXW, w)
  el(i, EC_TAG, SY_CTL)
  if sm(n, 5) & 2 != 0
    if ss_get(S_SOON) != 0
      i = el_box(6, 34, 34, 34)
      el(i, EC_TAG, SY_ARROW)
    end
  end
  el_close()
endfn
fn sy_tree win:i64 w:i64 h:i64
  n = sl_n()
  ; the names beside the pictures, whole, as long as the page has enough beside them
  least = 36
  if w >= 760
    least = 220
  end
  r = el_open(EK_ROW, 0x10101)
  side = el_open(EK_COL, 0x10102)
  el_pad(side, 4, 3, 2)
  i = el_box(0x10103, least, 220, 36)
  el(i, EC_GROW, 1)
  el(i, EC_MAXW, 260)
  el(i, EC_TAG, SY_FIND)
  c = el_open(EK_COL, 0x10104)
  step = clamp((h - 70) / SM_CATS, 32, 42)
  for k 0 SM_CATS
    if sc_show(k) != 0
      i = el_box(0x10000 | k, least, 220, step)
      el(i, EC_GROW, 1)
      el(i, EC_MAXW, 260)
      el(i, EC_TAG, SY_CATS + k)
    end
  end
  el_close()
  el_close()
  i = el_box(0x10105, 1, 1, h)
  el(i, EC_TAG, SY_LINE)
  el_flag(i, EF_LOCK)
  page = el_open(EK_COL, 0x10106)
  el(page, EC_GROW, 8)
  el_pad(page, 6, 3, 3)
  i = el_box(0x10107, 300, 600, 40)
  el(i, EC_GROW, 1)
  el(i, EC_TAG, SY_TITLE)
  el_flag(i, EF_LOCK)
  c = el_open(EK_COL, SY_LIST)
  el(c, EC_GROW, 1)
  el_pad(c, 0, 0, 4)
  card = 0
  group = 0
  for i 0 n
    k = sl_k(i)
    m = sl_node(i)
    a = sl_card(k)
    if a != card
      if card != 0
        el_close()
        if group != 0
          el_close()
          group = 0
        end
      end
      card = a
      if a != 0
        j = el_open(EK_COL, 0x30000 | m | a << 14)
        el(j, EC_GROW, 1)
      end
    end
    if (k - SLK_GROUP) * (k - SLK_HEAD) == 0
      ; a name and the card under it are one thing
      group = 1
      j = el_open(EK_COL, 0x20000 | (m & 0xffff))
      el(j, EC_GROW, 1)
      el_pad(j, 0, 0, 2)
    end
    if a == 1
      sy_row(win, k, m)
    else
      ; the others are drawn as one thing each
      x = m
      if k == SLK_PAGE
        x = sm_page(m)
      end
      j = el_box(k << 18 | (x & 0x3ffff), 320, 600, sl_h(i))
      el(j, EC_GROW, 1)
      el(j, EC_TAG, 64 + i)
    end
  end
  if card != 0
    el_close()
  end
  if group != 0
    el_close()
  end
  el_close()
  el_close()
  el_close()
endfn
; the lines again in the order they stand in now: for each its height, the room under it, its element and the card it stands on + 1
fn sy_line i:i64 card:i64 key:i64
  l = static SLN
  q = static SLE
  c = static SLW
  e = static SLH
  n = l.u64[0]
  if n > 0
    p = q.u64[n - 1]
    e.u64[n] = e.u64[n] | (el_get(i, EC_Y) - el_get(p, EC_Y) - el_get(p, EC_H)) << 32
  end
  q.u64[n] = i
  c.u64[n] = card
  l.u64[n + 1] = key
  e.u64[n + 1] = el_get(i, EC_H)
  l.u64[0] = n + 1
endfn
fn sy_lines
  l = static SLN
  w = static SLW
  n = l.u64[0]
  ; what each was, by its place in the tree
  for i 0 n
    w.u64[i] = l.u64[i + 1]
  end
  was = static SLO
  for i 0 n
    was.u64[i] = w.u64[i]
  end
  l.u64[0] = 0
  m = el_count()
  i = 0
  while i < m
    if el_get(i, EC_KEY) == SY_LIST
      break
    end
    i += 1
  end
  root = i
  c = el_get(i, EC_KID)
  while c >= 0
    down = 0 - 1
    if el_get(c, EC_OFF) == 0
      up = el_get(c, EC_UP)
      card = 0
      if el_get(up, EC_KEY) >> 16 == 3
        card = up + 1
      end
      t = el_get(c, EC_TAG)
      if t >= 64
        sy_line(c, card, was.u64[t - 64])
      else
        if el_get(c, EC_KEY) >> 16 == 4
          k = SLK_ROW
          x = el_get(c, EC_KEY) & 0xffff
          if sm(x, 0) == SN_SUB
            k = SLK_SUB
          end
          sy_line(c, card, k << 32 | x)
        else
          down = el_get(c, EC_KID)
        end
      end
    end
    ; the next one: inside it, after it, or after what it is in
    if down >= 0
      c = down
    else
      while c != root
        d = el_get(c, EC_NEXT)
        if d >= 0
          break
        end
        c = el_get(c, EC_UP)
      end
      if c == root
        break
      end
      c = el_get(c, EC_NEXT)
    end
  end
endfn
static SLO 1024
; everything that scrolls, dy further down; and what then lies outside the list is not there
fn sy_scroll dy:i64 top:i64 low:i64
  m = el_count()
  for i 0 m
    k = el_get(i, EC_KEY) >> 16
    if (k - 2) * (k - 3) == 0
      ; a group or a card: as much of it as shows
      y = el_get(i, EC_Y) + dy
      b = imin(y + el_get(i, EC_H), low)
      y = imax(y, top)
      el(i, EC_Y, y)
      el(i, EC_H, imax(b - y, 0))
      if b <= y
        el(i, EC_OFF, 1)
      end
    end
  end
  n = sl_n()
  q = static SLE
  for j 0 n
    i = q.u64[j]
    y = el_get(i, EC_Y) + dy
    off = el_ge(top - 1, y) | el_ge(y + el_get(i, EC_H), low + 1)
    up = el_get(i, EC_UP)
    a = i
    loop
      el(a, EC_Y, el_get(a, EC_Y) + dy)
      if off != 0
        el(a, EC_OFF, 1)
      end
      a += 1
      if a >= m
        break
      end
      if el_get(a, EC_KEY) >> 16 != 0
        break
      end
      if el_get(a, EC_UP) < i
        break
      end
    end
  end
endfn

fn set_draw win:i64 x:i64 y:i64 w:i64 h:i64
  sm_fill()
  appcard(x, y, w, h)
  as_set(win, 101, 240)
  top = y + TITLEH
  low = y + h - 12
  sl_build(win, w - 312, low - top - 64)
  el_begin(0, 32)
  sy_tree(win, w, h - TITLEH)
  lt_plain(LS_WIN + A_SET, x, top, w, 30000)
  dr_side(win)
  m = el_count()
  ry = top + 64
  cx = x
  cw = w
  for i 0 m
    t = el_get(i, EC_TAG)
    if t == SY_LINE
      rrect(el_get(i, EC_X), top, 1, h - TITLEH - 1, pk(0, th_line(), 256))
      el(i, EC_H, h - TITLEH)
    end
    if t == SY_TITLE
      dr_ptitle(win, el_get(i, EC_X), el_get(i, EC_Y), el_get(i, EC_W))
    end
    if el_get(i, EC_KEY) == SY_LIST
      ry = el_get(i, EC_Y)
      cx = el_get(i, EC_X)
      cw = el_get(i, EC_W)
      el(i, EC_H, low - ry)
    end
    ; the window, the side and the page end where the window does
    if (el_get(i, EC_KEY) - 0x10101) * (el_get(i, EC_KEY) - 0x10102) * (el_get(i, EC_KEY) - 0x10106) == 0
      el(i, EC_H, h - TITLEH)
    end
  end
  as_set(win, 100, cx + cw - 260)
  sy_lines()
  n = sl_n()
  last = sl_last(low - ry)
  as_set(win, SS_LAST, last)
  ; a setting that was looked for: the page starts where it can be seen
  g = as_get(win, SS_FOUND)
  if g < 0
    g = 0 - g
    as_set(win, SS_FOUND, g)
    for i 0 n
      if sl_node(i) == g - 1
        if sl_k(i) <= SLK_SUB
          if sl_k(i) >= SLK_ROW
            as_set(win, SS_TOP, imax(i - 2, 0))
          end
        end
      end
    end
  end
  i = imin(as_get(win, SS_TOP), last)
  as_set(win, SS_TOP, i)
  if last > 0
    dr_bar(win, cx + cw + 6, ry, low - ry)
  end
  if n > 0
    q = static SLE
    wcard = static SLW
    first = i
    sy_scroll(ry - el_get(q.u64[i], EC_Y), ry, low)
    card = 0
    while i < n
      e = q.u64[i]
      if el_get(e, EC_OFF) != 0
        ; the first line is there in any case
        if i != first
          break
        end
        el(e, EC_OFF, 0)
      end
      ; a group's name does not stand at the bottom without its first setting
      if sl_k(i) == SLK_GROUP
        if i != first
          if i + 1 < n
            if el_get(q.u64[i + 1], EC_OFF) != 0
              el(e, EC_OFF, 1)
              break
            end
          end
        end
      end
      c = wcard.u64[i]
      ly = el_get(e, EC_Y)
      if c != card
        card = c
        if c != 0
          ; the card under all the lines of it that are there
          j = i
          b = ly
          while j < n
            if wcard.u64[j] != c
              break
            end
            if j != first
              if el_get(q.u64[j], EC_OFF) != 0
                break
              end
            end
            b = el_get(q.u64[j], EC_Y) + el_get(q.u64[j], EC_H)
            j += 1
          end
          grp(cx, ly, cw, b - ly)
          el(c - 1, EC_Y, ly)
          el(c - 1, EC_H, b - ly)
        end
      else
        if c != 0
          sep(cx + 20, ly, cw - 40)
        end
      end
      dr_line(win, i, el_get(e, EC_X), ly, el_get(e, EC_W))
      i += 1
    end
  end
  lt_over(LS_WIN + A_SET, win)
endfn

; the scroll bar: how much of the page is above, and a press or a drag goes there
fn dr_bar win:i64 x:i64 y:i64 h:i64
  last = as_get(win, SS_LAST)
  t = as_get(win, SS_TOP)
  kh = imax(h * (sl_n() - last) / sl_n(), 48)
  rrect(x + 6, y, 6, h, pk(3, th_muted(), 40))
  rrect(x + 6, y + (h - kh) * t / last, 6, kh, pk(3, th_muted(), 170))
  hit(18, x - 6, y, 32, h)
  ux_slider((cw() << 12) | 18, x - 6, y, 32, h)
  as_set(win, SS_BARY, y + kh / 2)
  as_set(win, SS_BARH, h - kh)
endfn

; ---------------------------------------------------------------- going places
fn set_go win:i64 sec:i64
  if sec >= SF_FIRST
    if as_get(win, SS_SEC) < SF_FIRST
      as_set(win, SS_FROM, as_get(win, SS_SEC))
    end
  end
  as_set(win, SS_SEC, sec)
  as_set(win, SS_TOP, 0)
  as_set(win, SS_QN, 0)
  as_set(win, SS_OPEN, 0)
  as_set(win, SS_FOUND, 0)
  as_set(win, SS_MSG, 0)
  set_clear(win)
endfn
; opened at one of its places by something else (a menu, the drawer, another panel): a category or a page
fn set_show win:i64 sec:i64
  if sec >= 16 + SM_PAGES
    ret
  end
  if sec == 15
    ret
  end
  set_go(win, sec)
endfn
fn set_up win:i64
  sm_fill()
  sec = as_get(win, SS_SEC)
  if as_get(win, SS_QN) != 0
    as_set(win, SS_QN, 0)
    as_set(win, SS_FIELD, 0)
    as_set(win, SS_TOP, 0)
    ret
  end
  if sec >= SF_FIRST
    set_go(win, as_get(win, SS_FROM))
    ret
  end
  if sec >= 16
    set_go(win, sm(sm_page(sec - 16), 3))
    ret
  end
endfn

; a press on region id of the frame; 1 when it was one
fn sp_click win:i64 id:i64 y:i64 -> i64
  if id < 16
    set_go(win, id - 1)
    ret 1
  end
  if id == 16
    as_set(win, SS_FIELD, SF_FIELD)
    ret 1
  end
  if id == 17
    set_up(win)
    ret 1
  end
  if id == 18
    bh = as_get(win, SS_BARH)
    if bh > 0
      last = as_get(win, SS_LAST)
      as_set(win, SS_TOP, clamp(((y - as_get(win, SS_BARY)) * last + bh / 2) / bh, 0, last))
    end
    ret 1
  end
  if id == 99
    ss_put(S_SOON, 1 - ss_get(S_SOON))
    ret 1
  end
  if id >= 130
    if id < 130 + SM_PAGES
      set_go(win, 16 + id - 130)
      ret 1
    end
  end
  if id >= 600
    if id < 664
      sp_open(win, id - 600)
      ret 1
    end
  end
  if id >= 300
    if id < 300 + NAPPS
      launch(id - 300)
      ret 1
    end
  end
  if id >= 700
    if id >= 700 + SL_MAX
      ret 0
    end
    i = id - 700
    if i < sl_n()
      n = sl_node(i)
      if sl_k(i) == SLK_FOUND
        pg = sm_on(n)
        par = n
        while sm(par, 0) == SN_SUB
          par -= 1
        end
        set_go(win, 16 + sm_pageno(pg))
        if n != pg
          as_set(win, SS_FOUND, 0 - n - 1)
          if par != n
            as_set(win, SS_OPEN, par + 1)
          end
        end
      end
    end
    ret 1
  end
  ret 0
endfn
; the arrow of a setting: its own settings come out under it, or go back
fn sp_open win:i64 low:i64
  l = sl_n()
  for i 0 l
    n = sl_node(i)
    if sl_k(i) == SLK_ROW
      if n & 63 == low
        if sm(n, 5) & 2 != 0
          if as_get(win, SS_OPEN) == n + 1
            as_set(win, SS_OPEN, 0)
          else
            as_set(win, SS_OPEN, n + 1)
          end
          ret
        end
      end
    end
  end
endfn

; how many lines a key moves the page: the arrows, the wheel (212 up, 213 down, its turns in the modifiers), Page Up and Page Down, End
fn set_rolls c:i64 mods:i64 -> i64
  if c == 202
    ret 0 - 1
  end
  if c == 203
    ret 1
  end
  if c == 212
    ret 0 - (mods >> 8)
  end
  if c == 213
    ret mods >> 8
  end
  if c == 210
    ret 0 - 6
  end
  if c == 211
    ret 6
  end
  if c == 214
    ret SL_MAX
  end
  ret 0
endfn
; keys that belong to the frame: the arrows move the page, letters search; 1 when it took this one
fn sp_key win:i64 c:i64 mods:i64 -> i64
  f = as_get(win, SS_FIELD)
  if f != 0
    if f != SF_FIELD
      ret 0
    end
  end
  d = set_rolls(c, mods)
  if c == 214
    if as_get(win, SS_QN) != 0
      ; End is the line's while something is typed in it
      d = 0
    end
  end
  if d != 0
    as_set(win, SS_TOP, clamp(as_get(win, SS_TOP) + d, 0, as_get(win, SS_LAST)))
    ret 1
  end
  if c == 27
    if as_get(win, SS_QN) != 0
      set_up(win)
    end
    as_set(win, SS_FIELD, 0)
    ret 1
  end
  if c == 13
    if as_get(win, SS_QN) != 0
      sp_click(win, 700, 0)
    end
    ret 1
  end
  if mods & 2 != 0
    ret 1
  end
  n = as_get(win, SS_QN)
  if f == 0
    if c == 8
      set_up(win)
      ret 1
    end
    if c == 32
      ret 1
    end
  end
  q = static SQB
  m = ln_edit(q, n, 32, c)
  if m != n
    as_set(win, SS_QN, m)
    as_set(win, SS_TOP, 0)
    as_set(win, SS_FIELD, SF_FIELD)
  end
  ret 1
endfn
