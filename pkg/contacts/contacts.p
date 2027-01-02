; pkg/contacts: Contacts. The people you know: name, phone, email, company, address, birthday and a note, in order of their names,
; with a search over everything and a mark for favourites. Click a line at the right to change it.
; Kept in Documents/Contacts.vcf a moment after every change, as vCards (version 3.0), so other address books can read the file and
; theirs can be read here. Of a card from elsewhere it keeps the seven lines it shows and the first of each; the rest is let go
; when the file is next written.
const CTC_SEL 0       ; the chosen contact + 1
const CTC_TOP 1
const CTC_QN 2        ; the search: its length and caret
const CTC_QC 3
const CTC_FOCUS 4     ; what the keys go to: 0 the search, 1 to 7 that line of the chosen contact
const CTC_EN 5        ; the line being changed: its length and caret
const CTC_EC 6
const CTC_MSG 7
const CTC_MSGT 8
const CTC_FAVO 9      ; 1: only favourites show
const CTC_ARM 10      ; Delete was pressed once
const CTC_MAX 150
const CTC_SLOT 480
; CTC_G: 0 how many, 2 the file as it was read, 3 ticks until it is kept (0 kept)
static CTC_G 64
static CTC_D 72000    ; 480 bytes each: the seven lines one after the other (ctc_off, ctc_cap)
static CTC_N 9600     ; for each: the seven lengths, then 1 for a favourite
static CTC_B 49152    ; the file
static CTC_X 1216     ; who shows, in order
static CTC_Q 640      ; the search: 40 bytes a window
static CTC_E 2816     ; the line being changed: 176 bytes a window
static CTC_S 512

fn ctc_g k:i64 -> i64
  t = static CTC_G
  ret t.u64[k]
endfn
fn ctc_gset k:i64 v:i64
  t = static CTC_G
  t.u64[k] = v
endfn
; line k (0 name, 1 phone, 2 email, 3 company, 4 address, 5 birthday, 6 note): where it starts in a contact's 480 bytes, and what it holds
fn ctc_off k:i64 -> i64
  ret (0x13120c09050300 >> (k * 8) & 255) * 16
endfn
fn ctc_cap k:i64 -> i64
  ret 0x9f0a5f2f3f1f2f >> (k * 8) & 255
endfn
fn ctc_len i:i64 k:i64 -> i64
  t = static CTC_N
  ret t.u64[i * 8 + k]
endfn
fn ctc_lset i:i64 k:i64 v:i64
  t = static CTC_N
  t.u64[i * 8 + k] = v
endfn
fn ctc_say win:i64 k:i64
  as_set(win, CTC_MSG, k)
  as_set(win, CTC_MSGT, 110)
endfn
fn ctc_touch
  ctc_gset(3, 12)
endfn

; ---------------------------------------------------------------- the file
; is b[p..p+m) app string k, whatever the case of its letters?
fn ctc_is b:buf p:i64 m:i64 k:i64 -> i64
  a = static ATB
  n = atext(k)
  if n != m
    ret 0
  end
  for i 0 n
    if evd_lower(b[p + i]) != evd_lower(a[i])
      ret 0
    end
  end
  ret 1
endfn

; what a card's line says, b[p..e), becomes line k of contact i. An address is seven parts with ; between: those that hold
; something are joined with commas. \, \; and \\ stand for the sign itself, \n for a new line, which becomes a space
fn ctc_take i:i64 k:i64 p:i64 e:i64
  b = static CTC_B
  d = static CTC_D
  at = i * CTC_SLOT + ctc_off(k)
  cap = ctc_cap(k)
  n = 0
  gap = 0
  q = p
  while q < e
    c = b[q]
    q += 1
    part = 0
    if c == 59
      if k == 4
        part = 1
      end
    end
    if part != 0
      if n > 0
        gap = 1
      end
    else
      if c == 92
        if q < e
          c = b[q]
          q += 1
          if evd_lower(c) == 110
            c = 32
          end
        end
      end
      if gap != 0
        if n + 2 < cap
          d[at + n] = 44
          d[at + n + 1] = 32
          n += 2
        end
        gap = 0
      end
      if n < cap
        if c >= 32
          if c != 127
            d[at + n] = c
            n += 1
          end
        end
      end
    end
  end
  ctc_lset(i, k, n)
