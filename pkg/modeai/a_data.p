; pkg/modeai: the shell of the mode "AI and projects" (shell/mode.p, docs/MODES.md). It covers the whole screen and leaves the top left
; corner to the switcher. Compact P-Type; every name here starts with mda_ or MDA_.
;
; A project is a folder of the user's: one in /home/neo/Projects, or any other whose path is a line of Projects/Folders.txt. The folders in
; it are the branches of its plant; the files are its leaves, and so is every line "- [ ] something" of a note: a task, done when it reads
; "- [x]". Nothing is kept anywhere else: what this shell shows is what the folder holds, and ticking a task changes that line of the note.
; Files: a_data.p what a project holds, b_plant.p its plant, c_view.p the pages, d_hand.p presses, keys and time.
;
; cells of the window
const MDA_VIEW 0      ; 0 home, 1 the plant, 2 the board, 3 one branch
const MDA_PROJ 1      ; the folder of the open project, or 0
const MDA_BR 2        ; the branch that is open (view 3)
const MDA_SHOW 3      ; 0 everything, 1 notes, 2 tasks, 3 files
const MDA_T 4         ; how much of the plant shows, 0 to 100, oldest first
const MDA_SEL 5       ; the chosen leaf + 1
const MDA_FOC 6       ; the field that has the keys: 0 none, 1 what to make, 2 ask, 3 a task, 4 the name of a branch
const MDA_KIND 7      ; what is to be made: 0 not said, 1 an app, 2 a picture, 3 a document, 4 something to fix
const MDA_TOP 8       ; the first row of projects, or the first column of the board
const MDA_PICK 9      ; the folder the list for "Start from a folder" stands in, or 0
const MDA_MSG 10      ; a line at the bottom, and for how long
const MDA_MSGT 11
const MDA_WAIT 12     ; 1 while an answer is on its way
const MDA_CHAT 13     ; the conversation with VEGA this shell began
const MDA_ANS 14      ; bytes of the answer that shows
const MDA_NOTE 15     ; which note of the branch is shown
const MDA_PTOP 16     ; the first folder of that list
const MDA_PIX 17      ; the plant's picture, and what it was drawn for
const MDA_PIXK 18
const MDA_SIG 19      ; what the files looked like when they were read
const MDA_CHOSE 20    ; 1: the user chose the kind, so the words no longer do
const MDA_AFTER 21    ; the folder a new branch goes into
const MDA_LEN 24      ; the letters in field k at MDA_LEN + k

const MDA_NP 24       ; projects
const MDA_NB 8        ; branches; the trunk is the ninth
const MDA_NI 200      ; leaves
const MDA_CAP 120     ; letters in a field
static MDA_P 2304     ; a project: 0 folder, 1 added from elsewhere, 2 branches, 3 notes, 4 to do, 5 done, 6 files, 7 letters of its line, 8 picture, 9 that picture's key
static MDA_PL 3072    ; its line, 128 bytes each
static MDA_B 720      ; a branch: 0 folder, 1 notes, 2 to do, 3 done, 4 files, 5 leaves drawn so far
static MDA_I 12800    ; a leaf: 0 what (1 note, 2 to do, 3 done, 4 file), 1 file, 2 place of the mark in it, 3 branch, 4 version, 5 letters, 6 rank and << 16 its place in the branch, 7 where it is on the screen
static MDA_X 19200    ; its words, 96 bytes each
static MDA_G 128      ; 0 projects, 1 branches, 2 leaves, 3 folders that are not shown, 4 files not shown, 5 and 6 from mda_mark
static MDA_L 65536    ; names of a folder in order
static MDA_T0 32768   ; a note being read
static MDA_F 640      ; the fields, 128 bytes each
static MDA_S 512      ; a line being put together
static MDA_SN 8
static MDA_A 4096     ; the answer
static MDA_N 64

fn mda_g k:i64 -> i64
  t = static MDA_G
  ret t.u64[k]
endfn
fn mda_gs k:i64 v:i64
  t = static MDA_G
  t.u64[k] = v
endfn
fn mda_p i:i64 k:i64 -> i64
  t = static MDA_P
  ret t.u64[i * 12 + k]
endfn
fn mda_ps i:i64 k:i64 v:i64
  t = static MDA_P
  t.u64[i * 12 + k] = v
