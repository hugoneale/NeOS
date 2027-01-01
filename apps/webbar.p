; apps/webbar.p: what stands over the page: the bar with back, forward, load again, home and the address; the bookmarks under it; and what
; opens from them: the main menu, the downloads, what the address bar offers while one types, the box of a bookmark, a folder of bookmarks, and
; the panel at the side with the bookmarks or the history. docs/BROWSER.md, "The window".
; Whatever it says about a page (its name, its address) was written by strangers: it is drawn as letters and never read as anything else.
; BB words, for the window and not for one tab: 0 what is open (BP_), 1 the row the keys are on, counted from 1 (0 none), 2 1: no bookmarks
; bar, 3 the panel at the side (0 none, 1 bookmarks, 2 history), 4 how far down it is, 5 rows of BBR in use, 6 what the rows were made for
; (bb_offer), 7 how many letters the first row adds to what was typed, 8 which folder is open, 9 where the open box stands, 10 the field of the
; bookmark's box with the keys (1 its name, 2 its folder), 11 bytes in the first, 12 in the second, 13 how many folders were found, 14 downloads
; noted, 15 how high the panel's rows are, 16 the letters of the word looked for in the panel, 17 1 while the keys go there, 18 folders shut in the panel (bits)
; 19 how high the Browser's own page is, 20 the place of the site's picture that is on its way, 21 the desktop's slot for those pictures, plus 1, 22 the
; colour they were made for, plus 1 (webhome.p), 23 the tab that was said to be heard, plus 1 (webtab.p)
static BB 256
const BP_MENU 1
const BP_DOWN 2
const BP_OFFER 3
const BP_STAR 4
const BP_DIR 5
const BP_MORE 6
; the address bar's height with the room around it, and the bookmarks'
const BB_BAR 52
const BB_MARKS 36
const BB_SIDE 320
; rows that can be pressed, four words each: 0 what it is (BK_), 1 where: the place in BSV of its line, or a tab's slot, 2 shelf, 3 free
static BBR 4096
const BK_TAB 1
const BK_LINE 2
const BK_FIND 3
const BK_GO 4
const BK_DIR 5
; the names of folders: 24 at most, each the place of its first letter in BSV << 16 | its length
static BBD 192
; the two fields of a bookmark's box, 256 bytes each, and the word looked for in the panel
static BBF 768
; what the tabs are called, 72 bytes for each: the length, then the letters
static BBT 2560
; downloads, the newest last, 16 places of 128 bytes: 0 bytes of the file, 1 how it ended (1 there, 2 not), 2 the time, 3 the length of its name, then the name
static BBL 2048

fn bb k:i64 -> i64
  t = static BB
  ret t.u64[k]
endfn

fn bbs k:i64 v:i64
  t = static BB
  t.u64[k] = v
endfn

; where the page begins
fn br_top -> i64
  if bb(2) == 0
    if sh_n(0) > 0
      ret TITLEH + BB_BAR + BB_MARKS
    end
  end
  ret TITLEH + BB_BAR
endfn

; how wide the panel is, and how much of that the page has to give: in a narrow window it lies over the page
fn bb_pw w:i64 -> i64
  if bb(3) == 0
    ret 0
  end
  ret wmin(BB_SIDE, w)
endfn

fn bb_side w:i64 -> i64
  oc_ = 0
  if bb(3) == 0
    oc_ = 1
  end
  if oc_ == 0
    if w < 700
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  ret BB_SIDE
endfn

fn bb_shut
  bbs(0, 0)
  bbs(1, 0)
  bbs(7, 0)
endfn

fn bb_low c:i64 -> i64
  if c >= 65
    if c <= 90
      ret c + 32
    end
  end
  ret c
endfn

; ---------------------------------------------------------------- a line of a shelf: address <tab> title <tab> folder
; part w of the line at p of shelf k, as start << 20 | end in BSV
fn bb_part k:i64 p:i64 w:i64 -> i64
  b = static BSV
  o = k * SH_MAX
  e = o + sh_end(k, p)
  a = o + p
  loop
    z = a
    loop
      if z >= e
        break
      end
      if b[z] == 9
        break
      end
      z += 1
    end
    if w == 0
      ret (a << 20) | z
    end
    if z >= e
      ret (e << 20) | e
    end
    a = z + 1
    w -= 1
  end
  ret 0
endfn

fn bb_same a:i64 z:i64 b0:i64 b1:i64 -> i64
  b = static BSV
  if z - a != b1 - b0
    ret 0
  end
  a1_ = z - a
  for i 0 a1_
    if b[a + i] != b[b0 + i]
      ret 0
    end
  end
  ret 1
endfn

; the folders the bookmarks are in, each once, in the order they came
fn bb_dirs
  d = static BBD
  n = 0
  p = 0
  while p < sh_n(0)
    r = bb_part(0, p, 2)
    a = r >> 20
    z = r & 0xfffff
    if z > a
      if n < 24
        dup = 0
        for i 0 n
          q = d.u64[i] >> 16
          if bb_same(a, z, q, q + (d.u64[i] & 65535)) != 0
            dup = 1
          end
        end
        if dup == 0
          d.u64[n] = (a << 16) | (z - a)
          n += 1
        end
      end
    end
    p = sh_end(0, p) + 1
  end
  bbs(13, n)
endfn

; which folder the bookmark at p is in, counted from 1; 0 for the bar itself
fn bb_dir_of p:i64 -> i64
  d = static BBD
  r = bb_part(0, p, 2)
  a = r >> 20
  z = r & 0xfffff
  if z == a
    ret 0
  end
  a1_ = bb(13)
  for i 0 a1_
    q = d.u64[i] >> 16
    if bb_same(a, z, q, q + (d.u64[i] & 65535)) != 0
      ret i + 1
    end
  end
  ret 0
endfn

; ---------------------------------------------------------------- how it is drawn
; a soft shadow and a box with a thin edge: what is open lies over the page
fn bb_box x:i64 y:i64 w:i64 h:i64
  for i 0 6
    g = (6 - i) * 3
    rrect(x - g, y - g + 8, w + g * 2, h + g * 2, pk(16 + g, 0x30121a, 9))
  end
  rrect(x - 1, y - 1, w + 2, h + 2, pk(15, th_edge(), 256))
  rrect(x, y, w, h, pk(14, th_field(), 256))
  hit(300, x, y, w, h)
