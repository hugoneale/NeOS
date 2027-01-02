; apps/webhome.p: the Browser's own two pages, drawn by itself and not from HTML: what a new tab shows (the search field, the bookmarks as tiles, what
; was read last) and the settings; and the pictures of the sites, which stand in tabs, bookmarks, history and on those tiles. docs/BROWSER.md.
; ---------------------------------------------------------------- the sites' pictures
; a site's picture is asked for once, when a page of it is there and the network has nothing else to do: the one the page names, else /favicon.ico.
; It is decoded here like any picture of a page and kept as 32 x 32 points of 0xAARRGGBB.
; for each of 64 sites four words: 0 the number of its name (bb_hash), 0 free, 1 1 it is there, 2 there is none, 4 5 it was asked for once, twice, 2 when it
; was last looked at, 3 free
static BFH 2048
static BFP 262144
; the same points over black and over white: how much of each is see-through follows from the two
static BFA 8192
; which picture the desktop has for each tab (tk_site)
static BFT 256
const BF_N 64
; the marks of a request for one (BRXK, apps/web.p)
const BF_ASK 0xfffff

fn bi_find h:i64 -> i64
  t = static BFH
  for i 0 BF_N
    if t.u64[i * 4] == h
      ret i
    end
  end
  ret 0 - 1
endfn

; a place for site h: a free one, else the one not looked at for the longest time
fn bi_new h:i64 -> i64
  t = static BFH
  k = 0
  for i 0 BF_N
    if t.u64[i * 4] == 0
      t.u64[i * 4 + 2] = 0
    end
    if t.u64[i * 4 + 2] < t.u64[k * 4 + 2]
      k = i
    end
  end
  t.u64[k * 4] = h
  t.u64[k * 4 + 1] = 0
  t.u64[k * 4 + 2] = ww_ticks() + 1
  ret k
endfn

; the number of the site of the page that is shown
fn bi_here -> i64
  n = bg(B_ULEN)
  oc_ = 0
  if bg(B_STATE) != BS_PAGE
    oc_ = 1
  end
  if oc_ == 0
    if n < 9
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  u = static BRU
  s = slice u 0 n
  ret bb_hash(8, ck_hend(s), u)
endfn

; the picture's points of place i over the colour of the bars go to the desktop, once as they are and once half as large
fn bi_paint i:i64
  y = 0
  x = 0
  p = static BFP
  row = static PWR
  c0 = th_card()
  ax = (i & 15) * 32
  ay = (i >> 4) * 48
  o = i * 1024
  for y 0 32
    for x 0 32
      c = p.u32[o + y * 32 + x]
      row.u32[x + (y & 15) * 32] = pw_mixc(c & 0xffffff, c0, c >> 24)
    end
    if (y & 15) == 15
      s = slice row 0 2048
      d_pix_box(bb(21) - 1, (ax << 16) | (ay + y - 15), 32, s)
    end
  end
  for y 0 16
    for x 0 16
      cr = 0
      cg = 0
      cb_ = 0
      ca = 0
      for k 0 4
        c = p.u32[o + (y * 2 + (k >> 1)) * 32 + x * 2 + (k & 1)]
        a = c >> 24
        cr += ((c >> 16) & 255) * a
        cg += ((c >> 8) & 255) * a
        cb_ += (c & 255) * a
        ca += a
      end
      c = 0
      if ca != 0
        c = ((cr / ca) << 16) | ((cg / ca) << 8) | (cb_ / ca)
      end
      row.u32[y * 16 + x] = pw_mixc(c, c0, ca / 4)
    end
  end
  s = slice row 0 1024
  d_pix_box(bb(21) - 1, (ax << 16) | (ay + 32), 16, s)
endfn