endfn
fn mda_b i:i64 k:i64 -> i64
  t = static MDA_B
  ret t.u64[i * 10 + k]
endfn
fn mda_bs i:i64 k:i64 v:i64
  t = static MDA_B
  t.u64[i * 10 + k] = v
endfn
fn mda_i i:i64 k:i64 -> i64
  t = static MDA_I
  ret t.u64[i * 8 + k]
endfn
fn mda_is i:i64 k:i64 v:i64
  t = static MDA_I
  t.u64[i * 8 + k] = v
endfn

; ---------------------------------------------------------------- a line put together from words, numbers and names
fn mda_s0
  t = static MDA_SN
  t.u64[0] = 0
endfn
fn mda_sc c:i64
  t = static MDA_SN
  b = static MDA_S
  n = t.u64[0]
  if n < 500
    b[n] = c
    t.u64[0] = n + 1
  end
endfn
fn mda_sb s:buf
  m = len(s)
  for i 0 m
    mda_sc(s[i])
  end
endfn
fn mda_sk k:i64
  b = static ATB
  n = atext(k)
  s = slice b 0 n
  mda_sb(s)
endfn
fn mda_sn v:i64
  b = static MDA_N
  n = uw_utoa(b, 0, v)
  s = slice b 0 n
  mda_sb(s)
endfn
fn mda_sf ino:i64
  b = static MDA_N
  n = vfs_name(ino, b)
  s = slice b 0 n
  mda_sb(s)
endfn
; "3 notes", "1 note": one is the word for one, the next string the word for more
fn mda_sm v:i64 one:i64
  mda_sn(v)
  mda_sc(32)
  if v == 1
    mda_sk(one)
  else
    mda_sk(one + 1)
  end
endfn
fn mda_sd f:i64 x:i64 y:i64 wc:i64 -> i64
  t = static MDA_SN
  b = static MDA_S
  n = t.u64[0]
  s = slice b 0 n
  ret dtf(f, x, y, s, wc)
endfn
fn mda_sw f:i64 -> i64
  t = static MDA_SN
  b = static MDA_S
  n = t.u64[0]
  s = slice b 0 n
  ret dtw(f, s)
endfn
fn mda_say win:i64 k:i64
  as_set(win, MDA_MSG, k)
  as_set(win, MDA_MSGT, 12)
endfn

; ---------------------------------------------------------------- reading a folder
; 1 for a note (.txt, .md), by its name in b
fn mda_isnote b:buf n:i64 -> i64
  if n > 3
    if b[n - 3] == 46
      if evd_lower(b[n - 2]) == 109
        if evd_lower(b[n - 1]) == 100
          ret 1
        end
      end
    end
  end
  if n > 4
    if b[n - 4] == 46
      if evd_lower(b[n - 3]) == 116
        if evd_lower(b[n - 2]) == 120
          if evd_lower(b[n - 1]) == 116
            ret 1
          end
        end
      end
    end
  end
  ret 0
endfn

; is the name in b the one of string k
fn mda_isname b:buf n:i64 k:i64 -> i64
  a = static ATB
  m = atext(k)
  if m != n
    ret 0
  end
  for i 0 n
    if evd_lower(a[i]) != evd_lower(b[i])
      ret 0
    end
  end
  ret 1
endfn

; does the line of b[0..n) at p hold a task: 0 no, 2 to do, 3 done. Then mda_g 5 is the place of its mark and 6 where its words start
fn mda_mark b:buf n:i64 p:i64 -> i64
  while p < n
    if b[p] != 32
      break
    end
    p += 1
  end
  if p + 6 > n
    ret 0
  end
  if b[p] != 45
    if b[p] != 42
      ret 0
    end
  end
  if b[p + 1] != 32
    ret 0
  end
  if b[p + 2] != 91
    ret 0
  end
  if b[p + 4] != 93
    ret 0
  end
  mda_gs(5, p + 3)
  p6 = p + 5
  if b[p6] == 32
    p6 += 1
  end
  mda_gs(6, p6)
  c = b[p + 3]
  if c == 32
    ret 2
  end
  if evd_lower(c) == 120
    ret 3
  end
  ret 0
endfn