endfn

; a button that is only an icon; on 0: it can do nothing now, 1, or 2: what it opens is open
fn bb_ic id:i64 x:i64 y:i64 g:i64 on:i64
  c = th_ink()
  if on == 0
    c = mix(th_card(), th_muted(), 110)
  end
  if on == 2
    rrect(x, y, 36, 36, pk(10, th_ink(), 26))
  end
  ic(g, x + 8, y + 8, 20, c)
  if on != 0
    hit(id, x, y, 36, 36)
  end
endfn

; letters a..z of BSV, cut to wd
fn bb_txt f:i64 x:i64 y:i64 az:i64 wc:i64
  b = static BSV
  a = az >> 20
  n = wmax(wmin((az & 0xfffff) - a, 200), 0)
  s = slice b a n
  bb_dtf(f, x, y, s, wc)
endfn

fn bb_txtw f:i64 az:i64 -> i64
  b = static BSV
  a = az >> 20
  n = wmax(wmin((az & 0xfffff) - a, 200), 0)
  s = slice b a n
  ret dtw(f, s)
endfn

; what a bookmark or a page is called: its title, else its address without https://
fn bb_name k:i64 p:i64 -> i64
  r = bb_part(k, p, 1)
  if (r >> 20) < (r & 0xfffff)
    ret r
  end
  r = bb_part(k, p, 0)
  if (r & 0xfffff) - (r >> 20) < 9
    ret r
  end
  ret r + (8 << 20)
endfn

; ---------------------------------------------------------------- the bar
fn bb_loading -> i64
  if bg(B_STATE) == BS_LOADING
    ret 1
  end
  ret 0
endfn

fn bb_bar w:i64
  y = TITLEH
  top = br_top()
  rrect(0, y, w, top - y, pk(0, th_card(), 256))
  hit(305, 0, y, w, top - y)
  y += 8
  back = 0
  oc_ = 0
  if bg(B_HPOS) >= 0
    oc_ = 1
  end
  if oc_ == 0
    if bg(B_OWN) != 0
      oc_ = 1
    end
  end
  if oc_ != 0
    back = 1
  end
  if bg(B_STATE) == BS_START
    if bg(B_OWN) == 0
      if bg(B_HPOS) < 0
        back = 0
      end
    end
  end
  bb_ic(2, 8, y, 90, back)
  fwd = 0
  if bg(B_HPOS) + 1 < bg(B_HN)
    fwd = 1
  end
  bb_ic(3, 46, y, 53, fwd)
  g = 51
  if bb_loading() != 0
    g = 54
  end
  bb_ic(301, 84, y, g, 1)
  bb_ic(302, 122, y, 33, 1)
  on = 1
  if bb(0) == BP_MENU
    on = 2
  end
  bb_ic(36, w - 44, y, 89, on)
  on = 1
  if bb(0) == BP_DOWN
    on = 2
  end
  bb_ic(304, w - 82, y, 55, on)
  on = 1
  if bb(3) != 0
    on = 2
  end
  bb_ic(303, w - 120, y, 76, on)
  bb_field(166, y, w - 166 - 128)
  if bb(2) == 0
    if sh_n(0) > 0
      bb_marks(w, TITLEH + BB_BAR)
    end
  end
  rrect(0, top - 1, w, 1, pk(0, th_line(), 256))
  if bb_loading() != 0
    ; how far it is nobody says: a piece that runs from one end to the other
    z = w / 4
    p = (env(4) * 12) % (w + z) - z
    a = wmax(p, 0)
    rrect(a, top - 3, wmin(p + z, w) - a, 3, pk(1, th_acc(), 256))
  end
endfn

; the address: a round field; at its left what kind of page it is, at its right the mark for a bookmark
fn bb_field x:i64 y:i64 w:i64
  q = 0
  if w < 60
    ret
  end
  own = bg(B_FOCUS)
  cur_area(x + 34, y, w - 74, 36, CU_TEXT)
  if own != 0
    rrect(x, y, w, 36, pk(18, th_acc(), 256))
    rrect(x + 2, y + 2, w - 4, 32, pk(16, th_field(), 256))
  else
    rrect(x, y, w, 36, pk(18, mix(th_card(), th_ink(), 18), 256))
  end
  hit(4, x, y, w, 36)
  st = bg(B_STATE)
  g = 21
  oc_ = 0
  if bg(B_ULEN) == 0
    oc_ = 1
  end
  if oc_ == 0
    if own != 0
      oc_ = 1
    end
  end
  if oc_ != 0
    g = 19
  end
  if bg(B_PRIV) != 0
    if own == 0
      g = 92
    end
  end
  if st == BS_ERROR
    if own == 0
      g = 60
    end
  end
  if own == 0
    rrect(x + 4, y + 4, 28, 28, pk(14, th_field(), 256))
  end
  ic(g, x + 10, y + 10, 16, th_ink())
  tx = x + 42
  fw = w - 52
  e = static BRE
  n = bg(B_ELEN)
  if own == 0
    if st == BS_PAGE
      if bg(B_ULEN) > 8
        fw -= 34
        sg_ = 87
        c = th_ink()
        a = static BRU
        a1_ = bg(B_ULEN)
        u = slice a 0 a1_
        if sh_find(0, u) >= 0
          sg_ = 88
          c = th_acc_text()
        end
        ic(sg_, x + w - 34, y + 8, 20, c)
        hit(35, x + w - 40, y + 2, 32, 32)
      end
    end
  end
  if n == 0
    c = th_muted()
    k = AT_BR_HINT
    if bg(B_PRIV) != 0
      k = AT_BR_HINTP
    end
    dk(F_BODY, tx, y + 8, k, c)
    if own != 0
      rrect(tx - 2, y + 8, 2, 20, pk(1, th_acc(), 256))
    end
    ret
  end
  if own == 0
    ; the site stands out, the rest of the address is paler; https:// is not worth a word
    a = 0
    if n > 8
      if e.u64[0] == 0x2f2f3a7370747468
        a = 8
      end
    end
    s0 = slice e 0 n
    z = n
    if a != 0
      z = ck_hend(s0)
    end
    a2_ = z - a
    s = slice e a a2_
    q = wmin(dtw(F_BODY, s), fw)
    bb_dtf(F_BODY, tx, y + 8, s, fit(fw, th_ink()))
    if z < n
      if fw - q > 30
        oc_ = 0
        if z != n - 1
          oc_ = 1
        end
        if oc_ == 0
          if e[z] != 47
            oc_ = 1
          end
        end
        if oc_ != 0
          a3_ = n - z
          r = slice e z a3_
          bb_dtf(F_BODY, tx + q, y + 8, r, fit(fw - q, th_muted()))
        end
      end
    end
    ret
  end
  ; the end is what is being typed: when it is too long the start goes out of view
  a = 0
  s = slice e 0 n
  loop
    a4_ = n - a
    s = slice e a a4_
    q = dtw(F_BODY, s)
    oc_ = 0
    if q <= fw - 10
      oc_ = 1
    end
    if oc_ == 0
      if a >= n
        oc_ = 1
      end
    end
    if oc_ != 0
      break
    end
    a += wmax((q - fw + 10) / 12, 1)
  end
  if bg(B_FRESH) != 0
    rrect(tx - 1, y + 7, q + 2, 22, pk(3, th_acc(), 60))
  end
  dt(F_BODY, tx, y + 8, s, th_ink())
  if bb(7) > 0
    if bb(1) == 0
      r = bb_auto()
      if r != 0
        b = static BSV
        a5_ = r >> 20
        a6_ = (r & 0xfffff) - (r >> 20)
        t = slice b a5_ a6_
        tw = dtw(F_BODY, t)
        if q + tw < fw
          rrect(tx + q, y + 7, tw + 1, 22, pk(3, th_acc(), 60))
          dt(F_BODY, tx + q, y + 8, t, th_ink())
        end
      end
    end
  end
  if bg(B_FRESH) == 0
    rrect(tx + q, y + 8, 2, 20, pk(1, th_acc(), 256))
  end