; the picture of site h, 16 to 20 or 32 large; 0 when there is none
fn bi_show h:i64 x:i64 y:i64 s:i64 -> i64
  i = bi_find(h)
  if i < 0
    ret 0
  end
  t = static BFH
  t.u64[i * 4 + 2] = ww_ticks() + 1
  if t.u64[i * 4 + 1] != 1
    ret 0
  end
  if bb(21) == 0
    r = d_pix_new(512, 192)
    if r <= 0
      ret 0
    end
    bbs(21, r + 1)
    bbs(22, 0)
  end
  if bb(22) != th_card() + 1
    bbs(22, th_card() + 1)
    for k 0 BF_N
      if t.u64[k * 4] != 0
        if t.u64[k * 4 + 1] == 1
          bi_paint(k)
        end
      end
    end
  end
  ax = (i & 15) * 32
  ay = (i >> 4) * 48
  z = 32
  if s < 32
    x += (s - 16) / 2
    y += (s - 16) / 2
    z = 16
    ay += 32
  end
  pic_show((bb(21) - 1) | (100 << 8), (x << 32) | y, (z << 16) | z, (ax << 32) | ay)
  ret 1
endfn

; the <link> of the page that names its picture; 0 none
fn bi_link -> i64
  tx = static WTX
  best = 0
  a1_ = wg(G_NN)
  for n 2 a1_
    if nd(n, N_KIND) == NK_EL
      if nd(n, N_TAG) == TG_LINK
        if best < 0x100000
          k = na_find(n, HA_REL)
          if k >= 0
            if na_find(n, HA_HREF) >= 0
              a = na_off(k)
              z = a + na_len(k)
              ; "icon" as a word of its own; "apple-touch-icon" only when there is nothing else, "mask-icon" never
              p = a
              while p + 4 <= z
                if bb_low(tx[p]) == 105
                  if bb_low(tx[p + 1]) == 99
                    if bb_low(tx[p + 2]) == 111
                      if bb_low(tx[p + 3]) == 110
                        if p == a
                          best = n
                        end
                        if p > a
                          if tx[p - 1] == 32
                            best = n
                          end
                          if tx[p - 1] == 45
                            if best == 0
                              if bb_low(tx[a]) == 97
                                best = n
                              end
                            end
                          end
                        end
                      end
                    end
                  end
                end
                p += 1
              end
            end
          end
        end
      end
    end
  end
  ret best
endfn

; the picture of the site that is shown is asked for when it was not yet; 1 when something is on its way
fn bi_want -> i64
  j = 0
  h = bi_here()
  oc_ = 0
  if h == 0
    oc_ = 1
  end
  if oc_ == 0
    if bg(B_XLOAD) != 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  i = bi_find(h)
  if i < 0
    i = bi_new(h)
  end
  t = static BFH
  s = t.u64[i * 4 + 1]
  if s != 0
    if s != 4
      ret 0
    end
  end
  if s == 0
    s = 3
  end
  t.u64[i * 4 + 1] = s + 1
  bbs(20, i)
  x = static BRX
  xl = static BRXL
  xk = static BRXK
  n = bi_link()
  m = 0
  if n != 0
    k = na_find(n, HA_HREF)
    off = na_off(k)
    m = wmin(na_len(k), 3000)
    if br_isdata(off, m) != 0
      bi_bytes(i, br_data(off, na_len(k), 0))
      ret 0
    end
    tx = static WTX
    b = static BRT
    for j 0 m
      b[j] = tx[off + j]
    end
    u = static BRU
    a1_ = bg(B_ULEN)
    base = slice u 0 a1_
    m = br_resolve(base, m)
    o = static BRO
    if m > BR_XW
      m = 0
    end
    for j 0 m
      x[j] = o[j]
    end
  end
  if m < 9
    u = static BRU
    a2_ = bg(B_ULEN)
    us = slice u 0 a2_
    ; with its port
    e = ck_hend(us)
    loop
      if e >= len(us)
        break
      end
      if us[e] == 47
        break
      end
      if us[e] == 63
        break
      end
      e += 1
    end
    for j 0 e
      x[j] = u[j]
    end
    b = static ATB
    k = atext(AT_BR_FAV)
    for j 0 k
      x[e + j] = b[j]
    end
    m = e + k
  end
  xl.u64[0] = m
  xk.u64[0] = BF_ASK
  bg_set(B_XN, 1)
  bg_set(B_XI, 0)
  bg_set(B_XHOP, 0)
  br_sheet_next()
  ret 1
