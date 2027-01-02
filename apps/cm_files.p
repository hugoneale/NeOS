; apps/cm_files.p (compact P-Type): the Terminal's commands for folders and files. Each is cm_<its name in apps/cmds.txt> and says what it has to say
; with out (apps/neosh.p). Words are arg_s and arg_l in NSHAP, files are numbers of apps/vfs.p.

; room to work in: numbers, by eights
static CMA 65536
static CMW 2097152

; ---------------------------------------------------------------- getting around
fn cm_move_to d:i64
  w = nq(NQ_WIN)
  nq_set(NQ_BACK + w, tq_get(w, T_CWD))
  tq_set(w, T_CWD, d)
endfn
fn cm_go win:i64
  if nsh_ok(0, 1) == 0
    ret
  end
  d = files_path(AT_P_HOME)
  if arg_n() > 1
    p = static NSHAP
    if arg_is(1, "-") != 0
      cm_back(win)
      ret
    end
    if p[arg_s(1)] == 64
      nsh_errk("there is no place called ", 1)
      ret
    end
    d = nsh_dir(1)
  end
  if d != 0
    cm_move_to(d)
  end
endfn
fn cm_back win:i64
  w = nq(NQ_WIN)
  d = nq(NQ_BACK + w)
  if d == 0
    nsh_fail("there is no folder before this one")
    ret
  end
  if vfs_kind(d) != VKIND_DIR
    nsh_fail("that folder is gone")
    ret
  end
  cm_move_to(d)
endfn
fn cm_up win:i64
  if nsh_ok(0, 1) == 0
    ret
  end
  n = 1
  if arg_n() > 1
    n = imin(arg_num(1), 24)
  end
  d = nsh_cwd()
  for i 0 n
    d = imax(vfs_parent(d), 1)
  end
  cm_move_to(d)
endfn
fn cm_here win:i64
  out_path(nsh_cwd())
  out_nl()
endfn
; the values of one kind: name, value
fn cm_values kind:i64
  v = static NSHV
  n = 0
  for i 0 NV_N
    b = i * 256
    if v[b] == kind
      m = v[b + 1]
      if kind != NV_LET
        out_col(TLK_NAME)
      end
      out(slice(v, b + 2, m))
      out_sp(imax(16 - m, 1))
      out_col(TLK_INK)
      out(slice(v, b + 26, nv_len(i)))
      out_nl()
      n += 1
    end
  end
  if n == 0
    nsh_note("none yet")
  end
endfn
; are all the letters of word k ones a name may have?
fn cm_goodname k:i64 -> i64
  p = static NSHAP
  n = arg_l(k)
  for i 0 n
    if nsh_isname(p[arg_s(k) + i]) == 0
      nsh_errk("a name has letters, digits and _ only: ", k)
      ret 0
    end
  end
  if n == 0
    nsh_usage()
    ret 0
  end
  ret 1
endfn
fn cm_place win:i64
  if nsh_ok(0, 2) == 0
    ret
  end
  if arg_n() == 1
    cm_values(NV_PLACE)
    ret
  end
  if cm_goodname(1) == 0
    ret
  end
  d = nsh_cwd()
  if arg_n() > 2
    d = nsh_dir(2)
    if d == 0
      ret
    end
  end
  p = static NSHAP
  b = static NSHP
  n = vfs_path(d, b)
  if nv_set(NV_PLACE, slice(p, arg_s(1), arg_l(1)), slice(b, 0, n)) != 0
    nsh_keep()
  end
endfn
; files n of NSHG in order: how 1 the largest first, 2 the last changed first. What a folder holds is in CMA
fn cm_sortfiles n:i64 how:i64
  g = static NSHG
  a = static CMA
  gap = 1
  while gap * 3 < n
    gap = gap * 3 + 1
  end
  while gap > 0
    for i gap n
      x = g.u64[i]
      kx = cm_filekey(x, how)
      j = i
      while j >= gap
        if cm_filekey(g.u64[j - gap], how) >= kx
          break
        end
        g.u64[j] = g.u64[j - gap]
        j -= gap
      end
      g.u64[j] = x
    end
    gap = gap / 3
  end
endfn
fn cm_filekey i:i64 how:i64 -> i64
  if how == 2
    ret vget(i, V_VER)
  end
  a = static CMA
  if vfs_kind(i) == VKIND_DIR
    ret a.u64[i]
  end
  ret afs_size(i)
endfn
; CMA word i: how large everything in folder i is together, for the folders right in top
fn cm_weigh top:i64
  a = static CMA
  for i 0 VMAXINO
    a.u64[i] = 0
  end
  for i 2 VMAXINO
    if vget(i, V_KIND) == VKIND_FILE
      c = i
      n = 0
      while c > 1
        p = vget(c, V_PARENT)
        if p == top
          a.u64[c] = a.u64[c] + afs_size(i)
          break
        end
        c = p
        n += 1
        if n > 40
          break
        end
      end
    end
  end
endfn
fn cm_hidden i:i64 -> i64
  b = static NSHN
  n = vfs_name(i, b)
  ret is_eq(b[0], 46)
endfn
; a file or folder with its picture, where that is seen
fn cm_item i:i64
  if nq(NQ_TTY) != 0
    nq_set(NQ_RICH, 1)
    out_c(term_pic(i))
    out_sp(2)
    out_name(i)
    ret
  end
  out_name(i)
