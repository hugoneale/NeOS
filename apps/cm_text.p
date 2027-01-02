; apps/cm_text.p (compact P-Type): the Terminal's commands for text. What they work on comes in with a pipe or from the files that are named
; (nsh_gather in apps/neosh.p): inp_l bytes. Lines are counted from 0 here and from 1 for the person.

; the lines of what came in: for each where it starts << 24 | how long it is
const CML_MAX 65536
static CML 524288
static CMLN 64
static CMLX 524288
fn cm_linesn -> i64
  c = static CMLN
  ret c.u64[0]
endfn
fn cm_ls i:i64 -> i64
  t = static CML
  ret t.u64[i] >> 24
endfn
fn cm_ll i:i64 -> i64
  t = static CML
  ret t.u64[i] & 0xffffff
endfn
; make the table: how many lines, or -1 and an error when there are more than it holds
fn cm_table -> i64
  if nsh_need(2, 1) == 0
    ret 0 - 1
  end
  t = static CML
  c = static CMLN
  n = inp_l()
  p = 0
  k = 0
  while p < n
    e = inp_eol(p)
    if k >= CML_MAX
      nsh_fail("more than 65536 lines")
      c.u64[0] = 0
      ret 0 - 1
    end
    l = e - p
    if l > 0
      if inp_at(e - 1) == 13
        l -= 1
      end
    end
    if nsh_need(2, (k + 1) * 8) == 0
      c.u64[0] = 0
      ret 0 - 1
    end
    t.u64[k] = p << 24 | l
    k += 1
    p = e + 1
  end
  c.u64[0] = k
  ret k
endfn
fn cm_outline i:i64
  out_in(cm_ls(i), cm_ll(i))
  out_nl()
endfn
fn cm_lineeq i:i64 j:i64 -> i64
  o = static NSHIO
  n = cm_ll(i)
  if n != cm_ll(j)
    ret 0
  end
  a = inp_s() + cm_ls(i)
  b = inp_s() + cm_ls(j)
  for k 0 n
    if o[a + k] != o[b + k]
      ret 0
    end
  end
  ret 1
endfn
; the files of words k and k + 1, one after the other: how many lines the first one has, -1 and an error when that cannot be
fn cm_two k:i64 -> i64
  a = nsh_file(k)
  if a == 0
    ret 0 - 1
  end
  b = nsh_file(k + 1)
  if b == 0
    ret 0 - 1
  end
  nq_set(NQ_INL, 0)
  if inp_add(a) == 0
    ret 0 - 1
  end
  n1 = cm_table()
  if n1 < 0
    ret 0 - 1
  end
  if inp_add(b) == 0
    ret 0 - 1
  end
  if cm_table() < 0
    ret 0 - 1
  end
  ret n1
endfn
; the files from word k on, and the table of their lines
fn cm_gatherl k:i64 -> i64
  if nsh_gather(k) == 0
    ret 0 - 1
  end
  ret cm_table()
endfn
; \n and \t in letters s, as they are meant
fn cm_outesc s:buf
  n = len(s)
  i = 0
  while i < n
    c = s[i]
    if c == 92
      if i + 1 < n
        x = s[i + 1]
        if either(x, 'n', 't') != 0
          c = 10
          if x == 't'
            c = 9
          end
          i += 1
        end
      end
    end
    out_c(c)
    i += 1
  end
endfn
; words a and after with blanks between them
fn cm_outwords a:i64
  p = static NSHAP
  n = arg_n()
  for k a n
    if k > a
      out_c(32)
    end
    cm_outesc(slice(p, arg_s(k), arg_l(k)))
  end
endfn
fn cm_say win:i64
  ; echo is what it was before there was say: a new file holds the words and no end of line, and what is added later begins on a line of its own
  red = nq(NQ_RED) * arg_is(0, "echo")
  if red == 2
    p = static NSHAP
    f = afs_resolve(nsh_cwd(), slice(p, nq(NQ_REDS), nq(NQ_REDL)))
    if f != 0
      n = afs_size(f)
      if n > 0
        b = static CMN
        if afs_read(f, n - 1, slice(b, 0, 1), 1) == 1
          if b[0] != 10
            out_nl()
          end
        end
      end
    end
  end
  cm_outwords(1)
  if red != 1
    out_nl()
  end
endfn

; ---------------------------------------------------------------- patterns
; A pattern (sift -pattern): . one letter, [abc] [a-z] [^a] one of them, \d a digit, \w a letter or digit, \s a blank, ^ the start, $ the end; one|two either of them; behind
; one of these * any number of it, + one or more, ? one or none. CMR: 0 where the pattern is in NSHAP, 1 its length, 2 steps taken, 3 exact
static CMR 64
; the end of the one thing that starts at p of pattern s
fn cmr_one s:buf p:i64 -> i64
  n = len(s)
  if s[p] == 92
    ret imin(p + 2, n)
  end
  if s[p] == 91
    q = p + 1
    if q < n
      if s[q] == 94
        q += 1
      end
    end
    q += 1
    while q < n
      if s[q] == 93
        ret q + 1
      end
      q += 1
    end
    ret n
  end
  ret p + 1
endfn
fn cmr_fold c:i64 -> i64
  r = static CMR
  if r.u64[3] != 0
    ret c
  end
  ret files_lower(c)
endfn
; does letter c fit the thing p..e of the pattern?
fn cmr_fits s:buf p:i64 e:i64 c:i64 -> i64
  x = s[p]
  if x == 46
    ret 1
  end
  if is_eq(x, 92) * is_lt(p + 1, e) != 0
    x = s[p + 1]
    if x == 'd'
      ret btw(c, 48, 57)
    end
    if x == 'w'
      ret nsh_isname(c)
    end
    if x == 's'
      ret either(c, 32, 9)
    end
    ret is_eq(cmr_fold(c), cmr_fold(x))
  end
  if is_eq(x, 91) * is_gt(e, p + 2) != 0
    q = p + 1
    no = 0
    if s[q] == 94
      no = 1
      q += 1
    end
    hit = 0
    c = cmr_fold(c)
    while q < e - 1
      if is_eq(s[q + 1], 45) * is_lt(q + 2, e - 1) != 0
        hit |= btw(c, cmr_fold(s[q]), cmr_fold(s[q + 2]))
        q += 3
      else
        hit |= is_eq(cmr_fold(s[q]), c)
        q += 1
      end
    end
    ret hit ^ no
  end
  ret is_eq(cmr_fold(c), cmr_fold(x))
