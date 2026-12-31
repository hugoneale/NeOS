; apps/webdev.p: the tools for people who make web pages, at the bottom of the window (Ctrl+Shift+I or J): what the page's scripts said, with a line
; to try things in; the page as a tree, as its scripts have made it; and what was asked of the network. Everything runs inside the page's own
; engine, with the page's rights: nothing here can do more than the page itself.
; WDV words: 0 1 while the tools are there, 1 which of the three is shown, 2 bytes in the line that is typed, 3 how many rows it is moved up
; from the end (the tree: down from the start), 4 1 while the keys go there, 5 how many lines were given before (WVH), 6 which of them is in
; the line, counted back, 0 for none, 7 bytes of the tree (WVT), 8 how many requests were noted (WVN), 9 their clock at the start of the page
static WDV 128
static WVI 1024
const DV_IMAX 1000
; the last 16 lines given, a kilobyte each: the length, then the bytes
static WVH 16384
const WVT_MAX 131072
static WVT 131080
; the last 64 requests, 256 bytes each. Words: 0 when, in ms, 1 how long it took plus 1 (0: still on its way), 2 what the site answered (0 nothing),
; 3 how many bytes, 4 the length of the address, 5 the method, 8 letters; the address from byte 48 on
static WVN 16384

fn wk k:i64 -> i64
  w = static WDV
  ret w.u64[k]
endfn

fn wks k:i64 v:i64
  w = static WDV
  w.u64[k] = v
endfn

; how many pixels of the window they take
fn wk_h h:i64 -> i64
  if wk(0) == 0
    ret 0
  end
  ret wmax(wmin(h * 2 / 5, 340), 120)
endfn

; ---------------------------------------------------------------- what is asked of the network
fn wk_ask u:buf how:i64
  b = static WVN
  k = (wk(8) & 63) * 256
  n = wmin(len(u), 208)
  b.u64[k / 8] = ww_ticks()
  b.u64[k / 8 + 1] = 0
  b.u64[k / 8 + 2] = 0
  b.u64[k / 8 + 3] = 0
  b.u64[k / 8 + 4] = n
  b.u64[k / 8 + 5] = how
  for i 0 n
    b[k + 48 + i] = u[i]
  end
  wks(8, wk(8) + 1)
endfn

; the last one is there (code 0) or came to nothing
fn wk_got code:i64
  if wk(8) == 0
    ret
  end
  b = static WVN
  k = ((wk(8) - 1) & 63) * 32
  if b.u64[k + 1] != 0
    ret
  end
  b.u64[k + 1] = ww_ticks() - b.u64[k] + 1
  if code != 0
    ret
  end
  b.u64[k + 3] = page_size()
  t = static WWE
  o = slice t 64 16
  if page_part(0, o) < 12
    ret
  end
  b.u64[k + 2] = (t[73] - 48) * 100 + (t[74] - 48) * 10 + t[75] - 48
endfn

; another page is asked for: what the last one said and asked for goes
fn wk_new
  l = static WWL
  l.u64[0] = 0
  wks(8, 0)
  wks(3, 0)
endfn

; ---------------------------------------------------------------- what the person does
fn wk_open
  if wk(0) != 0
    wks(0, 0)
    wks(4, 0)
    ret
  end
  wks(0, 1)
  wks(4, 1)
  wks(3, 0)
  bg_set(B_FOCUS, 0)
  wk_ready()
  if wk(1) == 1
    wk_tree()
  end
endfn

; a page without scripts has no engine yet: it gets one now
fn wk_ready
  oc_ = 0
  if bg(B_STATE) != BS_PAGE
    oc_ = 1
  end
  if oc_ == 0
    if bg(B_PLAIN) != 0
      oc_ = 1
    end
  end
  if oc_ == 0
    if pj(0) != 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret
  end
  ww_begin()
  bg_set(B_LW, 0)
endfn

; the page as text, made anew
fn wk_tree
  wks(7, 0)
  if pj(0) == 0
    ret
  end
  r = pj_call(JA_tree, 0)
  pj_soon()
  if (r >> 48) != JT_STR
    ret
  end
  b = static WVT
  o = slice b 0 WVT_MAX
  wks(7, ww_put(r, o))
endfn

fn wk_run
  i = static WVI
  h = static WVH
  n = wk(2)
  if n == 0
    ret
  end
  k = (wk(5) & 15) * 1024
  h.u64[k / 8] = n
  for j 0 n
    h[k + 8 + j] = i[j]
  end
  wks(5, wk(5) + 1)
  wks(6, 0)
  wks(2, 0)
  wks(3, 0)
  s = slice i 0 n
  if pj(0) == 0
    wk_ready()
    if pj(0) == 0
      ret
    end
  end
  v = js_utf(s, n)
  ww_say(7, v)
  js_push(js_utf(s, n))
  r = pj_call(JA_run, 1)
  ww_soon()