endfn

; the bookmarks in a row: those in no folder, then the folders; what has no room goes into a list at the end
fn bb_marks w:i64 y:i64
  bb_dirs()
  x = 10
  r = static BBR
  n = 0
  p = 0
  more = 0
  while p < sh_n(0)
    if bb_dir_of(p) == 0
      a = bb_name(0, p)
      tw = wmin(bb_txtw(F_SMALL, a), 150)
      oc_ = 0
      if x + tw + 88 > w
        oc_ = 1
      end
      if oc_ == 0
        if n >= 20
          oc_ = 1
        end
      end
      if oc_ != 0
        more = 1
        break
      end
      bb_site(0, p, x + 10, y + 8, 16)
      bb_txt(F_SMALL, x + 34, y + 7, a, fit(152, th_ink()))
      hit(310 + n, x, y + 1, tw + 44, 30)
      r.u64[256 + n] = p
      n += 1
      x += tw + 48
    end
    p = sh_end(0, p) + 1
  end
  d = static BBD
  if more == 0
    a1_ = bb(13)
    for i 0 a1_
      a = d.u64[i] >> 16
      az = (a << 20) | (a + (d.u64[i] & 65535))
      tw = wmin(bb_txtw(F_SMALL, az), 150)
      if x + tw + 88 > w
        more = 1
      end
      if more == 0
        ic(1, x + 10, y + 8, 16, pu_ink(PU_AMBER))
        bb_txt(F_SMALL, x + 34, y + 7, az, fit(152, th_ink()))
        if bb(0) == BP_DIR
          if bb(8) == i + 1
            rrect(x, y + 1, tw + 44, 30, pk(8, th_ink(), 26))
            bbs(9, x)
          end
        end
        hit(700 + i, x, y + 1, tw + 44, 30)
        x += tw + 48
      end
    end
  end
  if more != 0
    bb_ic(309, w - 42, y - 2, 86, 1)
  end
endfn

; ---------------------------------------------------------------- the picture of a site: fetched when one was there (bb_have), else its first letter on a colour of its own
fn bb_hash a:i64 z:i64 b:buf -> i64
  h = 0xcbf29ce484222325
  for i a z
    h = (h ^ bb_low(b[i])) * 0x100000001b3
  end
  ret h | 1
endfn

fn bb_letter c:i64 h:i64 x:i64 y:i64 s:i64
  rrect(x, y, s, s, pk(s / 4, pu_bar((h >> 20) & 7), 256))
  c = bb_low(c)
  if c >= 97
    if c <= 122
      c -= 32
    end
  end
  oc_ = 0
  if c < 33
    oc_ = 1
  end
  if oc_ == 0
    if c > 126
      oc_ = 1
    end
  end
  if oc_ != 0
    c = 63
  end
  t = static BRT
  t[4000] = c
  q = slice t 4000 1
  f = F_TINY
  if s > 24
    f = F_ROWT
  end
  up = 19
  if s > 24
    up = 27
  end
  dt(f, x + (s - dtw(f, q)) / 2, y + (s - up) / 2, q, 0xffffff)
endfn

; the site of the address b[a, z)
fn bb_fav b:buf az:i64 x:i64 y:i64 s:i64
  a = az >> 20
  z = az & 0xfffff
  if z - a < 9
    ic(2, x, y, s, th_muted())
    ret
  end
  a1_ = z - a
  u = slice b a a1_
  e = a + ck_hend(u)
  a += 8
  h = bb_hash(a, e, b)
  if bi_show(h, x, y, s) != 0
    ret
  end
  if e - a > 4
    if b[a] == 119
      if b[a + 1] == 119
        if b[a + 2] == 119
          if b[a + 3] == 46
            a += 4
          end
        end
      end
    end
  end
  bb_letter(b[a], h, x, y, s)
endfn

fn bb_site k:i64 p:i64 x:i64 y:i64 s:i64
  b = static BSV
  bb_fav(b, bb_part(k, p, 0), x, y, s)
endfn

; ---------------------------------------------------------------- lists that open: a row with an icon, a word, and what stands at its right
fn bb_row id:i64 y:i64 g:i64 k:i64 key:i64
  x = bb(9)
  w = 316
  if g != 0
    ic(g, x + 16, y + 8, 18, th_ink())
  end
  dk(F_SMALL, x + 48, y + 7, k, th_ink())
  if key != 0
    dkr(F_SMALL, x + w - 16, y + 7, key, th_muted())
  end
  hit(id, x + 6, y, w - 12, 34)