endfn
; the pattern from p on against the line t from i on: where it ends there, -1 when it does not fit
fn cmr_here s:buf p:i64 t:buf i:i64 -> i64
  r = static CMR
  n = len(s)
  m = len(t)
  loop
    if p >= n
      ret i
    end
    r.u64[2] = r.u64[2] + 1
    if r.u64[2] > 200000
      ret 0 - 1
    end
    if is_eq(s[p], 36) * is_eq(p, n - 1) != 0
      if i == m
        ret i
      end
      ret 0 - 1
    end
    e = cmr_one(s, p)
    c = 0
    if e < n
      c = s[e]
    end
    if either(c, 42, 43) + is_eq(c, 63) != 0
      ; as many as there are, then one less until the rest fits
      most = 0
      cap = m - i
      if c == 63
        cap = imin(cap, 1)
      end
      while most < cap
        if cmr_fits(s, p, e, t[i + most]) == 0
          break
        end
        most += 1
      end
      least = is_eq(c, 43)
      while most >= least
        x = cmr_here(s, e + 1, t, i + most)
        if x >= 0
          ret x
        end
        most -= 1
      end
      ret 0 - 1
    end
    if i >= m
      ret 0 - 1
    end
    if cmr_fits(s, p, e, t[i]) == 0
      ret 0 - 1
    end
    i += 1
    p = e
  end
  ret 0 - 1
endfn
; where pattern s is in line t from place at on: start << 32 | end, or -1
; one|two: the one that fits first
fn cmr_find s:buf t:buf at:i64 -> i64
  n = len(s)
  a = 0
  best = 0 - 1
  i = 0
  while i <= n
    c = 124
    if i < n
      c = s[i]
    end
    if c == 92
      i += 2
      cont
    end
    if c == 91
      i = cmr_one(s, i)
      cont
    end
    if c == 124
      if i > a
        r = cmr_find1(slice(s, a, i - a), t, at)
        if r >= 0
          if either(best, 0 - 1, r) + is_lt(r >> 32, best >> 32) != 0
            best = r
          end
        end
      end
      a = i + 1
    end
    i += 1
  end
  ret best
endfn
fn cmr_find1 s:buf t:buf at:i64 -> i64
  r = static CMR
  r.u64[2] = 0
  m = len(t)
  if len(s) > 0
    if s[0] == 94
      if at > 0
        ret 0 - 1
      end
      e = cmr_here(s, 1, t, 0)
      if e < 0
        ret 0 - 1
      end
      ret e
    end
  end
  while at <= m
    e = cmr_here(s, 0, t, at)
    if e >= 0
      ret at << 32 | e
    end
    at += 1
  end
  ret 0 - 1
endfn
; where the words or the pattern in word 1 are in line i, from letter at on: start << 32 | end, or -1
fn cm_hit i:i64 at:i64 pat:i64 exact:i64 -> i64
  o = static NSHIO
  p = static NSHAP
  w = slice(p, arg_s(1), arg_l(1))
  t = slice(o, inp_s() + cm_ls(i), cm_ll(i))
  if pat != 0
    r = static CMR
    r.u64[3] = exact
    ret cmr_find(w, t, at)
  end
  x = cm_where(t, at, w, exact)
  if x < 0
    ret x
  end
  ret x << 32 | (x + len(w))
endfn
fn cm_sift win:i64
  no = nsh_opt("not")
  exact = nsh_opt("case")
  only = nsh_opt("count")
  num = nsh_opt("numbers")
  names = nsh_opt("names")
  pat = nsh_opt("pattern")
  if nsh_ok(1, NSH_ARGS) == 0
    ret
  end
  if arg_l(1) == 0
    nsh_usage()
    ret
  end
  files = arg_n() - 2
  if files == 0
    if nq(NQ_PIPE) == 0
      n = nsh_gather(2)
      ret
    end
  end
  found = 0
  k = 2
  to = 2 + imax(files, 1)
  while k < to
    f = 0
    ok = 1
    if files > 0
      f = nsh_ino(k)
      if f == 0
        ret
      end
      ; a folder that a star brought along is passed over
      if vfs_kind(f) == VKIND_DIR
        ok = 0
      end
      if vfs_big(f) != 0
        ok = 0
      end
      if ok != 0
        nq_set(NQ_INL, 0)
        if inp_add(f) == 0
          ret
        end
      end
    end
    if ok != 0
      found += cm_sift1(f * is_gt(files, 1), no | exact << 1 | only << 2 | num << 3 | names << 4 | pat << 5)
    end
    k += 1
  end
  if is_ne(only, 0) * is_lt(files, 2) != 0
    out_num(found)
    out_nl()
  end
  if found == 0
    nq_set(NQ_FAIL, 1)
    if is_ne(nq(NQ_TTY), 0) * is_eq(only, 0) != 0
      nsh_note("no line has that")
    end
  end
endfn
fn cm_sift1 f:i64 how:i64 -> i64
  n = cm_table()
  no = how & 1
  exact = how >> 1 & 1
  only = how >> 2 & 1
  num = how >> 3 & 1
  names = how >> 4 & 1
  pat = how >> 5 & 1
  found = 0
  for i 0 n
    h = cm_hit(i, 0, pat, exact)
    if is_ge(h, 0) ^ no != 0
      found += 1
      if names != 0
        if f != 0
          cm_item(f)
          out_nl()
        end
        ret 1
      end
      if only == 0
        if f != 0
          out_col(TLK_MUTED)
          out_name(f)
          out("  ")
          out_col(TLK_INK)
        end
        if num != 0
          out_col(TLK_MUTED)
          out_numw(i + 1, 5)
          out_sp(2)
          out_col(TLK_INK)
        end
        cm_lit(i, no, pat, exact)
      end
    end
  end
  if is_ne(only, 0) * is_ne(f, 0) != 0
    out_numw(found, 7)
    out_sp(2)
    out_name(f)
    out_nl()
  end
  ret found