; one more leaf with the words s; its number, or -1 when there are as many as fit
fn mda_leaf what:i64 ino:i64 at:i64 br:i64 s:buf -> i64
  i = mda_g(2)
  if i >= MDA_NI
    mda_gs(4, mda_g(4) + 1)
    ret 0 - 1
  end
  x = static MDA_X
  n = len(s)
  if n > 95
    ; not in the middle of a letter
    n = 95
    while n > 0
      if s[n] & 192 != 128
        break
      end
      n -= 1
    end
  end
  for k 0 n
    x[i * 96 + k] = s[k]
  end
  mda_is(i, 0, what)
  mda_is(i, 1, ino)
  mda_is(i, 2, at)
  mda_is(i, 3, br)
  mda_is(i, 4, vget(ino, V_VER))
  mda_is(i, 5, n)
  mda_is(i, 7, 0)
  mda_gs(2, i + 1)
  k = what
  mda_bs(br, k, mda_b(br, k) + 1)
  ret i
endfn

; the tasks written in note ino become leaves of branch br
fn mda_tasks ino:i64 br:i64
  b = static MDA_T0
  n = evd_load(ino, b, 32760)
  p = 0
  while p < n
    e = evd_eol(b, n, p)
    w = mda_mark(b, e, p)
    if w != 0
      a = mda_g(6)
      m = e - a
      if m > 0
        s = slice b a m
        mda_leaf(w, ino, mda_g(5), br, s)
      end
    end
    p = e + 1
  end
endfn

; the branch of project p file i lies in: 0 to 7, 8 when it lies in the folder itself, -1 when it is not in it or in one that is not shown
fn mda_in i:i64 p:i64 -> i64
  c = i
  for step 0 12
    u = vget(c, V_PARENT)
    if u == p
      if c == i
        ret MDA_NB
      end
      nb = mda_g(1)
      for b 0 nb
        if mda_b(b, 0) == c
          ret b
        end
      end
      ret 0 - 1
    end
    if u < 2
      ret 0 - 1
    end
    c = u
  end
  ret 0 - 1
endfn

; everything folder p holds, into the branches and leaves
fn mda_read p:i64
  t = static MDA_B
  for k 0 90
    t.u64[k] = 0
  end
  for k 1 5
    mda_gs(k, 0)
  end
  if p == 0
    ret
  end
  ; in the order they were made, so that a branch keeps its place and its colour when another one grows
  nb = 0
  nm = static MDA_N
  for d 2 VMAXINO
    if vget(d, V_KIND) == VKIND_DIR
      if vget(d, V_PARENT) == p
        vfs_name(d, nm)
        if nm[0] != 46
          if nb < MDA_NB
            mda_bs(nb, 0, d)
            nb += 1
          else
            mda_gs(3, mda_g(3) + 1)
          end
        end
      end
    end
  end
  mda_gs(1, nb)
  mda_bs(MDA_NB, 0, p)
  for i 2 VMAXINO
    if vget(i, V_KIND) == VKIND_FILE
      br = mda_in(i, p)
      if br >= 0
        mda_file(i, br)
      end
    end
  end
  mda_rank()
endfn

fn mda_file i:i64 br:i64
  nm = static MDA_N
  n = vfs_name(i, nm)
  if nm[0] == 46
    ret
  end
  s = slice nm 0 n
  note = mda_isnote(nm, n)
  if note == 0
    mda_leaf(4, i, 0, br, s)
    ret
  end
  ; the file the tasks are added to is no note of its own
  if mda_isname(nm, n, AT_MDA_TASKS) == 0
    mda_leaf(1, i, 0, br, s)
  end
  mda_tasks(i, br)
endfn

; where each leaf comes when they are put in the order they were last changed
fn mda_rank
  n = mda_g(2)
  for i 0 n
    v = mda_i(i, 4)
    r = 0
    for j 0 n
      u = mda_i(j, 4)
      if u < v
        r += 1
      end
      if u == v
        if j < i
          r += 1
        end
      end
    end
    mda_is(i, 6, r)
  end
  ; and which it is in its own branch, from the trunk outwards
  for i 0 n
    v = mda_i(i, 6)
    w = mda_i(i, 3)
    r = 0
    for j 0 n
      if mda_i(j, 3) == w
        if mda_i(j, 6) & 65535 < v
          r += 1
        end
      end
    end
    mda_is(i, 6, v | (r << 16))
  end
endfn

