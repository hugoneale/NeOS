; apps/webjar.p: the browser's cookies. A site hands one over with its answer (Set-Cookie) and gets it back with each later
; request; that is how it knows who has signed in. They are kept in the browser's own memory; the ones a site gave an end in time are also
; put away on the sealed drive by the desktop, where no other program gets them (apps/webkeep.p). Closing the browser forgets the rest.
; Which requests carry one is decided here and is the part that matters:
;  - it goes to the host that set it, or, when that host named its whole site (Domain), to every host of that site. A Domain
;    that is not the host's own, or is no single site (co.uk), is refused.
;  - a page's own pictures and style sheets carry it only when they come from the page's own site, so no third party ever gets
;    or leaves one (br_ask in apps/web.p). Only pages leave cookies, not what they are made of.
;  - a form or a link on another site: SameSite as the site asked for it, and Lax where it asked for nothing.
; CJ: CJ_N places of CJ_W bytes. Words: 0 bytes of name=value (0: free), 1 bytes of the name, 2 of the host, 3 of the path,
; 4 flags (1 this host only, 2 SameSite=None, 4 Strict, 8 no script may see it; from bit 8 on
; when it ends, as ck_date counts, 0 when it ends with the browser), 5 when it was last set, 6 the jar it is in: 0, or 1 for the private tabs. The host at 56, the path at 304, name=value at 512
const CJ_N 240
const CJ_W 4608
const CJ_HOST 56
const CJ_PATH 304
const CJ_TEXT 512
const CJ_TMAX 4096
static CJ 1105920
; words: 0 counts the cookies set, 1 the jar that is in use (ck_jar), 2 the date of the last answer that gave one (ck_date)
static CJT 24
static CKM 96
; 1 January 2026 as ck_date counts: an end before it is past even when the answer gives no date
const CK_LONGAGO 77801700000
; the line of cookies made for a request
const CKL_MAX 7900
static CKL 8192

fn cj k:i64 w:i64 -> i64
  c = static CJ
  ret c.u64[k * 576 + w]
endfn

fn cj_set k:i64 w:i64 v:i64
  c = static CJ
  c.u64[k * 576 + w] = v
endfn

; the jar that is set and read from here on
fn ck_jar j:i64
  t = static CJT
  t.u64[1] = j
endfn

; the private jar is emptied
fn ck_forget
  for i 0 CJ_N
    if cj(i, 6) != 0
      cj_set(i, 0, 0)
    end
  end
endfn

; where the host ends in the address u ("https://host:port/path")
fn ck_hend u:buf -> i64
  n = len(u)
  i = 8
  while i < n
    c = u[i]
    if c == 58
      break
    end
    if c == 47
      break
    end
    if c == 63
      break
    end
    if c == 35
      break
    end
    i += 1
  end
  ret i
endfn

; where the origin of u ends: its host and port
fn ck_org u:buf -> i64
  ret ck_path(u) >> 32
endfn

; where the site starts in that host: a.shop.com and www.shop.com are both of the site shop.com. There is no list here of every
; ending the world's registries sell names under; two short parts at the end (co.uk, com.au) are taken as such an ending. A
; host of numbers, or of one part, is a site by itself
fn ck_site u:buf -> i64
  e = ck_hend(u)
  d1 = 0
  d2 = 0
  d3 = 0
  i = e - 1
  while i >= 8
    if u[i] == 46
      if d1 == 0
        d1 = i
      else
        if d2 == 0
          d2 = i
        else
          if d3 == 0
            d3 = i
          end
        end
      end
    end
    i -= 1
  end
  if d1 == 0
    ret 8
  end
  if d1 + 1 < e
    c = u[d1 + 1]
    if c >= 48
      if c <= 57
        ret 8
      end
    end
  end
  if d2 == 0
    ret 8
  end
  if e - d1 == 3
    if d1 - d2 <= 4
      if d3 == 0
        ret 8
      end
      ret d3 + 1
    end
  end
  ret d2 + 1
endfn

; 1 when two addresses are of one site
fn ck_same u:buf v:buf -> i64
  a = ck_site(u)
  b = ck_site(v)
  n = ck_hend(u) - a
  if n != ck_hend(v) - b
    ret 0
  end
  if n < 1
    ret 0
  end
  for i 0 n
    if w_lower(u[a + i]) != w_lower(v[b + i])
      ret 0
    end
  end
  ret 1
endfn

