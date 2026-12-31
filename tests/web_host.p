; The page engine (apps/web*.p) as a Linux program, for tests/test_web.py. Standard input: the window's width in digits, a line
; end, then the page. Standard output: what the engine draws for the whole page, one call a line, as the browser would draw it
; with the page's top at the window's top:
;   D width height nodes pieces cut title      R x y w h colour radius opacity(of 256)      T font x y colour text
;   A first line 'Q words' before the width line looks for those words in the page: 'M places x y' and the marks are drawn.
;   Instead of a page: a first line 'K' and then lines for the cookie jar (jar_line below); the answers are lines too.
; and with a 'L x y' line as input's first line instead of the width (after a width line): the address of the link there.
static IN 3145728
static OUT 65536
static OUTN 8
static HNB 32

fn flush !os
  o = static OUT
  n = static OUTN
  k = n.u64[0]
  if k != 0
    s = slice o 0 k
    r = syscall 1 1 s
  end
  n.u64[0] = 0
endfn

fn putc c:i64 !os
  o = static OUT
  n = static OUTN
  k = n.u64[0]
  o[k] = c
  k += 1
  n.u64[0] = k
  if k u>= 60000
    flush()
  end
endfn

fn putn v:i64 !os
  if v < 0
    putc(45)
    v = 0 - v
  end
  b = static HNB
  k = 0
  loop
    b[k] = 48 + v % 10
    v = v / 10
    k += 1
    if v == 0
      break
    end
  end
  while k > 0
    k -= 1
    putc(b[k])
  end
  putc(32)
endfn

fn puth v:i64 !os
  for i 0 6
    d = (v >> ((5 - i) * 4)) & 15
    if d < 10
      putc(48 + d)
    else
      putc(87 + d)
    end
  end
  putc(32)
endfn

; the desktop's calls, as lines
fn pk r:i64 col:i64 a:i64 -> i64
  ret (r << 40) | (a << 24) | col
endfn

fn rrect x:i64 y:i64 w:i64 h:i64 p:i64 !os
  putc(82)
  putc(32)
  putn(x)
  putn(y)
  putn(w)
  putn(h)
  puth(p & 0xffffff)
  putn(p >> 40)
  putn((p >> 24) & 0xffff)
  putc(10)
endfn

fn dtw f:i64 s:buf -> i64
  t = static HADV
  w = 0
  for i 0 len(s)
    w += t.u16[f * 256 + s[i]]
  end
  ret w >> 2
endfn

fn dt f:i64 x:i64 y:i64 s:buf col:i64 -> i64 !os
  putc(84)
  putc(32)
  putn(f)
  putn(x)
  putn(y)
  puth(col)
  for i 0 len(s)
    putc(s[i])
  end
  putc(10)
  ret 0
endfn

; a picture: the host has none to show
fn pic_show slot:i64 xy:i64 wh:i64 sy:i64
endfn

; one line for the cookie jar, IN[a..z]: 'S from url <tab> date <tab> Set-Cookie value': an answer's cookie is read (prints K and 1 or 0);
; 'G from url': the line of cookies a request for url carries (prints K and the line). from: as ck_goes says
fn jar_line a:i64 z:i64 !os
  inb = static IN
  src = static WSRC
  k = inb[a]
  from = inb[a + 2] - 48
  if k == 74
    ; 'J 1': the private jar from here on, 'J 0' the other; 'J 2' empties the private one
    if from == 2
      ck_forget()
    else
      ck_jar(from)
    end
    putc(75)
    putc(10)
    ret
  end
  u0 = a + 4
  t1 = u0
  while t1 < z
    if inb[t1] == 9
      break
    end
    t1 += 1
  end
  un = t1 - u0
  u = slice inb u0 un
  putc(75)
  putc(32)
  if k == 71
    n = ck_line(u, from)
    l = static CKL
    for i 0 n
      putc(l[i])
    end
  else
    m = z - t1
    for i 0 m
      src[i] = inb[t1 + i]
    end
    wg_set(G_SRCN, m)
    d = 1
    while d < m
      if src[d] == 9
        break
      end
      d += 1
    end
    putn(ck_set(d + 1, m, u, ck_date(1, d)))
  end
  putc(10)
endfn

fn main -> i64 !os
  inb = static IN
  src = static WSRC
  n = 0
  loop
    room = 3145728 - n
    if room == 0
      break
    end
    s = slice inb n room
    r = syscall 0 0 s
    if r <= 0
      break
    end
    n += r
  end
  if inb[0] == 75
    i = 2
    while i < n
      e = i
      while e < n
        if inb[e] == 10
          break
        end
        e += 1
      end
      if e > i
        jar_line(i, e)
      end
      i = e + 1
    end
    flush()
    ret 0
  end
  vw = 0
  i = 0
  ql = 0
  if inb[0] == 81
    i = 2
    f = static WFQ
    while inb[i] != 10
      f[ql] = w_lower(inb[i])
      ql += 1
      i += 1
    end
    i += 1
  end
  while i < n
    c = inb[i]
    i += 1
    if c == 10
      break
    end
    if c >= 48
      if c <= 57
        vw = vw * 10 + c - 48
      end
    end
  end
  m = n - i
  for k 0 m
    src[k] = inb[i + k]
  end
  hadv_init()
  wgen_init()
  wp_parse(m)
  if vw > 99999
    ; 'width' as zoom * 100000 + width
    wg_set(G_ZM, vw / 100000)
    vw = vw % 100000
  end
  web_layout(vw, 600)
  wg_set(G_FQN, ql)
  wd_search()
  putc(68)
  putc(32)
  putn(wg(G_DOCW))
  putn(wg(G_DOCH))
  putn(wg(G_NN))
  putn(wg(G_FRN))
  putn(wg(G_CUT))
  t = static WTX
  to = wg(G_TITLE)
  tn = wg(G_TITLEN)
  for k 0 tn
    putc(t[to + k])
  end
  putc(10)
  wd_paint(0, 0, 0, wg(G_DOCH))
  ; every link: where its first piece stands and where it leads
  fn0 = wg(G_FRN)
  last = 0
  for k 0 fn0
    a = wd_link_at(fr(k, FR_X), fr(k, FR_Y))
    if a != 0
      if a != last
        last = a
        putc(76)
        putc(32)
        putn(fr(k, FR_X))
        putn(fr(k, FR_Y))
        q = na_find(a, HA_HREF)
        ho = na_off(q)
        hn = na_len(q)
        for j 0 hn
          putc(t[ho + j])
        end
        putc(10)
      end
    end
  end
  flush()
  ret 0
endfn