endfn
fn cm_list win:i64
  long = nsh_opt("long")
  all = nsh_opt("all")
  how = nsh_opt("size")
  if nsh_opt("new") != 0
    how = 2
  end
  plain = nsh_opt("plain")
  if nsh_ok(0, NSH_ARGS) == 0
    ret
  end
  g = static NSHG
  n = 0
  top = nsh_cwd()
  if arg_n() == 2
    top = nsh_ino(1)
    if top == 0
      ret
    end
    if vfs_kind(top) != VKIND_DIR
      g.u64[0] = top
      n = 1
      top = 0
    end
  end
  if arg_n() > 2
    m = arg_n()
    for k 1 m
      i = nsh_ino(k)
      if i == 0
        ret
      end
      g.u64[n] = i
      n += 1
    end
    top = 0
  end
  if top != 0
    m = vfs_list(top, slice(g, 0, 65536))
    for k 0 m
      if is_eq(all, 0) * cm_hidden(g.u64[k]) == 0
        g.u64[n] = g.u64[k]
        n += 1
      end
    end
  end
  if n == 0
    nsh_note("this folder is empty")
    ret
  end
  if how == 1
    a = static CMA
    if top != 0
      cm_weigh(top)
    else
      for i 0 VMAXINO
        a.u64[i] = 0
      end
    end
  end
  if how != 0
    cm_sortfiles(n, how)
  end
  if long + is_eq(how, 1) != 0
    for k 0 n
      i = g.u64[k]
      if is_eq(vfs_kind(i), VKIND_DIR) * is_ne(how, 1) != 0
        out_sp(10)
      else
        out_col(TLK_MUTED)
        out_size(cm_filekey(i, 1), 10)
        out_col(TLK_INK)
      end
      out_sp(2)
      cm_item(i)
      if is_eq(vfs_kind(i), VKIND_DIR) * is_eq(nq(NQ_TTY), 0) != 0
        out_c(47)
      end
      out_nl()
    end
    ret
  end
  ; columns where it is seen, one name to a line where it goes on
  b = static NSHN
  w = 0
  for k 0 n
    w = imax(w, vfs_name(g.u64[k], b))
  end
  w += 6
  per = imax(term_cols(win) / w, 1)
  if plain + (nq(NQ_TTY) ^ 1) != 0
    per = 1
  end
  for k 0 n
    i = g.u64[k]
    if plain != 0
      out_name(i)
    else
      cm_item(i)
    end
    if is_eq(k % per, per - 1) + is_eq(k, n - 1) != 0
      out_nl()
    else
      out_sp(w - 3 - vfs_name(i, b))
    end
  end
endfn
fn cm_tree win:i64
  if nsh_ok(0, 1) == 0
    ret
  end
  d = nsh_cwd()
  if arg_n() > 1
    d = nsh_dir(1)
    if d == 0
      ret
    end
  end
  nq_set(NQ_ON, nq(NQ_TTY) ^ 1)
  term_tree(win, d, 0)
  nq_set(NQ_ON, 0)
endfn
; an option with a size: its bytes, -1 when it was not given, -2 and an error when it is no size
fn cm_optsize s:buf -> i64
  v = nsh_optv(s)
  if v < 0
    ret 0 - 1
  end
  r = arg_size(v)
  if r < 0
    nsh_err("a size is a number, with k, m or g behind it: -", s)
    ret 0 - 2
  end
  ret r
endfn
fn cm_seek win:i64
  files = nsh_opt("files")
  folders = nsh_opt("folders")
  over = cm_optsize("over")
  under = cm_optsize("under")
  if is_eq(over, 0 - 2) + is_eq(under, 0 - 2) != 0
    ret
  end
  if nsh_ok(1, 2) == 0
    ret
  end
  p = static NSHAP
  top = nsh_cwd()
  if arg_n() > 2
    top = nsh_dir(2)
    if top == 0
      ret
    end
  end
  a = arg_s(1)
  n = arg_l(1)
  ; words without a star are looked for anywhere in a name
  star = 0
  for i 0 n
    star |= either(p[a + i], 42, 63)
  end
  b = static NSHN
  found = 0
  for i 2 VMAXINO
    k = vget(i, V_KIND)
    ok = is_ne(k, 0)
    if files != 0
      ok = is_eq(k, VKIND_FILE)
    end
    if folders != 0
      ok = is_eq(k, VKIND_DIR)
    end
    if is_ge(over, 0) * is_le(afs_size(i), over) != 0
      ok = 0
    end
    if is_ge(under, 0) * is_ge(afs_size(i), under) != 0
      ok = 0
    end
    if is_ge(over, 0) + is_ge(under, 0) != 0
      ok = ok * is_eq(k, VKIND_FILE)
    end
    if ok != 0
      m = vfs_name(i, b)
      if star != 0
        ok = nsh_fits(slice(p, a, n), slice(b, 0, m))
      else
        ok = cm_within(slice(b, 0, m), slice(p, a, n))
      end
      if ok * vfs_is_under(i, top) != 0
        if i != top
          out_under(i, top)
          out_nl()
          found += 1
        end
      end
    end
  end
  if found == 0
    nsh_note("nothing of that name")
    nq_set(NQ_FAIL, 2)
  end
endfn
; does a hold b, large and small letters the same?
fn cm_within a:buf b:buf -> i64
  ret is_ge(cm_where(a, 0, b, 0), 0)
endfn
; where b stands in a from place at on, -1 nowhere. exact: large and small letters are not the same
fn cm_where a:buf at:i64 b:buf exact:i64 -> i64
  n = len(a)
  m = len(b)
  while at + m <= n
    i = 0
    while i < m
      x = a[at + i]
      y = b[i]
      if x != y
        if exact != 0
          break
        end
        if files_lower(x) != files_lower(y)
          break
        end
      end
      i += 1
    end
    if i == m
      ret at
    end
    at += 1
  end
  ret 0 - 1
endfn
fn cm_latest win:i64
  n = 10
  if arg_n() > 1
    if arg_isnum(1) != 0
      n = arg_num(1)
      arg_drop(1)
    end
  end
  if nsh_ok(0, 1) == 0
    ret
  end
  top = files_path(AT_P_HOME)
  if arg_n() > 1
    top = nsh_dir(1)
    if top == 0
      ret
    end
  end
  g = static NSHG
  m = 0
  for i 2 VMAXINO
    if vget(i, V_KIND) == VKIND_FILE
      if vfs_is_under(i, top) != 0
        g.u64[m] = i
        m += 1
      end
    end
  end
  cm_sortfiles(m, 2)
  to1 = imin(m, n)
  for k 0 to1
    out_under(g.u64[k], top)
    out_nl()
  end