; the path in an address: start << 32 | end; both the same when it has none
fn ck_path u:buf -> i64
  n = len(u)
  a = ck_hend(u)
  while a < n
    if u[a] == 47
      break
    end
    if u[a] == 63
      break
    end
    if u[a] == 35
      break
    end
    a += 1
  end
  e = a
  while e < n
    if u[e] == 63
      break
    end
    if u[e] == 35
      break
    end
    e += 1
  end
  ret (a << 32) | e
endfn

; a date in the answer's bytes a..z ("Wed, 21 Oct 2026 07:28:00 GMT", also with - between) as a number that grows with time;
; 0 when it is none
fn ck_date a:i64 z:i64 -> i64
  day = 0 - 1
  year = 0 - 1
  mon = 0
  secs = 0
  i = a
  while i < z
    c = sb(i)
    dig = 0
    if c >= 48
      if c <= 57
        dig = 1
      end
    end
    if dig != 0
      v = 0
      k = 0
      while i < z
        c = sb(i)
        if c < 48
          break
        end
        if c > 57
          break
        end
        if k < 6
          v = v * 10 + c - 48
        end
        k += 1
        i += 1
      end
      if sb(i) == 58
        if i < z
          secs = secs * 60 + v
          i += 1
          cont
        end
      end
      if sb(i - k - 1) == 58
        secs = secs * 60 + v
        cont
      end
      if day < 0
        day = v
      else
        if year < 0
          year = v
          if k <= 2
            year = v + 2000
            if v >= 70
              year = v + 1900
            end
          end
        end
      end
      cont
    end
    c = w_lower(c)
    if c >= 97
      if c <= 122
        ; a word: its first three letters may be a month
        t = c | (w_lower(sb(i + 1)) << 8) | (w_lower(sb(i + 2)) << 16)
        if mon == 0
          mon = ck_month(t)
        end
        while i < z
          c = w_lower(sb(i))
          if c < 97
            break
          end
          if c > 122
            break
          end
          i += 1
        end
        cont
      end
    end
    i += 1
  end
  if mon == 0
    ret 0
  end
  if year < 0
    ret 0
  end
  ret ((year * 12 + mon) * 32 + day) * 100000 + secs
endfn

fn ck_month t:i64 -> i64
  m = static CKM
  if m.u64[0] == 0
    m.u64[0] = 0x6e616a
    m.u64[1] = 0x626566
    m.u64[2] = 0x72616d
    m.u64[3] = 0x727061
    m.u64[4] = 0x79616d
    m.u64[5] = 0x6e756a
    m.u64[6] = 0x6c756a
    m.u64[7] = 0x677561
    m.u64[8] = 0x706573
    m.u64[9] = 0x74636f
    m.u64[10] = 0x766f6e
    m.u64[11] = 0x636564
  end
  for i 0 12
    if m.u64[i] == t
      ret i + 1
    end
  end
  ret 0
endfn

; the date that is as many seconds after date d as the digits from v to y say, 400 days at most (what other browsers allow); a far one when the
; date is not known yet. Counted in months of 31 days, as ck_date does: it may come a few days early in a year
fn ck_after d:i64 v:i64 y:i64 -> i64
  n = 0
  while v < y
    c = sb(v) - 48
    if c u> 9
      break
    end
    n = wmin(n * 10 + c, 34560000)
    v += 1
  end
  if d == 0
    ret 0xffffffffffff
  end
  s = d % 100000 + n
  k = d / 100000
  a = k % 32 + s / 86400
  m = k / 32
  while a > 31
    a -= 31
    m += 1
  end
  ret (m * 32 + a) * 100000 + s % 86400
endfn