endfn

; its answer is there
fn bi_done code:i64
  t = static BFH
  i = bb(20)
  if code != 0
    t.u64[i * 4 + 1] = 2
    ret
  end
  sz = page_size()
  if sz > 1048576
    t.u64[i * 4 + 1] = 2
    ret
  end
  vd = static VD
  s = slice vd 0 1048576
  sz = br_read(s, sz)
  n = br_answer(s, sz)
  ; somewhere else: br_elsewhere asks there
  if n < 16
    if bg(B_XI) != 0
      t.u64[i * 4 + 1] = 2
    end
    ret
  end
  bi_bytes(i, n)
endfn

fn bi_le a:i64 n:i64 -> i64
  d = static VD
  r = 0
  for i 0 n
    r = r | (d[a + i] << (i * 8))
  end
  ret r
endfn

; the file in VD[0, n) becomes the picture of place i
fn bi_bytes i:i64 n:i64
  k = 0
  t = static BFH
  t.u64[i * 4 + 1] = 2
  if n < 16
    ret
  end
  at = 0
  len_ = n
  dib = 0
  if bi_le(0, 4) == 0x10000
    ; an .ico: several pictures in one file; the smallest that is at least 32 wide, else the largest
    best = 0
    bw = 0
    a1_ = wmin(bi_le(4, 2), 32)
    for k 0 a1_
      e = 6 + k * 16
      if e + 16 <= n
        w = bi_le(e, 1)
        if w == 0
          w = 256
        end
        new = 0
        oc_ = 0
        if bw == 0
          oc_ = 1
        end
        if oc_ == 0
          if bw < 32
            if w > bw
              oc_ = 1
            end
          end
        end
        if oc_ == 0
          if w >= 32
            if w < bw
              oc_ = 1
            end
          end
        end
        if oc_ != 0
          new = 1
        end
        if w == bw
          if bi_le(e + 6, 2) > bi_le(best + 6, 2)
            new = 1
          end
        end
        if new != 0
          bw = w
          best = e
        end
      end
    end
    if best == 0
      ret
    end
    at = bi_le(best + 12, 4)
    len_ = bi_le(best + 8, 4)
    oc_ = 0
    if at + len_ > n
      oc_ = 1
    end
    if oc_ == 0
      if len_ < 41
        oc_ = 1
      end
    end
    if oc_ != 0
      ret
    end
    if bi_le(at, 4) != 0x474e5089
      dib = 1
    end
  end
  pg = static PIXG
  o = static BFA
  for pass 0 2
    under = pass * 0xffffff
    sw = 32
    sh = 32
    if dib != 0
      sw = bi_dib(at, len_, under)
      if sw == 0
        ret
      end
      sh = sw & 0xffff
      sw = sw >> 16
    else
      pg.u64[0] = 0
      pg.u64[7] = under ^ 0xffffff
      rc = picx_load(at, len_)
      pg.u64[7] = 0
      if rc == 0
        sw = pic_get(PC_OW)
        sh = pic_get(PC_OH)
      else
        if svg_size(at, len_) != 0
          ret
        end
        if svg_draw(32, 32, under) != 0
          ret
        end
      end
    end
    oc_ = 0
    if sw < 1
      oc_ = 1
    end
    if oc_ == 0
      if sh < 1
        oc_ = 1
      end
    end
    if oc_ == 0
      if sw > PIX_W
        oc_ = 1
      end
    end
    if oc_ == 0
      if sh > PIX_H
        oc_ = 1
      end
    end
    if oc_ != 0
      ret
    end
    m = wmax(sw, sh)
    dw = wmax(32 * sw / m, 1)
    dh = wmax(32 * sh / m, 1)
    ox = (32 - dw) / 2
    oy = (32 - dh) / 2
    for y 0 32
      for x 0 32
        c = under
        if x - ox u< dw
          if y - oy u< dh
            c = pw_mean(x - ox, y - oy, sw, sh, dw, dh)
          end
        end
        o.u32[pass * 1024 + y * 32 + x] = c & 0xffffff
      end
    end
  end
  p = static BFP
  any = 0
  for k 0 1024
    c = o.u32[k]
    w = o.u32[1024 + k]
    ; how much darker the middle colour is over black
    a = clamp(255 - ((w >> 8) & 255) + ((c >> 8) & 255), 0, 255)
    v = 0
    if a != 0
      v = (wmin(((c >> 16) & 255) * 255 / a, 255) << 16) | (wmin(((c >> 8) & 255) * 255 / a, 255) << 8) | wmin((c & 255) * 255 / a, 255)
      any = 1
    end
    p.u32[i * 1024 + k] = (a << 24) | v
  end
  if any == 0
    ret
  end
  t.u64[i * 4 + 1] = 1
  if bb(21) != 0
    if bb(22) == th_card() + 1
      bi_paint(i)
    end
  end
  bt = static BFT
  for k 0 TB_N
    bt.u64[k] = 0
  end
  if sh_near(t.u64[i * 4]) != 0
    sks(6, 1)
  end