endfn

; one line of the file, b[p..e); cur is the card it belongs to, or -1. Returns the card the next line belongs to
fn ctc_line p:i64 e:i64 cur:i64 -> i64
  b = static CTC_B
  ke = p
  while ke < e
    if b[ke] == 58
      break
    end
    if b[ke] == 59
      break
    end
    ke += 1
  end
  col = ke
  while col < e
    if b[col] == 58
      break
    end
    col += 1
  end
  if col >= e
    ret cur
  end
  m = ke - p
  if ctc_is(b, p, m, AT_CTC_KB) != 0
    cnt = ctc_g(0)
    if cnt >= CTC_MAX
      ret 0 - 1
    end
    for k 0 8
      ctc_lset(cnt, k, 0)
    end
    ctc_gset(0, cnt + 1)
    ret cnt
  end
  if ctc_is(b, p, m, AT_CTC_KE) != 0
    ret 0 - 1
  end
  if cur < 0
    ret cur
  end
  if ctc_is(b, p, m, AT_CTC_KC) != 0
    a = static ATB
    n = atext(AT_CTC_FAVW)
    t = slice a 0 n
    vn = e - col - 1
    vp = col + 1
    v = slice b vp vn
    if evd_has(v, vn, t, n) != 0
      ctc_lset(cur, 7, 1)
    end
    ret cur
  end
  for k 0 7
    if ctc_len(cur, k) == 0
      if ctc_is(b, p, m, AT_CTC_K1 + k) != 0
        ctc_take(cur, k, col + 1, e)
      end
    end
  end
  ret cur
endfn

fn ctc_read
  ino = evd_path(AT_CTC_PATH)
  b = static CTC_B
  n = evd_load(ino, b, 49152)
  ctc_gset(0, 0)
  cur = 0 - 1
  p = 0
  while p < n
    e = evd_eol(b, n, p)
    lend = e
    if lend > p
      if b[lend - 1] == 13
        lend -= 1
      end
    end
    if lend > p
      cur = ctc_line(p, lend, cur)
    end
    p = e + 1
  end
  ctc_gset(2, evd_ver(ino))
  ctc_gset(3, 0)
endfn

; app string k at place n of the file; returns the place after it
fn ctc_puts n:i64 k:i64 -> i64
  b = static CTC_B
  a = static ATB
  m = atext(k)
  for i 0 m
    b[n + i] = a[i]
  end
  ret n + m
endfn

; d[at..at+m) at place n of the file, with \ before , ; and \; returns the place after it
fn ctc_putv n:i64 at:i64 m:i64 -> i64
  b = static CTC_B
  d = static CTC_D
  for i 0 m
    c = d[at + i]
    esc = 0
    if c == 44
      esc = 1
    end
    if c == 59
      esc = 1
    end
    if c == 92
      esc = 1
    end
    if esc != 0
      b[n] = 92
      n += 1
    end
    b[n] = c
    n += 1
  end
  ret n
endfn

; the card of contact i at place n of the file; returns the place after it
fn ctc_card n:i64 i:i64 -> i64
  b = static CTC_B
  d = static CTC_D
  n = ctc_puts(n, AT_CTC_CARD0)
  b[n] = 10
  n = ctc_puts(n + 1, AT_CTC_CARD1)
  b[n] = 10
  n += 1
  for k 0 7
    m = ctc_len(i, k)
    at = i * CTC_SLOT + ctc_off(k)
    if m > 0
      n = ctc_puts(n, AT_CTC_K1 + k)
      b[n] = 58
      n += 1
      if k == 4
        b[n] = 59
        b[n + 1] = 59
        n += 2
      end
      n = ctc_putv(n, at, m)
      if k == 4
        for j 0 4
          b[n + j] = 59
        end
        n += 4
      end
      b[n] = 10
      n += 1
      if k == 0
        ; N: the last word is the family name, what stands before it the given names
        sp = m
        while sp > 0
          if d[at + sp - 1] == 32
            break
          end
          sp -= 1
        end
        b[n] = 78
        b[n + 1] = 58
        n = ctc_putv(n + 2, at + sp, m - sp)
        b[n] = 59
        n += 1
        if sp > 0
          n = ctc_putv(n, at, sp - 1)
        end
        for j 0 3
          b[n + j] = 59
        end
        b[n + 3] = 10
        n += 4
      end
    end
  end
  if ctc_len(i, 7) != 0
    n = ctc_puts(n, AT_CTC_KC)
    b[n] = 58
    n = ctc_puts(n + 1, AT_CTC_FAVW)
    b[n] = 10
    n += 1
  end
  n = ctc_puts(n, AT_CTC_CARD2)
  b[n] = 10
  ret n + 1