endfn

; one of the lines given before comes back: d 1 further back, -1 nearer
fn wk_before d:i64
  k = wk(6) + d
  oc_ = 0
  if k < 0
    oc_ = 1
  end
  if oc_ == 0
    if k > wk(5)
      oc_ = 1
    end
  end
  if oc_ == 0
    if k > 15
      oc_ = 1
    end
  end
  if oc_ != 0
    ret
  end
  wks(6, k)
  wks(2, 0)
  if k == 0
    ret
  end
  h = static WVH
  i = static WVI
  o = ((wk(5) - k) & 15) * 1024
  n = h.u64[o / 8]
  for j 0 n
    i[j] = h[o + 8 + j]
  end
  wks(2, n)
endfn

fn wk_move d:i64
  ; the console is read from its end, the others from their start
  if wk(1) == 0
    d = 0 - d
  end
  wks(3, wmax(wk(3) + d, 0))
endfn

; a key: 1 when it was for the tools
fn wk_key c:i64 mods:i64 -> i64
  if mods == 12
    x = c | 32
    oc_ = 0
    if x == 105
      oc_ = 1
    end
    if oc_ == 0
      if x == 106
        oc_ = 1
      end
    end
    if oc_ == 0
      if x == 9
        oc_ = 1
      end
    end
    if oc_ == 0
      if x == 10
        oc_ = 1
      end
    end
    if oc_ != 0
      wk_open()
      ret 1
    end
  end
  oc_ = 0
  if wk(0) == 0
    oc_ = 1
  end
  if oc_ == 0
    if wk(4) == 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  oc_ = 0
  if (mods & 4) != 0
    if c == 108
      oc_ = 1
    end
  end
  if oc_ == 0
    if (mods & 4) != 0
      if c == 102
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if (mods & 4) != 0
      if c == 116
        oc_ = 1
      end
    end
  end
  if oc_ != 0
    wks(4, 0)
  end
  oc_ = 0
  if c == 212
    oc_ = 1
  end
  if oc_ == 0
    if c == 213
      oc_ = 1
    end
  end
  if oc_ == 0
    if (mods & 6) != 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  if c == 27
    wk_open()
    ret 1
  end
  if c == 210
    wk_move(0 - 8)
    ret 1
  end
  if c == 211
    wk_move(8)
    ret 1
  end
  if wk(1) != 0
    ret 0
  end
  oc_ = 0
  if c == 13
    oc_ = 1
  end
  if oc_ == 0
    if c == 10
      oc_ = 1
    end
  end
  if oc_ != 0
    wk_run()
    ret 1
  end
  if c == 202
    wk_before(1)
    ret 1
  end
  if c == 203
    wk_before(0 - 1)
    ret 1
  end
  oc_ = 0
  if c == 8
    oc_ = 1
  end
  if oc_ == 0
    if c >= 32
      if c <= 126
        oc_ = 1
      end
    end
  end
  if oc_ != 0
    i = static WVI
    wks(2, uw_edit(i, wk(2), DV_IMAX, c))
  end
  ret 1
endfn

; a press on hit k of theirs; 0 when it is none
fn wk_hit k:i64 -> i64
  oc_ = 0
  if k < 50
    oc_ = 1
  end
  if oc_ == 0
    if k > 56
      oc_ = 1
    end
  end
  if oc_ != 0
    wks(4, 0)
    ret 0
  end
  wks(4, 1)
  bg_set(B_FOCUS, 0)
  wg_set(G_FOCUSN, 0)
  if k >= 51
    if k <= 53
      wks(1, k - 51)
      wks(3, 0)
      if k == 52
        wk_ready()
        wk_tree()
      end
    end
  end
  if k == 54
    l = static WWL
    if wk(1) == 0
      l.u64[0] = 0
    end
    if wk(1) == 2
      wks(8, 0)
    end
    if wk(1) == 1
      wk_tree()
    end
    wks(3, 0)
  end
  if k == 55
    wk_open()
  end
  ret 1
endfn