; one Set-Cookie line of the answer in WSRC, its value from v0 to ve, for the address u it was asked for; now: the answer's own
; date (ck_date), 0 when it gave none, -1 when a script of the page sets it (document.cookie). Returns 1 when a cookie was kept or taken away
fn ck_set v0:i64 ve:i64 u:buf now:i64 -> i64
  he = ck_hend(u)
  hs = 8
  if he - hs > 248
    ret 0
  end
  ; name=value, up to the first ';'
  z = ck_part(v0, ve)
  a = v0
  while a < z
    if sb(a) != 32
      break
    end
    a += 1
  end
  e = ck_trim(a, z)
  nend = a
  while nend < e
    if sb(nend) == 61
      break
    end
    nend += 1
  end
  if nend == a
    ret 0
  end
  if nend >= e
    ret 0
  end
  if e - a > CJ_TMAX
    ret 0
  end
  for i a e
    c = sb(i)
    if c < 32
      ret 0
    end
    if c > 126
      ret 0
    end
  end
  pp = ck_path(u)
  ps = pp >> 32
  ; without a Path: the folder the page is in
  pn = 0
  i = pp & 0xffffffff
  while i > ps
    i -= 1
    if u[i] == 47
      pn = i - ps
      break
    end
  end
  p0 = 0 - 1
  flags = 1
  gone = 0
  aged = 0
  ends = 0
  t = static CJT
  if now > 0
    t.u64[2] = now
  end
  dom = 0
  while z < ve
    b = z + 1
    z = ck_part(b, ve)
    while b < z
      if sb(b) != 32
        break
      end
      b += 1
    end
    k = b
    while k < z
      if sb(k) == 61
        break
      end
      k += 1
    end
    h = wh_src(b, k - b)
    v = k + 1
    while v < z
      if sb(v) != 32
        break
      end
      v += 1
    end
    y = ck_trim(v, z)
    if h == HH_DOMAIN
      if v < y
        if sb(v) == 46
          v += 1
        end
      end
      if v < y
        dom = 1
        r = ck_dom(v, y, u)
        if r == 0
          ret 0
        end
        flags = flags & 14
        if r == 1
          flags = flags | 1
        else
          hs = r
        end
      end
    end
    if h == HH_PATH
      if v < y
        if sb(v) == 47
          p0 = v
          pn = wmin(y - v, 201)
        end
      end
    end
    if h == HH_MAX_AGE
      if v < y
        aged = 1
        gone = 0
        c = sb(v)
        if c == 45
          gone = 1
        end
        if c == 48
          gone = 1
        end
        ends = ck_after(t.u64[2], v, y)
      end
    end
    if h == HH_EXPIRES
      if aged == 0
        d = ck_date(v, y)
        if d != 0
          ends = d
          if now > 0
            if d <= now
              gone = 1
            end
          else
            if d < CK_LONGAGO
              gone = 1
            end
          end
        end
      end
    end
    if h == HH_HTTPONLY
      flags = flags | 8
      if now < 0
        ret 0
      end
    end
    if h == HH_SAMESITE
      c = w_lower(sb(v))
      flags = flags & 9
      if c == 110
        flags = flags | 2
      end
      if c == 115
        flags = flags | 4
      end
    end
  end
  if pn > 200
    ret 0
  end
  ; __Host- in front of a name is the site's word that no Domain came with it
  if wh_src(a, wmin(e - a, 7)) == HH___HOST_
    if dom != 0
      ret 0
    end
  end
  hn = he - hs
  ; its place: the one of the same name, host and path, else a free one, else the one set longest ago
  c = static CJ
  t = static CJT
  jar = t.u64[1]
  at = 0 - 1
  old = 0
  for i 0 CJ_N
    n = cj(i, 0)
    if n == 0
      if at < 0
        at = i
      end
    else
      if cj(i, 5) < cj(old, 5)
        old = i
      end
      same = 1
      if cj(i, 1) != nend - a
        same = 0
      end
      if cj(i, 2) != hn
        same = 0
      end
      if cj(i, 3) != pn
        same = 0
      end
      if cj(i, 6) != jar
        same = 0
      end
      if same != 0
        same = ck_is(i, a, hs, p0, u)
      end
      if same != 0
        if now < 0
          if cj(i, 4) & 8 != 0
            ; the site keeps this one from its pages' scripts
            ret 0
          end
        end
        cj_set(i, 0, 0)
        at = i
      end
    end
  end
  if gone != 0
    t.u64[0] = t.u64[0] + 1
    ret 1
  end
  if at < 0
    at = old
  end
  o = at * CJ_W
  for i 0 hn
    c[o + CJ_HOST + i] = w_lower(u[hs + i])
  end
  for i 0 pn
    x = 0
    if p0 >= 0
      x = sb(p0 + i)
    else
      x = u[ps + i]
    end
    c[o + CJ_PATH + i] = x
  end
  n = e - a
  for i 0 n
    c[o + CJ_TEXT + i] = sb(a + i)
  end
  t.u64[0] = t.u64[0] + 1
  cj_set(at, 6, jar)
  cj_set(at, 1, nend - a)
  cj_set(at, 2, hn)
  cj_set(at, 3, pn)
  cj_set(at, 4, flags | (ends << 8))
  cj_set(at, 5, t.u64[0])
  cj_set(at, 0, n)
  ret 1
endfn

; the end of the part that starts at a: the next ';' or ve
fn ck_part a:i64 ve:i64 -> i64
  while a < ve
    if sb(a) == 59
      break
    end
    a += 1
  end
  ret a
endfn

; e without the spaces before it
fn ck_trim a:i64 e:i64 -> i64
  while e > a
    if sb(e - 1) != 32
      break
    end
    e -= 1
  end
  ret e
endfn