endfn

fn ctc_write win:i64
  ctc_gset(3, 0)
  ino = evd_make(AT_CTC_PATH, AT_CTC_DIR, AT_CTC_FILE, VKIND_FILE)
  n = 0
  cnt = ctc_g(0)
  for i 0 cnt
    n = ctc_card(n, i)
  end
  b = static CTC_B
  if evd_save(ino, b, n) == 0
    ctc_say(win, AT_CTC_NOROOM)
    ret
  end
  ctc_gset(2, evd_ver(ino))
endfn

; ---------------------------------------------------------------- who shows
; -1 when contact i comes before contact j by name, 1 when after; those without a name come last
fn ctc_cmp i:i64 j:i64 -> i64
  d = static CTC_D
  n = ctc_len(i, 0)
  m = ctc_len(j, 0)
  if n == 0
    if m == 0
      ret 0
    end
    ret 1
  end
  if m == 0
    ret 0 - 1
  end
  k = 0
  loop
    if k >= n
      break
    end
    if k >= m
      break
    end
    a = evd_lower(d[i * CTC_SLOT + k])
    c = evd_lower(d[j * CTC_SLOT + k])
    if a < c
      ret 0 - 1
    end
    if a > c
      ret 1
    end
    k += 1
  end
  if n < m
    ret 0 - 1
  end
  if n > m
    ret 1
  end
  ret 0
endfn

; does contact i show: a favourite when only those do, and the search is in one of its lines
fn ctc_shows win:i64 i:i64 -> i64
  if as_get(win, CTC_FAVO) != 0
    if ctc_len(i, 7) == 0
      ret 0
    end
  end
  qn = as_get(win, CTC_QN)
  if qn == 0
    ret 1
  end
  q = static CTC_Q
  d = static CTC_D
  qa = win * 40
  qs = slice q qa qn
  for k 0 7
    at = i * CTC_SLOT + ctc_off(k)
    m = ctc_len(i, k)
    s = slice d at m
    if evd_has(s, m, qs, qn) != 0
      ret 1
    end
  end
  ret 0
endfn

; the contacts that show into CTC_X, by name; returns how many
fn ctc_build win:i64 -> i64
  x = static CTC_X
  n = 0
  cnt = ctc_g(0)
  for i 0 cnt
    if ctc_shows(win, i) != 0
      j = n
      while j > 0
        if ctc_cmp(x.u64[j - 1], i) <= 0
          break
        end
        x.u64[j] = x.u64[j - 1]
        j -= 1
      end
      x.u64[j] = i
      n += 1
    end
  end
  ret n
endfn
fn ctc_at j:i64 -> i64
  x = static CTC_X
  ret x.u64[j]
endfn

; ---------------------------------------------------------------- changes
; start changing line k (1 to 7) of the chosen contact
fn ctc_begin win:i64 k:i64
  i = as_get(win, CTC_SEL) - 1
  if i < 0
    ret
  end
  d = static CTC_D
  e = static CTC_E
  n = ctc_len(i, k - 1)
  at = i * CTC_SLOT + ctc_off(k - 1)
  for j 0 n
    e[win * 176 + j] = d[at + j]
  end
  as_set(win, CTC_EN, n)
  as_set(win, CTC_EC, n)
  as_set(win, CTC_FOCUS, k)
endfn

; keep the line that is being changed
fn ctc_commit win:i64
  k = as_get(win, CTC_FOCUS)
  as_set(win, CTC_FOCUS, 0)
  i = as_get(win, CTC_SEL) - 1
  if k == 0
    ret
  end
  if i < 0
    ret
  end
  d = static CTC_D
  e = static CTC_E
  n = as_get(win, CTC_EN)
  ; no spaces at the end
  while n > 0
    if e[win * 176 + n - 1] != 32
      break
    end
    n -= 1
  end
  at = i * CTC_SLOT + ctc_off(k - 1)
  same = 0
  if n == ctc_len(i, k - 1)
    same = 1
    for j 0 n
      if d[at + j] != e[win * 176 + j]
        same = 0
      end
    end
  end
  if same != 0
    ret
  end
  for j 0 n
    d[at + j] = e[win * 176 + j]
  end
  ctc_lset(i, k - 1, n)
  ctc_touch()