endfn

fn bb_menu w:i64
  x = wmax(w - 324, 4)
  bbs(9, x)
  y = TITLEH + BB_BAR - 4
  bb_box(x, y, 316, 498)
  y += 8
  bb_row(340, y, 83, AT_BR_NEW, AT_BR_K1)
  bb_row(341, y + 34, 142, AT_BR_NEWW, AT_BR_K2)
  bb_row(342, y + 68, 92, AT_BR_NEWP, AT_BR_K3)
  sep(x + 14, y + 106, 288)
  y += 111
  bb_row(343, y, 113, AT_BR_HIST, AT_BR_K4)
  bb_row(344, y + 34, 55, AT_BR_DOWN, AT_BR_K5)
  bb_row(345, y + 68, 87, AT_BR_MARKS, AT_BR_K6)
  bb_row(346, y + 102, 84, AT_BR_MBAR, 0)
  bb_switch(x + 262, y + 108, bb(2) ^ 1)
  sep(x + 14, y + 140, 288)
  y += 145
  ic(19, x + 16, y + 8, 18, th_ink())
  dk(F_SMALL, x + 48, y + 7, AT_BR_ZOOM, th_ink())
  bh_zoom(x + 178, y + 3)
  sep(x + 14, y + 38, 288)
  y += 43
  bb_row(349, y, 19, AT_BR_FINDP, AT_BR_K7)
  bb_row(350, y + 34, 34, AT_BR_SAVEP, AT_BR_K8)
  bb_row(351, y + 68, 76, AT_BR_VERT, 0)
  bb_switch(x + 262, y + 74, bb_vert(0 - 1))
  bb_row(352, y + 102, 101, AT_BR_DEV, AT_BR_K9)
  sep(x + 14, y + 140, 288)
  bb_row(353, y + 145, 4, AT_BR_SETT, 0)
endfn

fn bb_switch x:i64 y:i64 on:i64
  c = mix(th_field(), th_muted(), 140)
  if on != 0
    c = th_acc()
  end
  rrect(x, y, 38, 22, pk(11, c, 256))
  if on != 0
    x += 16
  end
  rrect(x + 3, y + 3, 16, 16, pk(8, 0xffffff, 256))
endfn

; the tabs at the side: 1 and 2 when they are there (docs/TABS.md)
fn bb_vert m:i64 -> i64
  ret tk_vert(0, m)
endfn

fn bb_vert_flip
  m = 1
  if bb_vert(0 - 1) != 0
    m = 0
  end
  bb_vert(m)
endfn

; ---------------------------------------------------------------- downloads
fn bb_noted ok:i64
  t = static BBL
  k = (bb(14) & 15) * 16
  f = static BRF
  n = wmin(bg(B_FLEN), 90)
  t.u64[k] = bg(B_KLEN)
  t.u64[k + 1] = ok
  t.u64[k + 2] = env(5)
  t.u64[k + 3] = n
  for i 0 n
    t[k * 8 + 32 + i] = f[i]
  end
  bbs(14, bb(14) + 1)
endfn

fn bb_downs w:i64
  x = wmax(w - 404, 4)
  bbs(9, x)
  y = TITLEH + BB_BAR - 4
  n = wmin(bb(14), 6)
  come = 0
  if bb_loading() != 0
    come = page_size()
  end
  k = n
  if come > 0
    k += 1
  end
  bb_box(x, y, 396, 62 + wmax(k, 1) * 60)
  dk(F_BTN, x + 20, y + 14, AT_BR_DOWN, th_ink())
  y += 48
  if come > 0
    ; what is on its way now: how much of it is here
    sep(x + 14, y, 368)
    ic(34, x + 26, y + 20, 20, th_acc_text())
    dk(F_SMALL, x + 70, y + 10, AT_BR_COMING, th_ink())
    q0 = br_size_of(come)
    ts = static BRT
    s = slice ts 64 q0
    dt(F_SMALL, x + 70, y + 31, s, th_muted())
    y += 60
  end
  if k == 0
    dk(F_SMALL, x + 20, y + 12, AT_BR_NODOWN, th_muted())
    ret
  end
  l = static BBL
  t = static BRT
  for i 0 n
    k = ((bb(14) - 1 - i) & 15) * 16
    sep(x + 14, y, 368)
    p = PU_BLUE
    if l.u64[k + 1] != 1
      p = PU_ROSE
    end
    rrect(x + 16, y + 10, 40, 40, pk(10, pu_tint(p), 256))
    ic(5, x + 26, y + 20, 20, pu_ink(p))
    a1_ = k * 8 + 32
    a2_ = l.u64[k + 3]
    s = slice l a1_ a2_
    bb_dtf(F_SMALL, x + 70, y + 10, s, fit(300, th_ink()))
    if l.u64[k + 1] != 1
      dk(F_SMALL, x + 70, y + 31, AT_BR_NOSAVE, th_muted())
    else
      m = br_size_of(l.u64[k])
      q = slice t 64 m
      a = dt(F_SMALL, x + 70, y + 31, q, th_muted())
      dk(F_SMALL, x + 70 + dtw(F_SMALL, q) + 10, y + 31, AT_BR_INDOWN, th_muted())
    end
    y += 60
  end
endfn

; ---------------------------------------------------------------- what the address bar offers
; does b[a, z) have what was typed in it, capitals or not: 0 no, 1 somewhere, 2 at the start of a word, 3 at its start
fn bb_match b:buf az:i64 -> i64
  e = static BRE
  n = bg(B_ELEN)
  a = az >> 20
  z = az & 0xfffff
  best = 0
  p = a
  while p + n <= z
    i = 0
    loop
      if i >= n
        break
      end
      if bb_low(b[p + i]) != bb_low(e[i])
        break
      end
      i += 1
    end
    if i == n
      if p == a
        ret 3
      end
      c = b[p - 1]
      oc_ = 0
      if c == 32
        oc_ = 1
      end
      if oc_ == 0
        if c == 46
          oc_ = 1
        end
      end
      if oc_ == 0
        if c == 47
          oc_ = 1
        end
      end
      if oc_ == 0
        if c == 45
          oc_ = 1
        end
      end
      if oc_ != 0
        best = 2
      end
      if best == 0
        best = 1
      end
    end
    p += 1
  end
  ret best
