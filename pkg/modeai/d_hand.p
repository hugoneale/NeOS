; presses, keys and time
fn mda_init win:i64
  for k 0 64
    as_set(win, k, 0)
  end
  for i 0 MDA_NP
    mda_ps(i, 8, 0)
  end
  for k 0 8
    mda_gs(k, 0)
  end
  as_set(win, MDA_T, 100)
  as_set(win, MDA_FOC, 1)
endfn
fn mda_leave win:i64
  mda_nopix(win)
endfn

; open the project in folder d
fn mda_enter win:i64 d:i64
  if d != as_get(win, MDA_PROJ)
    as_set(win, MDA_ANS, 0)
    as_set(win, MDA_SHOW, 0)
  end
  as_set(win, MDA_PROJ, d)
  as_set(win, MDA_PICK, 0)
  mda_go(win, 1)
endfn
; page v
fn mda_go win:i64 v:i64
  mda_nopix(win)
  as_set(win, MDA_VIEW, v)
  as_set(win, MDA_TOP, 0)
  as_set(win, MDA_SEL, 0)
  as_set(win, MDA_T, 100)
  as_set(win, MDA_NOTE, 0)
  k = 2
  if v == 0
    k = 1
  end
  if v == 3
    k = 3
  end
  as_set(win, MDA_FOC, k)
  mda_fresh(win)
endfn
fn mda_desk ino:i64 a:i64
  ; the app opens on the desktop, and there one goes with it
  app_open_file(a, ino)
  mds_leave()
endfn
; what is typed in field k
fn mda_typed win:i64 k:i64 -> i64
  ret as_get(win, MDA_LEN + k)
endfn

; field 2 as a task of the branch that is open, or of the project
fn mda_addtask win:i64 k:i64
  n = mda_typed(win, k)
  if n == 0
    ret
  end
  f = static MDA_F
  a = k * 128
  s = slice f a n
  d = as_get(win, MDA_PROJ)
  if as_get(win, MDA_VIEW) == 3
    d = mda_b(as_get(win, MDA_BR), 0)
  end
  if mda_todo(d, s) != 0
    as_set(win, MDA_LEN + k, 0)
    mda_say(win, AT_MDA_ADDED)
  else
    mda_say(win, AT_MDA_NOROOM)
  end
  mda_fresh(win)
endfn
fn mda_send win:i64
  n = mda_typed(win, 2)
  if n == 0
    ret
  end
  if as_get(win, MDA_WAIT) != 0
    ret
  end
  c = as_get(win, MDA_CHAT)
  if ch_is(c) == 0
    c = ch_new(0)
    as_set(win, MDA_CHAT, c)
  end
  if c == 0
    mda_say(win, AT_MDA_NOROOM)
    ret
  end
  f = static MDA_F
  s = slice f 256 n
  r = ch_send(c, s)
  if r == 3
    mda_say(win, AT_MDA_BUSY)
    ret
  end
  as_set(win, MDA_LEN + 2, 0)
  as_set(win, MDA_ANS, 0)
  as_set(win, MDA_WAIT, 1)
  if r == 0
    mda_heard(win)
  end
endfn
; the last answer in the conversation: everything after the user's last words
fn mda_heard win:i64
  b = static MDA_T0
  t = slice b 0 8192
  n = ch_text(as_get(win, MDA_CHAT), t)
  at = 0
  p = 0
  while p < n
    if b[p] == 62
      at = evd_eol(b, n, p) + 1
    end
    p = evd_eol(b, n, p) + 1
  end
  a = static MDA_A
  m = 0
  bol = 1
  while at < n
    c = b[at]
    skip = 0
    if bol != 0
      ; "< " before an answer, two blanks before its further lines
      if at + 1 < n
        if b[at + 1] == 32
          if c == 60
            skip = 2
          end
          if c == 32
            skip = 2
          end
        end
      end
    end
    bol = 0
    if skip != 0
      at += 2
    else
      if m < 4000
        a[m] = c
        m += 1
      end
      if c == 10
        bol = 1
      end
      at += 1
    end
  end
  while m > 0
    if a[m - 1] > 32
      break
    end
    m -= 1
  end
  as_set(win, MDA_ANS, m)
  as_set(win, MDA_WAIT, 0)
endfn
fn mda_keep win:i64
  d = as_get(win, MDA_PROJ)
  if as_get(win, MDA_VIEW) == 3
    d = mda_b(as_get(win, MDA_BR), 0)
  end
  a = static MDA_A
  n = as_get(win, MDA_ANS)
  s = slice a 0 n
  if mda_newnote(d, AT_MDA_NEWTXT, s) != 0
    as_set(win, MDA_ANS, 0)
    mda_say(win, AT_MDA_KEPT)
  else
    mda_say(win, AT_MDA_NOROOM)
  end
  mda_fresh(win)