; a number that changes with any file of the user's: made from the versions and the folders they lie in
fn mda_sig -> i64
  s = 0
  for i 2 VMAXINO
    k = vget(i, V_KIND)
    if k != 0
      s += (vget(i, V_VER) * 31 + vget(i, V_PARENT) * 7 + k) * (i & 1023 | 1)
    end
  end
  ret s & 0xffffffffffff | 1
endfn

; ---------------------------------------------------------------- the projects
fn mda_root mk:i64 -> i64
  if mk == 0
    ret evd_path(AT_MDA_ROOT)
  end
  ret evd_make(AT_MDA_ROOT, AT_P_HOME, AT_MDA_ROOTN, VKIND_DIR)
endfn

; what is written about project i: the first line of its first note that is no task
fn mda_line i:i64
  pl = static MDA_PL
  mda_ps(i, 7, 0)
  n = mda_g(2)
  b = static MDA_T0
  for j 0 n
    if mda_i(j, 0) == 1
      if mda_i(j, 3) == MDA_NB
        m = evd_load(mda_i(j, 1), b, 400)
        p = 0
        while p < m
          e = evd_eol(b, m, p)
          if e > p
            if mda_mark(b, e, p) == 0
              w = imin(e - p, 127)
              for k 0 w
                pl[i * 128 + k] = b[p + k]
              end
              mda_ps(i, 7, w)
              ret
            end
          end
          p = e + 1
        end
      end
    end
  end
endfn

fn mda_add d:i64 from:i64
  n = mda_g(0)
  if n >= MDA_NP
    ret
  end
  if vget(d, V_KIND) != VKIND_DIR
    ret
  end
  for k 0 n
    if mda_p(k, 0) == d
      ret
    end
  end
  mda_ps(n, 0, d)
  mda_ps(n, 1, from)
  mda_gs(0, n + 1)
endfn

; the folders that are projects, and what each holds
fn mda_projects
  mda_gs(0, 0)
  r = mda_root(0)
  if r == 0
    ret
  end
  l = static MDA_L
  nl = vfs_list(r, l)
  for k 0 nl
    mda_add(l.u64[k], 0)
  end
  f = evd_path(AT_MDA_LIST)
  b = static MDA_T0
  n = evd_load(f, b, 8000)
  p = 0
  while p < n
    e = evd_eol(b, n, p)
    m = e - p
    if m > 1
      s = slice b p m
      d = afs_resolve(1, s)
      if d > 1
        mda_add(d, 1)
      end
    end
    p = e + 1
  end
  np = mda_g(0)
  for i 0 np
    mda_read(mda_p(i, 0))
    mda_ps(i, 2, mda_g(1))
    for k 1 5
      t = 0
      for j 0 9
        t += mda_b(j, k)
      end
      ; 1 note, 2 to do, 3 done, 4 file
      mda_ps(i, k + 2, t)
    end
    mda_line(i)
  end
endfn

; which project folder d is, or -1
fn mda_which d:i64 -> i64
  n = mda_g(0)
  for i 0 n
    if mda_p(i, 0) == d
      ret i
    end
  end
  ret 0 - 1
endfn

; read again what shows
fn mda_fresh win:i64
  as_set(win, MDA_SIG, mda_sig())
  p = as_get(win, MDA_PROJ)
  if p != 0
    if vget(p, V_KIND) != VKIND_DIR
      p = 0
      as_set(win, MDA_PROJ, 0)
      as_set(win, MDA_VIEW, 0)
    end
  end
  mda_projects()
  if as_get(win, MDA_VIEW) != 0
    mda_read(p)
    if as_get(win, MDA_VIEW) == 3
      b = as_get(win, MDA_BR)
      if b < MDA_NB
        if b >= mda_g(1)
          as_set(win, MDA_VIEW, 1)
        end
      end
    end
  end
  if as_get(win, MDA_SEL) > mda_g(2)
    as_set(win, MDA_SEL, 0)
  end
endfn

; ---------------------------------------------------------------- changes
; tick task i, or take the tick off. The mark is looked at first: the note may have been changed since it was read
fn mda_tick_off win:i64 i:i64
  f = mda_i(i, 1)
  at = mda_i(i, 2)
  b = static MDA_N
  s = slice b 0 3
  if at < 1
    ret
  end
  ok = 0
  if afs_read(f, at - 1, s, 3) == 3
    if b[0] == 91
      if b[2] == 93
        ok = 1
      end
    end
  end
  if ok == 0
    mda_fresh(win)
    ret
  end
  c = 120
  if mda_i(i, 0) == 3
    c = 32
  end
  b[0] = c
  s = slice b 0 1
  if afs_write(f, at, s, 1) != 1
    mda_say(win, AT_MDA_NOROOM)
  end
  mda_fresh(win)