endfn

; the address without https:// and www.
fn bb_bare b:buf az:i64 -> i64
  a = az >> 20
  z = az & 0xfffff
  if z - a > 8
    a += 8
  end
  if z - a > 4
    if b[a] == 119
      if b[a + 1] == 119
        if b[a + 2] == 119
          if b[a + 3] == 46
            a += 4
          end
        end
      end
    end
  end
  ret (a << 20) | z
endfn

fn bb_put k:i64 kind:i64 at:i64 shelf:i64
  r = static BBR
  r.u64[k * 4] = kind
  r.u64[k * 4 + 1] = at
  r.u64[k * 4 + 2] = shelf
endfn

; the rows for what stands in the address bar now: the addresses that begin with it, then tabs, bookmarks and history that have it, then a search
fn bb_offer
  i = 0
  bbs(5, 0)
  bbs(7, 0)
  bbs(1, 0)
  n = bg(B_ELEN)
  oc_ = 0
  if bg(B_FOCUS) == 0
    oc_ = 1
  end
  if oc_ == 0
    if bg(B_FRESH) != 0
      oc_ = 1
    end
  end
  if oc_ == 0
    if n == 0
      oc_ = 1
    end
  end
  if oc_ != 0
    if bb(0) == BP_OFFER
      bb_shut()
    end
    ret
  end
  if bb(0) != 0
    if bb(0) != BP_OFFER
      ret
    end
  end
  b = static BSV
  r = static BBR
  c = 0
  for want 0 3
    ; 3: begins with it; 2: a word of it does; 1: it is in there
    w = 3 - want
    if w == 3
      for s 0 TB_N
        if ti(s, 0) != 0
          if s != tb(TB_CUR)
            if c < 3
              if bb_tab_has(s) != 0
                bb_put(c, BK_TAB, s, 0)
                c += 1
              end
            end
          end
        end
      end
    end
    for k 0 2
      p = sh_n(k)
      seen = 0
      loop
        if p <= 0
          break
        end
        if c >= 7
          break
        end
        if seen >= 400
          break
        end
        seen += 1
        p -= 1
        loop
          if p <= 0
            break
          end
          if b[k * SH_MAX + p - 1] == 10
            break
          end
          p -= 1
        end
        u = bb_part(k, p, 0)
        m = bb_match(b, bb_bare(b, u))
        q = bb_match(b, bb_part(k, p, 1))
        if q == 3
          q = 2
        end
        m = wmax(m, q)
        if m == w
          dup = 0
          for i 0 c
            if r.u64[i * 4] == BK_LINE
              v = bb_part(r.u64[i * 4 + 2], r.u64[i * 4 + 1], 0)
              if bb_same(u >> 20, u & 0xfffff, v >> 20, v & 0xfffff) != 0
                dup = 1
              end
            end
          end
          if dup == 0
            bb_put(c, BK_LINE, p, k)
            c += 1
          end
        end
      end
    end
  end
  ; what is typed goes on by itself to the end of the site's name when one begins with it
  for i 0 c
    if bb(7) == 0
      if r.u64[i * 4] == BK_LINE
        if bg(B_AUTO) == 0
          u = bb_part(r.u64[i * 4 + 2], r.u64[i * 4 + 1], 0)
          v = bb_bare(b, u)
          if bb_match(b, v) == 3
            a1_ = u >> 20
            a2_ = (u & 0xfffff) - (u >> 20)
            s = slice b a1_ a2_
            z = (u >> 20) + ck_hend(s)
            if (v >> 20) + n < z
              bbs(7, i + 1)
            end
          end
        end
      end
    end
  end
  bb_put(c, BK_FIND, 0, 0)
  c += 1
  bbs(5, c)
  bbs(0, BP_OFFER)
endfn

; the letters that are added to what was typed
fn bb_auto -> i64
  k = bb(7) - 1
  if k < 0
    ret 0
  end
  r = static BBR
  b = static BSV
  u = bb_part(r.u64[k * 4 + 2], r.u64[k * 4 + 1], 0)
  v = bb_bare(b, u)
  a1_ = u >> 20
  a2_ = (u & 0xfffff) - (u >> 20)
  s = slice b a1_ a2_
  ret (((v >> 20) + bg(B_ELEN)) << 20) | ((u >> 20) + ck_hend(s))
endfn

; Enter in the address bar: 1 when a row of the list was meant
fn bb_enter -> i64
  if bb(0) != BP_OFFER
    ret 0
  end
  k = bb(1)
  if k == 0
    z = bb_auto()
    if z != 0
      b = static BSV
      e = static BRE
      n = bg(B_ELEN)
      a1_ = z >> 20
      a2_ = z & 0xfffff
      for i a1_ a2_
        e[n] = b[i]
        n += 1
      end
      bg_set(B_ELEN, n)
    end
    bb_shut()
    ret 0
  end
  bb_take(k - 1)
  ret 1
endfn

; row k of the list is taken
fn bb_take k:i64
  r = static BBR
  kind = r.u64[k * 4]
  at = r.u64[k * 4 + 1]
  sf = r.u64[k * 4 + 2]
  bb_shut()
  if kind == BK_TAB
    bg_set(B_FOCUS, 0)
    br_edit_is_url()
    tk_on(0, at)
    tb_show(at)
    ret
  end
  if kind == BK_LINE
    bb_open(sf, at)
    ret
  end
  if kind == BK_FIND
    br_words()
  end
endfn

; the page of a line of a shelf
fn bb_open k:i64 p:i64
  b = static BSV
  o = static BRO
  r = bb_part(k, p, 0)
  a = r >> 20
  n = wmin((r & 0xfffff) - a, 3000)
  for i 0 n
    o[i] = b[a + i]
  end
  bg_set(B_BY, 0)
  br_go(n, 1)
endfn

fn bb_tab_has s:i64 -> i64
  t = static BBT
  n = t.u64[s * 9 + 0]
  if n == 0
    ret 0
  end
  o = s * 72 + 8
  if bb_match(t, (o << 20) | (o + n)) >= 2
    ret 1
  end
  ret 0
