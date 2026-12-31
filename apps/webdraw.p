; apps/webdraw.p: the page on the screen. The fourth part of the page engine (after webdom, webcss and weblay).
; wd_paint draws the part of the page that is in view with the app SDK's own calls (rrect, dt), so the desktop's renderer, its
; fonts and its checks on a program's drawing list apply to a page like to any other window. Boxes first (their colour, their
; lines), then what stands in the lines. wd_link_at says which link is at a place, wd_find says where a named part is.

; a line around a box, inside it
fn wd_outline x:i64 y:i64 wh:i64 t:i64 col:i64
  w = wh >> 16
  h = wh & 0xffff
  p = pk(0, col, 256)
  rrect(x, y, w, t, p)
  rrect(x, y + h - t, w, t, p)
  rrect(x, y + t, t, h - t * 2, p)
  rrect(x + w - t, y + t, t, h - t * 2, p)
endfn

; the colour behind everything: the page's own, or white
fn wd_canvas -> i64
  c = 0xffffff
  nn = wmin(wg(G_NN), 200)
  for n 2 nn
    if nd(n, N_KIND) == NK_EL
      t = nd(n, N_TAG)
      own = 0
      if t == TG_HTML
        own = 1
      end
      if t == TG_BODY
        own = 1
      end
      if own != 0
        b = st(n, S_BG)
        if b >= 0
          c = b & 0xffffff
        end
      end
    end
  end
  ret c
endfn

; box n with its top left corner at (x, y) on the screen
fn wd_box n:i64 x:i64 y:i64
  w = nd(n, N_W)
  h = nd(n, N_H)
  if w <= 0
    ret
  end
  if h <= 0
    ret
  end
  bg = st(n, S_BG)
  if bg >= 0
    rrect(x, y, w, h, pk(st(n, S_RAD), bg & 0xffffff, 256 - (bg >> 24)))
  end
  col = st(n, S_BCOL)
  if col < 0
    col = st(n, S_COLOR)
  end
  p = pk(0, col, 256)
  t = st(n, S_BT)
  if t > 0
    rrect(x, y, w, wmin(t, h), p)
  end
  t = st(n, S_BB)
  if t > 0
    t = wmin(t, h)
    rrect(x, y + h - t, w, t, p)
  end
  t = st(n, S_BL)
  if t > 0
    rrect(x, y, wmin(t, w), h, p)
  end
  t = st(n, S_BR)
  if t > 0
    t = wmin(t, w)
    rrect(x + w - t, y, t, h, p)
  end
endfn

; how many of the m bytes at off fit into w pixels in font f
fn wd_fit f:i64 off:i64 m:i64 w:i64 -> i64
  t = static WTX
  w4 = w * 4
  u = 0
  for i 0 m
    u += wf_adv(f, t[off + i])
    if u > w4
      ret i
    end
  end
  ret m
endfn

; field n at (x, y), wh its width and height: when it was typed in or is being typed in, what was typed (the end of it
; when it is longer than the field), with a caret and a blue edge while it has the keys. 1 when it drew the text
fn wd_typed n:i64 x:i64 y:i64 wh:i64 -> i64
  w = wh >> 16
  h = wh & 0xffff
  r = wv_find(n)
  focus = 0
  if wg(G_FOCUSN) == n
    focus = 1
    wd_outline(x, y, wh, 2, 0x0b57d0)
  end
  if r < 0
    if focus == 0
      ret 0
    end
  end
  f = F_SMALL
  m = 0
  if r >= 0
    m = wv_len(r)
  end
  v = static WFV
  base = r * 128 + 16
  a = m
  u = 0
  w4 = (w - 16) * 4
  secret = 0
  if na_word(n, HA_TYPE) == KW_PASSWORD
    secret = 1
  end
  while a > 0
    c = v[base + a - 1]
    if secret != 0
      c = 128
    end
    u += wf_adv(f, c)
    if u > w4
      u -= wf_adv(f, c)
      break
    end
    a -= 1
  end
  ty = y + (h - wf_lh(f)) / 2
  if m > a
    if secret != 0
      d = static WFD
      k = m - a
      for i 0 k
        d[i] = 128
      end
      s = slice d 0 k
      dt(f, x + 6, ty, s, 0x101418)
    else
      at = base + a
      k = m - a
      s = slice v at k
      dt(f, x + 6, ty, s, 0x101418)
    end
  end
  if focus != 0
    rrect(x + 6 + (u >> 2) + 1, y + 5, 1, h - 10, pk(0, 0x101418, 256))
  end
  ret 1
