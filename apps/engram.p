; apps/engram.p: the Engram memory, its first part. What the user tells VEGA to remember is kept in one text file,
; /home/neo/Engram/memory.txt, so it is on the sealed drive, can be read and changed in the Editor, and a line that is deleted there
; is forgotten. Nothing is written that the user did not ask for, and nothing here leaves the machine.
; A line is  <number> <kind> <date> | <words>  with kind `told` (the user said it) or `old` (corrected since: the line above the
; newer one with the same number, kept as its history). A line that starts with ! holds a switch (`!off`: not used in answers);
; every other line (the heading, anything written by hand that does not fit) is left as it is.
; VEGA gets the memories that share words with a question in front of the question (eg_context). Without a language model the
; same search answers by itself (ch_send). Matching is by whole words, no more: see docs/ENGRAM.md for what that misses.
const EG_FULL 7600
const EG_TEXT 160
const EG_WORDS 12
const EG_LINES 96
static EGT 8192
static EGO 8192
static EGL 256
static EGR 1600
static EGC 512
static EGX 256
static EGK 256
; 0 the conversation that was asked "are you sure" before everything is forgotten  1 number  2 kind (0 told 1 old 2 noticed 3 other)
; 3 where the words start  4 their length  5 the next line  6 where the date starts  7 the last eg_add found the same words
; 8 memories that shared a word with the last question  9 words of the question  10.. where each starts in EGL, 30.. its length
static EGS 512
static EGV 1024

fn eg_low c:i64 -> i64
  if c >= 65
    if c <= 90
      ret c + 32
    end
  end
  ret c
endfn

; 1 for a letter or a digit
fn eg_al c:i64 -> i64
  if c >= 48
    if c <= 57
      ret 1
    end
  end
  c = eg_low(c)
  if c >= 97
    if c <= 122
      ret 1
    end
  end
  ret 0
endfn

fn eg_dir make:i64 -> i64
  b = static ATB
  n = atext(AT_EG_DIR)
  s = slice b 0 9
  h = afs_resolve(1, s)
  if h == 0
    ret 0
  end
  m = n - 10
  s = slice b 10 m
  d = vfs_find(h, s)
  if d == 0
    if make != 0
      d = vfs_make(h, s, VKIND_DIR)
    end
  end
  ret d
endfn

; the file of memories, made with its heading when make is 1 and it is not there
fn eg_file make:i64 -> i64
  d = eg_dir(make)
  if d == 0
    ret 0
  end
  b = static ATB
  n = atext(AT_EG_FILE)
  s = slice b 0 n
  f = vfs_find(d, s)
  if f == 0
    if make != 0
      f = vfs_make(d, s, VKIND_FILE)
      if f != 0
        n = atext(AT_EG_HEAD)
        afs_write(f, 0, b, n)
      end
    end
  end
  ret f
endfn

; the file into EGT; its length. A file somebody made larger than this by hand is read as far as it fits
fn eg_load -> i64
  f = eg_file(0)
  if f == 0
    ret 0
  end
  t = static EGT
  ret afs_read(f, 0, t, 8000)
endfn

; the line at p of the n bytes in EGT. 1 when it is a memory: number, kind, date and words go to EGS. EGS 5 is the next line either way
fn eg_line p:i64 n:i64 -> i64
  t = static EGT
  x = static EGS
  e = p
  while e < n
    if t[e] == 10
      break
    end
    e += 1
  end
  x.u64[5] = e + 1
  q = p
  id = 0
  while q < e
    c = t[q]
    if c < 48
      break
    end
    if c > 57
      break
    end
    if id < 100000
      id = id * 10 + c - 48
    end
    q += 1
  end
  if q == p
    ret 0
  end
  if id == 0
    ret 0
  end
  if id > 9999
    ret 0
  end
  if q + 2 >= e
    ret 0
  end
  if t[q] != 32
    ret 0
  end
  q += 1
  kind = 3
  if t[q] == 116
    kind = 0
  end
  if t[q] == 111
    kind = 1
  end
  if t[q] == 110
    kind = 2
  end
  ; the date comes after the kind's word
  d = q
  while d < e
    if t[d] == 32
      break
    end
    d += 1
  end
  d += 1
  b = q
  while b < e
    if t[b] == 124
      break
    end
    b += 1
  end
  if b >= e
    ret 0
  end
  if d > b
    d = b
  end
  ts = b + 1
  if ts < e
    if t[ts] == 32
      ts += 1
    end
  end
  while e > ts
    if t[e - 1] > 32
      break
    end
    e -= 1
  end
  x.u64[1] = id
  x.u64[2] = kind
  x.u64[3] = ts
  x.u64[4] = e - ts
  x.u64[6] = d
  ret 1
