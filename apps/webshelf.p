; apps/webshelf.p: bookmarks and history. The browser keeps both as lists of lines, `address <tab> title`, the newest last, in its
; memory, and the desktop writes them to two text files, Browser/Bookmarks.txt and Browser/History.txt in the home folder
; (page_shelve, page_shelved; the browser itself has no folder and cannot name a file). A bookmark's line may name a folder after a second tab.
; What shows them is apps/webbar.p's and apps/webhome.p's: as letters, whatever a stranger wrote into a title.
; Shelf 0: bookmarks, 1: history. BSV: SH_MAX bytes for each; BSN: how many are used
const SH_MAX 32768
static BSV 65536
static BSN 16

fn sh_n k:i64 -> i64
  n = static BSN
  ret n.u64[k]
endfn

fn sh_load
  n = static BSN
  b = static BSV
  for k 0 2
    p = 0
    base = k * SH_MAX
    while p < SH_MAX
      at = base + p
      m = wmin(4000, SH_MAX - p)
      o = slice b at m
      r = page_shelf(k, p, o)
      if r <= 0
        break
      end
      p += r
    end
    ; a file someone cut in the middle of a line: only whole lines count
    while p > 0
      if b[base + p - 1] == 10
        break
      end
      p -= 1
    end
    n.u64[k] = p
  end
endfn

fn sh_save k:i64
  b = static BSV
  n = sh_n(k)
  p = 0
  one = slice b 0 1
  if page_shelve(k, 0 - 1, one) == 0
    ret
  end
  while p < n
    m = wmin(4000, n - p)
    at = k * SH_MAX + p
    s = slice b at m
    if page_shelve(k, p, s) == 0
      ret
    end
    p += m
  end
  page_shelved(k)
endfn

; where line i of shelf k starts, counted from the newest (0) back; -1 when there are not so many
fn sh_line k:i64 i:i64 -> i64
  b = static BSV
  base = k * SH_MAX
  p = sh_n(k)
  loop
    if p <= 0
      ret 0 - 1
    end
    p -= 1
    while p > 0
      if b[base + p - 1] == 10
        break
      end
      p -= 1
    end
    if i == 0
      ret p
    end
    i -= 1
  end
  ret 0 - 1
endfn

; the end of the line at p (its line end not counted)
fn sh_end k:i64 p:i64 -> i64
  b = static BSV
  n = sh_n(k)
  base = k * SH_MAX
  while p < n
    if b[base + p] == 10
      break
    end
    p += 1
  end
  ret p
endfn

fn sh_cut k:i64 p:i64
  b = static BSV
  c = static BSN
  base = k * SH_MAX
  e = sh_end(k, p) + 1
  n = sh_n(k)
  d = e - p
  m = n - e
  for i 0 m
    b[base + p + i] = b[base + e + i]
  end
  c.u64[k] = n - d
endfn

; where the line for address u stands, -1 when there is none
fn sh_find k:i64 u:buf -> i64
  b = static BSV
  base = k * SH_MAX
  n = sh_n(k)
  un = len(u)
  p = 0
  while p < n
    e = sh_end(k, p)
    if e - p > un
      if b[base + p + un] == 9
        i = 0
        while i < un
          if b[base + p + i] != u[i]
            break
          end
          i += 1
        end
        if i == un
          ret p
        end
      end
    end
    p = e + 1
  end
  ret 0 - 1
endfn

; the page that is shown becomes the newest line of shelf k; a line it had goes
fn sh_add k:i64
  n = bg(B_ULEN)
  if n < 9
    ret
  end
  if n > 2000
    ret
  end
  a = static BRU
  u = slice a 0 n
  p = sh_find(k, u)
  if p >= 0
    sh_cut(k, p)
  end
  tn = wmin(wg(G_TITLEN), 120)
  need = n + tn + 2
  while sh_n(k) + need > SH_MAX
    sh_cut(k, 0)
  end
  b = static BSV
  c = static BSN
  w = k * SH_MAX + sh_n(k)
  for i 0 n
    b[w + i] = u[i]
  end
  w += n
  b[w] = 9
  w += 1
  x = static WTX
  at = wg(G_TITLE)
  for i 0 tn
    ch = x[at + i]
    if ch < 32
      ch = 32
    end
    if ch > 126
      ch = 45
    end
    b[w + i] = ch
  end
  w += tn
  b[w] = 10
  c.u64[k] = w + 1 - k * SH_MAX
  sh_save(k)
endfn

; bookmark the page, or take its bookmark away
fn sh_star
  if bg(B_STATE) != BS_PAGE
    ret
  end
  a = static BRU
  n = bg(B_ULEN)
  if n == 0
    ret
  end
  u = slice a 0 n
  p = sh_find(0, u)
  if p >= 0
    sh_cut(0, p)
    sh_save(0)
    ret
  end
  sh_add(0)
endfn