endfn
fn mda_newbr win:i64
  n = mda_typed(win, 4)
  as_set(win, MDA_FOC, 2)
  if n == 0
    ret
  end
  f = static MDA_F
  s = slice f 512 n
  if mda_dir(as_get(win, MDA_PROJ), s, VKIND_DIR) == 0
    mda_say(win, AT_MDA_NOROOM)
  end
  as_set(win, MDA_LEN + 4, 0)
  mda_fresh(win)
endfn

fn mda_click win:i64 hit:i64 x:i64 y:i64
  v = as_get(win, MDA_VIEW)
  if hit < 50
    mda_press(win, hit, x, v)
    ret
  end
  if hit >= MDA_H_OPEN
    i = hit - MDA_H_OPEN
    if i < mda_g(2)
      f = mda_i(i, 1)
      mda_desk(f, file_app(f))
    end
    ret
  end
  if hit >= MDA_H_TASK
    i = hit - MDA_H_TASK
    if i < mda_g(2)
      mda_tick_off(win, i)
    end
    ret
  end
  if hit >= MDA_H_LEAF
    i = hit - MDA_H_LEAF + 1
    if as_get(win, MDA_SEL) == i
      i = 0
    end
    as_set(win, MDA_SEL, i)
    ret
  end
  if hit >= 200
    as_set(win, MDA_NOTE, hit - 200)
    ret
  end
  if hit >= 140
    l = static MDA_L
    n = mda_subs(as_get(win, MDA_PICK))
    i = hit - 140 + as_get(win, MDA_PTOP)
    if i < n
      as_set(win, MDA_PICK, l.u64[i])
      as_set(win, MDA_PTOP, 0)
    end
    ret
  end
  if hit >= 100
    i = hit - 100
    if i < mda_g(0)
      mda_enter(win, mda_p(i, 0))
    end
    ret
  end
  if hit >= 60
    as_set(win, MDA_BR, hit - 60)
    mda_go(win, 3)
  end
endfn
fn mda_press win:i64 hit:i64 x:i64 v:i64
  if hit == 0
    as_set(win, MDA_SEL, 0)
  end
  if hit == 1
    as_set(win, MDA_PICK, 0)
    mda_go(win, 0)
  end
  if hit == 2
    as_set(win, MDA_PICK, 0)
    mda_go(win, 1)
  end
  if hit == 3
    agx_pause_all(mda_awake())
  end
  if hit == 4
    mds_leave()
  end
  if hit == 5
    mda_make(win)
  end
  if hit >= 6
    if hit <= 9
      k = hit - 5
      if as_get(win, MDA_KIND) == k
        k = 0
      end
      as_set(win, MDA_KIND, k)
      as_set(win, MDA_CHOSE, 1)
      as_set(win, MDA_FOC, 1)
    end
  end
  if hit == 10
    as_set(win, MDA_FOC, 1)
  end
  if hit == 11
    as_set(win, MDA_PICK, evd_path(AT_P_HOME))
    as_set(win, MDA_PTOP, 0)
  end
  if hit == 12
    as_set(win, MDA_PICK, vfs_parent(as_get(win, MDA_PICK)))
    as_set(win, MDA_PTOP, 0)
  end
  if hit == 13
    mda_link(win, as_get(win, MDA_PICK))
  end
  if hit == 14
    as_set(win, MDA_PICK, 0)
  end
  if hit >= 20
    mda_press2(win, hit, x, v)
  end
endfn
fn mda_press2 win:i64 hit:i64 x:i64 v:i64
  if hit == 20
    mda_go(win, 1)
  end
  if hit == 21
    mda_go(win, 2)
  end
  if hit == 22
    s = static MDA_SX
    as_set(win, MDA_T, slider_val(s.u64[0], s.u64[1], x))
    as_set(win, MDA_SEL, 0)
  end
  if hit == 23
    as_set(win, MDA_FOC, 2)
  end
  if hit == 24
    mda_send(win)
  end
  if hit == 25
    mda_addtask(win, 2)
  end
  if hit == 26
    mda_keep(win)
  end
  if hit == 27
    as_set(win, MDA_ANS, 0)
  end
  if hit == 28
    agx_approve(1)
  end
  if hit == 29
    agx_approve(0)
  end
  if hit >= 30
    if hit < 34
      as_set(win, MDA_SHOW, hit - 30)
      as_set(win, MDA_SEL, 0)
    end
  end
  if hit == 35
    as_set(win, MDA_FOC, 4)
  end
  if hit == 37
    mda_newbr(win)
  end
  if hit == 38
    d = as_get(win, MDA_PROJ)
    if v == 3
      d = mda_b(as_get(win, MDA_BR), 0)
    end
    mda_desk(d, A_FILES)
  end
  if hit == 39
    mda_unlink(win, as_get(win, MDA_PROJ))
    as_set(win, MDA_PROJ, 0)
    mda_go(win, 0)
  end
  if hit == 40
    mda_go(win, 1)
  end
  if hit >= 41
    mda_press3(win, hit)
  end