endfn
; line i with the words that were looked for in another colour
fn cm_lit i:i64 no:i64 pat:i64 exact:i64
  a = cm_ls(i)
  n = cm_ll(i)
  at = 0
  if is_ne(nq(NQ_TTY), 0) * is_eq(no, 0) != 0
    while at < n
      h = cm_hit(i, at, pat, exact)
      if h < 0
        break
      end
      s = h >> 32
      e = h & 0xffffffff
      if e <= s
        break
      end
      ; a colour takes the place of a blank, so the whole word gets it
      while s > at
        if inp_at(a + s - 1) <= 32
          break
        end
        s -= 1
      end
      while e < n
        if inp_at(a + e) <= 32
          break
        end
        e += 1
      end
      out_in(a + at, s - at)
      out_col(TLK_NAME)
      out_in(a + s, e - s)
      out_col(TLK_INK)
      at = e
    end
  end
  out_in(a + at, n - at)
  out_nl()
endfn
fn cm_swap win:i64
  keep = nsh_opt("save")
  if nsh_ok(2, NSH_ARGS) == 0
    ret
  end
  if arg_l(1) == 0
    nsh_usage()
    ret
  end
  m = arg_n()
  if keep != 0
    if m < 4
      nsh_fail("-save needs the names of files")
      ret
    end
    for k 3 m
      f = nsh_file(k)
      if f == 0
        ret
      end
      if nsh_may(f) == 0
        ret
      end
      nq_set(NQ_INL, 0)
      nq_set(NQ_OUTL, 0)
      if inp_add(f) == 0
        ret
      end
      c = cm_swap1()
      if nq(NQ_CUT) != 0
        nsh_errk("too large when it is done: ", k)
        nq_set(NQ_CUT, 0)
        nq_set(NQ_OUTL, 0)
        ret
      end
      if c > 0
        o = static NSHIO
        n = nq(NQ_OUTL)
        ok = 1
        if n == 0
          vfs_trunc(f, 0)
        else
          ok = afs_put(f, slice(o, nq(NQ_OUT), n), n)
        end
        nq_set(NQ_OUTL, 0)
        if ok == 0
          nsh_errk("the drive has no room for ", k)
          ret
        end
      end
      nq_set(NQ_OUTL, 0)
      b = static NSHP
      n = uw_utoa(b, 0, c)
      t = " places in "
      for i 0 11
        b[n + i] = t[i]
      end
      p = static NSHAP
      l = imin(arg_l(k), 200)
      for i 0 l
        b[n + 11 + i] = p[arg_s(k) + i]
      end
      nsh_note(slice(b, 0, n + 11 + l))
    end
    ret
  end
  if nsh_gather(3) != 0
    c = cm_swap1()
  end
endfn
fn cm_swap1 -> i64
  p = static NSHAP
  o = static NSHIO
  w = slice(p, arg_s(1), arg_l(1))
  s = slice(o, inp_s(), inp_l())
  n = len(s)
  m = len(w)
  c = 0
  i = 0
  while i < n
    hit = 0
    if s[i] == w[0]
      if i + m <= n
        hit = 1
        for j 1 m
          if s[i + j] != w[j]
            hit = 0
            break
          end
        end
      end
    end
    if hit != 0
      cm_outesc(slice(p, arg_s(2), arg_l(2)))
      i += m
      c += 1
    else
      out_c(s[i])
      i += 1
    end
  end
  ret c
endfn

; ---------------------------------------------------------------- some of the lines
; a number in front of the files: taken away, or d
fn cm_howmany d:i64 -> i64
  if arg_n() > 1
    if arg_isnum(1) != 0
      d = imax(arg_num(1), 0)
      arg_drop(1)
    end
  end
  ret d
endfn
fn cm_part a:i64 e:i64
  ; whole lines are copied at once
  n = cm_linesn()
  e = imin(e, n)
  if a >= e
    ret
  end
  p = cm_ls(a)
  q = inp_l()
  if e < n
    q = cm_ls(e)
  end
  out_in(p, q - p)
  if inp_at(q - 1) != 10
    out_nl()
  end
endfn
fn cm_first win:i64
  c = cm_howmany(10)
  if nsh_ok(0, NSH_ARGS) == 0
    ret
  end
  if cm_gatherl(1) >= 0
    cm_part(0, c)
  end
endfn
fn cm_last win:i64
  c = cm_howmany(10)
  if nsh_ok(0, NSH_ARGS) == 0
    ret
  end
  n = cm_gatherl(1)
  if n >= 0
    cm_part(imax(n - c, 0), n)
  end
endfn
; "3", "3-7", "3-", "-7" in letters s: from << 32 | to, to 0xffffff when it is open; -1 when it is none
fn cm_fromto s:buf -> i64
  n = len(s)
  dash = 0 - 1
  for i 0 n
    if s[i] == 45
      if dash >= 0
        ret 0 - 1
      end
      dash = i
    else
      if btw(s[i], 48, 57) == 0
        ret 0 - 1
      end
    end
  end
  if n == 0
    ret 0 - 1
  end
  if dash < 0
    v = nsh_num(s)
    ret v << 32 | v
  end
  a = 1
  e = 0xffffff
  if dash > 0
    a = nsh_num(slice(s, 0, dash))
  end
  if dash < n - 1
    e = nsh_num(slice(s, dash + 1, n - dash - 1))
  end
  ret a << 32 | e
endfn
fn cm_lines win:i64
  if nsh_ok(1, NSH_ARGS) == 0
    ret
  end
  p = static NSHAP
  r = cm_fromto(slice(p, arg_s(1), arg_l(1)))
  if r < 0
    nsh_usage()
    ret
  end
  if cm_gatherl(2) >= 0
    cm_part(imax((r >> 32) - 1, 0), r & 0xffffffff)
  end
endfn
fn cm_count win:i64
  a = nsh_opt("lines")
  b = nsh_opt("words")
  c = nsh_opt("letters")
  if nsh_ok(0, NSH_ARGS) == 0
    ret
  end
  files = arg_n() - 1
  if files < 2
    if nsh_gather(1) == 0
      ret
    end
    cm_count1(a, b, c)
    ret
  end
  to1 = files + 1
  for k 1 to1
    f = nsh_file(k)
    if f == 0
      ret
    end
    nq_set(NQ_INL, 0)
    if inp_add(f) == 0
      ret
    end
    out_col(TLK_NAME)
    out_name(f)
    out_col(TLK_INK)
    out_nl()
    cm_count1(a, b, c)
  end