endfn

fn ctc_remove win:i64 i:i64
  cnt = ctc_g(0)
  if i < 0
    ret
  end
  if i >= cnt
    ret
  end
  d = static CTC_D
  t = static CTC_N
  last = cnt - 1
  for k i last
    for j 0 CTC_SLOT
      d[k * CTC_SLOT + j] = d[k * CTC_SLOT + CTC_SLOT + j]
    end
    for j 0 8
      t.u64[k * 8 + j] = t.u64[k * 8 + 8 + j]
    end
  end
  ctc_gset(0, cnt - 1)
  sel = as_get(win, CTC_SEL) - 1
  if sel == i
    as_set(win, CTC_SEL, 0)
  end
  if sel > i
    as_set(win, CTC_SEL, sel)
  end
  as_set(win, CTC_FOCUS, 0)
  ctc_touch()
endfn

; a contact with nothing written in it is not kept when it is left
fn ctc_tidy win:i64
  ctc_commit(win)
  i = as_get(win, CTC_SEL) - 1
  if i < 0
    ret
  end
  for k 0 7
    if ctc_len(i, k) != 0
      ret
    end
  end
  ctc_remove(win, i)
endfn

fn ctc_new win:i64
  ctc_tidy(win)
  i = ctc_g(0)
  if i >= CTC_MAX
    ctc_say(win, AT_CTC_FULL)
    ret
  end
  for k 0 8
    ctc_lset(i, k, 0)
  end
  ctc_gset(0, i + 1)
  as_set(win, CTC_QN, 0)
  as_set(win, CTC_QC, 0)
  as_set(win, CTC_FAVO, 0)
  as_set(win, CTC_SEL, i + 1)
  ctc_begin(win, 1)
endfn

; the chosen contact as plain lines to the clipboard
fn ctc_copy win:i64
  i = as_get(win, CTC_SEL) - 1
  if i < 0
    ret
  end
  ctc_commit(win)
  d = static CTC_D
  s = static CTC_S
  n = 0
  for k 0 7
    m = ctc_len(i, k)
    at = i * CTC_SLOT + ctc_off(k)
    if m > 0
      for j 0 m
        s[n + j] = d[at + j]
      end
      n += m
      s[n] = 10
      n += 1
    end
  end
  if n > 0
    t = slice s 0 n
    clip_set(t)
    ctc_say(win, AT_CTC_COPIED)
  end
endfn

fn ctc_delete win:i64
  i = as_get(win, CTC_SEL) - 1
  if i < 0
    ret
  end
  if as_get(win, CTC_ARM) == 0
    as_set(win, CTC_ARM, 1)
    ctc_say(win, AT_CTC_SURE)
    ret
  end
  as_set(win, CTC_ARM, 0)
  ctc_remove(win, i)
  ctc_say(win, AT_CTC_GONE)
endfn

; ---------------------------------------------------------------- the window
fn ctc_init win:i64
  for k 0 16
    as_set(win, k, 0)
  end
  ctc_read()
  if ctc_build(win) > 0
    as_set(win, CTC_SEL, ctc_at(0) + 1)
  end
endfn

fn ctc_leave win:i64
  ctc_tidy(win)
  if ctc_g(3) != 0
    ctc_write(win)
  end
endfn

fn ctc_unsaved win:i64 -> i64
  if ctc_g(3) != 0
    ret 1
  end
  ret 0
endfn

fn ctc_tick win:i64
  t = as_get(win, CTC_MSGT)
  if t > 0
    as_set(win, CTC_MSGT, t - 1)
    if t == 1
      as_set(win, CTC_ARM, 0)
    end
  end
  d = ctc_g(3)
  if d == 1
    ctc_write(win)
  end
  if d > 1
    ctc_gset(3, d - 1)
  end
  if d == 0
    if as_get(win, CTC_FOCUS) == 0
      if evd_ver(evd_path(AT_CTC_PATH)) != ctc_g(2)
        ctc_read()
        as_set(win, CTC_SEL, 0)
      end
    end
  end