endfn

; "- [ ] s" at the end of the tasks of folder d. 1 when it was written
fn mda_todo d:i64 s:buf -> i64
  a = static ATB
  nm = static MDA_N
  n = atext(AT_MDA_TASKS)
  for i 0 n
    nm[i] = a[i]
  end
  q = slice nm 0 n
  f = vfs_find(d, q)
  if f == 0
    f = vfs_make(d, q, VKIND_FILE)
  end
  if f == 0
    ret 0
  end
  b = static MDA_T0
  z = afs_size(f)
  p = 0
  if z > 0
    q = slice b 0 1
    afs_read(f, z - 1, q, 1)
    if b[0] != 10
      b[0] = 10
      p = 1
    end
  end
  b[p] = 45
  b[p + 1] = 32
  b[p + 2] = 91
  b[p + 3] = 32
  b[p + 4] = 93
  b[p + 5] = 32
  p += 6
  m = len(s)
  for i 0 m
    b[p + i] = s[i]
  end
  p += m
  b[p] = 10
  p += 1
  q = slice b 0 p
  r = 0
  if afs_write(f, z, q, p) == p
    r = 1
  end
  ret r
endfn

; a folder in d with the name s, and a number behind it when there is one already; 0: no room
fn mda_dir d:i64 s:buf kind:i64 -> i64
  nm = static MDA_N
  n = 0
  m = len(s)
  for i 0 m
    c = s[i]
    if c == 47
      c = 45
    end
    if c >= 32
      if n < 27
        nm[n] = c
        n += 1
      end
    end
  end
  ; not in the middle of a letter, and no blank at the end
  if n == 27
    while n > 0
      n -= 1
      if nm[n] & 192 != 128
        break
      end
    end
  end
  while n > 0
    if nm[n - 1] != 32
      break
    end
    n -= 1
  end
  if n == 0
    ret 0
  end
  q = slice nm 0 n
  for k 2 100
    if vfs_find(d, q) == 0
      ret vfs_make(d, q, kind)
    end
    nm[n] = 32
    e = uw_utoa(nm, n + 1, k)
    q = slice nm 0 e
  end
  ret 0
endfn

; is the word s one of those in string k
fn mda_oneof s:buf k:i64 -> i64
  b = static ATB
  n = atext(k)
  p = 0
  m = len(s)
  while p < n
    e = p
    while e < n
      if b[e] == 32
        break
      end
      e += 1
    end
    if e - p == m
      same = 1
      for j 0 m
        if evd_lower(s[j]) != b[p + j]
          same = 0
          break
        end
      end
      if same != 0
        ret 1
      end
    end
    p = e + 1
  end
  ret 0
endfn
; what a word of the user's is: 1 an app, 2 a picture, 3 a document, 4 something to fix, 9 one that says nothing (make, me, a), 0 another
fn mda_word s:buf -> i64
  for k 0 5
    if mda_oneof(s, AT_MDA_W1 + k) != 0
      if k == 4
        ret 9
      end
      ret k + 1
    end
  end
  ret 0
endfn

; the kind the words b[0..n) speak of, and with 1 in how where the name of it starts (after make me a ...)
fn mda_guess b:buf n:i64 how:i64 -> i64
  p = 0
  start = 1
  while p < n
    e = p
    while e < n
      if b[e] == 32
        break
      end
      e += 1
    end
    m = e - p
    if m > 0
      s = slice b p m
      w = mda_word(s)
      if how == 1
        if w != 9
          if w != 4
            ret p
          end
        end
      else
        if w > 0
          if w < 9
            ret w
          end
        end
      end
    end
    p = e + 1
  end
  ret 0
endfn