endfn
fn cm_count1 a:i64 b:i64 c:i64
  o = static NSHIO
  n = inp_l()
  s = slice(o, inp_s(), n)
  lines = 0
  words = 0
  letters = 0
  in = 0
  for i 0 n
    x = s[i]
    if x == 10
      lines += 1
    end
    if x & 0xc0 != 0x80
      letters += 1
    end
    if x > 32
      if in == 0
        words += 1
      end
      in = 1
    else
      in = 0
    end
  end
  if n > 0
    if s[n - 1] != 10
      lines += 1
    end
  end
  ; one of them alone is a plain number, so that it can be counted with
  if a + b + c == 1
    v = lines * a + words * b + letters * c
    out_num(v)
    out_nl()
    ret
  end
  all = is_eq(a + b + c, 0)
  if a + all != 0
    out_kn("lines", lines)
  end
  if b + all != 0
    out_kn("words", words)
  end
  if c + all != 0
    out_kn("letters", letters)
  end
  if all != 0
    out_kn("bytes", n)
  end
endfn

; ---------------------------------------------------------------- order
; CMQ: 0 by numbers, 1 by size (10k, 3.4 MB), 2 which column (0 the whole line), 3 the sign between columns (0: blanks)
static CMQ 64
; column k (from 1 on) of line i: start << 24 | length, from the start of the line
fn cm_col i:i64 k:i64 by:i64 -> i64
  o = static NSHIO
  n = cm_ll(i)
  s = slice(o, inp_s() + cm_ls(i), n)
  p = 0
  c = 1
  loop
    if by == 0
      while p < n
        if either(s[p], 32, 9) == 0
          break
        end
        p += 1
      end
    end
    q = p
    while q < n
      if by == 0
        if either(s[q], 32, 9) != 0
          break
        end
      else
        if s[q] == by
          break
        end
      end
      q += 1
    end
    if c == k
      ret p << 24 | (q - p)
    end
    if q >= n
      ret 0 - 1
    end
    p = q + 1
    c += 1
  end
  ret 0 - 1
endfn
; the number at the start of letters a..a+n of the input, times 1000
fn cm_milli a:i64 n:i64 -> i64
  o = static NSHIO
  s = slice(o, a, n)
  i = 0
  while i < n
    if s[i] > 32
      break
    end
    i += 1
  end
  neg = 0
  if i < n
    if s[i] == 45
      neg = 1
      i += 1
    end
  end
  v = 0
  while i < n
    if btw(s[i], 48, 57) == 0
      break
    end
    v = v * 10 + s[i] - 48
    i += 1
  end
  v = v * 1000
  if i < n
    if s[i] == 46
      u = 100
      i += 1
      while i < n
        if btw(s[i], 48, 57) == 0
          break
        end
        v += (s[i] - 48) * u
        u = u / 10
        i += 1
      end
    end
  end
  q = static CMQ
  if q.u64[1] != 0
    while i < n
      c = s[i] | 32
      if c != 32
        if c == 'k'
          v = v * 1024
        end
        if c == 'm'
          v = v * 1048576
        end
        if c == 'g'
          v = v * 1073741824
        end
        break
      end
      i += 1
    end
  end
  if neg != 0
    ret 0 - v
  end
  ret v
endfn
; the part of line i that it is put in order by
fn cm_key i:i64 -> i64
  q = static CMQ
  if q.u64[2] == 0
    ret cm_ll(i)
  end
  r = cm_col(i, q.u64[2], q.u64[3])
  if r < 0
    ret 0
  end
  ret r
endfn
; -1, 0, 1: line i before j, the same, after it
fn cm_cmp2 i:i64 j:i64 -> i64
  o = static NSHIO
  q = static CMQ
  ka = cm_key(i)
  kb = cm_key(j)
  a = inp_s() + cm_ls(i) + (ka >> 24)
  b = inp_s() + cm_ls(j) + (kb >> 24)
  n = ka & 0xffffff
  m = kb & 0xffffff
  if q.u64[0] + q.u64[1] != 0
    x = cm_milli(a, n)
    y = cm_milli(b, m)
    ret is_gt(x, y) - is_lt(x, y)
  end
  to2 = imin(n, m)
  for k 0 to2
    x = files_lower(o[a + k])
    y = files_lower(o[b + k])
    if x != y
      if x < y
        ret 0 - 1
      end
      ret 1
    end
  end
  if n != m
    ret is_gt(n, m) - is_lt(n, m)
  end
  ; the same but for large letters: those come first, always in the same order
  ret nsh_cmp(slice(o, a, n), slice(o, b, m))
endfn
; the sign that -at names: , ; : or the word tab
fn cm_sign v:i64 -> i64
  p = static NSHAP
  n = v & 65535
  if is_lt(v, 0) + is_eq(n, 0) != 0
    ret 0
  end
  a = v >> 16
  if is_gt(n, 1) * is_eq(p[a], 't') != 0
    ret 9
  end
  ret p[a]
endfn
; the table in order, by merging: lines that are the same stay as they stood
fn cm_sortlines n:i64
  if nsh_need(3, n * 8 + 8) == 0
    ret
  end
  t = static CML
  x = static CMLX
  w = 1
  while w < n
    i = 0
    while i < n
      a = i
      m = imin(i + w, n)
      b = m
      e = imin(i + 2 * w, n)
      for k i e
        take = 0
        if a < m
          take = 1
          if b < e
            take = is_le(cm_cmp2(a, b), 0)
          end
        end
        if take != 0
          x.u64[k] = t.u64[a]
          a += 1
        else
          x.u64[k] = t.u64[b]
          b += 1
        end
      end
      i += 2 * w
    end
    for k 0 n
      t.u64[k] = x.u64[k]
    end
    w = w * 2
  end
endfn
fn cm_order win:i64
  q = static CMQ
  p = static NSHAP
  back = nsh_opt("back")
  q.u64[1] = nsh_opt("size")
  q.u64[0] = nsh_opt("numbers")
  uniq = nsh_opt("once")
  q.u64[3] = cm_sign(nsh_optv("at"))
  q.u64[2] = 0
  v = nsh_optv("by")
  if v >= 0
    q.u64[2] = nsh_num(slice(p, v >> 16, v & 65535))
    if q.u64[2] < 1
      nsh_fail("-by wants the number of a column, from 1 on")
      ret
    end
  end
  if nsh_ok(0, NSH_ARGS) == 0
    ret
  end
  n = cm_gatherl(1)
  if n < 1
    ret
  end
  cm_sortlines(n)
  for k 0 n
    i = k
    if back != 0
      i = n - 1 - k
    end
    go = 1
    if uniq * is_gt(k, 0) != 0
      j = i - 1
      if back != 0
        j = i + 1
      end
      go = cm_lineeq(i, j) ^ 1
    end
    if go != 0
      cm_outline(i)
    end
  end