endfn

; the chosen contact moves up (d -1) or down (1) the list
fn ctc_step win:i64 d:i64
  ctc_tidy(win)
  n = ctc_build(win)
  if n == 0
    ret
  end
  sel = as_get(win, CTC_SEL) - 1
  at = 0 - 1
  for j 0 n
    if ctc_at(j) == sel
      at = j
    end
  end
  if at < 0
    at = 0
  else
    at = clamp(at + d, 0, n - 1)
  end
  as_set(win, CTC_SEL, ctc_at(at) + 1)
endfn

fn ctc_key win:i64 c:i64 mods:i64
  f = as_get(win, CTC_FOCUS)
  if c != 127
    as_set(win, CTC_ARM, 0)
  end
  if mods & 4 != 0
    if c == 110
      ctc_new(win)
      ret
    end
  end
  if f > 0
    nx = 0
    if c == 13
      nx = f + 1
    end
    if c == 9
      nx = f + 1
    end
    if c == 203
      nx = f + 1
    end
    if c == 202
      nx = imax(f - 1, 1)
    end
    if nx != 0
      ctc_commit(win)
      if nx <= 7
        ctc_begin(win, nx)
      end
      ret
    end
    if c == 27
      as_set(win, CTC_FOCUS, 0)
      ctc_tidy(win)
      ret
    end
    ; a birthday is digits and dashes
    if f == 6
      if c >= 32
        if c <= 126
          good = 0
          if c >= 48
            if c <= 57
              good = 1
            end
          end
          if c == 45
            good = 1
          end
          if good == 0
            ret
          end
        end
      end
    end
    e = static CTC_E
    at = win * 176
    s = slice e at 176
    r = evd_edit(s, as_get(win, CTC_EN) << 16 | as_get(win, CTC_EC), ctc_cap(f - 1), c, mods)
    as_set(win, CTC_EN, r >> 16)
    as_set(win, CTC_EC, r & 65535)
    ret
  end
  if c == 202
    ctc_step(win, 0 - 1)
    ret
  end
  if c == 203
    ctc_step(win, 1)
    ret
  end
  if c == 13
    ctc_begin(win, 1)
    ret
  end
  if c == 27
    as_set(win, CTC_QN, 0)
    as_set(win, CTC_QC, 0)
    ret
  end
  if c == 127
    if as_get(win, CTC_QN) == 0
      ctc_delete(win)
      ret
    end
  end
  q = static CTC_Q
  at = win * 40
  s = slice q at 40
  r = evd_edit(s, as_get(win, CTC_QN) << 16 | as_get(win, CTC_QC), 30, c, mods)
  as_set(win, CTC_QN, r >> 16)
  as_set(win, CTC_QC, r & 65535)
  as_set(win, CTC_TOP, 0)
endfn

fn ctc_click win:i64 hit:i64 x:i64 y:i64
  if hit != 7
    as_set(win, CTC_ARM, 0)
  end
  sel = as_get(win, CTC_SEL) - 1
  if hit == 1
    ctc_new(win)
  end
  if hit == 2
    as_set(win, CTC_FAVO, 0)
  end
  if hit == 3
    as_set(win, CTC_FAVO, 1)
  end
  if hit == 4
    ctc_tidy(win)
  end
  if hit == 5
    if sel >= 0
      ctc_lset(sel, 7, 1 - ctc_len(sel, 7))
      ctc_touch()
    end
  end
  if hit == 6
    ctc_copy(win)
  end
  if hit == 7
    ctc_commit(win)
    ctc_delete(win)
  end
  if hit >= 20
    if hit < 27
      ctc_commit(win)
      ctc_begin(win, hit - 19)
    end
  end
  if hit >= 100
    ctc_tidy(win)
    n = ctc_build(win)
    j = as_get(win, CTC_TOP) + hit - 100
    if j < n
      as_set(win, CTC_SEL, ctc_at(j) + 1)
    end
  end
  if hit == 0
    ctc_commit(win)
  end
endfn