; ---------------------------------------------------------------- what is seen of them
; the rows of text b[a, e) that begins at row r: each cut at n letters. They are written from y on when they are among those seen, top to top + rows;
; how many there are
fn wk_rows b:buf at:i64 n:i64 r:i64 p:i64 -> i64
  ; p: where the words of the place are (WVP)
  q = static WVP
  a = at >> 32
  e = at & 0xffffffff
  k = 0
  loop
    z = wmin(a + n, e)
    ; not in the middle of a letter
    loop
      if z >= e
        break
      end
      if z <= a + 1
        break
      end
      if (b[z] & 0xc0) != 0x80
        break
      end
      z -= 1
    end
    y = r + k - q.u64[0]
    if y >= 0
      if y < q.u64[1]
        a1_ = z - a
        s = slice b a a1_
        dtf(F_MONO2, p, q.u64[2] + y * q.u64[3], s, fit(q.u64[4], q.u64[5]))
      end
    end
    a = z
    k += 1
    if a >= e
      break
    end
  end
  ret k
endfn
; WVP: 0 the first row that is seen, 1 how many are, 2 where the first is, 3 how high one is, 4 how wide, 5 the colour, 6 how many letters fit
static WVP 64

fn wk_draw w:i64 h:i64
  if wk(0) == 0
    ret
  end
  ph = wk_h(h)
  top = h - ph
  p = static WVP
  t = static BRT
  rrect(0, top, w, ph, pk(0, th_card(), 256))
  rrect(0, top, w, 1, pk(0, th_line(), 256))
  hit(50, 0, top, w, ph)
  x = 10
  for i 0 3
    on = 0
    if wk(1) == i
      on = 1
    end
    bw = dkw(F_SMALL, AT_DV_CONS + i) + 22
    if on != 0
      rrect(x, top + 6, bw, 26, pk(8, th_field(), 256))
    end
    dkc(F_SMALL, x, bw, top + 11, AT_DV_CONS + i, th_ink())
    hit(51 + i, x, top + 4, bw, 30)
    x += bw + 4
  end
  k = AT_DV_CLEAR
  if wk(1) == 1
    k = AT_DV_AGAIN
  end
  bw = dkw(F_SMALL, k) + 22
  dkc(F_SMALL, w - 44 - bw, bw, top + 11, k, th_muted())
  hit(54, w - 44 - bw, top + 4, bw, 30)
  t[0] = 140
  s = slice t 0 1
  dsc(F_ROWT, w - 40, top + 8, s, fit(30, th_muted()))
  hit(55, w - 40, top + 4, 34, 30)
  rh = wf_lh(F_MONO2)
  adv = wmax(wf_adv(F_MONO2, 109), 4)
  p.u64[2] = top + 40
  p.u64[3] = rh
  p.u64[4] = w - 34
  p.u64[5] = th_ink()
  bottom = h - 6
  if wk(1) == 0
    bottom = h - 34
  end
  rows = wmax((bottom - top - 40) / rh, 1)
  p.u64[1] = rows
  n = wmax((w - 40) * 4 / adv, 8)
  p.u64[6] = n
  if wk(1) < 1
    if wk(1) == 0
      wk_console(w, h, n)
    end
  else
    if wk(1) == 1
      wk_text()
    else
      if wk(1) == 2
        wk_net(w)
      end
    end
  end
endfn

fn wk_console w:i64 h:i64 n:i64
  p = static WVP
  l = static WWL
  t = static BRT
  z = l.u64[0]
  ; twice: how many rows there are, then those that are seen
  p.u64[0] = 0
  seen = p.u64[1]
  p.u64[1] = 0
  all = wk_lines(z, n)
  over = wmax(all - seen, 0)
  wks(3, wmin(wk(3), over))
  p.u64[0] = over - wk(3)
  p.u64[1] = seen
  all = wk_lines(z, n)
  y = h - 32
  rrect(0, y, w, 1, pk(0, th_line(), 256))
  t[0] = 62
  s = slice t 0 1
  dt(F_MONO2, 10, y + 8, s, th_acc())
  i = static WVI
  m = wk(2)
  a = wmax(m - (n - 3), 0)
  a1_ = m - a
  s = slice i a a1_
  x = 26 + dt(F_MONO2, 26, y + 8, s, th_ink())
  if wk(4) != 0
    rrect(x + 1, y + 7, 2, p.u64[3], pk(0, th_acc(), 256))
  else
    if m == 0
      dk(F_SMALL, 26, y + 8, AT_DV_HINT, th_muted())
    end
  end
endfn