; the Domain v..y a cookie names, against the address u it came from: 0 not that host's to name, 1 this host only, else where in
; u the named part of the host starts
fn ck_dom v:i64 y:i64 u:buf -> i64
  he = ck_hend(u)
  n = y - v
  s = he - n
  if s < 8
    ret 0
  end
  for i 0 n
    if w_lower(sb(v + i)) != w_lower(u[s + i])
      ret 0
    end
  end
  if s > 8
    if u[s - 1] != 46
      ret 0
    end
  end
  site = ck_site(u)
  if s > site
    ; wider than one site: co.uk, com
    ret 0
  end
  if s == site
    ; a host that is its site and has no dot, or is a number, has no others under it
    if s == 8
      if ck_wide(u) == 0
        ret 1
      end
    end
  end
  ret s
endfn

; 1 when the whole host of u may stand for hosts under it: it has a dot, is no number and no ending like co.uk
fn ck_wide u:buf -> i64
  e = ck_hend(u)
  dots = 0
  last = 0
  for i 8 e
    if u[i] == 46
      dots += 1
      last = i
    end
  end
  if dots == 0
    ret 0
  end
  if last + 1 >= e
    ret 0
  end
  c = u[last + 1]
  if c >= 48
    if c <= 57
      ret 0
    end
  end
  if dots == 1
    if e - last == 3
      if last - 8 <= 3
        ret 0
      end
    end
  end
  ret 1
endfn

; 1 when place i has the name at a, the host of u from hs on, and the path at p0 (below 0: the start of u's own path)
fn ck_is i:i64 a:i64 hs:i64 p0:i64 u:buf -> i64
  c = static CJ
  o = i * CJ_W
  n = cj(i, 1)
  for k 0 n
    if c[o + CJ_TEXT + k] != sb(a + k)
      ret 0
    end
  end
  n = cj(i, 2)
  for k 0 n
    if c[o + CJ_HOST + k] != w_lower(u[hs + k])
      ret 0
    end
  end
  ps = ck_path(u) >> 32
  n = cj(i, 3)
  for k 0 n
    x = 0
    if p0 >= 0
      x = sb(p0 + k)
    else
      x = u[ps + k]
    end
    if c[o + CJ_PATH + k] != x
      ret 0
    end
  end
  ret 1
endfn

; 1 when the cookie in place i belongs to a request for u. from: 0 the person or the site itself asks, 1 a link or a form's
; question on another site, 2 a form on another site that sends its fields; 8 a script that reads document.cookie
fn ck_goes i:i64 u:buf from:i64 -> i64
  if cj(i, 0) == 0
    ret 0
  end
  t = static CJT
  if cj(i, 6) != t.u64[1]
    ret 0
  end
  f = cj(i, 4)
  if f >> 8 != 0
    if t.u64[2] > f >> 8
      ret 0
    end
  end
  if from == 8
    if f & 8 != 0
      ret 0
    end
  end
  if from == 1
    if f & 4 != 0
      ret 0
    end
  end
  if from == 2
    if f & 2 == 0
      ret 0
    end
  end
  c = static CJ
  o = i * CJ_W
  he = ck_hend(u)
  n = cj(i, 2)
  s = he - n
  if s < 8
    ret 0
  end
  if s > 8
    if f & 1 != 0
      ret 0
    end
    if u[s - 1] != 46
      ret 0
    end
  end
  for k 0 n
    if c[o + CJ_HOST + k] != w_lower(u[s + k])
      ret 0
    end
  end
  n = cj(i, 3)
  if n <= 1
    ret 1
  end
  pp = ck_path(u)
  ps = pp >> 32
  m = (pp & 0xffffffff) - ps
  if m < n
    ret 0
  end
  for k 0 n
    if c[o + CJ_PATH + k] != u[ps + k]
      ret 0
    end
  end
  if m == n
    ret 1
  end
  if u[ps + n] == 47
    ret 1
  end
  if c[o + CJ_PATH + n - 1] == 47
    ret 1
  end
  ret 0
endfn

; the line of cookies for a request for u, into CKL ("a=1; b=2"); returns its length, 0 for none. One that no longer fits is left out
fn ck_line u:buf from:i64 -> i64
  l = static CKL
  c = static CJ
  w = 0
  for i 0 CJ_N
    if ck_goes(i, u, from) != 0
      n = cj(i, 0)
      if w + n + 2 <= CKL_MAX
        if w > 0
          l[w] = 59
          l[w + 1] = 32
          w += 2
        end
        o = i * CJ_W + CJ_TEXT
        for k 0 n
          l[w + k] = c[o + k]
        end
        w += n
      end
    end
  end
  ret w
endfn