endfn

; memories in use: every line that is not an old version
fn eg_count -> i64
  n = eg_load()
  x = static EGS
  c = 0
  p = 0
  while p < n
    if eg_line(p, n) != 0
      if x.u64[2] != 1
        c += 1
      end
    end
    p = x.u64[5]
  end
  ret c
endfn

; 1 when the file says that its memories are not to be used in answers
fn eg_off -> i64
  n = eg_load()
  t = static EGT
  x = static EGS
  p = 0
  while p < n
    if t[p] == 33
      ret 1
    end
    eg_line(p, n)
    p = x.u64[5]
  end
  ret 0
endfn

; the words of s as they are kept: one line, no more than EG_TEXT bytes, nothing after the last letter but ? or )
; into EGR from place 1200 on; their length
fn eg_clean s:buf -> i64
  r = static EGR
  n = len(s)
  a = 0
  while a < n
    if s[a] > 32
      break
    end
    a += 1
  end
  while n > a
    c = s[n - 1]
    k = 0
    if c <= 32
      k = 1
    end
    if c == 46
      k = 1
    end
    if c == 33
      k = 1
    end
    if k == 0
      break
    end
    n -= 1
  end
  m = 0
  for i a n
    if m < EG_TEXT
      c = s[i]
      if c < 32
        c = 32
      end
      if c == 127
        c = 63
      end
      r[1200 + m] = c
      m += 1
    end
  end
  ret m
endfn

; a memory's line into o at p: number, `told`, today, the words; the place after it
fn eg_put o:buf p:i64 id:i64 s:buf -> i64
  p = uw_utoa(o, p, id)
  o[p] = 32
  p += 1
  b = static ATB
  n = atext(AT_EG_TOLD)
  for k 0 n
    o[p + k] = b[k]
  end
  p += n
  o[p] = 32
  p += 1
  cal_stamp(o, p, cal_today())
  p += 10
  o[p] = 32
  o[p + 1] = 124
  o[p + 2] = 32
  p += 3
  n = len(s)
  for k 0 n
    o[p + k] = s[k]
  end
  p += n
  o[p] = 10
  ret p + 1
endfn

; remember s. The memory's number; 0 when there is no room. The same words twice are one memory (EGS 7 is 1 then)
fn eg_add s:buf -> i64
  x = static EGS
  t = static EGT
  x.u64[7] = 0
  f = eg_file(1)
  if f == 0
    ret 0
  end
  n = eg_load()
  m = len(s)
  top = 0
  p = 0
  while p < n
    if eg_line(p, n) != 0
      if x.u64[1] > top
        top = x.u64[1]
      end
      if x.u64[2] != 1
        if x.u64[4] == m
          same = 1
          a = x.u64[3]
          for k 0 m
            if eg_low(t[a + k]) != eg_low(s[k])
              same = 0
            end
          end
          if same != 0
            x.u64[7] = 1
            ret x.u64[1]
          end
        end
      end
    end
    p = x.u64[5]
  end
  sz = afs_size(f)
  if sz + m + 40 > EG_FULL
    ret 0
  end
  o = static EGO
  q = eg_put(o, 0, top + 1, s)
  if afs_write(f, sz, o, q) != q
    ret 0
  end
  ret top + 1
