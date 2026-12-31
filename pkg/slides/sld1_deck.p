; pkg/slides: the deck. Up to 60 slides; a slide is a layout, a title, a body of lines (a tab in front puts a line one step in)
; and notes for the speaker. Files are Markdown with a line of three dashes between slides, the way Marp and Deckset read it, so
; a deck is readable in any editor. Every name starts with sld_ or SLD_.
const SLD_MAXN 60
const SLD_REC 2048
static SLD_D 122880
static SLD_X 1024
; earlier states of the whole deck: 17 of them, each the slides and three numbers
static SLD_U 2090048
const SLD_USIZE 122944
static SLD_F 262144
static SLD_T 2048
const SLD_N 0
const SLD_CUR 1
const SLD_THEME 2
const SLD_FOCUS 3
const SLD_CAR 4
const SLD_UN 5
const SLD_RN 6
const SLD_DIRTY 7
const SLD_TYPING 8
const SLD_FN 9
const SLD_INO 10
const SLD_NAMEN 11
const SLD_MSG 12

fn sld_g k:i64 -> i64
  t = static SLD_X
  ret t.u64[k]
endfn

fn sld_s k:i64 v:i64
  t = static SLD_X
  t.u64[k] = v
endfn

; where field f (0 title, 1 body, 2 notes) of a slide starts in its record, and how much it holds
fn sld_foff f:i64 -> i64
  if f == 0
    ret 64
  end
  if f == 1
    ret 256
  end
  ret 1600
endfn

fn sld_fmax f:i64 -> i64
  if f == 0
    ret 160
  end
  if f == 1
    ret 1280
  end
  ret 400
endfn

fn sld_flen i:i64 f:i64 -> i64
  d = static SLD_D
  ret d.u64[i * 256 + 1 + f]
endfn

fn sld_layout i:i64 -> i64
  d = static SLD_D
  ret d.u64[i * 256]
endfn

fn sld_set_layout i:i64 v:i64
  d = static SLD_D
  d.u64[i * 256] = v
endfn

; field f of slide i becomes s
fn sld_fset i:i64 f:i64 s:buf
  d = static SLD_D
  n = imin(len(s), sld_fmax(f))
  o = i * SLD_REC + sld_foff(f)
  for k 0 n
    d[o + k] = s[k]
  end
  d.u64[i * 256 + 1 + f] = n
endfn

; put c into field f of slide i at place p. 0 when the field is full
fn sld_ins i:i64 f:i64 p:i64 c:i64 -> i64
  d = static SLD_D
  n = sld_flen(i, f)
  if n >= sld_fmax(f)
    ret 0
  end
  o = i * SLD_REC + sld_foff(f)
  k = n
  while k > p
    d[o + k] = d[o + k - 1]
    k -= 1
  end
  d[o + p] = c
  d.u64[i * 256 + 1 + f] = n + 1
  ret 1
endfn

; take the byte at place p out of field f of slide i
fn sld_del i:i64 f:i64 p:i64
  d = static SLD_D
  n = sld_flen(i, f)
  if p >= n
    ret
  end
  o = i * SLD_REC + sld_foff(f)
  e = n - 1
  for k p e
    d[o + k] = d[o + k + 1]
  end
  d.u64[i * 256 + 1 + f] = n - 1
endfn

fn sld_wipe i:i64
  d = static SLD_D
  o = i * 256
  for k 0 256
    d.u64[o + k] = 0
  end
endfn

fn sld_copy from:i64 to:i64
  d = static SLD_D
  a = from * 256
  b = to * 256
  for k 0 256
    d.u64[b + k] = d.u64[a + k]
  end
endfn

; ---------------------------------------------------------------- undo
fn sld_snap_put slot:i64
  u = static SLD_U
  d = static SLD_D
  o = slot * (SLD_USIZE / 8)
  n = sld_g(SLD_N)
  u.u64[o] = n
  u.u64[o + 1] = sld_g(SLD_CUR)
  u.u64[o + 2] = sld_g(SLD_THEME)
  m = n * 256
  for k 0 m
    u.u64[o + 8 + k] = d.u64[k]
  end
endfn

fn sld_snap_get slot:i64
  u = static SLD_U
  d = static SLD_D
  o = slot * (SLD_USIZE / 8)
  n = u.u64[o]
  sld_s(SLD_N, n)
  sld_s(SLD_CUR, u.u64[o + 1])
  sld_s(SLD_THEME, u.u64[o + 2])
  m = n * 256
  for k 0 m
    d.u64[k] = u.u64[o + 8 + k]
  end