fn wk_lines z:i64 n:i64 -> i64
  p = static WVP
  l = static WWL
  b = slice l 8 16376
  i = 0
  r = 0
  while i < z
    e = i
    while e < z
      if b[e] == 10
        break
      end
      e += 1
    end
    how = b[i] - 48
    c = th_ink()
    if how == 1
      c = 0xb26a00
    end
    oc_ = 0
    if how == 2
      oc_ = 1
    end
    if oc_ == 0
      if how == 5
        oc_ = 1
      end
    end
    if oc_ != 0
      c = 0xc62828
    end
    if how == 7
      c = th_acc()
    end
    if how == 8
      c = th_muted()
    end
    p.u64[5] = c
    if how == 6
      y = r - p.u64[0]
      if y >= 0
        if y < p.u64[1]
          k = AT_DV_SLOW
          if b[i + 1] == 50
            k = AT_DV_FULL
          end
          dk(F_SMALL, 24, p.u64[2] + y * p.u64[3], k, 0xc62828)
        end
      end
      r += 1
    else
      if how == 7
        y = r - p.u64[0]
        t = static BRT
        t[0] = 62
        s = slice t 0 1
        if y >= 0
          if y < p.u64[1]
            dt(F_MONO2, 10, p.u64[2] + y * p.u64[3], s, th_acc())
          end
        end
      end
      r += wk_rows(b, ((i + 1) << 32) | e, n, r, 24)
    end
    i = e + 1
  end
  ret r
endfn

fn wk_text
  p = static WVP
  b = static WVT
  z = wk(7)
  if z == 0
    dk(F_SMALL, 24, p.u64[2], AT_DV_NONE, th_muted())
    ret
  end
  ; no further than to the last row
  p.u64[0] = wk(3)
  i = 0
  r = 0
  while i < z
    e = i
    while e < z
      if b[e] == 10
        break
      end
      e += 1
    end
    s = slice b 0 z
    c = i
    while c < e
      if b[c] != 32
        break
      end
      c += 1
    end
    p.u64[5] = th_ink()
    if b[c] == 60
      p.u64[5] = 0x1f5fbf
    end
    if b[c] == 60
      if th_dark() != 0
        p.u64[5] = 0x8ab4f8
      end
    end
    r += wk_rows(s, (i << 32) | e, p.u64[6], r, 14)
    i = e + 1
  end
  wks(3, wmin(wk(3), wmax(r - p.u64[1], 0)))
endfn

fn wk_net w:i64
  p = static WVP
  b = static WVN
  t = static BRT
  n = wk(8)
  m = wmin(n, 64)
  if m == 0
    dk(F_SMALL, 24, p.u64[2], AT_DV_QUIET, th_muted())
    ret
  end
  wks(3, wmin(wk(3), wmax(m - p.u64[1], 0)))
  i = 0
  loop
    if i >= p.u64[1]
      break
    end
    if i + wk(3) >= m
      break
    end
    ; the newest first
    k = ((n - 1 - i - wk(3)) & 63) * 256
    y = p.u64[2] + i * p.u64[3]
    c = th_ink()
    st = b.u64[k / 8 + 2]
    oc_ = 0
    if st >= 400
      oc_ = 1
    end
    if oc_ == 0
      if st == 0
        if b.u64[k / 8 + 1] != 0
          oc_ = 1
        end
      end
    end
    if oc_ != 0
      c = 0xc62828
    end
    a1_ = k + 40
    s = slice b a1_ 8
    z = 0
    while z < 8
      if s[z] == 0
        break
      end
      z += 1
    end
    a2_ = k + 40
    s = slice b a2_ z
    dt(F_MONO2, 14, y, s, th_muted())
    e = 0
    if st != 0
      e = br_dig(0, st)
    else
      if b.u64[k / 8 + 1] != 0
        t[0] = 45
        e = 1
      else
        t[0] = 46
        t[1] = 46
        t[2] = 46
        e = 3
      end
    end
    s = slice t 0 e
    dt(F_MONO2, 84, y, s, c)
    if b.u64[k / 8 + 1] != 0
      e = br_dig(0, b.u64[k / 8 + 1] - 1)
      t[e] = 32
      t[e + 1] = 109
      t[e + 2] = 115
      a3_ = e + 3
      s = slice t 0 a3_
      dt(F_MONO2, 130, y, s, th_muted())
      e = br_dig(0, (b.u64[k / 8 + 3] + 1023) / 1024)
      t[e] = 32
      t[e + 1] = 75
      t[e + 2] = 66
      a4_ = e + 3
      s = slice t 0 a4_
      dt(F_MONO2, 214, y, s, th_muted())
    end
    a5_ = k + 48
    a6_ = b.u64[k / 8 + 4]
    s = slice b a5_ a6_
    dtf(F_MONO2, 300, y, s, fit(wmax(w - 320, 20), c))
    i += 1
  end
endfn