endfn

static WFD 128

; the field or button of a form at (x, y) on the page, 0 when there is none there
fn wd_field_at x:i64 y:i64 -> i64
  fn0 = wg(G_FRN)
  for k 0 fn0
    if fr(k, FR_KIND) == FK_BOX
      fy = fr(k, FR_Y)
      if y >= fy
        if y < fy + fr(k, FR_H)
          fx = fr(k, FR_X)
          if x >= fx
            if x < fx + fr(k, FR_W)
              a = fr(k, FR_NODE)
              t = nd(a, N_TAG)
              if t == TG_INPUT
                ret a
              end
              if t == TG_BUTTON
                ret a
              end
            end
          end
        end
      end
    end
  end
  ret 0
endfn

; a picture that is not loaded, a form field or a button: piece k at (x, y)
fn wd_piece k:i64 x:i64 y:i64
  n = fr(k, FR_NODE)
  w = fr(k, FR_W)
  h = fr(k, FR_H)
  tag = nd(n, N_TAG)
  if tag == TG_IMG
    r = wi_find(n)
    if r >= 0
      if wi_get(r, 1) == 2
        ; the pixels are with the desktop: the part of them that lies between the page's first and last line on the screen
        pw = wmin(w, wi_get(r, 5))
        ph = wmin(h, wi_get(r, 6))
        sy = 0
        if y < wg(G_CLIP0)
          sy = wg(G_CLIP0) - y
        end
        if y + ph > wg(G_CLIP1)
          ph = wg(G_CLIP1) - y
        end
        if ph > sy
          if pw > 0
            pic_show(wi_get(r, 2), (x << 32) | (y + sy), (pw << 16) | (ph - sy), sy)
          end
        end
        ret
      end
    end
  end
  off = fr(k, FR_OFF)
  m = fr(k, FR_LEN)
  f = F_SMALL
  ink = 0x5f6368
  tx = x + 6
  wh = (w << 16) | h
  field = 0
  if tag == TG_INPUT
    field = 1
  end
  if tag == TG_SELECT
    field = 1
  end
  if tag == TG_TEXTAREA
    field = 1
  end
  if field != 0
    ty = na_word(n, HA_TYPE)
    press = 0
    if ty == KW_SUBMIT
      press = 1
    end
    if ty == KW_RESET
      press = 1
    end
    if ty == TG_BUTTON
      press = 1
    end
    if press != 0
      rrect(x, y, w, h, pk(5, 0xe9e9ed, 256))
      ink = 0x101418
      tw = wf_w4(f, off, m) >> 2
      if tw < w
        tx = x + (w - tw) / 2
      end
    else
      rrect(x, y, w, h, pk(0, 0xffffff, 256))
      if na_find(n, HA_VALUE) >= 0
        ink = 0x101418
      end
    end
    wd_outline(x, y, wh, 1, 0x8a8f98)
    if wv_tickable(n) != 0
      if wv_ticked(n) != 0
        rrect(x + 3, y + 3, w - 6, h - 6, pk(2, 0x0b57d0, 256))
      end
      ret
    end
    if press == 0
      if ty == KW_PASSWORD
        if na_find(n, HA_VALUE) >= 0
          ; one the page filled in itself is shown as dots too
          r = wv_row(n)
        end
      end
      if wv_typed(n) != 0
        if wd_typed(n, x, y, wh) != 0
          ret
        end
      end
    end
  else
    rrect(x, y, w, h, pk(0, 0xeef0f3, 256))
    wd_outline(x, y, wh, 1, 0xd3d7de)
  end
  if m == 0
    ret
  end
  if h < 18
    ret
  end
  m = wd_fit(f, off, m, w - 12)
  if m == 0
    ret
  end
  tb = static WTX
  s = slice tb off m
  ty2 = y + 4
  if tag != TG_TEXTAREA
    ty2 = y + (h - wf_lh(f)) / 2
  end
  dt(f, tx, ty2, s, ink)