endfn

; a picture of an .ico that is no PNG: its lines from the bottom up, then one bit for each point that is see-through. Its size, w << 16 | h
fn bi_dib at:i64 n:i64 under:i64 -> i64
  y = 0
  x = 0
  c = 0
  d = static VD
  im = static VIMG
  w = bi_le(at + 4, 4)
  h = bi_le(at + 8, 4) / 2
  bits = bi_le(at + 14, 2)
  oc_ = 0
  if w < 1
    oc_ = 1
  end
  if oc_ == 0
    if h < 1
      oc_ = 1
    end
  end
  if oc_ == 0
    if w > 256
      oc_ = 1
    end
  end
  if oc_ == 0
    if h > 256
      oc_ = 1
    end
  end
  if oc_ == 0
    if bi_le(at + 16, 4) != 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  if bits != 1
    if bits != 4
      if bits != 8
        if bits != 24
          if bits != 32
            ret 0
          end
        end
      end
    end
  end
  pal = at + bi_le(at, 4)
  cols = bi_le(at + 32, 4)
  if bits <= 8
    if cols == 0
      cols = 1 << bits
    end
  end
  if bits > 8
    cols = 0
  end
  if cols > 256
    ret 0
  end
  px = pal + cols * 4
  st_ = ((w * bits + 31) >> 5) * 4
  ms = ((w + 31) >> 5) * 4
  mk = px + st_ * h
  if mk > at + n
    ret 0
  end
  if mk + ms * h > at + n
    ms = 0
  end
  ; with 32 bits the see-through part is in the points, when any of them says so
  al = 0
  if bits == 32
    for y 0 h
      for x 0 w
        al = al | d[px + y * st_ + x * 4 + 3]
      end
    end
  end
  for y 0 h
    q = px + (h - 1 - y) * st_
    mq = mk + (h - 1 - y) * ms
    for x 0 w
      if bits >= 24
        c = bi_le(q + x * (bits >> 3), 3)
      else
        v = (d[q + ((x * bits) >> 3)] >> (8 - bits - ((x * bits) & 7))) & ((1 << bits) - 1)
        c = 0
        if v < cols
          c = bi_le(pal + v * 4, 3)
        end
      end
      a = 255
      if al != 0
        a = d[q + x * 4 + 3]
      end
      if al == 0
        if ms > 0
          if (d[mq + (x >> 3)] >> (7 - (x & 7))) & 1 != 0
            a = 0
          end
        end
      end
      im.u32[y * PIX_W + x] = pw_mixc(c, under, a)
    end
  end
  ret (w << 16) | h
endfn