endfn

; forget memory id, with its older versions: its lines are taken out of the file. How many lines went
fn eg_forget id:i64 -> i64
  f = eg_file(0)
  if f == 0
    ret 0
  end
  n = eg_load()
  t = static EGT
  o = static EGO
  x = static EGS
  gone = 0
  q = 0
  p = 0
  while p < n
    keep = 1
    if eg_line(p, n) != 0
      if x.u64[1] == id
        keep = 0
        gone += 1
      end
    end
    e = x.u64[5]
    if e > n
      e = n
    end
    if keep != 0
      for k p e
        o[q] = t[k]
        q += 1
      end
    end
    p = x.u64[5]
  end
  if gone != 0
    afs_put(f, o, q)
  end
  ret gone
endfn

; memory id now says s. The line it had stays in the file as `old`. 0 when there is no such memory or no room
fn eg_correct id:i64 s:buf -> i64
  f = eg_file(0)
  if f == 0
    ret 0
  end
  n = eg_load()
  if n + len(s) + 40 > EG_FULL
    ret 0
  end
  t = static EGT
  o = static EGO
  x = static EGS
  b = static ATB
  did = 0
  q = 0
  p = 0
  while p < n
    old = 0
    if eg_line(p, n) != 0
      if x.u64[1] == id
        if x.u64[2] != 1
          old = 1
        end
      end
    end
    e = x.u64[5]
    if e > n
      e = n
    end
    if old != 0
      did = 1
      q = uw_utoa(o, q, id)
      o[q] = 32
      q += 1
      w = atext(AT_EG_OLD)
      for k 0 w
        o[q + k] = b[k]
      end
      q += w
      o[q] = 32
      q += 1
      p = x.u64[6]
    end
    for k p e
      o[q] = t[k]
      q += 1
    end
    p = x.u64[5]
  end
  if did == 0
    ret 0
  end
  if q > 0
    if o[q - 1] != 10
      o[q] = 10
      q += 1
    end
  end
  q = eg_put(o, q, id, s)
  ret afs_put(f, o, q)
endfn

; forget everything: the file is its heading again, and the habits that were noticed go too. How many memories there were
fn eg_wipe -> i64
  c = eg_count()
  f = eg_file(0)
  if f == 0
    ret 0
  end
  b = static ATB
  n = atext(AT_EG_HEAD)
  afs_put(f, b, n)
  hb_wipe()
  tr_wipe()
  ret c
endfn

; memories used in answers (1) or left alone (0): a line `!off` in the file says so, and so can be put there or removed by hand
fn eg_use on:i64
  f = eg_file(1)
  if f == 0
    ret
  end
  n = eg_load()
  t = static EGT
  o = static EGO
  x = static EGS
  q = 0
  p = 0
  while p < n
    eg_line(p, n)
    e = x.u64[5]
    if e > n
      e = n
    end
    if t[p] != 33
      for k p e
        o[q] = t[k]
        q += 1
      end
    end
    p = x.u64[5]
  end
  if on == 0
    if q > 0
      if o[q - 1] != 10
        o[q] = 10
        q += 1
      end
    end
    b = static ATB
    w = atext(AT_EG_OFFLINE)
    for k 0 w
      o[q + k] = b[k]
    end
    q += w
  end
  afs_put(f, o, q)
endfn

; the words of question s that are worth looking for, lower case, into EGL and EGS: at least three letters, not one of the
; everyday words of AT_EG_STOP, and without a last s, so that "themes" finds "theme"
fn eg_words s:buf
  l = static EGL
  x = static EGS
  sw = static EGX
  b = static ATB
  sn = atext(AT_EG_STOP)
  for k 0 sn
    sw[k] = b[k]
  end
  n = len(s)
  if n > 200
    n = 200
  end
  for i 0 n
    l[i] = eg_low(s[i])
  end
  l[n] = 32
  w = 0
  i = 0
  while i < n
    if eg_al(l[i]) == 0
      i += 1
    else
      a = i
      while i < n
        if eg_al(l[i]) == 0
          break
        end
        i += 1
      end
      m = i - a
      if m >= 3
        ; " word " in the list of everyday words?
        kw = static EGK
        kw[0] = 32
        for j 0 m
          kw[1 + j] = l[a + j]
        end
        kw[1 + m] = 32
        if uw_find(sw, sn, kw, m + 2) == 0
          if m > 3
            if l[a + m - 1] == 115
              m -= 1
            end
          end
          if w < EG_WORDS
            x.u64[10 + w] = a
            x.u64[30 + w] = m
            w += 1
          end
        end
      end
    end
  end
  x.u64[9] = w