endfn

; remember the deck as it is, before a change
fn sld_mark
  u = static SLD_U
  un = sld_g(SLD_UN)
  if un == 15
    ; the oldest goes
    m = 15 * (SLD_USIZE / 8)
    w = SLD_USIZE / 8
    for k 0 m
      u.u64[k] = u.u64[k + w]
    end
    un = 14
  end
  sld_snap_put(un)
  sld_s(SLD_UN, un + 1)
  sld_s(SLD_RN, 0)
  sld_s(SLD_DIRTY, 1)
  sld_s(SLD_TYPING, 0)
endfn

; before a letter is typed or deleted: a run of typing in one field is one step
fn sld_mark_typing
  key = sld_g(SLD_CUR) * 4 + sld_g(SLD_FOCUS) + 1
  if sld_g(SLD_TYPING) == key
    sld_s(SLD_DIRTY, 1)
    ret
  end
  sld_mark()
  sld_s(SLD_TYPING, key)
endfn

fn sld_undo
  un = sld_g(SLD_UN)
  if un == 0
    ret
  end
  sld_snap_put(un)
  sld_snap_get(un - 1)
  sld_s(SLD_UN, un - 1)
  sld_s(SLD_RN, sld_g(SLD_RN) + 1)
  sld_s(SLD_TYPING, 0)
  sld_s(SLD_FOCUS, 0)
  sld_s(SLD_DIRTY, 1)
endfn

fn sld_redo
  un = sld_g(SLD_UN)
  if sld_g(SLD_RN) == 0
    ret
  end
  sld_snap_get(un + 1)
  sld_s(SLD_UN, un + 1)
  sld_s(SLD_RN, sld_g(SLD_RN) - 1)
  sld_s(SLD_TYPING, 0)
  sld_s(SLD_FOCUS, 0)
  sld_s(SLD_DIRTY, 1)
endfn

; ---------------------------------------------------------------- slides come and go
; a new slide behind slide at with layout lay; returns its place, or -1 when the deck is full
fn sld_add at:i64 lay:i64 -> i64
  n = sld_g(SLD_N)
  if n >= SLD_MAXN
    ret 0 - 1
  end
  k = n
  while k > at + 1
    sld_copy(k - 1, k)
    k -= 1
  end
  to = imin(at + 1, n)
  sld_wipe(to)
  sld_set_layout(to, lay)
  sld_s(SLD_N, n + 1)
  ret to
endfn

fn sld_remove at:i64
  n = sld_g(SLD_N)
  if n <= 1
    ret
  end
  e = n - 1
  for k at e
    sld_copy(k + 1, k)
  end
  sld_s(SLD_N, n - 1)
  if sld_g(SLD_CUR) >= n - 1
    sld_s(SLD_CUR, n - 2)
  end
endfn

; slides a and b change places (SLD_T is the hand that holds one)
fn sld_swap a:i64 b:i64
  d = static SLD_D
  t = static SLD_T
  oa = a * 256
  ob = b * 256
  for k 0 256
    t.u64[k] = d.u64[oa + k]
    d.u64[oa + k] = d.u64[ob + k]
    d.u64[ob + k] = t.u64[k]
  end
endfn

; a deck of one empty title slide
fn sld_fresh
  sld_wipe(0)
  sld_s(SLD_N, 1)
  sld_s(SLD_CUR, 0)
  sld_s(SLD_THEME, 0)
  sld_s(SLD_FOCUS, 0)
  sld_s(SLD_UN, 0)
  sld_s(SLD_RN, 0)
  sld_s(SLD_DIRTY, 0)
  sld_s(SLD_TYPING, 0)
  sld_s(SLD_INO, 0)
  sld_s(SLD_NAMEN, 0)
endfn

; ---------------------------------------------------------------- writing Markdown
bytes SLD_M_HEAD "---\nmarp: true\n---\n\n"
bytes SLD_M_TH "<!-- neos-theme: "
bytes SLD_M_END " -->\n"
bytes SLD_M_LAY "<!-- layout: "
bytes SLD_M_NOTE "<!-- notes: "
bytes SLD_M_SEP "\n---\n\n"

fn sld_o c:i64
  f = static SLD_F
  n = sld_g(SLD_FN)
  if n < 262000
    f[n] = c
    sld_s(SLD_FN, n + 1)
  end
endfn

