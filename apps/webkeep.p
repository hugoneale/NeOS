; apps/webkeep.p: what stays when the Browser is closed: the cookies that a site gave an end in time (they keep the person signed in), and
; what sites store with localStorage. The desktop puts it away in a file of the system's on the sealed drive (page_sites, page_site; shell/
; deskcalls.p, ud_web_sites), which no folder shows and no other program can ask for. Private tabs leave nothing here, and the page with the
; bookmarks and the history lists the sites, lets go of one or of all, and turns the keeping off (webshelf.p).
; The text, in whole words: the mark, then pieces: 1 | bytes << 8, five words of a cookie (its name's length, its host's, its path's, the
; flags with the end, the length of the text) and those three; 2 | bytes << 8, the site's number, how many bytes, and those; then a 0.
const SK_MAX 983040
const SK_MARK 0x3153455449536557
static SK 983048
; words: 0 how long the text is, 1 how far it was handed over, plus 1 (0: nothing is on its way), 2 what CJT word 0 was when it was last made,
; 3 how often a store was changed since, 4 the clock when the first of those changes was seen (0 none), 5 1: nothing is to be kept, 6 1: it
; has to be made again whatever changed, 7 the clock when it was last made
static SKW 64

fn sk k:i64 -> i64
  w = static SKW
  ret w.u64[k]
endfn

fn sks k:i64 v:i64
  w = static SKW
  w.u64[k] = v
endfn

; a store was written: k the kind of store (ww_store)
fn sk_stored k:i64
  if k == 0
    sks(3, sk(3) + 1)
  end
endfn

fn sk_date -> i64
  t = static CJT
  ret t.u64[2]
endfn

; the text is made: what is kept now
fn sk_make
  j = 0
  b = static SK
  c = static CJ
  s = static WWK
  t = static CJT
  sks(2, t.u64[0])
  sks(3, 0)
  sks(4, 0)
  sks(6, 0)
  sks(7, ww_ticks())
  b.u64[0] = SK_MARK
  b.u64[1] = sk(5)
  p = 2
  if sk(5) == 0
    for i 0 CJ_N
      f = cj(i, 4)
      oc_ = 0
      if cj(i, 0) != 0
        if cj(i, 6) == 0
          if (f >> 8) != 0
            if sk_date() == 0
              oc_ = 1
            end
          end
        end
      end
      if oc_ == 0
        if cj(i, 0) != 0
          if cj(i, 6) == 0
            if (f >> 8) != 0
              if (f >> 8) > sk_date()
                oc_ = 1
              end
            end
          end
        end
      end
      if oc_ != 0
        n = cj(i, 2) + cj(i, 3) + cj(i, 0)
        z = (n + 7) >> 3
        if (p + 8 + z) * 8 < SK_MAX
          b.u64[p] = 1 | (n << 8)
          b.u64[p + 1] = cj(i, 1)
          b.u64[p + 2] = cj(i, 2)
          b.u64[p + 3] = cj(i, 3)
          b.u64[p + 4] = f
          b.u64[p + 5] = cj(i, 0)
          b.u64[p + 5 + z] = 0
          q = (p + 6) * 8
          o = i * CJ_W
          n = cj(i, 2)
          for j 0 n
            b[q + j] = c[o + CJ_HOST + j]
          end
          q += n
          n = cj(i, 3)
          for j 0 n
            b[q + j] = c[o + CJ_PATH + j]
          end
          q += n
          n = cj(i, 0)
          for j 0 n
            b[q + j] = c[o + CJ_TEXT + j]
          end
          p += 6 + z
        end
      end
    end
    ; the stores: when not all of them fit, the ones written last
    e = ww(18) / 8
    all = 0
    i = 0
    while i < e
      if s.u64[i + 2] == 0
        all += s.u64[i]
      end
      i += s.u64[i] / 8
    end
    i = 0
    while i < e
      n = s.u64[i] / 8
      if s.u64[i + 2] == 0
        if (p + 2) * 8 + all <= SK_MAX
          b.u64[p] = 2 | (s.u64[i + 3] << 8)
          b.u64[p + 1] = s.u64[i + 1]
          b.u64[p + 2] = s.u64[i + 3]
          z = (s.u64[i + 3] + 7) >> 3
          for j 0 z
            b.u64[p + 3 + j] = s.u64[i + 4 + j]
          end
          p += 3 + z
        end
        all -= n * 8
      end
      i += n
    end
  end
  b.u64[p] = 0
  sks(0, p * 8 + 8)