endfn
fn cm_once win:i64
  cnt = nsh_opt("count")
  twice = nsh_opt("twice")
  if nsh_ok(0, NSH_ARGS) == 0
    ret
  end
  n = cm_gatherl(1)
  i = 0
  while i < n
    j = i + 1
    while j < n
      if cm_lineeq(i, j) == 0
        break
      end
      j += 1
    end
    if is_eq(twice, 0) + is_gt(j, i + 1) != 0
      if cnt != 0
        out_numw(j - i, 6)
        out_sp(2)
      end
      cm_outline(i)
    end
    i = j
  end
endfn
fn cm_flip win:i64
  if nsh_ok(0, NSH_ARGS) == 0
    ret
  end
  n = cm_gatherl(1)
  i = n - 1
  while i >= 0
    cm_outline(i)
    i -= 1
  end
endfn
fn cm_shuffle win:i64
  if nsh_ok(0, NSH_ARGS) == 0
    ret
  end
  n = cm_gatherl(1)
  t = static CML
  i = n - 1
  while i > 0
    j = cm_chance(i + 1)
    x = t.u64[i]
    t.u64[i] = t.u64[j]
    t.u64[j] = x
    i -= 1
  end
  to3 = imax(n, 0)
  for k 0 to3
    cm_outline(k)
  end
endfn

; ---------------------------------------------------------------- columns
fn cm_pick win:i64
  by = cm_sign(nsh_optv("at"))
  if nsh_ok(1, NSH_ARGS) == 0
    ret
  end
  p = static NSHAP
  a = arg_s(1)
  m = arg_l(1)
  n = cm_gatherl(2)
  if n < 0
    ret
  end
  ; the parts of 1,3-5
  for i 0 n
    first = 1
    x = 0
    while x < m
      y = x
      while y < m
        if p[a + y] == 44
          break
        end
        y += 1
      end
      r = cm_fromto(slice(p, a + x, y - x))
      if r < 0
        nsh_usage()
        ret
      end
      k = imax(r >> 32, 1)
      e = r & 0xffffffff
      while k <= e
        c = cm_col(i, k, by)
        if c < 0
          break
        end
        if first == 0
          if by == 0
            out_c(32)
          else
            out_c(by)
          end
        end
        first = 0
        out_in(cm_ls(i) + (c >> 24), c & 0xffffff)
        k += 1
      end
      x = y + 1
    end
    out_nl()
  end
endfn
; how many letters are seen of n bytes at place a of the input
fn cm_seen a:i64 n:i64 -> i64
  o = static NSHIO
  c = 0
  for i 0 n
    if o[inp_s() + a + i] & 0xc0 != 0x80
      c += 1
    end
  end
  ret c
endfn
fn cm_columns win:i64
  by = cm_sign(nsh_optv("at"))
  if nsh_ok(0, NSH_ARGS) == 0
    ret
  end
  n = cm_gatherl(1)
  w = static CMA
  for k 0 64
    w.u64[k] = 0
  end
  to4 = imax(n, 0)
  for i 0 to4
    for k 1 64
      c = cm_col(i, k, by)
      if c < 0
        break
      end
      w.u64[k] = imax(w.u64[k], cm_seen(cm_ls(i) + (c >> 24), c & 0xffffff))
    end
  end
  to5 = imax(n, 0)
  for i 0 to5
    pad = 0
    for k 1 64
      c = cm_col(i, k, by)
      if c < 0
        break
      end
      out_sp(pad)
      a = cm_ls(i) + (c >> 24)
      out_in(a, c & 0xffffff)
      pad = w.u64[k] + 2 - cm_seen(a, c & 0xffffff)
    end
    out_nl()
  end
endfn
fn cm_beside win:i64
  by = cm_sign(nsh_optv("with"))
  if nsh_ok(2, 2) == 0
    ret
  end
  n1 = cm_two(1)
  if n1 < 0
    ret
  end
  n2 = cm_linesn() - n1
  w = 0
  for i 0 n1
    w = imax(w, cm_seen(cm_ls(i), cm_ll(i)))
  end
  to6 = imax(n1, n2)
  for i 0 to6
    l = 0
    if i < n1
      out_in(cm_ls(i), cm_ll(i))
      l = cm_seen(cm_ls(i), cm_ll(i))
    end
    if by == 0
      out_sp(w + 2 - l)
    else
      out_c(by)
    end
    if i < n2
      out_in(cm_ls(n1 + i), cm_ll(n1 + i))
    end
    out_nl()
  end
endfn
; is line i one of the lines a..e? The second file was put in order by whoever asks
fn cm_among i:i64 a:i64 e:i64 -> i64
  while a < e
    m = (a + e) / 2
    c = cm_cmp2(m, i)
    if c == 0
      ret 1
    end
    if c < 0
      a = m + 1
    else
      e = m
    end
  end
  ret 0
endfn
fn cm_sides want:i64
  if nsh_ok(2, 2) == 0
    ret
  end
  n1 = cm_two(1)
  if n1 < 0
    ret
  end
  q = static CMQ
  for k 0 4
    q.u64[k] = 0
  end
  n = cm_linesn()
  if nsh_need(3, n * 8 + 8) == 0
    ret
  end
  t = static CML
  x = static CMLX
  ; the second file in order, the first as it is
  for i 0 n1
    x.u64[n1 + n + i] = t.u64[i]
  end
  for i n1 n
    t.u64[i - n1] = t.u64[i]
  end
  cm_sortlines(n - n1)
  i = n - 1
  while i >= n1
    t.u64[i] = t.u64[i - n1]
    i -= 1
  end
  for i 0 n1
    t.u64[i] = x.u64[n1 + n + i]
  end
  for i 0 n1
    if cm_among(i, n1, n) == want
      cm_outline(i)
    end
  end
endfn
fn cm_both win:i64
  cm_sides(1)
endfn
fn cm_only win:i64
  cm_sides(0)