; a round picture for contact i: the first letter of the name on a colour of its own. sf = size << 32 | font
fn ctc_face i:i64 x:i64 y:i64 sf:i64
  d = static CTC_D
  g = static CTC_S
  s = sf >> 32
  f = sf & 0xffffffff
  n = ctc_len(i, 0)
  hsh = n
  for k 0 n
    hsh = hsh * 31 + d[i * CTC_SLOT + k]
  end
  p = (hsh & 0xffff) % 8
  rrect(x, y, s, s, pk(s / 2, pu_bar(p), 256))
  c = 63
  if n > 0
    c = d[i * CTC_SLOT]
    if c >= 97
      if c <= 122
        c -= 32
      end
    end
  end
  g[500] = c
  t = slice g 500 1
  dy = 6
  if s > 40
    dy = 14
  end
  dsc(f, x, y + dy, t, fit(s, 0xffffff))
endfn

; the search and the list: 290 wide
fn ctc_side win:i64 x:i64 y:i64 sw:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  q = static CTC_Q
  d = static CTC_D
  top = y + TITLEH + 12
  qn = as_get(win, CTC_QN)
  qa = win * 40
  qs = slice q qa qn
  foc = 0
  if as_get(win, CTC_FOCUS) == 0
    foc = 1
  end
  evd_field(x + 16, top, sw - 33, qs, as_get(win, CTC_QC) << 1 | foc)
  if qn == 0
    fm_word(F_SMALL, x + 36, top + 9, AT_CTC_SEARCH, fit(sw - 60, mut))
  end
  hit(4, x + 16, top, sw - 33, 36)
  segs(2, x + 16, top + 46, 2 << 32 | ((sw - 33) / 2), AT_CTC_ALL << 8 | as_get(win, CTC_FAVO))
  sep(x + 1, top + 91, sw - 2)
  ly = top + 98
  low = y + h - 62
  vis = imax((low - ly) / 54, 1)
  n = ctc_build(win)
  sel = as_get(win, CTC_SEL) - 1
  sj = 0 - 1
  for j 0 n
    if ctc_at(j) == sel
      sj = j
    end
  end
  tp = as_get(win, CTC_TOP)
  if sj >= 0
    tp = uw_scroll_to(tp, sj, vis, n)
  end
  tp = clamp(tp, 0, imax(n - vis, 0))
  as_set(win, CTC_TOP, tp)
  for r 0 vis
    j = tp + r
    if j < n
      i = ctc_at(j)
      ry = ly + r * 54
      on = 0
      if i == sel
        on = 1
      end
      row_bg(x + 10, ry, sw - 21, 50, on)
      ctc_face(i, x + 18, ry + 7, 36 << 32 | F_ROWT)
      m = ctc_len(i, 0)
      at = i * CTC_SLOT
      if m > 0
        t = slice d at m
        dtf(F_BODY, x + 64, ry + 5, t, fit(sw - 105, ink))
      else
        dk(F_BODY, x + 64, ry + 5, AT_CTC_NONAME, mut)
      end
      ; under the name: the phone, or the email, or the company
      k = 1
      if ctc_len(i, 1) == 0
        k = 2
        if ctc_len(i, 2) == 0
          k = 3
        end
      end
      m = ctc_len(i, k)
      at = i * CTC_SLOT + ctc_off(k)
      t = slice d at m
      dtf(F_SMALL, x + 64, ry + 27, t, fit(sw - 105, mut))
      if ctc_len(i, 7) != 0
        rrect(x + sw - 29, ry + 21, 8, 8, pk(4, th_acc(), 256))
      end
      hit(100 + r, x + 10, ry, sw - 21, 50)
    end
  end
  if n == 0
    k = AT_CTC_NOMATCH
    if ctc_g(0) == 0
      k = AT_CTC_EMPTY
    end
    fm_word(F_SMALL, x + 20, ly + 10, k, fit(sw - 30, mut))
  end
  if n > vis
    bh = imax((low - ly) * vis / n, 24)
    rrect(x + sw - 8, ly + (low - ly - bh) * tp / imax(n - vis, 1), 4, bh, pk(2, mut, 120))
  end
  btni(1, x + 16, y + h - 52, sw - 33, 28 << 16 | AT_CTC_NEW)
  rrect(x + sw - 1, y + TITLEH, 1, h - TITLEH - 1, pk(0, th_line(), 256))
endfn