endfn

; once in each turn of the window: what changed is put away when it has been quiet for a moment; a site's stores alone at most every 10 s
fn sk_turn
  b = static SK
  t = static CJT
  one = slice b 0 1
  p = sk(1)
  if p == 0
    now = ww_ticks()
    new = t.u64[0] - sk(2)
    if new == 0
      if sk(3) == 0
        if sk(6) == 0
          ret
        end
      end
    end
    if sk(5) != 0
      if sk(6) == 0
        ret
      end
    end
    if sk(4) == 0
      sks(4, now)
      ret
    end
    if now - sk(4) < 1000
      ret
    end
    if new == 0
      if sk(6) == 0
        if now - sk(7) < 10000
          ret
        end
      end
    end
    sk_make()
    if page_site(0 - 1, one) == 0
      ret
    end
    sks(1, 1)
    ret
  end
  p -= 1
  n = sk(0)
  for i 0 16
    if p < n
      m = wmin(4000, n - p)
      w = slice b p m
      ; another window of the Browser puts its own away: this one tries again
      if page_site(p, w) == 0
        sks(1, 0)
        sks(6, 1)
        ret
      end
      p += m
    end
  end
  sks(1, p + 1)
  if p < n
    ret
  end
  page_site(0 - 2, one)
  sks(1, 0)
endfn

; at the start: what was kept
fn sk_load
  j = 0
  b = static SK
  c = static CJ
  s = static WWK
  t = static CJT
  e = 0
  while e < SK_MAX
    m = wmin(4000, SK_MAX - e)
    o = slice b e m
    r = page_sites(e, o)
    if r <= 0
      break
    end
    e += r
  end
  b.u64[e >> 3] = 0
  if e < 24
    ret
  end
  if b.u64[0] != SK_MARK
    ret
  end
  sks(5, b.u64[1] & 1)
  e = e >> 3
  p = 2
  k = 0
  while p < e
    x = b.u64[p]
    n = x >> 8
    if n > SK_MAX
      ret
    end
    z = (n + 7) >> 3
    if (x & 255) == 1
      oc_ = 0
      if p + 6 + z > e
        oc_ = 1
      end
      if oc_ == 0
        if k >= CJ_N
          oc_ = 1
        end
      end
      if oc_ != 0
        ret
      end
      hn = b.u64[p + 2]
      pn = b.u64[p + 3]
      tn = b.u64[p + 5]
      oc_ = 0
      if hn u> 247
        oc_ = 1
      end
      if oc_ == 0
        if pn u> 200
          oc_ = 1
        end
      end
      if oc_ == 0
        if tn u> CJ_TMAX
          oc_ = 1
        end
      end
      if oc_ == 0
        if hn + pn + tn != n
          oc_ = 1
        end
      end
      if oc_ != 0
        ret
      end
      q = (p + 6) * 8
      o = k * CJ_W
      for j 0 hn
        c[o + CJ_HOST + j] = b[q + j]
      end
      q += hn
      for j 0 pn
        c[o + CJ_PATH + j] = b[q + j]
      end
      q += pn
      for j 0 tn
        c[o + CJ_TEXT + j] = b[q + j]
      end
      t.u64[0] = t.u64[0] + 1
      cj_set(k, 1, wmin(b.u64[p + 1] & 0xffff, tn))
      cj_set(k, 2, hn)
      cj_set(k, 3, pn)
      cj_set(k, 4, b.u64[p + 4])
      cj_set(k, 5, t.u64[0])
      cj_set(k, 6, 0)
      cj_set(k, 0, tn)
      k += 1
      p += 6 + z
    else
      if (x & 255) == 2
        oc_ = 0
        if p + 3 + z > e
          oc_ = 1
        end
        if oc_ == 0
          if n > WWK_ONE
            oc_ = 1
          end
        end
        if oc_ != 0
          ret
        end
        w = ww(18) / 8
        if (w + 6 + z) * 8 > WWK_MAX
          ret
        end
        s.u64[w] = (n + 39) & (0 - 8)
        s.u64[w + 1] = b.u64[p + 1]
        s.u64[w + 2] = 0
        s.u64[w + 3] = n
        for j 0 z
          s.u64[w + 4 + j] = b.u64[p + 3 + j]
        end
        wws(18, w * 8 + s.u64[w])
        p += 3 + z
      else
        break
      end
    end
  end
  sks(2, t.u64[0])