endfn

fn bb_list x:i64 w:i64
  c = bb(5)
  y = TITLEH + 48
  bb_box(x, y, w, c * 42 + 16)
  r = static BBR
  b = static BSV
  t = static BBT
  y += 8
  for i 0 c
    on = 0
    oc_ = 0
    if bb(1) == i + 1
      oc_ = 1
    end
    if oc_ == 0
      if bb(1) == 0
        if bb(7) == i + 1
          oc_ = 1
        end
      end
    end
    if oc_ != 0
      on = 1
    end
    if on != 0
      rrect(x + 6, y, w - 12, 42, pk(10, th_acc(), 40))
    end
    kind = r.u64[i * 4]
    at = r.u64[i * 4 + 1]
    if kind == BK_TAB
      o = at * 72 + 8
      a1_ = t.u64[at * 9]
      s = slice t o a1_
      ic(95, x + 20, y + 12, 18, th_muted())
      bb_dtf(F_SMALL, x + 52, y + 11, s, fit(w - 230, th_ink()))
      dkr(F_SMALL, x + w - 20, y + 11, AT_BR_TOTAB, th_acc_text())
    end
    if kind == BK_LINE
      sf = r.u64[i * 4 + 2]
      bb_site(sf, at, x + 20, y + 12, 18)
      a = bb_name(sf, at)
      q = wmin(bb_txtw(F_SMALL, a), w / 2)
      bb_txt(F_SMALL, x + 52, y + 11, a, fit(w / 2 + 2, th_ink()))
      bb_txt(F_SMALL, x + 66 + q, y + 11, bb_bare(b, bb_part(sf, at, 0)), fit(wmax(w - q - 116, 20), th_muted()))
      g = 113
      if sf == 0
        g = 87
      end
      ic(g, x + w - 36, y + 13, 16, th_muted())
    end
    if kind == BK_FIND
      ic(19, x + 20, y + 12, 18, th_muted())
      e = static BRE
      a2_ = bg(B_ELEN)
      s = slice e 0 a2_
      bb_dtf(F_SMALL, x + 52, y + 11, s, fit(w / 2, th_ink()))
      dkr(F_SMALL, x + w - 20, y + 11, AT_BR_LOOKUP, th_muted())
    end
    hit(360 + i, x + 6, y, w - 12, 42)
    y += 42
  end
endfn

; ---------------------------------------------------------------- the box of a bookmark: its name and its folder
fn bb_star
  a = static BRU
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
    ret
  end
  u = slice a 0 n
  if sh_find(0, u) < 0
    sh_add(0)
  end
  p = sh_find(0, u)
  if p < 0
    ret
  end
  f = static BBF
  b = static BSV
  for w 1 3
    r = bb_part(0, p, w)
    m = wmin((r & 0xfffff) - (r >> 20), 120)
    for i 0 m
      f[(w - 1) * 256 + i] = b[(r >> 20) + i]
    end
    bbs(10 + w, m)
  end
  bbs(0, BP_STAR)
  bbs(10, 1)
  bg_set(B_FOCUS, 0)
endfn

; its line is written anew with what stands in the box; its place in the list stays
fn bb_star_keep
  i = 0
  a = static BRU
  n = bg(B_ULEN)
  u = slice a 0 n
  p = sh_find(0, u)
  if p < 0
    ret
  end
  b = static BSV
  c = static BSN
  f = static BBF
  e = sh_end(0, p)
  m = n + 1 + bb(11)
  if bb(12) != 0
    m += 1 + bb(12)
  end
  d = m - (e - p)
  if sh_n(0) + d > SH_MAX
    ret
  end
  if d > 0
    i = sh_n(0)
    while i > e
      i -= 1
      b[i + d] = b[i]
    end
  end
  if d < 0
    a1_ = sh_n(0)
    for i e a1_
      b[i + d] = b[i]
    end
  end
  c.u64[0] = sh_n(0) + d
  q = p + n + 1
  a2_ = bb(11)
  for i 0 a2_
    b[q + i] = f[i]
  end
  q += bb(11)
  if bb(12) != 0
    b[q] = 9
    a3_ = bb(12)
    for i 0 a3_
      b[q + 1 + i] = f[256 + i]
    end
  end
  sh_save(0)
endfn

fn bb_star_draw w:i64
  x = wmax(w - 470, 4)
  bbs(9, x)
  y = TITLEH + BB_BAR - 4
  bb_box(x, y, 340, 214)
  dk(F_BTN, x + 20, y + 16, AT_BR_MARKED, th_ink())
  f = static BBF
  for k 1 3
    yy = y + 8 + k * 46
    dk(F_SMALL, x + 20, yy + 8, AT_BR_NAME + k - 1, th_muted())
    a1_ = (k - 1) * 256
    a2_ = bb(10 + k)
    s = slice f a1_ a2_
    on = 0
    if bb(10) == k
      on = 1
    end
    tfield(x + 96, yy, 224, s, on)
    hit(329 + k, x + 96, yy, 224, 36)
  end
  btn(332, x + 96, y + 160, 108, AT_BR_UNMARK)
  hot_set(1)
  btn(333, x + 212, y + 160, 108, AT_BR_DONE)
endfn

fn bb_star_key c:i64
  if c == 27
    bb_shut()
    ret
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
    bb_star_keep()
    bb_shut()
    ret
  end
  if c == 9
    bbs(10, bb(10) ^ 3)
    ret
  end
  f = static BBF
  k = bb(10)
  o = (k - 1) * 256
  s = slice f o 256
  bbs(10 + k, ln_edit(s, bb(10 + k), 120, c))
endfn