endfn
fn cm_folderarg k:i64 -> i64
  if arg_n() > k
    ret nsh_dir(k)
  end
  ret nsh_cwd()
endfn
fn cm_tally win:i64
  if nsh_ok(0, 1) == 0
    ret
  end
  top = cm_folderarg(1)
  if top == 0
    ret
  end
  f = 0
  d = 0
  s = 0
  for i 2 VMAXINO
    k = vget(i, V_KIND)
    if is_ne(k, 0) * is_ne(i, top) != 0
      if vfs_is_under(i, top) != 0
        if k == VKIND_DIR
          d += 1
        else
          f += 1
          s += afs_size(i)
        end
      end
    end
  end
  out_kn("files", f)
  out_kn("folders", d)
  out_key("together")
  out_size(s, 0)
  out_nl()
endfn
fn cm_sizes win:i64
  if nsh_ok(0, 1) == 0
    ret
  end
  top = cm_folderarg(1)
  if top == 0
    ret
  end
  cm_weigh(top)
  g = static NSHG
  n = vfs_list(top, slice(g, 0, 65536))
  cm_sortfiles(n, 1)
  all = 0
  for k 0 n
    all += cm_filekey(g.u64[k], 1)
  end
  for k 0 n
    i = g.u64[k]
    v = cm_filekey(i, 1)
    out_size(v, 10)
    out_numw(v * 100 / imax(all, 1), 5)
    out("%  ")
    cm_item(i)
    out_nl()
  end
  out_size(all, 10)
  out_line("        together")
endfn
fn cm_room win:i64
  if sys_get(SYS_DISK) > 0
    out_key("drive")
    out_size(sys_get(SYS_DISKFREE) * 1024, 0)
    out(" free of ")
    out_size(sys_get(SYS_DISK) * 1024, 0)
    out_nl()
  end
  out_key("files in memory")
  u = vfs_used()
  out_size(u, 0)
  out(" of ")
  out_size(VARENA, 0)
  out_nl()
  out_key("files, folders")
  out_num(vfs_files())
  out(" of ")
  out_num(VMAXINO)
  out_nl()
endfn

; ---------------------------------------------------------------- files
fn cm_show win:i64
  num = nsh_opt("numbers")
  if nsh_ok(0, NSH_ARGS) == 0
    ret
  end
  nq_set(NQ_RAW, is_eq(num, 0))
  ok = nsh_gather(1)
  nq_set(NQ_RAW, 0)
  if ok == 0
    ret
  end
  if num == 0
    out_in(0, inp_l())
    ret
  end
  cm_numbered()
endfn
fn cm_new win:i64
  if nsh_ok(1, NSH_ARGS) == 0
    ret
  end
  m = arg_n()
  for k 1 m
    i = nsh_at(k)
    if i != 0
      if nsh_may(i) != 0
        vfs_touch(i)
      end
    else
      i = nsh_mkfile(arg_s(k), arg_l(k))
    end
  end
endfn
fn cm_folder win:i64
  if nsh_ok(1, NSH_ARGS) == 0
    ret
  end
  p = static NSHAP
  m = arg_n()
  for k 1 m
    a = arg_s(k)
    n = arg_l(k)
    d = nsh_cwd()
    i = 0
    if n > 0
      if p[a] == 47
        d = 1
      end
    end
    while i < n
      j = i
      while j < n
        if p[a + j] == 47
          break
        end
        j += 1
      end
      if j > i
        s = slice(p, a + i, j - i)
        e = afs_resolve(d, s)
        if e == 0
          nq_set(NQ_NS, a + i)
          nq_set(NQ_NL, j - i)
          if nsh_goodname() * nsh_may(d) == 0
            ret
          end
          e = vfs_make(d, s, VKIND_DIR)
          if e == 0
            nsh_errk("this cannot be made: ", k)
            ret
          end
        end
        if vfs_kind(e) != VKIND_DIR
          nsh_errk("there is a file of that name: ", k)
          ret
        end
        d = e
      end
      i = j + 1
    end
  end
endfn
; copy (how 0) or move (1) src to folder dir under the name s. What is there goes only when over is 1, and only once the new one is in place
fn cm_put src:i64 dir:i64 s:buf how:i64 -> i64
  over = how >> 1
  how = how & 1
  if nsh_may(dir) == 0
    ret 0
  end
  if how != 0
    if nsh_may(src) == 0
      ret 0
    end
  end
  old = vfs_find(dir, s)
  if old == src
    nsh_err("from and to are the same: ", s)
    ret 0
  end
  if old != 0
    if over == 0
      nsh_err("it is there already, -over replaces it: ", s)
      ret 0
    end
    if nsh_may(old) == 0
      ret 0
    end
    if is_eq(vfs_kind(old), VKIND_DIR) + vfs_is_under(src, old) != 0
      nsh_err("a folder is not replaced: ", s)
      ret 0
    end
    t = ".neosh-new"
    r = cm_put1(src, dir, t, how)
    if r == 0
      ret 0
    end
    if vfs_remove(old) == 0
      nsh_err("could not be replaced: ", s)
      ret 0
    end
    x = afs_rename(r, s)
    ret r
  end
  ret cm_put1(src, dir, s, how)
endfn
fn cm_put1 src:i64 dir:i64 s:buf how:i64 -> i64
  if vfs_is_under(dir, src) != 0
    nsh_err("a folder does not go into itself: ", s)
    ret 0
  end
  if how != 0
    if vfs_move(src, dir, s) != 0
      ret src
    end
  end
  j = vfs_copy(src, dir, s)
  if j == 0
    nsh_err("no room, too deep, or too long a name: ", s)
    ret 0
  end
  if how != 0
    x = vfs_remove(src)
  end
  ret j