; a text with \n written as the two letters stands for a line end
fn sld_ob which:i64
  n = 0
  if which == 0
    n = SLD_M_HEAD.len
  end
  if which == 1
    n = SLD_M_END.len
  end
  if which == 2
    n = SLD_M_LAY.len
  end
  if which == 3
    n = SLD_M_NOTE.len
  end
  if which == 4
    n = SLD_M_SEP.len
  end
  if which == 5
    n = SLD_M_TH.len
  end
  i = 0
  while i < n
    c = 0
    d = 0
    if which == 0
      c = SLD_M_HEAD(i)
      if i + 1 < n
        d = SLD_M_HEAD(i + 1)
      end
    end
    if which == 1
      c = SLD_M_END(i)
      if i + 1 < n
        d = SLD_M_END(i + 1)
      end
    end
    if which == 2
      c = SLD_M_LAY(i)
    end
    if which == 3
      c = SLD_M_NOTE(i)
    end
    if which == 5
      c = SLD_M_TH(i)
    end
    if which == 4
      c = SLD_M_SEP(i)
      if i + 1 < n
        d = SLD_M_SEP(i + 1)
      end
    end
    if c == 92
      if d == 110
        c = 10
        i += 1
      end
    end
    sld_o(c)
    i += 1
  end
endfn

; the deck as Markdown into SLD_F; returns its length
fn sld_write -> i64
  d = static SLD_D
  sld_s(SLD_FN, 0)
  sld_ob(0)
  sld_ob(5)
  sld_o(48 + sld_g(SLD_THEME))
  sld_ob(1)
  n = sld_g(SLD_N)
  for i 0 n
    if i > 0
      sld_ob(4)
    end
    lay = sld_layout(i)
    sld_ob(2)
    sld_o(48 + lay)
    sld_ob(1)
    o = i * SLD_REC
    m = sld_flen(i, 0)
    if m > 0
      sld_o(35)
      sld_o(32)
      for k 0 m
        c = d[o + 64 + k]
        if c == 10
          c = 32
        end
        sld_o(c)
      end
      sld_o(10)
      sld_o(10)
    end
    ; the body: in the layout with points every line is a point, a tab in front makes it a point under a point
    m = sld_flen(i, 1)
    start = 1
    for k 0 m
      c = d[o + 256 + k]
      if start != 0
        if c == 9
          sld_o(32)
          sld_o(32)
          c = 0
        else
          if lay == 1
            if c != 10
              sld_o(45)
              sld_o(32)
            end
          end
          start = 0
        end
      end
      if c != 0
        sld_o(c)
        if c == 10
          start = 1
          ; a line end alone does not end a line in Markdown outside a list: an empty line does
          if lay != 1
            sld_o(10)
          end
        end
      end
    end
    if m > 0
      sld_o(10)
    end
    m = sld_flen(i, 2)
    if m > 0
      sld_o(10)
      sld_ob(3)
      for k 0 m
        c = d[o + 1600 + k]
        if c == 10
          sld_ob(1)
          sld_ob(3)
        else
          sld_o(c)
        end
      end
      sld_ob(1)
    end
  end
  ret sld_g(SLD_FN)
endfn

; ---------------------------------------------------------------- reading Markdown
; add the n bytes at p of SLD_F to field f of slide i, a line end before them when the field holds something
fn sld_app i:i64 f:i64 p:i64 n:i64
  src = static SLD_F
  d = static SLD_D
  have = sld_flen(i, f)
  max = sld_fmax(f)
  o = i * SLD_REC + sld_foff(f)
  if have > 0
    if have < max
      d[o + have] = 10
      have += 1
    end
  end
  for k 0 n
    if have < max
      d[o + have] = src[p + k]
      have += 1
    end
  end
  d.u64[i * 256 + 1 + f] = have
endfn

; does the line at p, n long, start with the words w? (w: 1 "<!-- layout:", 2 "<!-- notes:", 3 "<!-- neos-theme:")
fn sld_starts p:i64 n:i64 w:i64 -> i64
  f = static SLD_F
  m = SLD_M_LAY.len - 1
  if w == 2
    m = SLD_M_NOTE.len - 1
  end
  if w == 3
    m = SLD_M_TH.len - 1
  end
  if n < m
    ret 0
  end
  for k 0 m
    c = 0
    if w == 1
      c = SLD_M_LAY(k)
    end
    if w == 2
      c = SLD_M_NOTE(k)
    end
    if w == 3
      c = SLD_M_TH(k)
    end
    if f[p + k] != c
      ret 0
    end
  end
  ret m
endfn