; ---------------------------------------------------------------- a folder of the bar, opened; or what had no room in it
fn bb_dir_draw w:i64
  i = 0
  want = bb(8)
  x = wmin(bb(9), w - 310)
  if want == 0
    x = w - 310
  end
  r = static BBR
  n = 0
  p = 0
  skip = 0
  loop
    if p >= sh_n(0)
      break
    end
    if n >= 14
      break
    end
    if bb_dir_of(p) == want
      bb_put(n, BK_LINE, p, 0)
      n += 1
    end
    p = sh_end(0, p) + 1
  end
  if want == 0
    a1_ = bb(13)
    for i 0 a1_
      if n < 16
        bb_put(n, BK_DIR, i + 1, 0)
        n += 1
      end
    end
  end
  bbs(5, n)
  y = TITLEH + BB_BAR + BB_MARKS - 4
  bb_box(x, y, 300, n * 36 + 12)
  y += 6
  d = static BBD
  for i 0 n
    p = r.u64[i * 4 + 1]
    if r.u64[i * 4] == BK_LINE
      bb_site(0, p, x + 16, y + 9, 18)
      bb_txt(F_SMALL, x + 46, y + 8, bb_name(0, p), fit(238, th_ink()))
    else
      a = d.u64[p - 1] >> 16
      ic(1, x + 16, y + 9, 18, pu_ink(PU_AMBER))
      bb_txt(F_SMALL, x + 46, y + 8, (a << 20) | (a + (d.u64[p - 1] & 65535)), fit(238, th_ink()))
    end
    hit(360 + i, x + 6, y, 288, 36)
    y += 36
  end
endfn

; ---------------------------------------------------------------- the panel at the side
fn bb_panel w:i64 h:i64
  sw = bb_pw(w)
  if sw == 0
    ret
  end
  x = w - sw
  y = br_top()
  rrect(x, y, sw, h - y, pk(0, th_card(), 256))
  rrect(x, y, 1, h - y, pk(0, th_line(), 256))
  hit(305, x, y, sw, h - y)
  segs(306, x + 14, y + 12, (2 << 32) | 124, (AT_BR_MARKP << 8) | (bb(3) - 1))
  bb_ic(303, x + sw - 44, y + 12, 54, 1)
  y0 = y + 60
  y = y0 - bb(4)
  k = bb(3) - 1
  r = static BBR
  n = 0
  bb_dirs()
  d = static BBD
  if sh_n(k) == 0
    dk(F_SMALL, x + 20, y0 + 8, AT_BR_NOMARK + k, th_muted())
  end
  if k == 0
    a1_ = bb(13) + 1
    for g 0 a1_
      shut = 0
      if g != 0
        if (bb(18) >> g) & 1 != 0
          shut = 1
        end
        if y >= y0
          if y + 36 < h
            if n < 44
              a = d.u64[g - 1] >> 16
              ic(103 - shut * 17, x + 14, y + 10, 16, th_muted())
              ic(1, x + 36, y + 9, 18, pu_ink(PU_AMBER))
              bb_txt(F_SMALL, x + 64, y + 8, (a << 20) | (a + (d.u64[g - 1] & 65535)), fit(sw - 90, th_ink()))
              hit(400 + n, x + 6, y, sw - 12, 36)
              bb_put(16 + n, BK_DIR, g, 0)
              n += 1
            end
          end
        end
        y += 36
      end
      p = 0
      loop
        if p >= sh_n(0)
          break
        end
        if shut != 0
          break
        end
        if bb_dir_of(p) == g
          if y >= y0
            if y + 36 < h
              if n < 44
                ins = 0
                if g != 0
                  ins = 22
                end
                bb_prow(n, x, y, ins, p)
                bb_put(16 + n, BK_LINE, p, 0)
                n += 1
              end
            end
          end
          y += 36
        end
        p = sh_end(0, p) + 1
      end
    end
  else
    i = 0
    loop
      if i >= 300
        break
      end
      if y >= h
        break
      end
      p = sh_line(1, i)
      if p < 0
        break
      end
      if y >= y0
        if y + 36 < h
          if n < 44
            bb_prow(n, x, y, 0, p)
            bb_put(16 + n, BK_LINE, p, 1)
            n += 1
          end
        end
      end
      y += 36
      i += 1
    end
    b = static BSV
    c = 0
    a2_ = SH_MAX + sh_n(1)
    for j SH_MAX a2_
      if b[j] == 10
        c += 1
      end
    end
    y = y0 - bb(4) + wmin(c, 300) * 36
  end
  bbs(15, wmax(y + bb(4) - h + 12, 0))
endfn

fn bb_prow n:i64 x:i64 y:i64 ins:i64 p:i64
  k = bb(3) - 1
  bb_site(k, p, x + 16 + ins, y + 9, 18)
  bb_txt(F_SMALL, x + 46 + ins, y + 8, bb_name(k, p), fit(BB_SIDE - 90 - ins, th_ink()))
  hit(400 + n, x + 6, y, BB_SIDE - 48, 36)
  ic(54, x + BB_SIDE - 32, y + 11, 14, th_muted())
  hit(450 + n, x + BB_SIDE - 40, y + 3, 30, 30)
endfn

; is the pointer over the panel
fn bb_over -> i64
  p = env(147)
  oc_ = 0
  if p == 0
    oc_ = 1
  end
  if oc_ == 0
    if bb(3) == 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  if ((p - 1) >> 32) >= env(1) - bb_pw(env(1))
    ret 1
  end
  ret 0
endfn

fn bb_move d:i64
  bbs(4, wmax(wmin(bb(4) + d, bb(15)), 0))
endfn

; ---------------------------------------------------------------- everything, over the page
fn bb_draw w:i64 h:i64
  bb_panel(w, h)
  bb_bar(w)
  k = bb(0)
  if k == 0
    ret
  end
  if k != BP_OFFER
    hit(299, 0, TITLEH + BB_BAR, w, h - TITLEH - BB_BAR)
  end
  if k == BP_MENU
    bb_menu(w)
  end
  if k == BP_DOWN
    bb_downs(w)
  end
  if k == BP_STAR
    bb_star_draw(w)
  end
  if k == BP_DIR
    bb_dir_draw(w)
  end
  if k == BP_OFFER
    bb_list(166, wmax(w - 294, 60))
  end
endfn

fn bb_flip k:i64
  if bb(0) == k
    bb_shut()
    ret
  end
  bb_shut()
  bbs(0, k)
  bg_set(B_FOCUS, 0)
endfn

; the address on its way is no longer wanted
fn bb_stop
  if bg(B_STATE) != BS_LOADING
    ret
  end
  bg_set(B_PEND, 0)
  if bg(B_ULEN) == 0
    br_start()
    ret
  end
  bg_set(B_STATE, BS_PAGE)
  br_edit_is_url()
endfn