endfn

; ---------------------------------------------------------------- letters
; every letter of the files from word k on through one rule: 1 large, 2 small, 3 a large one at the start of each word
fn cm_letters how:i64
  if nsh_ok(0, NSH_ARGS) == 0
    ret
  end
  if nsh_gather(1) == 0
    ret
  end
  n = inp_l()
  was = 32
  for i 0 n
    c = inp_at(i)
    x = c
    if how == 1
      if btw(c, 'a', 'z') != 0
        x = c - 32
      end
    end
    if how == 2
      x = files_lower(c)
    end
    if how == 3
      x = files_lower(c)
      if nsh_isname(was) + is_gt(was, 127) + is_eq(was, 39) == 0
        if btw(x, 'a', 'z') != 0
          x -= 32
        end
      end
    end
    out_c(x)
    was = c
  end
endfn
fn cm_upper win:i64
  cm_letters(1)
endfn
fn cm_lower win:i64
  cm_letters(2)
endfn
fn cm_title win:i64
  cm_letters(3)
endfn
; the letters of word k with a-z written out, into CMA from word at on: how many
fn cm_set k:i64 at:i64 -> i64
  p = static NSHAP
  w = static CMA
  a = arg_s(k)
  n = arg_l(k)
  m = 0
  i = 0
  while i < n
    c = p[a + i]
    e = c
    if c == 92
      if i + 1 < n
        c = p[a + i + 1]
        if c == 'n'
          c = 10
        end
        if c == 't'
          c = 9
        end
        e = c
        i += 1
      end
    else
      if i + 2 < n
        if p[a + i + 1] == 45
          e = p[a + i + 2]
          i += 2
        end
      end
    end
    while c <= e
      if m < 512
        w.u64[at + m] = c
        m += 1
      end
      c += 1
    end
    i += 1
  end
  ret m
endfn
fn cm_turn win:i64
  if nsh_ok(2, NSH_ARGS) == 0
    ret
  end
  w = static CMA
  n = cm_set(1, 1024)
  m = cm_set(2, 2048)
  if m == 0
    nsh_usage()
    ret
  end
  for i 0 256
    w.u64[i] = i
  end
  for i 0 n
    w.u64[w.u64[1024 + i]] = w.u64[2048 + imin(i, m - 1)]
  end
  if nsh_gather(3) == 0
    ret
  end
  n = inp_l()
  for i 0 n
    out_c(w.u64[inp_at(i)])
  end
endfn
fn cm_drop win:i64
  if nsh_ok(1, NSH_ARGS) == 0
    ret
  end
  w = static CMA
  n = cm_set(1, 1024)
  for i 0 256
    w.u64[i] = 0
  end
  for i 0 n
    w.u64[w.u64[1024 + i]] = 1
  end
  if nsh_gather(2) == 0
    ret
  end
  n = inp_l()
  for i 0 n
    c = inp_at(i)
    if w.u64[c] == 0
      out_c(c)
    end
  end
endfn
fn cm_trim win:i64
  if nsh_ok(0, NSH_ARGS) == 0
    ret
  end
  n = cm_gatherl(1)
  to7 = imax(n, 0)
  for i 0 to7
    a = cm_ls(i)
    e = a + cm_ll(i)
    while a < e
      if inp_at(a) > 32
        break
      end
      a += 1
    end
    while e > a
      if inp_at(e - 1) > 32
        break
      end
      e -= 1
    end
    out_in(a, e - a)
    out_nl()
  end
endfn
fn cm_squeeze win:i64
  if nsh_ok(0, NSH_ARGS) == 0
    ret
  end
  if nsh_gather(1) == 0
    ret
  end
  n = inp_l()
  nl = 0
  sp = 0
  for i 0 n
    c = inp_at(i)
    if c == 10
      nl += 1
      sp = 0
      if nl < 3
        out_c(10)
      end
    else
      if either(c, 32, 9) != 0
        if sp == 0
          out_c(32)
        end
        sp = 1
      else
        out_c(c)
        sp = 0
        nl = 0
      end
    end
  end
endfn
fn cm_backwards win:i64
  if nsh_ok(0, NSH_ARGS) == 0
    ret
  end
  n = cm_gatherl(1)
  to8 = imax(n, 0)
  for i 0 to8
    a = cm_ls(i)
    e = a + cm_ll(i)
    ; a letter of several bytes stays one letter
    while e > a
      b = e - 1
      while b > a
        if inp_at(b) & 0xc0 != 0x80
          break
        end
        b -= 1
      end
      out_in(b, e - b)
      e = b
    end
    out_nl()
  end
endfn
fn cm_numbered
  n = cm_table()
  to9 = imax(n, 0)
  for i 0 to9
    out_col(TLK_MUTED)
    out_numw(i + 1, 5)
    out_col(TLK_INK)
    out_sp(2)
    cm_outline(i)
  end
endfn
fn cm_number win:i64
  if nsh_ok(0, NSH_ARGS) == 0
    ret
  end
  if nsh_gather(1) != 0
    cm_numbered()
  end
endfn
fn cm_wrap win:i64
  if nsh_ok(1, NSH_ARGS) == 0
    ret
  end
  w = arg_num(1)
  if is_eq(arg_isnum(1), 0) + is_lt(w, 5) != 0
    nsh_fail("a width is a number from 5 on")
    ret
  end
  n = cm_gatherl(2)
  to10 = imax(n, 0)
  for i 0 to10
    a = cm_ls(i)
    e = a + cm_ll(i)
    loop
      if e - a <= w
        out_in(a, e - a)
        out_nl()
        break
      end
      q = a + w
      while q > a
        if inp_at(q) == 32
          break
        end
        q -= 1
      end
      if q == a
        q = a + w
      end
      out_in(a, q - a)
      out_nl()
      a = q
      while a < e
        if inp_at(a) != 32
          break
        end
        a += 1
      end
      if a >= e
        break
      end
    end
  end
endfn
fn cm_around after:i64
  if nsh_ok(1, NSH_ARGS) == 0
    ret
  end
  p = static NSHAP
  n = cm_gatherl(2)
  to11 = imax(n, 0)
  for i 0 to11
    if after == 0
      cm_outesc(slice(p, arg_s(1), arg_l(1)))
    end
    out_in(cm_ls(i), cm_ll(i))
    if after != 0
      cm_outesc(slice(p, arg_s(1), arg_l(1)))
    end
    out_nl()
  end