; the Markdown in SLD_F (n bytes) becomes the deck
fn sld_read n:i64
  f = static SLD_F
  sld_fresh()
  i = 0
  given = 0
  points = 0
  plain = 0
  p = 0
  first = 1
  front = 0
  while p < n
    ; one line: from p to e, without the spaces and the \r at its end
    e = p
    while e < n
      if f[e] == 10
        break
      end
      e += 1
    end
    next = e + 1
    while e > p
      c = f[e - 1]
      if c != 32
        if c != 13
          break
        end
      end
      e -= 1
    end
    m = e - p
    dash = 0
    if m >= 3
      dash = 1
      for k 0 m
        if f[p + k] != 45
          dash = 0
        end
      end
    end
    if dash != 0
      ; three dashes: the next slide, or the edge of the settings at the top of the file
      if first != 0
        front = 1
      else
        if front == 1
          front = 0
        else
          if given == 0
            sld_guess(i, points, plain)
          end
          k = sld_add(i, 1)
          if k < 0
            break
          end
          i = k
          given = 0
          points = 0
          plain = 0
        end
      end
    else
      if front == 0
        if m > 0
          sld_line(i, p, m)
          r = sld_g(SLD_FN)
          if r == 1
            given = 1
          end
          if r == 2
            points += 1
          end
          if r == 3
            plain += 1
          end
        end
      end
    end
    first = 0
    p = next
  end
  if given == 0
    sld_guess(i, points, plain)
  end
  sld_s(SLD_CUR, 0)
  sld_s(SLD_DIRTY, 0)
endfn

; no layout was written for slide i: points make it the layout with points, a first slide with a title is the title slide,
; a title alone a section, anything else a statement
fn sld_guess i:i64 points:i64 plain:i64
  lay = 3
  if points > 0
    lay = 1
  else
    if sld_flen(i, 0) > 0
      lay = 2
      if i == 0
        lay = 0
      end
      if plain > 0
        if i > 0
          lay = 1
        end
      end
    end
  end
  sld_set_layout(i, lay)
endfn

; one line of slide i. Leaves in SLD_FN what it was: 1 a layout, 2 a point, 3 other text, 0 nothing that counts
fn sld_line i:i64 p:i64 m:i64
  f = static SLD_F
  sld_s(SLD_FN, 0)
  k = sld_starts(p, m, 3)
  if k != 0
    sld_s(SLD_THEME, clamp(f[p + k + 1] - 48, 0, 5))
    ret
  end
  k = sld_starts(p, m, 1)
  if k != 0
    sld_set_layout(i, clamp(f[p + k + 1] - 48, 0, 3))
    sld_s(SLD_FN, 1)
    ret
  end
  k = sld_starts(p, m, 2)
  if k != 0
    ; to the closing -->
    e = m
    if m >= k + 4
      if f[p + m - 1] == 62
        e = m - 3
        while e > k + 1
          if f[p + e - 1] != 32
            break
          end
          e -= 1
        end
      end
    end
    if e > k + 1
      sld_app(i, 2, p + k + 1, e - k - 1)
    end
    ret
  end
  ; other comments say nothing here
  if m >= 4
    if f[p] == 60
      if f[p + 1] == 33
        ret
      end
    end
  end
  ; a heading: the first is the title, later ones are text
  h = 0
  while h < m
    if f[p + h] != 35
      break
    end
    h += 1
  end
  if h > 0
    if h < m
      if f[p + h] == 32
        if sld_flen(i, 0) == 0
          sld_app(i, 0, p + h + 1, m - h - 1)
          ret
        end
        sld_app(i, 1, p + h + 1, m - h - 1)
        sld_s(SLD_FN, 3)
        ret
      end
    end
  end
  ; a point: - or * with a space; two spaces or a tab before it put it one step in
  q = 0
  deep = 0
  while q < m
    c = f[p + q]
    if c == 9
      deep = 1
    else
      if c != 32
        break
      end
      if q >= 1
        deep = 1
      end
    end
    q += 1
  end
  ispoint = 0
  if q + 2 <= m
    c = f[p + q]
    if f[p + q + 1] == 32
      if c == 45
        ispoint = 1
      end
      if c == 42
        ispoint = 1
      end
    end
  end
  if ispoint != 0
    if deep != 0
      ; the step in is a tab at the head of the line: write it over the space behind the dash
      f[p + q + 1] = 9
      sld_app(i, 1, p + q + 1, m - q - 1)
    else
      sld_app(i, 1, p + q + 2, m - q - 2)
    end
    sld_s(SLD_FN, 2)
    ret
  end
  sld_app(i, 1, p + q, m - q)
  sld_s(SLD_FN, 3)
endfn