endfn

; 1 when the words at ts (tl bytes of EGT) hold the question's word at a (m bytes of EGL) as a whole word, with or without an s
fn eg_has ts:i64 tl:i64 a:i64 m:i64 -> i64
  t = static EGT
  l = static EGL
  e = ts + tl
  i = ts
  while i + m <= e
    edge = 1
    if i > ts
      edge = 1 - eg_al(t[i - 1])
    end
    if edge != 0
      same = 1
      for k 0 m
        if eg_low(t[i + k]) != l[a + k]
          same = 0
          break
        end
      end
      if same != 0
        j = i + m
        if j < e
          if eg_low(t[j]) == 115
            j += 1
          end
        end
        if j >= e
          ret 1
        end
        if eg_al(t[j]) == 0
          ret 1
        end
      end
    end
    i += 1
  end
  ret 0
endfn

; the memories that fit question s best, a line "- words" each ("- 3: words" when how has 2), into out; the bytes written.
; A memory's score is the number of the question's words it holds. When how has 1 a memory that shares no word is left out;
; otherwise the newest of the others fill what room is left, so that a small store is known whole. EGS 8: how many shared a word,
; and EGS 1 the number of the best one
fn eg_recall s:buf out:buf cap:i64 how:i64 -> i64
  only = how & 1
  nums = how & 2
  x = static EGS
  t = static EGT
  v = static EGV
  eg_words(s)
  n = eg_load()
  w = x.u64[9]
  ; a score for each line: 0 not a memory in use, 1 in use, 1 + 16 for each word shared
  ln = 0
  hits = 0
  p = 0
  while p < n
    sc = 0
    if eg_line(p, n) != 0
      if x.u64[2] != 1
        sc = 1
        for k 0 w
          if eg_has(x.u64[3], x.u64[4], x.u64[10 + k], x.u64[30 + k]) != 0
            sc += 16
          end
        end
        if sc > 1
          hits += 1
        end
      end
    end
    if ln < EG_LINES
      v.u64[ln] = sc
    end
    ln += 1
    p = x.u64[5]
  end
  if ln > EG_LINES
    ln = EG_LINES
  end
  q = 0
  first = 0
  took = 0
  while took < 6
    ; the best line left, the newest of equals
    best = 0
    bi = 0
    for i 0 ln
      if v.u64[i] >= best
        if v.u64[i] != 0
          best = v.u64[i]
          bi = i
        end
      end
    end
    if best == 0
      break
    end
    if best == 1
      if only != 0
        break
      end
    end
    v.u64[bi] = 0
    p = 0
    for i 0 bi
      eg_line(p, n)
      p = x.u64[5]
    end
    eg_line(p, n)
    m = x.u64[4]
    if q + m + 12 > cap
      break
    end
    if first == 0
      first = x.u64[1]
    end
    out[q] = 45
    out[q + 1] = 32
    q += 2
    if nums != 0
      q = uw_utoa(out, q, x.u64[1])
      out[q] = 58
      out[q + 1] = 32
      q += 2
    end
    a = x.u64[3]
    for k 0 m
      out[q + k] = t[a + k]
    end
    q += m
    out[q] = 10
    q += 1
    took += 1
  end
  x.u64[8] = hits
  x.u64[1] = first
  ret q
endfn