endfn
fn cm_carry how:i64
  how += nsh_opt("over") * 2
  if nsh_ok(2, NSH_ARGS) == 0
    ret
  end
  p = static NSHAP
  n = arg_n()
  to = nsh_at(n - 1)
  dir = 0
  if to != 0
    if vfs_kind(to) == VKIND_DIR
      dir = to
    end
  end
  if is_gt(n, 3) * is_eq(dir, 0) != 0
    nsh_errk("several things go only into a folder: ", n - 1)
    ret
  end
  if dir == 0
    ; under a new name
    src = nsh_ino(1)
    if src == 0
      ret
    end
    d = nsh_target(arg_s(2), arg_l(2))
    if d == 0
      nsh_errk("there is no such folder: ", 2)
      ret
    end
    if nsh_goodname() != 0
      r = cm_put(src, d, slice(p, nq(NQ_NS), nq(NQ_NL)), how)
    end
    ret
  end
  b = static CMN
  to2 = n - 1
  for k 1 to2
    src = nsh_ino(k)
    if src != 0
      m = vfs_name(src, b)
      r = cm_put(src, dir, slice(b, 0, m), how)
    end
  end
endfn
static CMN 64
fn cm_copy win:i64
  cm_carry(0)
endfn
fn cm_move win:i64
  cm_carry(1)