; is site h among the bookmarks: only those pictures are kept when the Browser is closed
fn sh_near h:i64 -> i64
  b = static BSV
  p = 0
  if h == 0
    ret 0
  end
  while p < sh_n(0)
    r = bb_part(0, p, 0)
    a = r >> 20
    z = r & 0xfffff
    if z - a > 8
      a1_ = z - a
      u = slice b a a1_
      if bb_hash(a + 8, a + ck_hend(u), b) == h
        ret 1
      end
    end
    p = sh_end(0, p) + 1
  end
  ret 0
endfn

; the tab that is shown gets the picture of its site, once
fn bi_tab s:i64
  h = bi_here()
  v = 1
  i = 0 - 1
  if h != 0
    i = bi_find(h)
  end
  t = static BFH
  if i >= 0
    if t.u64[i * 4 + 1] == 1
      v = h
    end
  end
  b = static BFT
  if b.u64[s] == v
    ret
  end
  b.u64[s] = v
  p = static BFP
  n = 4096
  if v == 1
    n = 0
    i = 0
  end
  a1_ = i * 4096
  o = slice p a1_ n
  tk_site(0, s, o)
endfn

; ---------------------------------------------------------------- the first page
fn br_start
  ww_stop()
  mm_leave()
  pw_free()
  wp_parse(0)
  bg_set(B_OWN, 0)
  bg_set(B_STATE, BS_START)
  bg_set(B_PLAIN, 0)
  bg_set(B_ULEN, 0)
  bg_set(B_ELEN, 0)
  bg_set(B_SY, 0)
  bg_set(B_LW, 0)
  bg_set(B_FRAG, 0)
endfn

; the settings, in this tab when it is empty, else in a new one
fn br_shelf
  if bg(B_STATE) != BS_START
    if tb_new() == 0
      ret
    end
  end
  br_start()
  bg_set(B_OWN, 1)
  bg_set(B_FOCUS, 0)
endfn

fn br_home
  if bg(B_STATE) == BS_LOADING
    bg_set(B_PEND, 0)
  end
  br_start()
endfn

; what stands in the address bar is looked for on the web
fn br_words
  j = 0
  e = static BRE
  o = static BRO
  b = static BRB
  f = static WFIND
  n = bg(B_ELEN)
  for j 0 WFIND_N
    b[j] = f[j]
  end
  k = WFIND_N
  bg_set(B_LIM, 4000)
  for j 0 n
    k = br_enc(k, e[j])
  end
  for j 0 k
    o[j] = b[j]
  end
  br_go(k, 1)
endfn

; letters of s in at most wc >> 24 points: what does not fit ends in three dots
fn bb_dtf f:i64 x:i64 y:i64 s:buf wc:i64
  mx = wc >> 24
  c = wc & 0xffffff
  if dtw(f, s) <= mx
    dt(f, x, y, s, c)
    ret
  end
  t = static BRT
  t[4001] = 133
  d = slice t 4001 1
  mx -= dtw(f, d)
  n = len(s)
  loop
    q = slice s 0 n
    oc_ = 0
    if n == 0
      oc_ = 1
    end
    if oc_ == 0
      if dtw(f, q) <= mx
        oc_ = 1
      end
    end
    if oc_ != 0
      break
    end
    n -= 1
  end
  while n > 0
    if s[n - 1] != 32
      break
    end
    n -= 1
  end
  q = slice s 0 n
  w = dt(f, x, y, q, c)
  dt(f, x + dtw(f, q), y, d, c)
endfn

; one of the two pages in the window's part vw x vh from top on; how high it is altogether
fn bh_draw vw:i64 top:i64 vh:i64 -> i64
  rrect(0, top, vw, vh, pk(0, mix(th_card(), th_field(), 128), 256))
  y = top - bg(B_SY)
  if bg(B_OWN) != 0
    ret bh_settings(vw, y) - y
  end
  if bg(B_PRIV) != 0
    ret bh_private(vw, y, vh) - y
  end
  ret bh_tab(vw, y, vh) - y