; what VEGA is given in front of question s: a sentence that says what follows, then the memories. Into EGC; its length, 0 for none
fn eg_context s:buf -> i64
  if eg_off() != 0
    ret 0
  end
  if eg_count() == 0
    ret 0
  end
  o = static EGO
  m = eg_recall(s, o, 300, 0)
  if m == 0
    ret 0
  end
  c = static EGC
  b = static ATB
  n = atext(AT_EG_CTX)
  for k 0 n
    c[k] = b[k]
  end
  c[n] = 10
  n += 1
  for k 0 m
    c[n + k] = o[k]
  end
  ret n + m
endfn

; ---------------------------------------------------------------- what the user can say to VEGA about its memory
; string k into EGR at p; the place after it
fn eg_rk p:i64 k:i64 -> i64
  r = static EGR
  b = static ATB
  n = atext(k)
  for i 0 n
    r[p + i] = b[i]
  end
  ret p + n
endfn

; the length of string k when the n bytes of EGL start with it, or 0
fn eg_pre n:i64 k:i64 -> i64
  l = static EGL
  b = static ATB
  m = atext(k)
  if m > n
    ret 0
  end
  for i 0 m
    if l[i] != b[i]
      ret 0
    end
  end
  ret m
endfn

; 1 when the n bytes of EGL are string k
fn eg_is n:i64 k:i64 -> i64
  if eg_pre(n, k) == n
    ret 1
  end
  ret 0
endfn

; the memories as a list into EGR from p on: "3. words (2026-12-27)". With id not 0 every version of that one, the old ones marked
fn eg_list p:i64 id:i64 -> i64
  n = eg_load()
  t = static EGT
  r = static EGR
  x = static EGS
  q = 0
  while q < n
    if eg_line(q, n) != 0
      show = 0
      if id == 0
        if x.u64[2] != 1
          show = 1
        end
      else
        if x.u64[1] == id
          show = 1
        end
      end
      if p + x.u64[4] + 40 > 1180
        show = 0
      end
      if show != 0
        r[p] = 10
        p += 1
        p = uw_utoa(r, p, x.u64[1])
        r[p] = 46
        r[p + 1] = 32
        p += 2
        a = x.u64[3]
        m = x.u64[4]
        for k 0 m
          r[p + k] = t[a + k]
        end
        p += m
        r[p] = 32
        r[p + 1] = 40
        p += 2
        if id != 0
          if x.u64[2] == 1
            p = eg_rk(p, AT_EG_WAS)
          end
        end
        a = x.u64[6]
        for k 0 10
          c = t[a + k]
          ok = 0
          if c == 45
            ok = 1
          end
          if c >= 48
            if c <= 57
              ok = 1
            end
          end
          if ok != 0
            r[p] = c
            p += 1
          end
        end
        r[p] = 41
        p += 1
      end
    end
    q = x.u64[5]
  end
  ret p
endfn

; the number written at a in the n bytes of EGL, and EGS 5 the place after it; 0 when there is none
fn eg_num a:i64 n:i64 -> i64
  l = static EGL
  x = static EGS
  v = 0
  while a < n
    c = l[a]
    if c < 48
      break
    end
    if c > 57
      break
    end
    if v < 100000
      v = v * 10 + c - 48
    end
    a += 1
  end
  x.u64[5] = a
  ret v
endfn

fn eg_reply f:i64 p:i64
  r = static EGR
  s = slice r 0 p
  ch_add(f, 60, s)
endfn