endfn

; ---------------------------------------------------------------- words looked for in the page
; WFQ: the words, in small letters, G_FQN bytes (0: nothing is looked for). WFM: where each place that has them starts in WTX, in
; order, G_FQC of them, WFM_N at most; G_FQK is the one the reader is at. Words are found inside one piece of text of the page, also
; when it goes on in the next line, but not from one into another (half of them bold, say)
const G_FQN 56
const G_FQC 57
const G_FQK 58
static WFQ 128
const WFM_N 1000
static WFM 8000

fn wd_search
  wg_set(G_FQC, 0)
  q = wg(G_FQN)
  if q == 0
    ret
  end
  f = static WFQ
  t = static WTX
  m = static WFM
  c = 0
  fn0 = wg(G_FRN)
  k = 0
  while k < fn0
    if fr(k, FR_KIND) != FK_TEXT
      k += 1
      cont
    end
    n = fr(k, FR_NODE)
    a = fr(k, FR_OFF)
    e = a
    while k < fn0
      if fr(k, FR_NODE) != n
        break
      end
      if fr(k, FR_KIND) != FK_TEXT
        break
      end
      if fr(k, FR_OFF) < e
        break
      end
      e = fr(k, FR_OFF) + fr(k, FR_LEN)
      k += 1
    end
    while a + q <= e
      i = 0
      while i < q
        if w_lower(t[a + i]) != f[i]
          break
        end
        i += 1
      end
      if i == q
        if c < WFM_N
          m.u64[c] = a
          c += 1
        end
        a += q
      else
        a += 1
      end
    end
  end
  wg_set(G_FQC, c)
  if wg(G_FQK) >= c
    wg_set(G_FQK, 0)
  end
endfn

; the line place k is on
fn wd_match_y k:i64 -> i64
  m = static WFM
  at = m.u64[k]
  fn0 = wg(G_FRN)
  for i 0 fn0
    if fr(i, FR_KIND) == FK_TEXT
      o = fr(i, FR_OFF)
      if at >= o
        if at < o + fr(i, FR_LEN)
          ret fr(i, FR_Y)
        end
      end
    end
  end
  ret 0
endfn

; the first place at line y or under it becomes the reader's
fn wd_match_from y:i64
  c = wg(G_FQC)
  wg_set(G_FQK, 0)
  for k 0 c
    if wd_match_y(k) >= y
      wg_set(G_FQK, k)
      break
    end
  end
endfn

; a mark behind what was found in the n bytes at off, drawn at (x, y) in font f
fn wd_marks off:i64 n:i64 f:i64 x:i64 y:i64
  m = static WFM
  q = wg(G_FQN)
  c = wg(G_FQC)
  lo = 0
  hi = c
  while lo < hi
    mid = (lo + hi) / 2
    if m.u64[mid] + q <= off
      lo = mid + 1
    else
      hi = mid
    end
  end
  while lo < c
    a = m.u64[lo]
    if a >= off + n
      break
    end
    e = wmin(a + q, off + n)
    if a < off
      a = off
    end
    col = 0xffe28a
    if lo == wg(G_FQK)
      col = 0xff9f43
    end
    x0 = wf_w4(f, off, a - off) >> 2
    x1 = wf_w4(f, off, e - off) >> 2
    rrect(x + x0, y, x1 - x0, wf_lh(f), pk(2, col, 256))
    lo += 1
  end
endfn