endfn

fn bh_find x:i64 y:i64 w:i64
  rrect(x, y + 2, w, 52, pk(26, 0x30121a, 12))
  rrect(x, y, w, 52, pk(26, th_edge(), 256))
  rrect(x + 1, y + 1, w - 2, 50, pk(25, th_field(), 256))
  ic(19, x + 20, y + 16, 20, th_muted())
  dk(F_BODY, x + 54, y + 16, AT_BR_HINT, th_muted())
  hit(500, x, y, w, 52)
endfn

fn bh_tab w:i64 y:i64 vh:i64 -> i64
  cw_ = wmin(w - 48, 760)
  x = (w - cw_) / 2
  y += wmax((vh - 560) / 3, 28)
  hm = gget(G_HM)
  if hm != 0
    h = (hm - 1) / 100
    g = AT_BR_EVENING
    if h >= 5
      if h < 12
        g = AT_BR_MORNING
      end
    end
    if h >= 12
      if h < 18
        g = AT_BR_NOON
      end
    end
    dkc(F_H1, 0, w, y, g, th_ink())
  else
    dkc(F_H1, 0, w, y, AT_BR_NEW, th_ink())
  end
  y += 66
  bh_find(x, y, cw_)
  y += 84
  ; the bookmarks as tiles, or some places to begin with
  r = static BBR
  tw = cw_ / 5
  n = 0
  p = 0
  b = static BSV
  loop
    if p >= sh_n(0)
      break
    end
    if n >= 10
      break
    end
    r.u64[300 + n] = p
    bh_tile(n, x + (n % 5) * tw, y + (n / 5) * 112, tw)
    bb_site(0, p, x + (n % 5) * tw + tw / 2 - 16, y + (n / 5) * 112 + 20, 32)
    a = bb_name(0, p)
    q = wmin(bb_txtw(F_SMALL, a), tw - 16)
    bb_txt(F_SMALL, x + (n % 5) * tw + (tw - q) / 2, y + (n / 5) * 112 + 76, a, fit(tw - 16, th_ink()))
    n += 1
    p = sh_end(0, p) + 1
  end
  if n == 0
    t = static ATB
    for i 0 5
      bh_tile(i, x + i * tw, y, tw)
      k = atext(AT_BR_S1A + i * 2)
      bb_fav(t, k, x + i * tw + tw / 2 - 16, y + 20, 32)
      dkc(F_SMALL, x + i * tw, tw, y + 76, AT_BR_S1A + i * 2 + 1, th_ink())
    end
    n = 5
  end
  y += ((n + 4) / 5) * 112 + 18
  ; what was read last, each site once
  if sh_n(1) == 0
    ret y + 20
  end
  dk(F_BTN, x + 6, y, AT_BR_CARRY, th_ink())
  dkr(F_SMALL, x + cw_ - 6, y, AT_BR_ALL, th_acc_text())
  hit(511, x + cw_ - 90, y - 6, 90, 30)
  y += 34
  n = 0
  i = 0
  c2 = (cw_ - 14) / 2
  loop
    if n >= 6
      break
    end
    if i >= 60
      break
    end
    p = sh_line(1, i)
    if p < 0
      break
    end
    i += 1
    dup = 0
    for j 0 n
      if bh_twin(r.u64[320 + j], p) != 0
        dup = 1
      end
    end
    if dup == 0
      r.u64[320 + n] = p
      cx = x + (n & 1) * (c2 + 14)
      cy = y + (n >> 1) * 74
      rrect(cx, cy, c2, 62, pk(14, th_line(), 256))
      rrect(cx + 1, cy + 1, c2 - 2, 60, pk(13, th_card(), 256))
      bb_site(1, p, cx + 16, cy + 15, 32)
      bb_txt(F_SMALL, cx + 62, cy + 10, bb_name(1, p), fit(c2 - 78, th_ink()))
      bb_txt(F_SMALL, cx + 62, cy + 32, bb_bare(b, bb_part(1, p, 0)), fit(c2 - 78, th_muted()))
      hit(520 + n, cx, cy, c2, 62)
      n += 1
    end
  end
  ret y + ((n + 1) / 2) * 74 + 20