endfn
fn cm_before win:i64
  cm_around(0)
endfn
fn cm_after win:i64
  cm_around(1)
endfn
fn cm_wordsign c:i64 -> i64
  ret nsh_isname(c) | is_gt(c, 127) | is_eq(c, 39)
endfn
fn cm_words win:i64
  cnt = nsh_opt("count")
  if nsh_ok(0, NSH_ARGS) == 0
    ret
  end
  if nsh_gather(1) == 0
    ret
  end
  t = static CML
  c = static CMLN
  n = inp_l()
  k = 0
  i = 0
  while i < n
    if cm_wordsign(inp_at(i)) == 0
      i += 1
      cont
    end
    j = i
    while j < n
      if cm_wordsign(inp_at(j)) == 0
        break
      end
      j += 1
    end
    if cnt == 0
      out_in(i, j - i)
      out_nl()
    else
      if k >= CML_MAX
        nsh_fail("more than 65536 words")
        ret
      end
      if nsh_need(2, (k + 1) * 8) == 0
        ret
      end
      t.u64[k] = i << 24 | (j - i)
      k += 1
    end
    i = j
  end
  if cnt == 0
    ret
  end
  ; small letters count as large ones here, so they are made small first
  o = static NSHIO
  for z 0 n
    o[inp_s() + z] = files_lower(inp_at(z))
  end
  c.u64[0] = k
  q = static CMQ
  for z 0 4
    q.u64[z] = 0
  end
  if nsh_need(3, k * 8 + 8) == 0
    ret
  end
  cm_sortlines(k)
  ; each word once, with how often in the upper bits, and those in order again
  m = 0
  i = 0
  x = static CMLX
  while i < k
    j = i + 1
    while j < k
      if cm_lineeq(i, j) == 0
        break
      end
      j += 1
    end
    x.u64[m] = (j - i) << 20 | i
    m += 1
    i = j
  end
  gap = 1
  while gap * 3 < m
    gap = gap * 3 + 1
  end
  while gap > 0
    for i gap m
      v = x.u64[i]
      j = i
      while j >= gap
        if (x.u64[j - gap] >> 20) >= (v >> 20)
          if (x.u64[j - gap] >> 20) > (v >> 20)
            break
          end
          if (x.u64[j - gap] & 0xfffff) < (v & 0xfffff)
            break
          end
        end
        x.u64[j] = x.u64[j - gap]
        j -= gap
      end
      x.u64[j] = v
    end
    gap = gap / 3
  end
  for i 0 m
    out_numw(x.u64[i] >> 20, 6)
    out_sp(2)
    cm_outline(x.u64[i] & 0xfffff)
  end
endfn
; blanks and tabs, and how lines end: 1 tabs to blanks, 2 blanks to tabs at the start, 3 \r\n, 4 \n
fn cm_blanks how:i64
  if nsh_ok(0, NSH_ARGS) == 0
    ret
  end
  if nsh_gather(1) == 0
    ret
  end
  n = inp_l()
  at = 0
  start = 1
  sp = 0
  was = 0
  for i 0 n
    c = inp_at(i)
    if how == 1
      if c == 9
        k = 4 - at % 4
        out_sp(k)
        at += k
      else
        out_c(c)
        at += 1
      end
      if c == 10
        at = 0
      end
    end
    if how == 2
      if is_eq(c, 32) * start != 0
        sp += 1
        if sp == 4
          out_c(9)
          sp = 0
        end
      else
        out_sp(sp)
        sp = 0
        start = is_eq(c, 10) + is_eq(c, 9) * start
        out_c(c)
      end
    end
    if how == 3
      if is_eq(c, 10) * is_ne(was, 13) != 0
        out_c(13)
      end
      out_c(c)
    end
    if how == 4
      if c == 13
        if inp_at(i + 1) != 10
          out_c(10)
        end
      else
        out_c(c)
      end
    end
    was = c
  end
endfn
fn cm_tabs2blanks win:i64
  cm_blanks(1)
endfn
fn cm_blanks2tabs win:i64
  cm_blanks(2)
endfn
fn cm_winlines win:i64
  cm_blanks(3)
endfn
fn cm_neolines win:i64
  cm_blanks(4)
endfn
fn cm_save win:i64
  add = nsh_opt("add")
  if nsh_ok(1, 1) == 0
    ret
  end
  if nq(NQ_PIPE) == 0
    nsh_fail("save writes what comes in with |")
    ret
  end
  f = nsh_mkfile(arg_s(1), arg_l(1))
  if f == 0
    ret
  end
  o = static NSHIO
  n = inp_l()
  s = slice(o, inp_s(), n)
  if add != 0
    if n > 0
      if afs_write(f, afs_size(f), s, n) < n
        nsh_fail("the drive has no room for it")
      end
    end
  else
    if n == 0
      vfs_trunc(f, 0)
    else
      if afs_put(f, s, n) == 0
        nsh_fail("the drive has no room for it")
      end
    end
  end
  out_in(0, n)
endfn
fn cm_clip win:i64
  if arg_n() > 1
    cm_outwords(1)
    o = static NSHIO
    n = nq(NQ_OUTL)
    if n > 16384
      nsh_fail("the clipboard takes 16 KB")
    else
      clip_set(slice(o, nq(NQ_OUT), n))
    end
    nq_set(NQ_OUTL, 0)
    ret
  end
  if nq(NQ_PIPE) == 0
    nsh_usage()
    ret
  end
  o = static NSHIO
  n = inp_l()
  if n > 16384
    nsh_fail("the clipboard takes 16 KB")
    ret
  end
  clip_set(slice(o, inp_s(), n))
endfn
fn cm_paste win:i64
  cm_clipout()
  if nq(NQ_OUTL) == 0
    nsh_note("the clipboard is empty")
  end
endfn

; ---------------------------------------------------------------- JSON
; CMJ: 0 where it is in the input, 1 an error, 2 how deep. Set out with two blanks a level, or the one value that was asked for
static CMJ 64
fn cmj_p -> i64
  j = static CMJ
  ret j.u64[0]
endfn
fn cmj_to p:i64
  j = static CMJ
  j.u64[0] = p
endfn
fn cmj_bad
  j = static CMJ
  if j.u64[1] == 0
    j.u64[1] = cmj_p() + 1
  end