endfn
; rename a b, or with a star in both: what the star stood for is kept
fn cm_rename win:i64
  if nsh_ok(2, 2) == 0
    ret
  end
  p = static NSHAP
  a = arg_s(1)
  n = arg_l(1)
  sa = 0 - 1
  for i 0 n
    if p[a + i] == 42
      sa = i
    end
  end
  c = arg_s(2)
  m = arg_l(2)
  ; the folder may be named again: rename a/*.txt a/*.md
  f = 0
  q = imin(n, m)
  for i 0 q
    if p[a + i] != p[c + i]
      break
    end
    if p[a + i] == 47
      f = i + 1
    end
  end
  c += f
  m -= f
  sc = 0 - 1
  for i 0 m
    if p[c + i] == 42
      sc = i
    end
    if p[c + i] == 47
      nsh_fail("a new name has no / in it. move takes a file to another folder")
      ret
    end
  end
  if sa < 0
    f = nsh_ino(1)
    if f == 0
      ret
    end
    cm_name1(f, slice(p, c, m))
    ret
  end
  if sc < 0
    nsh_fail("the new name needs a * too: rename *.txt *.md")
    ret
  end
  d = nsh_target(a, n)
  if d == 0
    nsh_errk("there is no such folder: ", 1)
    ret
  end
  ps = nq(NQ_NS)
  pl = nq(NQ_NL)
  sa = sa - (ps - a)
  if sa < 0
    nsh_usage()
    ret
  end
  g = static NSHG
  cnt = vfs_list(d, slice(g, 0, 65536))
  b = static CMN
  o = static NSHP
  done = 0
  for k 0 cnt
    l = vfs_name(g.u64[k], b)
    if nsh_fits(slice(p, ps, pl), slice(b, 0, l)) != 0
      ; the letters the star stood for
      z = imax(l - (pl - sa - 1) - sa, 0)
      for i 0 sc
        o[i] = p[c + i]
      end
      for i 0 z
        o[sc + i] = b[sa + i]
      end
      from3 = sc + 1
      for i from3 m
        o[z + i - 1] = p[c + i]
      end
      cm_name1(g.u64[k], slice(o, 0, m - 1 + z))
      done += 1
    end
  end
  if done == 0
    nsh_errk("nothing fits ", 1)
  end
endfn
fn cm_name1 f:i64 s:buf
  if nsh_may(f) == 0
    ret
  end
  if len(s) > 31
    nsh_err("a name has 31 letters at the most: ", s)
    ret
  end
  e = vfs_find(vfs_parent(f), s)
  if is_ne(e, 0) * is_ne(e, f) != 0
    nsh_err("it is there already: ", s)
    ret
  end
  if e == f
    b = static NSHN
    n = vfs_name(f, b)
    if uw_eq(slice(b, 0, n), n, s, len(s)) != 0
      ret
    end
  end
  if afs_rename(f, s) == 0
    nsh_err("it cannot be called ", s)
  end
endfn
fn cm_bin win:i64
  if nsh_ok(0, NSH_ARGS) == 0
    ret
  end
  n = arg_n()
  if n == 1
    b = files_bin(0)
    g = static NSHG
    m = 0
    if b != 0
      m = vfs_list(b, slice(g, 0, 65536))
    end
    if m == 0
      nsh_note("the Recycle bin is empty")
      ret
    end
    for k 0 m
      i = g.u64[k]
      cm_item(i)
      out_sp(imax(34 - cm_namelen(i), 1))
      out_col(TLK_MUTED)
      out("from ")
      out_path(files_home_of(i))
      out_col(TLK_INK)
      out_nl()
    end
    ret
  end
  b = files_bin(1)
  if b == 0
    nsh_fail("there is no Recycle bin")
    ret
  end
  for k 1 n
    i = nsh_ino(k)
    if i != 0
      if nsh_may(i) != 0
        if cm_binned(i, b) == 0
          nsh_errk("this does not go into the bin: ", k)
        end
      end
    end
  end
endfn
fn cm_binned i:i64 b:i64 -> i64
  ; what NeOS needs, and what is in the bin, stays where it is
  if vfs_is_under(b, i) + vfs_is_under(i, b) != 0
    ret 0
  end
  if vfs_is_under(files_path(AT_P_HOME), i) != 0
    ret 0
  end
  was = vfs_parent(i)
  m = files_new_name(i, b, 0)
  if m == 0
    ret 0
  end
  t = static FTMP
  if vfs_move(i, b, slice(t, 0, m)) == 0
    ret 0
  end
  vset(i, V_FROM, was)
  ret 1
endfn
fn cm_unbin win:i64
  if nsh_ok(1, NSH_ARGS) == 0
    ret
  end
  b = files_bin(0)
  p = static NSHAP
  n = arg_n()
  for k 1 n
    i = 0
    if b != 0
      i = vfs_find(b, slice(p, arg_s(k), arg_l(k)))
    end
    if i == 0
      nsh_errk("the Recycle bin has no ", k)
    else
      d = files_home_of(i)
      m = files_new_name(i, d, 0)
      t = static FTMP
      r = 0
      if m > 0
        r = vfs_move(i, d, slice(t, 0, m))
      end
      if r == 0
        nsh_errk("could not be put back: ", k)
      else
        out_path(i)
        out_nl()
      end
    end
  end
endfn
fn cm_emptybin win:i64
  yes = nsh_opt("yes")
  if nsh_ok(0, 0) == 0
    ret
  end
  b = files_bin(0)
  g = static NSHG
  m = 0
  if b != 0
    m = vfs_list(b, slice(g, 0, 65536))
  end
  if m == 0
    nsh_note("the Recycle bin is empty")
    ret
  end
  if yes == 0
    out_num(m)
    out_line(" in the bin. This cannot be undone. To go on: emptybin -yes")
    ret
  end
  for k 0 m
    if vfs_remove(g.u64[k]) == 0
      nsh_fail("not everything could be deleted")
      ret
    end
  end
endfn
fn cm_remove win:i64
  deep = nsh_opt("r")
  if deep == 0
    deep = nsh_opt("deep")
  end
  if nsh_ok(1, NSH_ARGS) == 0
    ret
  end
  n = arg_n()
  for k 1 n
    i = nsh_ino(k)
    if i != 0
      if is_eq(vfs_kind(i), VKIND_DIR) * is_eq(deep, 0) != 0
        nsh_errk("a folder, remove -r deletes it with all that is in it: ", k)
      else
        if nsh_may(i) != 0
          if vfs_is_under(files_path(AT_P_HOME), i) != 0
            nsh_errk("your home folder is in it, so it stays: ", k)
          else
            if vfs_remove(i) == 0
              nsh_errk("could not be deleted: ", k)
            end
          end
        end
      end
    end
  end
  ; the folder one is in may have gone with it
  w = nq(NQ_WIN)
  if vfs_kind(tq_get(w, T_CWD)) != VKIND_DIR
    tq_set(w, T_CWD, files_path(AT_P_HOME))
  end
endfn
; have files a and b the same bytes? Read 32 KB at a time. Where they differ first, or -1
fn cm_differ_at a:i64 b:i64 -> i64
  if nsh_need(1, 32768) == 0
    ret 0
  end
  w = static CMW
  n = imin(afs_size(a), afs_size(b))
  at = 0
  while at < n
    m = imin(n - at, 32768)
    x = afs_read(a, at, slice(w, 0, m), m)
    y = afs_read(b, at, slice(w, 32768, m), m)
    if is_ne(x, m) + is_ne(y, m) != 0
      ret at
    end
    for i 0 m
      if w[i] != w[32768 + i]
        ret at + i
      end
    end
    at += m
  end
  if afs_size(a) != afs_size(b)
    ret n
  end
  ret 0 - 1
endfn
fn cm_mirror win:i64
  dry = nsh_opt("try")
  if nsh_ok(2, 2) == 0
    ret
  end
  a = nsh_dir(1)
  if a == 0
    ret
  end
  b = nsh_at(2)
  p = static NSHAP
  if b == 0
    d = nsh_target(arg_s(2), arg_l(2))
    if d == 0
      nsh_errk("there is no such folder: ", 2)
      ret
    end
    if nsh_goodname() * nsh_may(d) == 0
      ret
    end
    if dry != 0
      out_line("the folder is made, and everything is copied")
      ret
    end
    b = vfs_make(d, slice(p, nq(NQ_NS), nq(NQ_NL)), VKIND_DIR)
  end
  if b == 0
    nsh_errk("this cannot be made: ", 2)
    ret
  end
  if vfs_kind(b) != VKIND_DIR
    nsh_errk("this is not a folder: ", 2)
    ret
  end
  if vfs_is_under(a, b) + vfs_is_under(b, a) != 0
    nsh_fail("one of the two folders is inside the other")
    ret
  end
  if nsh_may(b) == 0
    ret
  end
  c = static CMA
  c.u64[0] = 0
  c.u64[1] = 0
  cm_mirror1(a, b, b, dry)
  out_num(c.u64[0])
  if dry != 0
    out(" would be copied, ")
  else
    out(" copied, ")
  end
  out_num(c.u64[1])
  out_line(" the same already. What is only in the second folder stays")
endfn
fn cm_mirror1 a:i64 b:i64 top:i64 dry:i64
  c = static CMA
  nm = static CMN
  for i 2 VMAXINO
    if vget(i, V_KIND) != 0
      if vget(i, V_PARENT) == a
        n = vfs_name(i, nm)
        s = slice(nm, 0, n)
        j = 0
        if b != 0
          j = vfs_find(b, s)
        end
        if vget(i, V_KIND) == VKIND_DIR
          if is_eq(j, 0) * is_eq(dry, 0) != 0
            j = vfs_make(b, s, VKIND_DIR)
          end
          if is_ne(j, 0) + dry != 0
            cm_mirror1(i, j, top, dry)
          else
            nsh_err("this cannot be made: ", s)
          end
        else
          go = 1
          if j != 0
            if vfs_kind(j) == VKIND_FILE
              if cm_differ_at(i, j) < 0
                go = 0
              end
            end
          end
          if go == 0
            c.u64[1] = c.u64[1] + 1
          else
            if dry == 0
              if cm_put(i, b, s, 2) == 0
                go = 0
              end
            else
              out_under(i, 1)
              out_nl()
            end
            c.u64[0] = c.u64[0] + go
          end
        end
      end
    end
  end
endfn
fn cm_spare win:i64
  if nsh_ok(1, NSH_ARGS) == 0
    ret
  end
  n = arg_n()
  t = static CMN
  for k 1 n
    i = nsh_ino(k)
    if i != 0
      ; the name, the day, then what it ends in
      m = vfs_name(i, t)
      dot = m
      for q 1 m
        if t[q] == 46
          dot = q
        end
      end
      o = static NSHP
      e = m - dot
      keep = imin(dot, 31 - 11 - e)
      for q 0 keep
        o[q] = t[q]
      end
      o[keep] = 32
      at = keep + 1 + cm_ymd(o, keep + 1, cm_today())
      for q 0 e
        o[at + q] = t[dot + q]
      end
      s = slice(o, 0, at + e)
      d = vfs_parent(i)
      if vfs_find(d, s) != 0
        nsh_err("today's copy is there already: ", s)
      else
        if cm_put(i, d, s, 0) != 0
          out_line(s)
        end
      end
    end
  end
endfn
; what a file is, from its first bytes and, for text, its name
fn cm_kind i:i64
  if vfs_kind(i) == VKIND_DIR
    out("folder")
    ret
  end
  b = static CMN
  n = afs_size(i)
  if n == 0
    out("empty file")
    ret
  end
  for k 0 16
    b[k] = 0
  end
  m = imin(n, 16)
  r = afs_read(i, 0, slice(b, 0, m), m)
  x = b.u32[0]
  y = b.u32[2]
  if x == 0x474e5089
    out("PNG picture")
    ret
  end
  if x & 0xffffff == 0xffd8ff
    out("JPEG picture")
    ret
  end
  if x == 0x38464947
    out("GIF picture")
    ret
  end
  if x & 0xffff == 0x4d42
    out("BMP picture")
    ret
  end
  if x == 0x46464952
    if y == 0x50424557
      out("WebP picture")
      ret
    end
    if y == 0x45564157
      out("WAV sound")
      ret
    end
    out("RIFF file")
    ret
  end
  if x == 0x04034b50
    out("zip archive (also .docx, .xlsx and .jar)")
    ret
  end
  if x == 0x46445025
    out("PDF document")
    ret
  end
  if x & 0xffff == 0x5a4d
    out("Windows program")
    ret
  end
  if x == 0x464c457f
    out("Linux program")
    ret
  end
  if x == 0x43614c66
    out("FLAC sound")
    ret
  end
  if x == 0x5367674f
    out("Ogg sound or film")
    ret
  end
  if x & 0xffffff == 0x334449
    out("MP3 sound")
    ret
  end
  if b.u32[1] == 0x70797466
    out("MP4 film or sound")
    ret
  end
  if x == 0xa3df451a
    out("Matroska or WebM film")
    ret
  end
  if x & 0xffff == 0x8b1f
    out("gzip archive")
    ret
  end
  if x & 0xffff == 0xfeff
    out("UTF-16 text")
    ret
  end
  if nsh_need(1, 4096) == 0
    ret
  end
  w = static CMW
  m = imin(n, 4096)
  m = afs_read(i, 0, slice(w, 0, m), m)
  for k 0 m
    if w[k] < 32
      if (either(w[k], 9, 10) + either(w[k], 13, 12)) + either(w[k], 27, 27) == 0
        out("data")
        ret
      end
    end
  end
  out("text")
endfn
fn cm_facts win:i64
  if nsh_ok(1, NSH_ARGS) == 0
    ret
  end
  n = arg_n()
  for k 1 n
    i = nsh_ino(k)
    if i != 0
      if k > 1
        out_nl()
      end
      b = static NSHN
      out_key("name")
      out_name(i)
      out_nl()
      out_key("kind")
      cm_kind(i)
      out_nl()
      out_key("where")
      out_path(imax(vfs_parent(i), 1))
      out_nl()
      if vfs_kind(i) == VKIND_DIR
        g = static NSHG
        out_kn("holds", vfs_list(i, slice(g, 0, 65536)))
      else
        out_key("size")
        out_size(afs_size(i), 0)
        out(", ")
        out_num(afs_size(i))
        out_line(" bytes")
      end
      if vfs_big(i) != 0
        out_kv("kept", "on the drive, not in memory")
      end
      out_key("may be changed")
      if files_writable(i) != 0
        out_line("yes")
      else
        out_line("no, it belongs to NeOS")
      end
    end
  end
endfn
fn cm_same win:i64
  if nsh_ok(2, 2) == 0
    ret
  end
  a = nsh_file(1)
  if a == 0
    ret
  end
  b = nsh_file(2)
  if b == 0
    ret
  end
  at = cm_differ_at(a, b)
  if at < 0
    out_line("the same")
    ret
  end
  out("they differ from byte ")
  out_num(at)
  out(" on. ")
  out_num(afs_size(a))
  out(" and ")
  out_num(afs_size(b))
  out_line(" bytes")
  nq_set(NQ_FAIL, 2)
endfn
fn cm_twins win:i64
  if nsh_ok(0, 1) == 0
    ret
  end
  top = cm_folderarg(1)
  if top == 0
    ret
  end
  g = static NSHG
  cm_weigh(top)
  n = 0
  for i 2 VMAXINO
    if vget(i, V_KIND) == VKIND_FILE
      if is_gt(afs_size(i), 0) * vfs_is_under(i, top) != 0
        g.u64[n] = i
        n += 1
      end
    end
  end
  cm_sortfiles(n, 1)
  found = 0
  for i 0 n
    a = g.u64[i]
    if a != 0
      j = i + 1
      first = 1
      while j < n
        b = g.u64[j]
        if b != 0
          if afs_size(b) != afs_size(a)
            break
          end
          if cm_differ_at(a, b) < 0
            if first != 0
              if found > 0
                out_nl()
              end
              out_under(a, top)
              out_nl()
              first = 0
              found += 1
            end
            out_under(b, top)
            out_nl()
            g.u64[j] = 0
          end
        end
        j += 1
      end
    end
  end
  if found == 0
    nsh_note("no two files are the same")
  end
endfn
fn cm_hexdigit v:i64 -> i64
  v = v & 15
  if v < 10
    ret 48 + v
  end
  ret 87 + v
endfn
; runs of letters that can be read, as they stand in any file
fn cm_readable win:i64
  least = 4
  k = nsh_optv("over")
  if k >= 0
    p = static NSHAP
    least = clamp(nsh_num(slice(p, k >> 16, k & 65535)), 1, 200)
  end
  if nsh_ok(0, NSH_ARGS) == 0
    ret
  end
  if nsh_gather(1) == 0
    ret
  end
  n = inp_l()
  a = 0
  e = n + 1
  for i 0 e
    c = 0
    if i < n
      c = inp_at(i)
    end
    if btw(c, 32, 126) == 0
      if i - a >= least
        out_in(a, i - a)
        out_nl()
      end
      a = i + 1
    end
  end
endfn
fn cm_inside win:i64
  if nsh_ok(1, 2) == 0
    ret
  end
  f = nsh_file(1)
  if f == 0
    ret
  end
  at = 0
  if arg_n() > 2
    at = imax(arg_num(2), 0)
  end
  if nsh_need(1, 65536) == 0
    ret
  end
  w = static CMW
  n = imin(imax(afs_size(f) - at, 0), 65536)
  ; on the screen a page of it is enough
  if nq(NQ_TTY) != 0
    n = imin(n, 1024)
  end
  if n > 0
    n = afs_read(f, at, slice(w, 0, n), n)
  end
  i = 0
  while i < n
    out_col(TLK_MUTED)
    k = 28
    while k >= 0
      out_c(cm_hexdigit((at + i) >> k))
      k -= 4
    end
    out_col(TLK_INK)
    out_c(32)
    for j 0 16
      if j == 8
        out_c(32)
      end
      if i + j < n
        out_c(32)
        out_c(cm_hexdigit(w[i + j] >> 4))
        out_c(cm_hexdigit(w[i + j]))
      else
        out_sp(3)
      end
    end
    out_sp(2)
    to4 = imin(16, n - i)
    for j 0 to4
      c = w[i + j]
      if btw(c, 32, 126) == 0
        c = 46
      end
      out_c(c)
    end
    out_nl()
    i += 16
  end
  if at + n < afs_size(f)
    if nq(NQ_TTY) != 0
      out_col(TLK_MUTED)
      out("it goes on: a number behind the name says from which byte")
      out_nl()
    end
  end
endfn
fn cm_split win:i64
  if nsh_ok(2, 2) == 0
    ret
  end
  f = nsh_file(1)
  if f == 0
    ret
  end
  z = arg_size(arg_v(2))
  if z < 1
    nsh_errk("a size is a number, with k, m or g behind it: ", 2)
    ret
  end
  n = afs_size(f)
  if z >= n
    nsh_fail("the file is not larger than that")
    ret
  end
  if z > 2097152
    nsh_fail("a piece has 2 MB at the most")
    ret
  end
  if (n + z - 1) / z > 200
    nsh_fail("that would be more than 200 pieces")
    ret
  end
  if nsh_need(1, NSH_HALF * 2) == 0
    ret
  end
  p = static NSHAP
  w = static CMW
  a = nq(NQ_AP)
  at = 0
  k = 1
  while at < n
    nq_set(NQ_AP, a)
    nw_s(slice(p, arg_s(1), arg_l(1)))
    nw_c(46)
    b = static NSHN
    m = uw_utoa(b, 0, k)
    nw_s(slice(b, 0, m))
    i = nsh_mkfile(a, nq(NQ_AP) - a)
    if i == 0
      ret
    end
    m = imin(z, n - at)
    m = afs_read(f, at, slice(w, 0, m), m)
    if m < 1
      nsh_fail("the file could not be read to its end")
      ret
    end
    if afs_put(i, slice(w, 0, m), m) == 0
      nsh_fail("the drive has no room for it")
      ret
    end
    out_line(slice(p, a, nq(NQ_AP) - a))
    at += m
    k += 1
  end
endfn
fn cm_blank win:i64
  if nsh_ok(2, 2) == 0
    ret
  end
  z = arg_size(arg_v(2))
  if is_lt(z, 0) + is_gt(z, 2097152) != 0
    nsh_errk("a size is a number, with k or m behind it, up to 2m: ", 2)
    ret
  end
  if nsh_at(1) != 0
    nsh_errk("it is there already: ", 1)
    ret
  end
  f = nsh_mkfile(arg_s(1), arg_l(1))
  if f == 0
    ret
  end
  if nsh_need(1, imin(imax(z, 1), NSH_HALF * 2)) == 0
    ret
  end
  w = static CMW
  for i 0 z
    w[i] = 0
  end
  if z > 0
    if afs_put(f, slice(w, 0, z), z) == 0
      nsh_fail("the drive has no room for it")
    end
  end
endfn
fn cm_shorten win:i64
  if nsh_ok(2, 2) == 0
    ret
  end
  f = nsh_file(1)
  if f == 0
    ret
  end
  z = arg_size(arg_v(2))
  if z < 0
    nsh_errk("a size is a number, with k, m or g behind it: ", 2)
    ret
  end
  if nsh_may(f) == 0
    ret
  end
  if z >= afs_size(f)
    nsh_fail("the file is not longer than that")
    ret
  end
  if vfs_big(f) != 0
    nsh_fail("a file over 2 MB cannot be cut off. split makes pieces of it")
    ret
  end
  vfs_trunc(f, z)
endfn
fn cm_pack win:i64
  if nsh_ok(1, NSH_ARGS) == 0
    ret
  end
  if nsh_need(1, 65536) == 0
    ret
  end
  w = static CMW
  n = arg_n()
  for k 1 n
    i = nsh_ino(k)
    if i == 0
      ret
    end
    w.u16[k - 1] = i
  end
  m = fop_pick(win & 15, 0, slice(w, 0, (n - 1) * 2))
  if fop_zip(win & 15, n - 1) == 0
    nsh_fail("these cannot be packed")
    ret
  end
  nsh_note("Zip packs them in its own window")
endfn
; the place after the last / of word k
fn cm_lastpart k:i64 -> i64
  p = static NSHAP
  a = arg_s(k)
  n = arg_l(k)
  at = a
  for i 0 n
    if p[a + i] == 47
      if i + 1 < n
        at = a + i + 1
      end
    end
  end
  ret at
endfn
fn cm_nameof win:i64
  if nsh_ok(1, NSH_ARGS) == 0
    ret
  end
  p = static NSHAP
  n = arg_n()
  for k 1 n
    a = cm_lastpart(k)
    e = arg_s(k) + arg_l(k)
    if e > a + 1
      if p[e - 1] == 47
        e -= 1
      end
    end
    out_line(slice(p, a, e - a))
  end
endfn
fn cm_folderof win:i64
  if nsh_ok(1, NSH_ARGS) == 0
    ret
  end
  p = static NSHAP
  n = arg_n()
  for k 1 n
    a = arg_s(k)
    e = cm_lastpart(k)
    if e > a + 1
      e -= 1
    end
    if e == a
      out_line(".")
    else
      out_line(slice(p, a, e - a))
    end
  end
endfn
fn cm_endingof win:i64
  if nsh_ok(1, NSH_ARGS) == 0
    ret
  end
  p = static NSHAP
  n = arg_n()
  for k 1 n
    a = cm_lastpart(k)
    e = arg_s(k) + arg_l(k)
    i = e - 1
    at = e
    while i > a
      if p[i] == 46
        at = i + 1
        break
      end
      i -= 1
    end
    out_line(slice(p, at, e - at))
  end
endfn
fn cm_full win:i64
  if nsh_ok(1, NSH_ARGS) == 0
    ret
  end
  n = arg_n()
  for k 1 n
    i = nsh_ino(k)
    if i != 0
      out_path(i)
      out_nl()
    end
  end
endfn
fn cm_edit win:i64
  if nsh_ok(1, 1) == 0
    ret
  end
  f = nsh_at(1)
  if f == 0
    f = nsh_mkfile(arg_s(1), arg_l(1))
  else
    f = nsh_file(1)
  end
  if f != 0
    app_open_file(A_EDIT, f)
  end
endfn
fn cm_view win:i64
  if nsh_ok(1, 1) == 0
    ret
  end
  f = nsh_file(1)
  if f != 0
    app_open_file(A_IMG, f)
  end
endfn
; ---------------------------------------------------------------- the differences of two files, line by line
; NSHIO holds both, the lines of both are in the table of apps/cm_text.p, n1 of them from the first. CMW: how many lines the best way from
; line i of the one and line j of the other has in common, two bytes each
const CMD_MAX 1000
fn cm_differ win:i64
  if nsh_ok(2, 2) == 0
    ret
  end
  n1 = cm_two(1)
  if n1 < 0
    ret
  end
  n = cm_linesn()
  n2 = n - n1
  ; what is the same at the start and at the end need not be compared with everything
  a = 0
  while a < imin(n1, n2)
    if cm_lineeq(a, n1 + a) == 0
      break
    end
    a += 1
  end
  e = 0
  while e < imin(n1, n2) - a
    if cm_lineeq(n1 - 1 - e, n - 1 - e) == 0
      break
    end
    e += 1
  end
  m1 = n1 - a - e
  m2 = n2 - a - e
  if m1 + m2 == 0
    nsh_note("no line differs")
    ret
  end
  if is_gt(m1, CMD_MAX) + is_gt(m2, CMD_MAX) != 0
    nsh_fail("more than 1000 lines in a row differ. same says from where on")
    ret
  end
  if nsh_need(1, (m1 + 1) * (m2 + 1) * 2) == 0
    ret
  end
  w = static CMW
  r = m2 + 1
  to5 = (m1 + 1) * r
  for i 0 to5
    w.u16[i] = 0
  end
  i = m1 - 1
  while i >= 0
    j = m2 - 1
    while j >= 0
      if cm_lineeq(a + i, n1 + a + j) != 0
        w.u16[i * r + j] = w.u16[(i + 1) * r + j + 1] + 1
      else
        w.u16[i * r + j] = imax(w.u16[(i + 1) * r + j], w.u16[i * r + j + 1])
      end
      j -= 1
    end
    i -= 1
  end
  i = 0
  j = 0
  nq_set(NQ_FAIL, 2)
  while i + j < m1 + m2
    how = 1
    if i < m1
      if j < m2
        if cm_lineeq(a + i, n1 + a + j) != 0
          how = 0
        else
          if w.u16[(i + 1) * r + j] < w.u16[i * r + j + 1]
            how = 2
          end
        end
      end
    else
      how = 2
    end
    if how == 0
      i += 1
      j += 1
    end
    if how == 1
      cm_change(45, a + i, a + i)
      i += 1
    end
    if how == 2
      cm_change(43, a + j, n1 + a + j)
      j += 1
    end
  end
endfn
; "- 12  the line"
fn cm_change sign:i64 no:i64 line:i64
  if sign == 43
    out_col(TLK_NAME)
  end
  out_c(sign)
  out_numw(no + 1, 5)
  out_sp(2)
  out_in(cm_ls(line), cm_ll(line))
  out_col(TLK_INK)
  out_nl()
endfn
fn cm_namelen i:i64 -> i64
  b = static NSHN
  ret vfs_name(i, b)
endfn