endfn

; are two lines of the history of one site
fn bh_twin p:i64 q:i64 -> i64
  if bh_site(p) == bh_site(q)
    ret 1
  end
  ret 0
endfn

fn bh_site p:i64 -> i64
  b = static BSV
  r = bb_part(1, p, 0)
  a = r >> 20
  z = r & 0xfffff
  if z - a < 9
    ret 0
  end
  a1_ = z - a
  u = slice b a a1_
  ret bb_hash(a + 8, a + ck_hend(u), b)
endfn

fn bh_tile i:i64 x:i64 y:i64 w:i64
  rrect(x + w / 2 - 33, y + 3, 66, 66, pk(20, th_line(), 256))
  rrect(x + w / 2 - 32, y + 4, 64, 64, pk(19, th_card(), 256))
  hit(501 + i, x + w / 2 - 33, y + 3, 66, 66)
endfn

fn bh_private w:i64 y:i64 vh:i64 -> i64
  cw_ = wmin(w - 48, 640)
  x = (w - cw_) / 2
  y += wmax((vh - 420) / 3, 28)
  rrect(w / 2 - 44, y, 88, 88, pk(26, pu_tint(PU_SLATE), 256))
  ic(92, w / 2 - 24, y + 20, 48, pu_ink(PU_SLATE))
  dkc(F_H1, 0, w, y + 104, AT_BR_PRIVT, th_ink())
  y += 170
  bh_find(x, y, cw_)
  y += 80
  for i 0 3
    g = 52
    if i == 2
      g = 25
    end
    ic(g, x + 10, y + 2, 18, th_acc_text())
    dk(F_SMALL, x + 42, y, AT_BR_PRIV1 + i, th_ink())
    y += 32
  end
  ret y + 20
endfn

; a card of the settings with its heading; y of its first row
fn bh_card x:i64 y:i64 w:i64 rows:i64 k:i64 -> i64
  dk(F_BTN, x + 4, y, k, th_ink())
  y += 32
  rrect(x, y, w, rows * 58, pk(16, th_line(), 256))
  rrect(x + 1, y + 1, w - 2, rows * 58 - 2, pk(15, th_card(), 256))
  for i 1 rows
    sep(x + 20, y + i * 58, w - 40)
  end
  ret y
endfn

fn bh_row x:i64 y:i64 g:i64 k:i64
  ic(g, x + 20, y + 19, 20, th_muted())
  dk(F_BODY, x + 56, y + 18, k, th_ink())
endfn