endfn
fn cmj_isbad -> i64
  j = static CMJ
  ret j.u64[1]
endfn
fn cmj_peek -> i64
  p = cmj_p()
  while p < inp_l()
    if inp_at(p) > 32
      break
    end
    p += 1
  end
  cmj_to(p)
  ret inp_at(p)
endfn
; past a text in quotes, a number or a word; written when show is 1
fn cmj_atom show:i64
  p = cmj_p()
  n = inp_l()
  q = p
  if inp_at(p) == 34
    q += 1
    while q < n
      c = inp_at(q)
      if c == 92
        q += 1
      end
      if c == 34
        break
      end
      q += 1
    end
    if q >= n
      cmj_bad()
      ret
    end
    q += 1
  else
    while q < n
      c = inp_at(q)
      if nsh_isname(c) + either(c, 45, 43) + is_eq(c, 46) == 0
        break
      end
      q += 1
    end
    if q == p
      cmj_bad()
      ret
    end
  end
  if show != 0
    out_in(p, q - p)
  end
  cmj_to(q)
endfn
; one value: show 1 writes it from column deep on
fn cmj_value show:i64 deep:i64
  if cmj_isbad() + is_gt(deep, 60) != 0
    cmj_bad()
    ret
  end
  c = cmj_peek()
  if either(c, 123, 91) == 0
    cmj_atom(show)
    ret
  end
  end_ = c + 2
  cmj_to(cmj_p() + 1)
  if cmj_peek() == end_
    cmj_to(cmj_p() + 1)
    if show != 0
      out_c(c)
      out_c(end_)
    end
    ret
  end
  if show != 0
    out_c(c)
  end
  loop
    if show != 0
      out_nl()
      out_sp(deep * 2 + 2)
    end
    x = cmj_peek()
    if c == 123
      if x != 34
        cmj_bad()
        ret
      end
      if show != 0
        out_col(TLK_NAME)
      end
      cmj_atom(show)
      if show != 0
        out_col(TLK_INK)
      end
      if cmj_peek() != 58
        cmj_bad()
        ret
      end
      cmj_to(cmj_p() + 1)
      if show != 0
        out(": ")
      end
    end
    cmj_value(show, deep + 1)
    if cmj_isbad() != 0
      ret
    end
    x = cmj_peek()
    cmj_to(cmj_p() + 1)
    if x == 44
      if show != 0
        out_c(44)
      end
    else
      if x != end_
        cmj_to(cmj_p() - 1)
        cmj_bad()
        ret
      end
      break
    end
  end
  if show != 0
    out_nl()
    out_sp(deep * 2)
    out_c(end_)
  end
endfn
; go into the value that stands here, to member s (a name or a number): 1 when it is there
fn cmj_into s:buf -> i64
  c = cmj_peek()
  if either(c, 123, 91) == 0
    ret 0
  end
  o = static NSHIO
  cmj_to(cmj_p() + 1)
  k = 0
  want = nsh_num(s)
  loop
    x = cmj_peek()
    if x == c + 2
      ret 0
    end
    hit = 0
    if c == 123
      p = cmj_p()
      cmj_atom(0)
      n = cmj_p() - p - 2
      if cmj_isbad() != 0
        ret 0
      end
      hit = uw_eq(slice(o, inp_s() + p + 1, n), n, s, len(s))
      if cmj_peek() != 58
        cmj_bad()
        ret 0
      end
      cmj_to(cmj_p() + 1)
    else
      hit = is_eq(k, want)
    end
    if hit != 0
      ret 1
    end
    cmj_value(0, 0)
    if cmj_isbad() != 0
      ret 0
    end
    x = cmj_peek()
    if x == 44
      cmj_to(cmj_p() + 1)
    end
    k += 1
  end
  ret 0
endfn
fn cm_json win:i64
  v = nsh_optv("get")
  if nsh_ok(0, NSH_ARGS) == 0
    ret
  end
  if nsh_gather(1) == 0
    ret
  end
  j = static CMJ
  j.u64[0] = 0
  j.u64[1] = 0
  p = static NSHAP
  if v >= 0
    a = v >> 16
    e = a + (v & 65535)
    while a < e
      q = a
      while q < e
        if p[q] == 46
          break
        end
        q += 1
      end
      if cmj_into(slice(p, a, q - a)) == 0
        if cmj_isbad() == 0
          nsh_err("there is no ", slice(p, a, q - a))
          ret
        end
        break
      end
      a = q + 1
    end
  end
  if cmj_isbad() == 0
    c = cmj_peek()
    at = cmj_p()
    if is_ge(v, 0) * is_eq(c, 34) != 0
      ; a text that was asked for is said without its quotes
      cmj_atom(0)
      if cmj_isbad() == 0
        cm_unjs(at + 1, cmj_p() - 1)
        out_nl()
        ret
      end
    else
      cmj_value(1, 0)
      out_nl()
      if is_lt(v, 0) * is_eq(cmj_isbad(), 0) != 0
        if cmj_peek() != 0
          cmj_bad()
        end
      end
    end
  end
  if cmj_isbad() != 0
    line = 1
    to12 = cmj_isbad() - 1
    for i 0 to12
      if inp_at(i) == 10
        line += 1
      end
    end
    nq_set(NQ_OUTL, 0)
    b = static NSHN
    n = uw_utoa(b, 0, line)
    nsh_err("this is not JSON, from line ", slice(b, 0, n))
  end
endfn
fn cm_unjs a:i64 e:i64
  while a < e
    c = inp_at(a)
    if c == 92
      a += 1
      c = inp_at(a)
      if c == 'n'
        c = 10
      end
      if c == 't'
        c = 9
      end
      if c == 'u'
        v = 0
        for i 1 5
          x = inp_at(a + i) | 32
          d = x - 48
          if x > 57
            d = x - 87
          end
          v = v * 16 + (d & 15)
        end
        a += 4
        cm_utf8(v)
        c = 0
      end
    end
    if c != 0
      out_c(c)
    end
    a += 1
  end
endfn
fn cm_utf8 v:i64
  if v < 128
    out_c(v)
    ret
  end
  if v < 2048
    out_c(192 | v >> 6)
  else
    out_c(224 | v >> 12)
    out_c(128 | (v >> 6 & 63))
  end
  out_c(128 | (v & 63))
endfn