; a press on hit h; 1 when it was for something here
fn bb_hit h:i64 -> i64
  if h >= 500
    if h < 700
      bb_shut()
      bh_hit(h)
      ret 1
    end
  end
  oc_ = 0
  if h < 299
    oc_ = 1
  end
  if oc_ == 0
    if h > 499
      if h < 700
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if h > 723
      oc_ = 1
    end
  end
  if oc_ != 0
    if h != 36
      if h != 4
        if h != 35
          bb_shut()
        end
      end
    end
    if h == 35
      bb_star()
      ret 1
    end
    if h == 36
      bb_flip(BP_MENU)
      ret 1
    end
    if h == 4
      if bb(0) != BP_OFFER
        bb_shut()
      end
    end
    ret 0
  end
  if h == 299
    bb_shut()
    ret 1
  end
  oc_ = 0
  if h == 300
    oc_ = 1
  end
  if oc_ == 0
    if h == 305
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 1
  end
  if h == 301
    bb_shut()
    if bb_loading() != 0
      bb_stop()
      ret 1
    end
    if bg(B_ULEN) != 0
      br_again(0)
    end
    ret 1
  end
  if h == 302
    bb_shut()
    br_home()
    ret 1
  end
  if h == 303
    bb_shut()
    if bb(3) != 0
      bb_side_set(0)
    else
      bb_side_set(1)
    end
    ret 1
  end
  if h == 304
    bb_flip(BP_DOWN)
    ret 1
  end
  oc_ = 0
  if h == 306
    oc_ = 1
  end
  if oc_ == 0
    if h == 307
      oc_ = 1
    end
  end
  if oc_ != 0
    bb_side_set(h - 305)
    ret 1
  end
  if h == 309
    bb_flip(BP_DIR)
    bbs(8, 0)
    ret 1
  end
  if h >= 310
    if h < 330
      r = static BBR
      bb_shut()
      bb_open(0, r.u64[256 + h - 310])
      ret 1
    end
  end
  oc_ = 0
  if h == 330
    oc_ = 1
  end
  if oc_ == 0
    if h == 331
      oc_ = 1
    end
  end
  if oc_ != 0
    bbs(10, h - 329)
    ret 1
  end
  if h == 332
    bb_shut()
    sh_star()
    ret 1
  end
  if h == 333
    bb_star_keep()
    bb_shut()
    ret 1
  end
  if h >= 700
    if h < 724
      bb_flip(BP_DIR)
      bbs(8, h - 699)
      ret 1
    end
  end
  if h >= 360
    if h < 380
      r = static BBR
      k = (h - 360) * 4
      if r.u64[k] == BK_DIR
        bbs(8, r.u64[k + 1])
        ret 1
      end
      bb_take(h - 360)
      ret 1
    end
  end
  if h >= 400
    if h < 450
      r = static BBR
      k = (h - 384) * 4
      if r.u64[k] == BK_DIR
        bbs(18, bb(18) ^ (1 << r.u64[k + 1]))
        ret 1
      end
      bb_open(r.u64[k + 2], r.u64[k + 1])
      ret 1
    end
  end
  if h >= 450
    r = static BBR
    k = (h - 434) * 4
    sh_cut(r.u64[k + 2], r.u64[k + 1])
    sh_save(r.u64[k + 2])
    ret 1
  end
  ; the main menu
  if h == 347
    br_zoom(0 - 1)
    ret 1
  end
  if h == 348
    br_zoom(1)
    ret 1
  end
  if h == 346
    bbs(2, bb(2) ^ 1)
    bg_set(B_LW, 0)
    bb_told()
    ret 1
  end
  if h == 351
    bb_vert_flip()
    ret 1
  end
  bb_shut()
  if h == 340
    tb_new()
  end
  if h == 341
    tk_window(0)
  end
  if h == 342
    if tb_new() != 0
      bg_set(B_PRIV, 1)
    end
  end
  if h == 343
    bb_side_set(2)
  end
  if h == 344
    bb_flip(BP_DOWN)
  end
  if h == 345
    bb_side_set(1)
  end
  if h == 349
    br_look_open()
  end
  if h == 350
    if bg(B_STATE) == BS_PAGE
      br_again(1)
    end
  end
  if h == 352
    wk_open()
  end
  if h == 353
    br_shelf()
  end
  ret 1
endfn

fn bb_flipside k:i64
  if bb(3) == k
    k = 0
  end
  bb_side_set(k)
endfn

fn bb_side_set k:i64
  bbs(3, k)
  bbs(4, 0)
  bg_set(B_LW, 0)
endfn

; the settings here are kept with what the sites left (webkeep.p)
fn bb_told
  sks(6, 1)
endfn

; a key: 1 when it was for something that is open here
fn bb_key c:i64 mods:i64 -> i64
  k = bb(0)
  oc_ = 0
  if c == 212
    if bb_over() != 0
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 213
      if bb_over() != 0
        oc_ = 1
      end
    end
  end
  if oc_ != 0
    d = (mods >> 8) * 72
    if c == 212
      d = 0 - d
    end
    bb_move(d)
    ret 1
  end
  if mods == 4
    if (c | 32) == 106
      bb_flip(BP_DOWN)
      ret 1
    end
  end
  if mods == 4
    if (c | 32) == 110
      tk_window(0)
      ret 1
    end
  end
  if mods == 12
    if (c | 32) == 111
      bb_flipside(1)
      ret 1
    end
  end
  if k == 0
    ret 0
  end
  if k == BP_STAR
    if mods != 0
      if mods != 8
        ret 0
      end
    end
    if c >= 200
      ret 0
    end
    bb_star_key(c)
    ret 1
  end
  if k == BP_OFFER
    n = bb(5)
    if c == 203
      bbs(1, (bb(1) + 1) % (n + 1))
      ret 1
    end
    if c == 202
      bbs(1, (bb(1) + n) % (n + 1))
      ret 1
    end
    if c == 201
      if bb(7) != 0
        if bb(1) == 0
          ; to the right: what was added is taken as typed
          bb_enter()
          bb_offer()
          ret 1
        end
      end
    end
    if c == 27
      bb_shut()
      ret 1
    end
    ret 0
  end
  if c == 27
    bb_shut()
    ret 1
  end
  bb_shut()
  ret 0
endfn