fn bh_settings w:i64 y:i64 -> i64
  i = 0
  cw_ = wmin(w - 48, 720)
  x = (w - cw_) / 2
  y += 34
  dk(F_H1, x, y, AT_BR_SETT, th_ink())
  y += 66
  y = bh_card(x, y, cw_, 3, AT_BR_LOOK)
  rx = x + cw_ - 66
  bh_row(x, y, 87, AT_BR_MBAR)
  toggle(540, rx, y + 16, bb(2) ^ 1)
  bh_row(x, y + 58, 76, AT_BR_VERT)
  toggle(541, rx, y + 74, bb_vert(0 - 1))
  bh_row(x, y + 116, 19, AT_BR_ZOOM)
  bh_zoom(x + cw_ - 144, y + 131)
  y += 3 * 58 + 30
  y = bh_card(x, y, cw_, 3, AT_BR_PRIVACY)
  bh_row(x, y, 21, AT_BR_STAY)
  toggle(542, rx, y + 16, sk(5) ^ 1)
  bh_row(x, y + 58, 157, AT_BR_HIST)
  btn(543, x + cw_ - 130, y + 69, 110, AT_BR_CLEAR)
  bh_row(x, y + 116, 2, AT_BR_SITES)
  btn(544, x + cw_ - 130, y + 127, 110, AT_BR_FORGET)
  y += 3 * 58 + 8
  dk(F_SMALL, x + 4, y, AT_BR_SAFE1, th_muted())
  dk(F_SMALL, x + 4, y + 22, AT_BR_SAFE2, th_muted())
  y += 58
  ; the sites that left something here
  n = 0
  for i 0 CJ_N
    n += bh_known(i)
  end
  if n == 0
    ret y
  end
  y = bh_card(x, y, cw_, n, AT_BR_KNOWN)
  c = static CJ
  k = 0
  for i 0 CJ_N
    if bh_known(i) != 0
      if y + 58 > 0
        if y < 4000
          if k < 64
            o = i * CJ_W + CJ_HOST
            a1_ = cj(i, 2)
            s = slice c o a1_
            h = bb_hash(o, o + cj(i, 2), c)
            if bi_show(h, x + 20, y + 20, 18) == 0
              bb_letter(c[o], h, x + 20, y + 20, 18)
            end
            bb_dtf(F_BODY, x + 56, y + 18, s, fit(cw_ - 130, th_ink()))
            ic(54, x + cw_ - 46, y + 21, 16, th_muted())
            hit(600 + k, x + cw_ - 54, y + 13, 32, 32)
          end
        end
      end
      k += 1
      y += 58
    end
  end
  ret y + 24
endfn

; does place i of the cookies stand for a site in that list
fn bh_known i:i64 -> i64
  oc_ = 0
  if cj(i, 0) == 0
    oc_ = 1
  end
  if oc_ == 0
    if cj(i, 6) != 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  ret sk_first(i)
endfn

; smaller, how large, larger
fn bh_zoom x:i64 y:i64
  t = static BRT
  z = wg(G_ZM)
  if z == 0
    z = 100
  end
  n = br_dig(0, z)
  t[n] = 37
  a1_ = n + 1
  s = slice t 0 a1_
  rrect(x, y, 30, 28, pk(8, th_ink(), 20))
  ic(58, x + 7, y + 6, 16, th_ink())
  hit(347, x, y, 30, 28)
  dt(F_BTN, x + 62 - dtw(F_BTN, s) / 2, y + 4, s, th_ink())
  rrect(x + 94, y, 30, 28, pk(8, th_ink(), 20))
  ic(83, x + 101, y + 6, 16, th_ink())
  hit(348, x + 94, y, 30, 28)
endfn

; a press on something of these two pages
fn bh_hit h:i64
  i = 0
  r = static BBR
  if h == 500
    bg_set(B_FOCUS, 1)
    bg_set(B_FRESH, 0)
    ret
  end
  if h == 511
    bb_side_set(2)
    ret
  end
  if h >= 501
    if h < 511
      if sh_n(0) != 0
        bb_open(0, r.u64[300 + h - 501])
        ret
      end
      b = static ATB
      o = static BRO
      n = atext(AT_BR_S1A + (h - 501) * 2)
      for i 0 n
        o[i] = b[i]
      end
      bg_set(B_BY, 0)
      br_go(n, 1)
      ret
    end
  end
  if h >= 520
    if h < 526
      bb_open(1, r.u64[320 + h - 520])
      ret
    end
  end
  if h == 540
    bbs(2, bb(2) ^ 1)
    bb_told()
  end
  if h == 541
    bb_vert_flip()
  end
  if h == 542
    sks(5, 1 - sk(5))
    sks(6, 1)
  end
  if h == 543
    bn = static BSN
    bn.u64[1] = 0
    sh_save(1)
    ; and the tabs and windows that could have come back
    tk_forget()
  end
  if h == 544
    sk_forget()
  end
  if h >= 600
    if h < 664
      k = h - 600
      for i 0 CJ_N
        if bh_known(i) != 0
          if k == 0
            sk_drop(i)
            ret
          end
          k -= 1
        end
      end
    end
  end
endfn