; the page from its line sy down, vh lines of it, with the page's left edge at ox and line sy at oy on the screen
fn wd_paint ox:i64 oy:i64 sy:i64 vh:i64
  wg_set(G_CLIP0, oy)
  wg_set(G_CLIP1, oy + vh)
  rrect(ox, oy, wg(G_VW), vh, pk(0, wd_canvas(), 256))
  nn = wg(G_NN)
  bot = sy + vh
  for n 2 nn
    if nd(n, N_FL) & NF_BOX != 0
      y = nd(n, N_Y)
      if y < bot
        if y + nd(n, N_H) > sy
          if st(n, S_FL) & SF_HIDDEN == 0
            wd_box(n, ox + nd(n, N_X), oy + y - sy)
          end
        end
      end
    end
  end
  tb = static WTX
  fn0 = wg(G_FRN)
  for k 0 fn0
    y = fr(k, FR_Y)
    h = fr(k, FR_H)
    if y < bot
      if y + h > sy
        n = fr(k, FR_NODE)
        kind = fr(k, FR_KIND)
        sn = n
        if nd(n, N_KIND) == NK_TEXT
          sn = nd(n, N_PAR)
        end
        if st(sn, S_FL) & SF_HIDDEN == 0
          x = ox + fr(k, FR_X)
          yy = oy + y - sy
          if kind == FK_BOX
            wd_piece(k, x, yy)
          else
            w = fr(k, FR_W)
            f = st(sn, S_FONT)
            col = st(sn, S_COLOR)
            if kind == FK_TEXT
              if nd(sn, N_FL) & NF_BOX == 0
                bg = st(sn, S_BG)
                if bg >= 0
                  rrect(x - 1, yy, w + 2, h, pk(2, bg & 0xffffff, 256 - (bg >> 24)))
                end
              end
            end
            off = fr(k, FR_OFF)
            m = wmin(fr(k, FR_LEN), 2000)
            if kind == FK_TEXT
              if wg(G_FQC) != 0
                wd_marks(off, m, f, x, yy)
              end
            end
            s = slice tb off m
            dt(f, x, yy, s, col)
            fl = st(sn, S_FL)
            if kind == FK_TEXT
              asc = wf_asc(f)
              if fl & SF_UNDER != 0
                rrect(x, yy + asc + 1, w, 1, pk(0, col, 256))
              end
              if fl & SF_STRIKE != 0
                rrect(x, yy + asc * 2 / 3, w, 1, pk(0, col, 256))
              end
            end
          end
        end
      end
    end
  end
endfn

; the link at (x, y) of the page: its <a> element, or 0
fn wd_link_at x:i64 y:i64 -> i64
  fn0 = wg(G_FRN)
  for k 0 fn0
    fy = fr(k, FR_Y)
    if y >= fy
      if y < fy + fr(k, FR_H)
        fx = fr(k, FR_X)
        if x >= fx
          if x < fx + fr(k, FR_W)
            a = fr(k, FR_NODE)
            while a > 1
              if nd(a, N_TAG) == TG_A
                if na_find(a, HA_HREF) >= 0
                  ret a
                end
              end
              a = nd(a, N_PAR)
            end
          end
        end
      end
    end
  end
  ; no words there: the box on top at that place, when it is a link or stands in one
  n = wg(G_NN) - 1
  while n > 1
    if nd(n, N_FL) & NF_BOX != 0
      by = nd(n, N_Y)
      if y >= by
        if y < by + nd(n, N_H)
          bx = nd(n, N_X)
          if x >= bx
            if x < bx + nd(n, N_W)
              if st(n, S_FL) & SF_HIDDEN == 0
                a = n
                while a > 1
                  if nd(a, N_TAG) == TG_A
                    if na_find(a, HA_HREF) >= 0
                      ret a
                    end
                  end
                  a = nd(a, N_PAR)
                end
                ret 0
              end
            end
          end
        end
      end
    end
    n -= 1
  end
  ret 0
endfn

; how far down the page the element with this id (or the <a name>) stands, -1 when there is none
fn wd_find h:i64 -> i64
  nn = wg(G_NN)
  hit = 0
  for n 2 nn
    if nd(n, N_KIND) == NK_EL
      if nd(n, N_ID) == h
        hit = n
        break
      end
      if nd(n, N_TAG) == TG_A
        k = na_find(n, HA_NAME)
        if k >= 0
          if wh_tx(na_off(k), na_len(k), 0) == h
            hit = n
            break
          end
        end
      end
    end
  end
  if hit == 0
    ret -1
  end
  if nd(hit, N_FL) & NF_BOX != 0
    ret nd(hit, N_Y)
  end
  ; not a box: the first piece that stands in it or after it
  fn0 = wg(G_FRN)
  for k 0 fn0
    a = fr(k, FR_NODE)
    if a >= hit
      ret fr(k, FR_Y)
    end
  end
  ret -1
endfn