; contact i at the right: from x, w wide
fn ctc_card_draw win:i64 i:i64 x:i64 y:i64 w:i64
  ink = th_ink()
  mut = th_muted()
  d = static CTC_D
  e = static CTC_E
  top = y + TITLEH + 16
  foc = as_get(win, CTC_FOCUS)
  ctc_face(i, x, top, 64 << 32 | F_H2)
  m = ctc_len(i, 0)
  at = i * CTC_SLOT
  if m > 0
    t = slice d at m
    dtf(F_H2, x + 82, top + 2, t, fit(w - 82, ink))
  else
    dk(F_H2, x + 82, top + 2, AT_CTC_NONAME, mut)
  end
  m = ctc_len(i, 3)
  at = i * CTC_SLOT + ctc_off(3)
  t = slice d at m
  dtf(F_BODY, x + 82, top + 40, t, fit(w - 82, mut))
  by = top + 82
  if ctc_len(i, 7) != 0
    hot_set(1)
  end
  btn(5, x, by, 110, AT_CTC_FAV)
  btni(6, x + 118, by, 90, 29 << 16 | AT_CTC_COPY)
  btni(7, x + 216, by, 102, 31 << 16 | AT_CTC_DEL)
  sep(x, by + 48, w)
  for k 0 7
    ry = by + 62 + k * 48
    dk(F_SMALL, x, ry + 8, AT_CTC_F1 + k, mut)
    if foc == k + 1
      en = as_get(win, CTC_EN)
      ea = win * 176
      t = slice e ea en
      evd_field(x + 100, ry, w - 100, t, as_get(win, CTC_EC) << 1 | 1)
      if en == 0
        if k == 5
          dk(F_SMALL, x + 120, ry + 9, AT_CTC_BDAYHINT, mut)
        end
      end
    else
      m = ctc_len(i, k)
      at = i * CTC_SLOT + ctc_off(k)
      t = slice d at m
      if m > 0
        dtf(F_BODY, x + 112, ry + 7, t, fit(w - 116, ink))
      else
        dk(F_BODY, x + 112, ry + 7, AT_CTC_ADDF, mix(mut, th_card(), 110))
      end
      rrect(x + 100, ry + 37, w - 100, 1, pk(0, th_line(), 256))
      hit(20 + k, x, ry - 4, w, 44)
      cur_area(x + 100, ry, w - 100, 36, CU_TEXT)
    end
  end
endfn

fn ctc_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  mut = th_muted()
  if as_get(win, CTC_SEL) > ctc_g(0)
    as_set(win, CTC_SEL, 0)
    as_set(win, CTC_FOCUS, 0)
  end
  fm_beside(A_CONTACTS << 16 | 291, win, x, y, w, h)
  i = fm_at(1)
  if fm_w(i) != 0
    ctc_side(win, fm_x(i), y, fm_w(i), h)
  end
  i = fm_at(2)
  px = fm_x(i) + 23
  pw = fm_w(i) - 47
  if pw <= 0
    ret
  end
  i = as_get(win, CTC_SEL) - 1
  if i >= 0
    ctc_card_draw(win, i, px, y, pw)
  else
    k = AT_CTC_PICK
    if ctc_g(0) == 0
      k = AT_CTC_NONE
    end
    fm_word(F_BODY, px, y + TITLEH + 30, k, fit(pw, mut))
  end
  if as_get(win, CTC_MSGT) > 0
    dk(F_SMALL, px, y + h - 34, as_get(win, CTC_MSG), th_acc_text())
  else
    if i >= 0
      fm_word(F_SMALL, px, y + h - 34, AT_CTC_KEYS, fit(pw, mut))
    end
  end
endfn

; what is there again when it is opened the next time (apps/keep.p): who was chosen, and the search
fn ctc_kept win:i64
  if kp_ver(1) == 0
    ret
  end
  kp_cell(win, CTC_SEL, 0, CTC_MAX)
  kp_cell(win, CTC_TOP, 0, CTC_MAX)
  kp_cell(win, CTC_FAVO, 0, 1)
  b = static CTC_Q
  at = win * 40
  s = slice b at 40
  n = kp_bytes(s, as_get(win, CTC_QN))
  as_set(win, CTC_QN, n)
  if kp_back() != 0
    as_set(win, CTC_QC, n)
    n = ctc_build(win)
    if as_get(win, CTC_SEL) > ctc_g(0)
      as_set(win, CTC_SEL, 0)
    end
  end
endfn