; the plan for kind k in the folder p: string MDA_PLAN1 + k - 1 is "Branch:task;task|Branch:task"
fn mda_plan p:i64 k:i64
  b = static MDA_L
  a = static ATB
  n = atext(AT_MDA_PLAN1 + k - 1)
  for i 0 n
    b[i] = a[i]
  end
  q = 0
  d = p
  while q < n
    e = q
    while e < n
      c = b[e]
      if c == 58
        break
      end
      if c == 59
        break
      end
      if c == 124
        break
      end
      e += 1
    end
    m = e - q
    s = slice b q m
    c = 0
    if e < n
      c = b[e]
    end
    if c == 58
      d = mda_dir(p, s, VKIND_DIR)
    else
      if d != 0
        mda_todo(d, s)
      end
    end
    q = e + 1
  end
endfn

; a project from the words in the first field: its folder, those words as its first note, and the plan for what it is
fn mda_make win:i64
  f = static MDA_F
  n = as_get(win, MDA_LEN + 1)
  if n == 0
    ret
  end
  r = mda_root(1)
  if r == 0
    mda_say(win, AT_MDA_NOROOM)
    ret
  end
  w = static MDA_S
  b = slice f 128 n
  at = mda_guess(b, n, 1)
  m = n - at
  for i 0 m
    w[i] = b[at + i]
  end
  ; whole words, as many as the name of a folder holds
  if m > 27
    m = 27
    while m > 8
      if w[m] == 32
        break
      end
      m -= 1
    end
  end
  if w[0] >= 97
    if w[0] <= 122
      w[0] = w[0] - 32
    end
  end
  s = slice w 0 m
  p = mda_dir(r, s, VKIND_DIR)
  if p == 0
    mda_say(win, AT_MDA_NOROOM)
    ret
  end
  nt = mda_newnote(p, AT_MDA_ABOUT, b)
  k = as_get(win, MDA_KIND)
  if k != 0
    mda_plan(p, k)
  end
  as_set(win, MDA_LEN + 1, 0)
  as_set(win, MDA_KIND, 0)
  as_set(win, MDA_CHOSE, 0)
  mda_enter(win, p)
endfn

; a note with the words s in folder d, its name string k; the file, or 0
fn mda_newnote d:i64 k:i64 s:buf -> i64
  a = static ATB
  t = static MDA_T0
  n = atext(k)
  ; the number for a second one goes before the end of the name
  e = n - 4
  for i 0 n
    t[i] = a[i]
  end
  nm = static MDA_N
  f = 0
  for j 1 100
    for i 0 e
      nm[i] = t[i]
    end
    p = e
    if j > 1
      nm[p] = 32
      p = uw_utoa(nm, p + 1, j)
    end
    for i 0 4
      nm[p + i] = t[e + i]
    end
    p += 4
    q = slice nm 0 p
    if vfs_find(d, q) == 0
      f = vfs_make(d, q, VKIND_FILE)
      break
    end
  end
  if f == 0
    ret 0
  end
  m = len(s)
  for i 0 m
    t[i] = s[i]
  end
  t[m] = 10
  m += 1
  q = slice t 0 m
  afs_write(f, 0, q, m)
  ret f
endfn

; folder d becomes a project where it lies: its path is one more line of Projects/Folders.txt
fn mda_link win:i64 d:i64
  r = mda_root(1)
  if r == 0
    mda_say(win, AT_MDA_NOROOM)
    ret
  end
  if vfs_parent(d) != r
    f = evd_make(AT_MDA_LIST, AT_MDA_ROOT, AT_MDA_LISTN, VKIND_FILE)
    b = static MDA_T0
    n = vfs_path(d, b)
    b[n] = 10
    n += 1
    s = slice b 0 n
    z = afs_size(f)
    if afs_write(f, z, s, n) != n
      mda_say(win, AT_MDA_NOROOM)
      ret
    end
  end
  mda_enter(win, d)
endfn

; take a folder off that list; the folder and its files stay
fn mda_unlink win:i64 d:i64
  f = evd_path(AT_MDA_LIST)
  b = static MDA_T0
  n = evd_load(f, b, 8000)
  p = 0
  q = 0
  while p < n
    e = evd_eol(b, n, p)
    m = e - p
    s = slice b p m
    keep = 1
    if m > 1
      if afs_resolve(1, s) == d
        keep = 0
      end
    end
    if keep != 0
      z = imin(e + 1, n)
      for i p z
        b[q] = b[i]
        q += 1
      end
    end
    p = e + 1
  end
  evd_save(f, b, q)
endfn