endfn

; ---------------------------------------------------------------- the sites in the list of bookmarks and history
; 1 when no cookie before place i has the host of that one
fn sk_first i:i64 -> i64
  for j 0 i
    if sk_twin(i, j) != 0
      ret 0
    end
  end
  ret 1
endfn

fn sk_twin i:i64 j:i64 -> i64
  c = static CJ
  oc_ = 0
  if cj(i, 0) == 0
    oc_ = 1
  end
  if oc_ == 0
    if cj(j, 0) == 0
      oc_ = 1
    end
  end
  if oc_ == 0
    if cj(i, 6) != 0
      oc_ = 1
    end
  end
  if oc_ == 0
    if cj(j, 6) != 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  n = cj(i, 2)
  if cj(j, 2) != n
    ret 0
  end
  for k 0 n
    if c[i * CJ_W + CJ_HOST + k] != c[j * CJ_W + CJ_HOST + k]
      ret 0
    end
  end
  ret 1
endfn

; a line for each site that has cookies here, from place p of the page on
fn sk_list p:i64 -> i64
  d = static WSRC
  c = static CJ
  k = 0
  for i 0 CJ_N
    if cj(i, 0) != 0
      if cj(i, 6) == 0
        if sk_first(i) != 0
          p = so_own(p, OW_SITE)
          n = cj(i, 2)
          for j 0 n
            x = c[i * CJ_W + CJ_HOST + j]
            if w_alnum(x) == 0
              if x != 46
                if x != 45
                  if x != 58
                    x = 63
                  end
                end
              end
            end
            d[p + j] = x
          end
          p = so_own(p + n, OW_D)
          p = so_num(p, 4)
          p = so_own(p, OW_COLON)
          p = so_num(p, i)
          p = so_own(p, OW_E)
          k += 1
        end
      end
    end
  end
  if k == 0
    p = so_own(p, OW_NONE)
  end
  ret p
endfn

; the site in place i is let go of: its cookies and its store
fn sk_drop i:i64
  j = 0
  c = static CJ
  if i u>= CJ_N
    ret
  end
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
    ret
  end
  u = static BRT
  a = br_out_https()
  o = static BRO
  for j 0 8
    u[j] = o[j]
  end
  n = cj(i, 2)
  for j 0 n
    u[8 + j] = c[i * CJ_W + CJ_HOST + j]
  end
  h = ww_hash(u, n + 8)
  for j 0 CJ_N
    if j != i
      if sk_twin(i, j) != 0
        cj_set(j, 0, 0)
      end
    end
  end
  cj_set(i, 0, 0)
  sk_unstore(h)
  sks(6, 1)
endfn

; the stores of site h that are kept, or all of them (0)
fn sk_unstore h:i64
  s = static WWK
  p = 0
  while p < ww(18)
    oc_ = 0
    if s.u64[p / 8 + 2] == 0
      if h == 0
        oc_ = 1
      end
    end
    if oc_ == 0
      if s.u64[p / 8 + 2] == 0
        if s.u64[p / 8 + 1] == h
          oc_ = 1
        end
      end
    end
    if oc_ != 0
      ww_drop(p)
    else
      p += s.u64[p / 8]
    end
  end
endfn

fn sk_forget
  for i 0 CJ_N
    if cj(i, 6) == 0
      cj_set(i, 0, 0)
    end
  end
  sk_unstore(0)
  sks(6, 1)
endfn

; the links under the list: k 2 let go of all, 3 keep nothing from now on, or keep again, 4 let go of the site in place v
fn sk_link k:i64 v:i64
  if k == 2
    sk_forget()
  end
  if k == 3
    sks(5, 1 - sk(5))
    sks(6, 1)
  end
  if k == 4
    sk_drop(v)
  end
endfn