; s said to VEGA in conversation f. 1 when it was about the memory: it is done and answered in f. 0: not for the memory
fn eg_say f:i64 s:buf -> i64
  l = static EGL
  r = static EGR
  x = static EGS
  n = len(s)
  if n > 200
    ret 0
  end
  a = 0
  while a < n
    if s[a] > 32
      break
    end
    a += 1
  end
  n -= a
  s = slice s a n
  ; what was said, in lower case and without the full stop at its end
  e = n
  while e > 0
    c = s[e - 1]
    k = 0
    if c <= 32
      k = 1
    end
    if c == 46
      k = 1
    end
    if c == 33
      k = 1
    end
    if k == 0
      break
    end
    e -= 1
  end
  for i 0 n
    l[i] = eg_low(s[i])
  end
  n = e
  if n == 0
    ret 0
  end
  ; "remember" and "forget" with nothing after them are still about the memory
  l[n] = 32
  ask = x.u64[0]
  x.u64[0] = 0
  if ask == f
    if eg_pre(n, AT_EG_C_YES) != 0
      c = eg_wipe()
      p = eg_rk(0, AT_EG_R_WIPED)
      eg_reply(f, p)
      ret 1
    end
  end
  k = 0
  if eg_is(n, AT_EG_C_ALL) != 0
    k = 1
  end
  if eg_is(n, AT_EG_C_ALL2) != 0
    k = 1
  end
  if k != 0
    if eg_count() == 0
      p = eg_rk(0, AT_EG_R_NONE)
      eg_reply(f, p)
      ret 1
    end
    x.u64[0] = f
    p = eg_rk(0, AT_EG_R_SURE)
    eg_reply(f, p)
    ret 1
  end
  m = eg_pre(n + 1, AT_EG_C_FORGET)
  if m != 0
    if m >= n
      p = eg_rk(0, AT_EG_R_HELP)
      eg_reply(f, p)
      ret 1
    end
    id = eg_num(m, n)
    if x.u64[5] != n
      ; not a number: the memory that shares words with what was said, when it is the only one
      id = 0
      g = n - m
      q = slice s m g
      o = static EGO
      g = eg_recall(q, o, 1000, 3)
      if x.u64[8] == 0
        p = eg_rk(0, AT_EG_R_NOMATCH)
        eg_reply(f, p)
        ret 1
      end
      if x.u64[8] > 1
        p = eg_rk(0, AT_EG_R_WHICH)
        r[p] = 10
        p += 1
        if g > 0
          g -= 1
        end
        for i 0 g
          r[p + i] = o[i]
        end
        eg_reply(f, p + g)
        ret 1
      end
      id = x.u64[1]
    end
    ; say which words went: they are read before the line is taken out
    p = eg_rk(0, AT_EG_R_GONE)
    p = uw_utoa(r, p, id)
    g = eg_load()
    t = static EGT
    q2 = 0
    while q2 < g
      if eg_line(q2, g) != 0
        if x.u64[1] == id
          if x.u64[2] != 1
            r[p] = 58
            r[p + 1] = 32
            p += 2
            a = x.u64[3]
            w = x.u64[4]
            for i 0 w
              r[p + i] = t[a + i]
            end
            p += w
          end
        end
      end
      q2 = x.u64[5]
    end
    if eg_forget(id) == 0
      p = eg_rk(0, AT_EG_R_NOSUCH)
    end
    eg_reply(f, p)
    ret 1
  end
  m = eg_pre(n, AT_EG_C_CORRECT)
  if m != 0
    id = eg_num(m, n)
    a = x.u64[5]
    ; "correct 3 to ...", "correct 3: ..."
    if a < n
      if l[a] == 58
        a += 1
      end
    end
    while a < n
      if l[a] != 32
        break
      end
      a += 1
    end
    if a + 3 <= n
      if l[a] == 116
        if l[a + 1] == 111
          if l[a + 2] == 32
            a += 3
          end
        end
      end
    end
    ok = 1
    if id == 0
      ok = 0
    end
    if a >= n
      ok = 0
    end
    if ok == 0
      p = eg_rk(0, AT_EG_R_HELP)
      eg_reply(f, p)
      ret 1
    end
    g = n - a
    q = slice s a g
    w = eg_clean(q)
    q = slice r 1200 w
    if eg_correct(id, q) == 0
      p = eg_rk(0, AT_EG_R_NOSUCH)
      eg_reply(f, p)
      ret 1
    end
    p = eg_rk(0, AT_EG_R_FIXED)
    p = uw_utoa(r, p, id)
    p = eg_rk(p, AT_EG_R_FIXED2)
    for i 0 w
      r[p + i] = r[1200 + i]
    end
    eg_reply(f, p + w)
    ret 1
  end
  m = eg_pre(n, AT_EG_C_HIST)
  if m != 0
    ; "history 3", "history of 3"
    if m + 3 <= n
      if l[m] == 111
        if l[m + 1] == 102
          if l[m + 2] == 32
            m += 3
          end
        end
      end
    end
    id = eg_num(m, n)
    if id != 0
      p = eg_rk(0, AT_EG_R_HIST)
      p = uw_utoa(r, p, id)
      r[p] = 58
      p += 1
      g = eg_list(p, id)
      if g == p
        p = eg_rk(0, AT_EG_R_NOSUCH)
        g = p
      end
      eg_reply(f, g)
      ret 1
    end
  end
  k = 0
  for i 0 6
    if eg_is(n, AT_EG_C_LIST0 + i) != 0
      k = 1
    end
  end
  if k != 0
    if eg_count() == 0
      p = eg_rk(0, AT_EG_R_NONE)
      eg_reply(f, p)
      ret 1
    end
    p = eg_rk(0, AT_EG_R_LIST)
    if eg_off() != 0
      p = eg_rk(0, AT_EG_R_LISTOFF)
    end
    p = eg_list(p, 0)
    eg_reply(f, p)
    ret 1
  end
  k = 0
  if eg_is(n, AT_EG_C_OFF) != 0
    k = 1
  end
  if eg_is(n, AT_EG_C_OFF2) != 0
    k = 1
  end
  if k != 0
    eg_use(0)
    p = eg_rk(0, AT_EG_R_OFF)
    eg_reply(f, p)
    ret 1
  end
  k = 0
  if eg_is(n, AT_EG_C_ON) != 0
    k = 1
  end
  if eg_is(n, AT_EG_C_ON2) != 0
    k = 1
  end
  if k != 0
    eg_use(1)
    p = eg_rk(0, AT_EG_R_ON)
    eg_reply(f, p)
    ret 1
  end
  if eg_is(n, AT_EG_C_HELP) != 0
    p = eg_rk(0, AT_EG_R_HELP)
    eg_reply(f, p)
    ret 1
  end
  ; "remember that ...": a question ("remember when ...?") is not an order to remember
  m = 0
  for i 0 5
    if m == 0
      m = eg_pre(n + 1, AT_EG_C_REM0 + i)
    end
  end
  if m != 0
    if s[len(s) - 1] == 63
      ret 0
    end
    if m >= n
      p = eg_rk(0, AT_EG_R_HELP)
      eg_reply(f, p)
      ret 1
    end
    g = n - m
    q = slice s m g
    w = eg_clean(q)
    q = slice r 1200 w
    id = eg_add(q)
    if id == 0
      p = eg_rk(0, AT_EG_R_FULL)
      eg_reply(f, p)
      ret 1
    end
    p = eg_rk(0, AT_EG_R_KEPT)
    if x.u64[7] != 0
      p = eg_rk(0, AT_EG_R_HAVE)
    end
    p = uw_utoa(r, p, id)
    r[p] = 58
    r[p + 1] = 32
    p += 2
    for i 0 w
      r[p + i] = r[1200 + i]
    end
    p += w
    eg_reply(f, p)
    ret 1
  end
  ret 0
endfn

; without a language model: what was told that shares words with s, as the answer in f. 0 when nothing does
fn eg_answer f:i64 s:buf -> i64
  if eg_off() != 0
    ret 0
  end
  o = static EGO
  x = static EGS
  g = eg_recall(s, o, 1000, 1)
  if g == 0
    ret 0
  end
  r = static EGR
  p = eg_rk(0, AT_EG_R_FROM)
  r[p] = 10
  p += 1
  g -= 1
  for i 0 g
    r[p + i] = o[i]
  end
  eg_reply(f, p + g)
  ret 1
endfn