endfn
fn mda_press3 win:i64 hit:i64
  b = as_get(win, MDA_BR)
  if hit == 41
    a = static MDA_A
    s = slice a 0 0
    f = mda_newnote(mda_b(b, 0), AT_MDA_NEWTXT, s)
    if f == 0
      mda_say(win, AT_MDA_NOROOM)
    else
      mda_desk(f, file_app(f))
    end
  end
  if hit == 42
    i = mda_thenote(win, b)
    if i >= 0
      f = mda_i(i, 1)
      mda_desk(f, file_app(f))
    end
  end
  if hit == 43
    as_set(win, MDA_FOC, 3)
  end
  if hit == 44
    mda_addtask(win, 3)
  end
  i = as_get(win, MDA_SEL) - 1
  if i >= 0
    if hit == 45
      f = mda_i(i, 1)
      mda_desk(f, file_app(f))
    end
    if hit == 46
      mda_tick_off(win, i)
    end
    if hit == 48
      as_set(win, MDA_SEL, 0)
    end
  end
endfn

fn mda_key win:i64 c:i64 mods:i64
  k = as_get(win, MDA_FOC)
  v = as_get(win, MDA_VIEW)
  if c == 212
    mda_wheel(win, 0 - imax(mods, 1))
    ret
  end
  if c == 213
    mda_wheel(win, imax(mods, 1))
    ret
  end
  if c == 27
    mda_back(win, v)
    ret
  end
  ; Enter is 10 from a keyboard and 13 from the simulator's script
  if c == 10
    c = 13
  end
  if as_get(win, MDA_PICK) != 0
    if c == 13
      mda_press(win, 13, 0, v)
    end
    if c == 8
      if as_get(win, MDA_PICK) != evd_path(AT_P_HOME)
        mda_press(win, 12, 0, v)
      end
    end
    ret
  end
  if c == 13
    if k == 1
      mda_make(win)
    end
    if k == 2
      mda_send(win)
    end
    if k == 3
      mda_addtask(win, 3)
    end
    if k == 4
      mda_newbr(win)
    end
    ret
  end
  if k == 0
    ret
  end
  if mods & 3 != 0
    ret
  end
  f = static MDA_F
  a = k * 128
  b = slice f a 128
  n = as_get(win, MDA_LEN + k)
  cap = MDA_CAP
  if k == 4
    cap = 26
  end
  n = ln_edit(b, n, cap, c)
  as_set(win, MDA_LEN + k, n)
  if k == 1
    if as_get(win, MDA_CHOSE) == 0
      as_set(win, MDA_KIND, mda_guess(b, n, 0))
    end
    if n == 0
      as_set(win, MDA_CHOSE, 0)
    end
  end
endfn
; Esc: one step back
fn mda_back win:i64 v:i64
  if as_get(win, MDA_PICK) != 0
    as_set(win, MDA_PICK, 0)
    ret
  end
  if as_get(win, MDA_FOC) == 4
    as_set(win, MDA_FOC, 2)
    ret
  end
  if as_get(win, MDA_ANS) != 0
    as_set(win, MDA_ANS, 0)
    ret
  end
  if as_get(win, MDA_SEL) != 0
    as_set(win, MDA_SEL, 0)
    ret
  end
  if v == 3
    mda_go(win, 1)
    ret
  end
  if v != 0
    mda_go(win, 0)
  end
endfn
fn mda_wheel win:i64 d:i64
  k = MDA_TOP
  if as_get(win, MDA_PICK) != 0
    k = MDA_PTOP
  end
  if as_get(win, MDA_VIEW) == 1
    as_set(win, MDA_T, clamp(as_get(win, MDA_T) + d * 4, 0, 100))
    ret
  end
  as_set(win, k, imax(as_get(win, k) + d, 0))
endfn

fn mda_tick win:i64
  ; messages that come now belong to the project that is open (shell/notepop.p)
  mds_bare(as_get(win, MDA_PROJ))
  t = as_get(win, MDA_MSGT)
  if t > 0
    as_set(win, MDA_MSGT, t - 1)
    if t == 1
      as_set(win, MDA_MSG, 0)
    end
  end
  if as_get(win, MDA_WAIT) != 0
    if ch_busy() == 0
      mda_heard(win)
    end
  end
  if mda_sig() != as_get(win, MDA_SIG)
    mda_fresh(win)
  end
endfn
