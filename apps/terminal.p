; apps/terminal.p: Terminal with neosh. A real command line over the vfs_* interface: ls, cd, cat, echo > file, mkdir,
; touch, rm, cp, mv, tree, ps, open, edit, view, calc, history, lock... Up/Down recall history, Tab completes a name,
; Left/Right scroll the output. Several terminals can be open at once (Super+T tiles them), each with its own state.
const T_CWD 0
const T_ILEN 1
const T_CNT 2
const T_SCR 3
const T_HN 4
const T_HSEL 5
; 1 while this Terminal waits for the compiler (shell/pcrun.p), and for the transfer drive (shell/xfer.p)
const T_PC 6
const T_XF 7
const TCOLS 100
const TROWS 120
const TERM_STRIDE 104
static TLINES 199680
static THIST 24576
static ATIN 2048
; word 0 how many, then start and length of each: a line of 128 characters has at most 64 words
static TARGS 1056
static TOUT 256
static TNAME 64
static TONE 8
static TTREE 393216
static ATP 32
static TPCO 512
const TA_N 0
const TA_REDIR 130

fn term_init win:i64
  for k 0 8
    as_set(win, k, 0)
  end
  as_set(win, T_CWD, files_path(AT_P_HOME))
  as_set(win, T_HSEL, 0 - 1)
  term_say(win, AT_TERM_WELCOME, 3)
endfn

fn term_say win:i64 k:i64 attr:i64
  b = static ATB
  n = atext(k)
  s = slice b 0 n
  term_print(win, s, attr)
endfn

; append s as one or more lines (newlines and the 100-column edge split it)
; letters that fit in a line of this window
fn term_cols win:i64 -> i64
  ; window 0 is nobody's: what the desktop prints there for the Terminal's program (shell/deskcalls.p) is broken into lines by
  ; that program, for the width of its own window
  if win == 0
    ret TCOLS
  end
  ch = static TONE
  ch[0] = 77
  one = slice ch 0 1
  n = (wget(win, W_W) - 44) / imax(dtw(F_MONO, one), 1)
  ret imax(imin(n, TCOLS), 20)
endfn

fn term_print win:i64 s:buf attr:i64
  cols = term_cols(win)
  n = len(s)
  l = static TLINES
  i = 0
  loop
    j = i
    while j < n
      if s[j] == 10
        break
      end
      if j - i >= cols
        break
      end
      j += 1
    end
    cnt = as_get(win, T_CNT)
    base = (win * TROWS + cnt % TROWS) * TERM_STRIDE
    l[base] = attr
    l[base + 1] = j - i
    for k 0 TCOLS
      if k < j - i
        l[base + 2 + k] = s[i + k]
      end
    end
    as_set(win, T_CNT, cnt + 1)
    i = j
    if i < n
      if s[i] == 10
        i += 1
      end
    end
    if i >= n
      break
    end
  end
endfn

; message key + text: "prefix" then the argument, printed as an error line
fn term_msg win:i64 k:i64 a:buf attr:i64
  o = static TOUT
  b = static ATB
  n = atext(k)
  for i 0 n
    o[i] = b[i]
  end
  m = len(a)
  if n + m > 200
    m = 200 - n
  end
  for i 0 m
    o[n + i] = a[i]
  end
  _so = 0
  _sl = n + m
  s = slice o _so _sl
  term_print(win, s, attr)
endfn

; ---------------------------------------------------------------- parsing
fn term_parse win:i64
  t = static TARGS
  in = static ATIN
  n = as_get(win, T_ILEN)
  base = win * 128
  argc = 0
  i = 0
  t.u64[TA_REDIR] = 0
  while i < n
    while i < n
      if in[base + i] != 32
        break
      end
      i += 1
    end
    if i >= n
      break
    end
    st = i
    while i < n
      if in[base + i] == 32
        break
      end
      i += 1
    end
    if argc < 64
      t.u64[1 + argc * 2] = base + st
      t.u64[2 + argc * 2] = i - st
      argc += 1
    end
  end
  t.u64[TA_N] = argc
endfn

fn targ_s k:i64 -> i64
  t = static TARGS
  ret t.u64[1 + k * 2]
endfn

fn targ_l k:i64 -> i64
  t = static TARGS
  ret t.u64[2 + k * 2]
endfn

fn is_cmd k:i64 -> i64
  in = static ATIN
  b = static ATB
  n = atext(k)
  tl = targ_l(0)
  if tl != n
    ret 0
  end
  st = targ_s(0)
  for i 0 n
    if in[st + i] != b[i]
      ret 0
    end
  end
  ret 1
endfn

; inode for token k relative to the cwd
fn targ_ino win:i64 k:i64 -> i64
  in = static ATIN
  _so = targ_s(k)
  _sl = targ_l(k)
  s = slice in _so _sl
  ret afs_resolve(as_get(win, T_CWD), s)
endfn

; ---------------------------------------------------------------- commands
fn term_ls win:i64 long:i64 dir:i64
  l = static TTREE
  s = slice l 0 65536
  n = vfs_list(dir, s)
  o = static TOUT
  nm = static TNAME
  col = 0
  for i 0 n
    ino = l.u64[i]
    k = vfs_name(ino, nm)
    d = 0
    if vfs_kind(ino) == VKIND_DIR
      d = 1
    end
    if long != 0
      o[0] = 45
      if d != 0
        o[0] = 100
      end
      o[1] = 32
      o[2] = 32
      p = 3
      sz = afs_size(ino)
      sp = uw_utoa(o, p, sz)
      while sp < 12
        o[sp] = 32
        sp += 1
      end
      for q 0 k
        o[sp + q] = nm[q]
      end
      sp += k
      if d != 0
        o[sp] = 47
        sp += 1
      end
      ls2 = slice o 0 sp
      term_print(win, ls2, 0)
    else
      if col + k + 3 > TCOLS
        ls3 = slice o 0 col
        term_print(win, ls3, 0)
        col = 0
      end
      for q 0 k
        o[col + q] = nm[q]
      end
      col += k
      if d != 0
        o[col] = 47
        col += 1
      end
      o[col] = 32
      o[col + 1] = 32
      col += 2
    end
  end
  if long == 0
    if col > 0
      ls4 = slice o 0 col
      term_print(win, ls4, 0)
    end
  end
endfn

fn term_tree win:i64 dir:i64 depth:i64
  if depth > 4
    ret
  end
  l = static TTREE
  _so = depth * VMAXINO * 8
  _sl = 65536
  s = slice l _so _sl
  n = vfs_list(dir, s)
  o = static TOUT
  nm = static TNAME
  for i 0 n
    ino = l.u64[depth * VMAXINO + i]
    _fe = depth * 2
    for q 0 _fe
      o[q] = 32
    end
    p = depth * 2
    o[p] = 124
    o[p + 1] = 45
    p += 2
    k = vfs_name(ino, nm)
    for q 0 k
      o[p + q] = nm[q]
    end
    p += k
    if vfs_kind(ino) == VKIND_DIR
      o[p] = 47
      p += 1
    end
    ts = slice o 0 p
    term_print(win, ts, 0)
    if vfs_kind(ino) == VKIND_DIR
      term_tree(win, ino, depth + 1)
    end
  end
endfn

; what cat shows of a file: its first 4000 bytes
static TCAT 4096
fn term_cat win:i64 ino:i64
  if vfs_kind(ino) == VKIND_DIR
    ret
  end
  sz = afs_size(ino)
  if sz > 4000
    sz = 4000
  end
  e = static TCAT
  s = slice e 0 sz
  n = afs_read(ino, 0, s, sz)
  t = slice e 0 n
  term_print(win, t, 0)
endfn

; echo: tokens 1.. joined by spaces, optionally "> file" or ">> file"
fn term_echo win:i64
  argc = static TARGS
  n = argc.u64[TA_N]
  in = static ATIN
  o = static TOUT
  p = 0
  red = 0
  for k 1 n
    s = targ_s(k)
    l = targ_l(k)
    if l == 1
      if in[s] == 62
        red = k
        break
      end
    end
    if l == 2
      if in[s] == 62
        if in[s + 1] == 62
          red = k
          break
        end
      end
    end
    if p + l + 1 < 250
      if k > 1
        o[p] = 32
        p += 1
      end
      for q 0 l
        o[p + q] = in[s + q]
      end
      p += l
    end
  end
  txt = slice o 0 p
  if red == 0
    term_print(win, txt, 0)
    ret
  end
  if red + 1 >= n
    term_say(win, AT_TERM_USAGE, 2)
    ret
  end
  append = 0
  if targ_l(red) == 2
    append = 1
  end
  dir = as_get(win, T_CWD)
  fs = targ_s(red + 1)
  fl = targ_l(red + 1)
  fname = slice in fs fl
  ino = afs_resolve(dir, fname)
  if ino == 0
    ; a path: the new file goes into the folder before the last '/', under the name after it
    ls = 0 - 1
    for q 0 fl
      if fname[q] == 47
        ls = q
      end
    end
    mdir = dir
    ms = 0
    ml = fl
    if ls >= 0
      pp = slice fname 0 ls
      if ls == 0
        mdir = 1
      else
        mdir = afs_resolve(dir, pp)
      end
      ms = ls + 1
      ml = fl - ms
    end
    mname = slice fname ms ml
    if mdir != 0
      ino = vfs_make(mdir, mname, VKIND_FILE)
    end
  end
  if ino == 0
    term_msg(win, AT_TERM_NOFILE, fname, 2)
    ret
  end
  if files_writable(ino) == 0
    term_msg(win, AT_TERM_RO, fname, 2)
    ret
  end
  if append == 0
    vfs_trunc(ino, 0)
    afs_write(ino, 0, txt, p)
  else
    sz = afs_size(ino)
    afs_write(ino, sz, txt, p)
    o[0] = 10
    nl = slice o 0 1
    afs_write(ino, sz + p, nl, 1)
  end
endfn

; chat <who> <words>: goes on with the newest conversation with them, and shows the answer
fn term_chat win:i64
  in = static ATIN
  t = static TARGS
  if t.u64[TA_N] < 3
    term_say(win, AT_CH_USAGE, 2)
    ret
  end
  a = targ_s(1)
  al = targ_l(1)
  nm = static TNAME
  who = 0 - 1
  for w 0 ch_whos()
    n = ch_who_name(w, nm)
    if n == al
      same = 1
      for k 0 n
        if ch_low(nm[k]) != ch_low(in[a + k])
          same = 0
        end
      end
      if same != 0
        who = w
      end
    end
  end
  if who < 0
    term_say(win, AT_CH_USAGE, 2)
    ret
  end
  f = 0
  for i 0 ch_count()
    g = ch_file(i)
    if ch_who(g) == who
      f = g
    end
  end
  if f == 0
    f = ch_new(who)
  end
  if f == 0
    term_say(win, AT_CH_USAGE, 2)
    ret
  end
  a = targ_s(2)
  m = as_get(win, T_ILEN) - (a - win * 128)
  s = slice in a m
  r = ch_send(f, s)
  if r == 1
    term_say(win, AT_CH_LATER, 3)
    ret
  end
  if r == 3
    term_say(win, AT_CH_LATER, 2)
    ret
  end
  ; the last answer of the file
  o = static CHR
  sz = afs_size(f)
  from = imax(sz - 1500, 0)
  g = afs_read(f, from, o, 1500)
  p = g - 1
  while p > 0
    if o[p] == 60
      if o[p - 1] == 10
        break
      end
    end
    p -= 1
  end
  p = imin(p + 2, g)
  m = g - p
  s = slice o p m
  term_print(win, s, 0)
endfn

; devices: other machines with NeOS (apps/link.p). TDO collects a line
static TDO 256
fn tdo_key p:i64 k:i64 -> i64
  o = static TDO
  b = static ATB
  n = atext(k)
  for i 0 n
    if p + i < 250
      o[p + i] = b[i]
    end
  end
  ret p + n
endfn

fn tdo_say win:i64 p:i64 attr:i64
  o = static TDO
  s = slice o 0 p
  term_print(win, s, attr)
endfn

fn term_dv_list win:i64
  o = static TDO
  nm = static TNAME
  p = tdo_key(0, AT_DV_ME)
  n = dv_me(nm)
  for i 0 n
    o[p + i] = nm[i]
  end
  tdo_say(win, p + n, 0)
  st = dv_state()
  if st != 0
    p = tdo_key(0, AT_DV_S0 + st)
    if st == DV_COMPARE
      c = dv_code()
      for i 0 6
        o[p + 5 - i] = 48 + c % 10
        c = c / 10
      end
      p += 6
    end
    if st == DV_FAILED
      p = tdo_key(p, AT_DV_W1 + dv_why() - 1)
    end
    a = 3
    if st == DV_FAILED
      a = 2
    end
    tdo_say(win, p, a)
    if st == DV_LOOKING
      for i 0 dv_found()
        o[0] = 32
        o[1] = 32
        o[2] = 49 + i
        o[3] = 32
        n = dv_found_name(i, nm)
        for k 0 n
          o[4 + k] = nm[k]
        end
        tdo_say(win, 4 + n, 0)
      end
    end
  end
  if dv_count() == 0
    if st == 0
      term_say(win, AT_DV_NONE, 0)
    end
  end
  for i 0 dv_count()
    r = dv_at(i)
    o[0] = 49 + i
    o[1] = 32
    n = dv_name(r, nm)
    for k 0 n
      o[2 + k] = nm[k]
    end
    p = n + 2
    o[p] = 58
    o[p + 1] = 32
    p += 2
    if dv_get(r, DV_ONLINE) != 0
      p = tdo_key(p, AT_DV_ON)
      p = uw_utoa(o, p, dv_get(r, DV_LOAD))
      p = tdo_key(p, AT_DV_MEM)
      p = uw_utoa(o, p, dv_get(r, DV_RAMUSED))
      p = tdo_key(p, AT_DV_MIB)
      p = uw_utoa(o, p, dv_get(r, DV_RAM))
    else
      p = tdo_key(p, AT_DV_AWAY)
    end
    if dv_get(r, DV_ALLOWED) != 0
      p = tdo_key(p, AT_DV_MAYASK)
    end
    if dv_get(r, DV_SHARED) != 0
      p = tdo_key(p, AT_DV_SH1 + clamp(dv_share_state(r), 1, 3) - 1)
    end
    tdo_say(win, p, 0)
    if dv_offer() == r + 1
      n = dv_name(r, nm)
      for k 0 n
        o[k] = nm[k]
      end
      o[n] = 32
      p = tdo_key(n + 1, AT_DV_OFFER)
      tdo_say(win, p, 3)
    end
  end
  ; what is shared, when it is with anyone
  any = 0
  for i 0 dv_count()
    if dv_get(dv_at(i), DV_SHARED) != 0
      any = 1
    end
  end
  if any != 0
    p = tdo_key(0, AT_DV_SHN)
    p = uw_utoa(o, p, dv_shared(1))
    if dv_shared(2) != 0
      p = tdo_key(p, AT_DV_SHW)
      p = uw_utoa(o, p, dv_shared(2))
    end
    if dv_shared(3) != 0
      p = tdo_key(p, AT_DV_SHK)
      p = uw_utoa(o, p, dv_shared(3))
    end
    tdo_say(win, p, 0)
    w = dv_shared(4)
    if w & SHR_P_SAVE != 0
      term_say(win, AT_DV_SHP1, 2)
    end
    if w & SHR_P_ROOM != 0
      term_say(win, AT_DV_SHP2, 2)
    end
    if w & SHR_P_BIG != 0
      term_say(win, AT_DV_SHP4, 3)
    end
    if w & SHR_P_MANY != 0
      term_say(win, AT_DV_SHP8, 3)
    end
  end
endfn

fn term_devices win:i64
  if dv_ready() == 0
    term_say(win, AT_DV_OFF, 2)
    ret
  end
  in = static ATIN
  b = static ATB
  t = static TARGS
  argc = t.u64[TA_N]
  if argc < 2
    term_dv_list(win)
    ret
  end
  a = targ_s(1)
  al = targ_l(1)
  c = slice in a al
  op = 0 - 1
  for k 0 13
    n = atext(AT_DV_C_SHOW + k)
    if uw_eq(b, n, c, al) != 0
      op = k
    end
  end
  if op < 0
    term_say(win, AT_DV_USAGE, 3)
    ret
  end
  ; the number after pair, send, look, allow and forget; the list counts from 1
  num = 0 - 1
  if argc > 2
    a = targ_s(2)
    if targ_l(2) == 1
      num = in[a] - 49
    end
  end
  r = dv_at(num)
  ok = 0
  if op == 0
    ok = dv_show()
  end
  if op == 1
    ok = dv_look()
  end
  if op == 2
    if num >= 0
      ok = dv_pair(num)
    end
  end
  if op == 3
    ok = dv_answer(1)
  end
  if op == 4
    ok = dv_answer(0)
    if ok == 0
      ok = dv_stop()
    end
  end
  if op == 5
    if argc > 3
      a = targ_s(3)
      m = as_get(win, T_ILEN) - (a - win * 128)
      s = slice in a m
      ok = dv_send(r, s)
    end
  end
  if op == 6
    ok = dv_send_look(r)
  end
  if op == 7
    ok = dv_take(1)
  end
  if op == 8
    on = 1
    if dv_get(r, DV_ALLOWED) != 0
      on = 0
    end
    ok = dv_allow(r, on)
  end
  if op == 9
    ok = dv_forget(r)
  end
  if op == 10
    if argc > 2
      a = targ_s(2)
      m = as_get(win, T_ILEN) - (a - win * 128)
      s = slice in a m
      ok = dv_rename(s)
    end
  end
  if op == 11
    on = 1
    if dv_get(r, DV_SHARED) != 0
      on = 0
    end
    ok = dv_share(r, on)
  end
  if op == 12
    ok = dv_revoke(r)
    if ok != 0
      term_say(win, AT_DV_REVOKED, 0)
      ret
    end
  end
  if ok == 0
    term_say(win, AT_DV_FULL, 2)
  else
    if op < 4
      term_say(win, AT_DV_LATER, 0)
    else
      term_say(win, AT_DV_OK, 0)
    end
  end
endfn

; look: the interface as numbers (apps/look.p)
fn term_look win:i64
  in = static ATIN
  t = static TARGS
  if t.u64[TA_N] < 2
    lk_begin()
    n = lk_text()
    l = static LKT
    s = slice l 0 n
    term_print(win, s, 0)
    term_say(win, AT_LK_HELP, 3)
    ret
  end
  _so = targ_s(1)
  _sl = targ_l(1)
  s = slice in _so _sl
  b = static ATB
  k = lk_find(s)
  bad = 0
  if k >= 0
    if t.u64[TA_N] < 3
      term_say(win, AT_TERM_USAGE, 2)
      ret
    end
    vo = targ_s(2)
    vl = targ_l(2)
    v = slice in vo vl
    lk_begin()
    if lk_put(k, lk_num(v)) == 0
      term_msg(win, AT_LK_BAD, v, 2)
      ret
    end
    bad = lk_go()
  else
    n = atext(AT_FILE_W)
    if uw_eq(b, n, s, _sl) != 0
      e = lk_from_file()
      if e != 0
        num = static TNAME
        n = uw_itoa(num, 0, e)
        m = slice num 0 n
        term_msg(win, AT_LK_LINE, m, 2)
        ret
      end
      bad = lk_go()
    else
      ; the whole line: "look windows xp", "look undo"
      from = targ_s(0)
      m = as_get(win, T_ILEN) - (from - win * 128)
      r = 0
      n = atext(AT_T_KEEP)
      if uw_eq(b, n, s, _sl) != 0
        r = 2
        if lk_keep() == 0
          r = 4
        end
      end
      n = atext(AT_T_UNDO)
      if uw_eq(b, n, s, _sl) != 0
        r = 3
        if lk_undo() == 0
          r = 4
        end
      end
      if r == 0
        w = slice in from m
        r = lk_say(w)
      end
      if r == 0
        term_say(win, AT_LK_HELP, 2)
        ret
      end
      if r > 1
        term_say(win, AT_LK_TRY + r - 1, 3)
        ret
      end
    end
  end
  if bad != 0
    n = atext(AT_LK_T0 + bad - 1)
    num = static TNAME
    for i 0 n
      num[i] = b[i]
    end
    m = slice num 0 n
    term_msg(win, AT_LK_READ, m, 2)
    ret
  end
  term_say(win, AT_LK_TRY, 3)
endfn

; the first app whose name holds the word s, or -1
fn term_app s:buf -> i64
  nm = static TNAME
  for a 1 NAPPS
    n = app_name(a, nm)
    ; a number no app has gives no name
    if n * uw_find(nm, n, s, len(s)) != 0
      ret a
    end
  end
  ret 0 - 1
endfn

fn term_open win:i64
  in = static ATIN
  if targ_l(1) == 0
    ret
  end
  _so = targ_s(1)
  _sl = targ_l(1)
  s = slice in _so _sl
  found = term_app(s)
  if found < 0
    term_msg(win, AT_TERM_NOAPP, s, 2)
    ret
  end
  launch(found)
  term_msg(win, AT_TERM_OPENED, s, 3)
endfn

; `fetch <address>` asks the system for a page over HTTPS: the network thread does the work (boot/web.p) and checks the server's
; certificate up to a root NeOS carries. `fetch` alone shows what came of it: the status and the start of the page's text.
; The three below are where the Terminal and the system meet over a fetch. The Terminal's program asks the desktop for them
; (prog/desk.txt), so each checks what it is handed.
; the address goes to the system: 1 when it took it
fn web_ask s:buf -> i64
  u = sys_get(SYS_WEB)
  if u == 1
    ret 0
  end
  if u == 2
    ret 0
  end
  n = len(s)
  if n < 1
    ret 0
  end
  if n > 250
    ret 0
  end
  w = static SYSW
  for i 0 n
    w[i] = s[i]
  end
  w.u64[32] = n
  sys_set(SYS_WEB, 1)
  ret 1
endfn

; the number the server answered with
fn web_code -> i64
  w = static SYSW
  ret w.u64[33]
endfn

; the start of the page's text into o; returns how much there is
fn web_text o:buf -> i64
  w = static SYSW
  n = w.u64[35]
  if n < 0
    n = 0
  end
  n = imin(imin(n, 3584), len(o))
  for i 0 n
    o[i] = w[512 + i]
  end
  ret n
endfn

static TWEB 3584
fn term_fetch win:i64 in:buf
  t = static TARGS
  u = sys_get(SYS_WEB)
  if t.u64[TA_N] > 1
    if sys_get(SYS_OK) == 0
      term_say(win, AT_WEB_NONE, 2)
      ret
    end
    if u == 1
      term_say(win, AT_WEB_BUSY, 3)
      ret
    end
    if u == 2
      term_say(win, AT_WEB_BUSY, 3)
      ret
    end
    s0 = targ_s(1)
    n = t.u64[4]
    if n > 250
      term_say(win, AT_WEB_USAGE, 2)
      ret
    end
    a = slice in s0 n
    if web_ask(a) == 0
      term_say(win, AT_WEB_BUSY, 3)
      ret
    end
    term_say(win, AT_WEB_ASK, 3)
    ret
  end
  if u == 0
    term_say(win, AT_WEB_USAGE, 2)
    ret
  end
  if u < 10
    term_say(win, AT_WEB_BUSY, 3)
    ret
  end
  u = u - 10
  if u == 0
    o = static TNAME
    n = uw_utoa(o, 0, web_code())
    s = slice o 0 n
    term_msg(win, AT_WEB_OK, s, 3)
    pg0 = static TWEB
    tl = web_text(pg0)
    if tl > 0
      pg = slice pg0 0 tl
      term_print(win, pg, 0)
    end
    sys_set(SYS_WEB, 0)
    ret
  end
  sys_set(SYS_WEB, 0)
  k = AT_WEB_R5
  if u == 1
    k = AT_WEB_R1
  end
  if u == 2
    k = AT_WEB_R2
  end
  if u == 3
    k = AT_WEB_R3
  end
  if u == 4
    k = AT_WEB_R4
  end
  if u == 6
    k = AT_WEB_R6
  end
  term_say(win, k, 2)
endfn

; the battery and the mains, as the system read them from the PC's ACPI tables (kernel/battery.p)
fn term_battery win:i64
  st = sys_get(SYS_BATST)
  o = static TNAME
  if st & 16 == 0
    term_say(win, AT_BAT_NONE, 2)
  else
    if sys_get(SYS_BATT) >= 0
      n = uw_utoa(o, 0, sys_get(SYS_BATT))
      s = slice o 0 n
      term_msg(win, AT_BAT_PCT, s, 3)
    end
    m = sys_get(SYS_BATMIN)
    k = AT_BAT_IDLE
    if st & 1 != 0
      k = AT_BAT_DISX
      if m >= 0
        k = AT_BAT_DIS
      end
    end
    if st & 2 != 0
      k = AT_BAT_CHGX
      if m >= 0
        k = AT_BAT_CHG
      end
    end
    if m >= 0
      n = uw_utoa(o, 0, m)
      s = slice o 0 n
      term_msg(win, k, s, 3)
    else
      term_say(win, k, 3)
    end
    if st & 4 != 0
      term_say(win, AT_BAT_LOW, 2)
    end
  end
  if st & 8 != 0
    term_say(win, AT_BAT_AC, 3)
  else
    if st & 16 != 0
      term_say(win, AT_BAT_NOAC, 3)
    end
  end
endfn

; the services outside the kernel (kernel/svc.p), as the system reports them. `services crash` ends the network service by a fault of
; its own, `services crash disk` the disk service, `services crash files` the files service, for testing: each has to be back by itself
fn term_services win:i64 in:buf
  t = static TARGS
  if t.u64[TA_N] > 1
    if t.u64[TA_N] > 2
      if in[targ_s(2)] == 100
        sys_set(SYS_SVCKILL, 2)
        term_say(win, AT_SVC_DCRASH, 3)
        ret
      end
      if in[targ_s(2)] == 102
        sys_set(SYS_SVCKILL, 3)
        term_say(win, AT_SVC_FCRASH, 3)
        ret
      end
      if in[targ_s(2)] == 115
        sys_set(SYS_SVCKILL, 4)
        term_say(win, AT_SVC_SCRASH, 3)
        ret
      end
      if in[targ_s(2)] == 117
        sys_set(SYS_SVCKILL, 5)
        term_say(win, AT_SVC_UCRASH, 3)
        ret
      end
    end
    if in[targ_s(1)] == 102
      sys_set(SYS_SVCKILL, 6)
      term_say(win, AT_SVC_FAIL, 3)
      ret
    end
    sys_set(SYS_SVCKILL, 1)
    term_say(win, AT_SVC_CRASH, 3)
    ret
  end
  st = sys_get(SYS_SVCS)
  ds = sys_get(SYS_DSKS)
  fs = (ds >> 8) & 255
  ds = ds & 255
  xs = sys_get(SYS_XSVS)
  ss = xs & 255
  us = (xs >> 8) & 255
  if st + ds + fs + xs == 0
    term_say(win, AT_SVC_NONE, 2)
    ret
  end
  o = static TNAME
  if st != 0
    k = AT_SVC_RUN
    if st != 1
      k = AT_SVC_DOWN
    end
    n = uw_utoa(o, 0, sys_get(SYS_SVCR))
    s = slice o 0 n
    term_msg(win, k, s, 3)
  end
  if ds != 0
    k = AT_SVC_DRUN
    if ds != 1
      k = AT_SVC_DDOWN
    end
    n = uw_utoa(o, 0, sys_get(SYS_DSKR) & 65535)
    s = slice o 0 n
    term_msg(win, k, s, 3)
  end
  if fs != 0
    k = AT_SVC_FRUN
    if fs != 1
      k = AT_SVC_FDOWN
    end
    n = uw_utoa(o, 0, (sys_get(SYS_DSKR) >> 16) & 65535)
    s = slice o 0 n
    term_msg(win, k, s, 3)
  end
  if ss != 0
    k = AT_SVC_SRUN
    if ss != 1
      k = AT_SVC_SDOWN
    end
    n = uw_utoa(o, 0, sys_get(SYS_XSVR) & 65535)
    s = slice o 0 n
    term_msg(win, k, s, 3)
  end
  if us != 0
    k = AT_SVC_URUN
    if us != 1
      k = AT_SVC_UDOWN
    end
    n = uw_utoa(o, 0, (sys_get(SYS_XSVR) >> 16) & 65535)
    s = slice o 0 n
    term_msg(win, k, s, 3)
  end
endfn

; the drive and this PC's TPM (boot/main.p nes_tpm_*): `tpm` says how it stands, `tpm on` ties the drive to this PC and its unchanged
; start, `tpm off` undoes it. Both happen at the next start, when the drive's password is typed
fn term_tpm win:i64
  in = static ATIN
  t = static TARGS
  st = sys_get(SYS_TPM)
  if t.u64[TA_N] > 1
    n = targ_l(1)
    c = 0
    if n > 1
      c = in[targ_s(1) + 1]
    end
    ; o-n, o-f-f
    if c == 110
      free = 0
      if st == 1
        free = 1
      end
      if st == 5
        free = 1
      end
      if free != 0
        if sys_get(SYS_RKEY) == 0
          term_say(win, AT_TPM_RK, 2)
          ret
        end
        sys_set(SYS_TPMGO, 1)
        st = 3
      end
      if st == 4
        sys_set(SYS_TPMGO, 1)
        st = 2
      end
    end
    if c == 102
      if st == 2
        sys_set(SYS_TPMGO, 2)
        st = 4
      else
        if st == 3
          sys_set(SYS_TPMGO, 2)
          st = 1
        end
      end
    end
  end
  term_say(win, AT_TPM_S0 + st, 3)
endfn

; drivers that are modules (kernel/mod.p): loaded when the machine has their device, and taken out and loaded again while the
; system runs. `modules` says how each stands, `modules out` takes one out, `modules in` loads it. Without a name that is the
; network's; `sound` and `usb` name the others
; the line for module i (0 the network's, 1 the sound card's, 2 USB's): 0 loaded, 1 out, 2 no device, 3 going out, 4 going in,
; 5 loaded and it stays (USB's only)
fn mod_text i:i64 what:i64 -> i64
  if i == 1
    if what == 0
      ret AT_MODS_IN
    end
    if what == 1
      ret AT_MODS_OUT
    end
    if what == 2
      ret AT_MODS_NODEV
    end
    if what == 3
      ret AT_MODS_GOOUT
    end
    ret AT_MODS_GOIN
  end
  if i == 2
    if what == 0
      ret AT_MODU_IN
    end
    if what == 1
      ret AT_MODU_OUT
    end
    if what == 2
      ret AT_MODU_NODEV
    end
    if what == 3
      ret AT_MODU_GOOUT
    end
    if what == 5
      ret AT_MODU_HELD
    end
    ret AT_MODU_GOIN
  end
  if what == 0
    ret AT_MOD_IN
  end
  if what == 1
    ret AT_MOD_OUT
  end
  if what == 2
    ret AT_MOD_NODEV
  end
  if what == 3
    ret AT_MOD_GOOUT
  end
  ret AT_MOD_GOIN
endfn

; how module i stands, as a line; 0 when there is no such module
fn mod_line win:i64 i:i64 -> i64
  st = (sys_get(SYS_MODS) >> (i * 4)) & 15
  if st == 0
    ret 0
  end
  k = mod_text(i, 1)
  if st == 2
    k = mod_text(i, 0)
  end
  if st == 3
    k = mod_text(i, 2)
  end
  if st == 4
    k = mod_text(i, 5)
  end
  term_say(win, k, 3)
  ret 1
endfn

fn term_modules win:i64 in:buf
  t = static TARGS
  if t.u64[TA_N] > 1
    i = 0
    if t.u64[TA_N] > 2
      if in[targ_s(2)] == 115
        i = 1
      end
      if in[targ_s(2)] == 117
        i = 2
      end
    end
    st = (sys_get(SYS_MODS) >> (i * 4)) & 15
    ; what is already so, or cannot be, is not asked for: the line below says how it stands instead
    if in[targ_s(1)] == 111
      if st == 2
        sys_set(SYS_MODCMD, 1 + i * 16)
        term_say(win, mod_text(i, 3), 3)
        ret
      end
    else
      if st == 1
        sys_set(SYS_MODCMD, 2 + i * 16)
        term_say(win, mod_text(i, 4), 3)
        ret
      end
    end
    if mod_line(win, i) == 0
      term_say(win, AT_MOD_NONE, 3)
    end
    ret
  end
  n = 0
  for i 0 3
    n += mod_line(win, i)
  end
  if n == 0
    term_say(win, AT_MOD_NONE, 3)
  end
endfn

; the NeOS chime through the sound card, to hear that sound works
fn term_sound win:i64
  if sys_get(SYS_SND) == 0
    term_say(win, AT_SND_NONE, 2)
    ret
  end
  sys_set(SYS_SNDGO, 1)
  term_say(win, AT_SND_PLAY, 3)
endfn

; the open windows as `ps` lists them: here the desktop's own. The Terminal's program fetches them in one request before it lists
; them (prog/terminal.p)
fn tw_load
endfn

fn tw_get i:i64 f:i64 -> i64
  ret wget(i, f)
endfn

; the name of circuit c and its title into TOUT from p on: "repair   Repair after a crash"; the place after it
fn term_circ_line c:i64 p:i64 -> i64
  o = static TOUT
  nm = static TNAME
  n = agc_name(c, nm)
  for q 0 n
    o[p + q] = nm[q]
  end
  p += n
  while p < 12
    o[p] = 32
    p += 1
  end
  o[p] = 32
  p += 1
  n = agc_title(c, nm)
  for q 0 n
    o[p + q] = nm[q]
  end
  ret p + n
endfn

; the state of the job that runs or ran last, as one line: "repair: Waiting for your answer, step 6 of 9"
fn term_circ_status win:i64
  act = agc_active()
  if act == 0
    term_say(win, AT_CI_T_NONE, 2)
    ret
  end
  c = act - 1
  o = static TOUT
  nm = static TNAME
  b = static ATB
  p = agc_name(c, nm)
  for q 0 p
    o[q] = nm[q]
  end
  o[p] = 58
  o[p + 1] = 32
  p += 2
  st = agc_state()
  k = AT_CI_ST_RUN
  if st == 2
    k = AT_CI_ST_USER
  end
  if st == 3
    k = AT_CI_ST_MODEL
  end
  if st == 4
    k = AT_CI_ST_DONE
  end
  if st == 5
    k = AT_CI_ST_STOP
  end
  n = atext(k)
  for q 0 n
    o[p + q] = b[q]
  end
  p += n
  o[p] = 44
  o[p + 1] = 32
  p += 2
  n = atext(AT_CI_T_STEP)
  for q 0 n
    o[p + q] = b[q]
  end
  p += n
  o[p] = 32
  p += 1
  cur = agc_cursor() + 1
  ns = agc_steps(c)
  if cur > ns
    cur = ns
  end
  p = uw_utoa(o, p, cur)
  o[p] = 32
  p += 1
  n = atext(AT_CI_T_OF)
  for q 0 n
    o[p + q] = b[q]
  end
  p += n
  o[p] = 32
  p += 1
  p = uw_utoa(o, p, ns)
  s = slice o 0 p
  term_print(win, s, 3)
  ; the report so far, its last lines
  rb = static TCREP
  rl = agc_report_len()
  off = 0
  if rl > 1500
    off = rl - 1500
  end
  n = agc_report(rb, 1500, off)
  ls = 0
  if off > 0
    ; from the first whole line
    while ls < n
      if rb[ls] == 10
        break
      end
      ls += 1
    end
    ls += 1
  end
  j = ls
  while j < n
    if rb[j] == 10
      ln = j - ls
      if ln > 200
        ln = 200
      end
      if ln > 0
        s = slice rb ls ln
        term_print(win, s, 0)
      end
      ls = j + 1
    end
    j += 1
  end
endfn
static TCREP 1536

; `circuit log`: how the ledger on the drive stands, and the last lines of the usage log
fn term_circ_log win:i64
  o = static TOUT
  b = static ATB
  st = agst_state()
  if st == 2
    term_say(win, AT_CI_T_ASIDE, 2)
  end
  if st == 3
    term_say(win, AT_CI_T_NOTKEPT, 2)
  else
    n = atext(AT_CI_T_KEPT)
    for q 0 n
      o[q] = b[q]
    end
    o[n] = 32
    p = uw_utoa(o, n + 1, agst_kept())
    s = slice o 0 p
    term_print(win, s, 3)
  end
  rb = static TCREP
  n = agst_usage_tail(rb, 1500)
  if n == 0
    term_say(win, AT_CI_T_NOLOG, 0)
    ret
  end
  ls = 0
  if n == 1500
    while ls < n
      if rb[ls] == 10
        break
      end
      ls += 1
    end
    ls += 1
  end
  j = ls
  while j < n
    if rb[j] == 10
      ln = j - ls
      if ln > 200
        ln = 200
      end
      if ln > 0
        s = slice rb ls ln
        term_print(win, s, 0)
      end
      ls = j + 1
    end
    j += 1
  end
endfn

; `circuit`: the jobs the agents do as fixed, visible paths (ai/circuits). With no word the list; with a name that job is
; started by hand; `status` and `stop`. `circuit crash <name>` makes the first step's process fail, for testing
fn term_circuit win:i64 in:buf
  t = static TARGS
  argc = t.u64[TA_N]
  nc = agc_count()
  o = static TOUT
  if argc < 2
    for c 0 nc
      if agc_steps(c) != 0
        p = term_circ_line(c, 0)
        s = slice o 0 p
        term_print(win, s, 0)
      end
    end
    if nc == 0
      term_say(win, AT_AG_NOBUILD, 2)
    end
    ret
  end
  k = 1
  a = targ_s(1)
  l = targ_l(1)
  if l == 6
    if in[a] == 115
      if in[a + 3] == 116
        term_circ_status(win)
        ret
      end
    end
  end
  if l == 3
    if in[a] == 108
      term_circ_log(win)
      ret
    end
  end
  if l == 6
    if in[a] == 102
      agst_forget()
      term_say(win, AT_CI_T_FORGOT, 3)
      ret
    end
  end
  if l == 4
    if in[a] == 115
      if in[a + 3] == 112
        agc_stop()
        term_say(win, AT_CI_T_STOPPED, 3)
        ret
      end
    end
  end
  if l == 5
    if in[a] == 99
      if in[a + 4] == 104
        if argc > 2
          agx_fault(2)
          k = 2
          a = targ_s(2)
          l = targ_l(2)
        end
      end
    end
  end
  nm = static TNAME
  for c 0 nc
    n = agc_name(c, nm)
    if n == l
      same = 1
      for q 0 n
        if nm[q] != in[a + q]
          same = 0
        end
      end
      if same != 0
        r = agc_start(c)
        if r == 0
          term_say(win, AT_CI_T_STARTED, 3)
        else
          term_say(win, AT_CI_NOSTART, 2)
        end
        ret
      end
    end
  end
  term_say(win, AT_CI_T_UNKNOWN, 2)
endfn

; `ask <words>`: the Coordinator's router places the request by its rules, or says that it is not sure and starts nothing
fn term_ask win:i64 in:buf
  t = static TARGS
  argc = t.u64[TA_N]
  if argc < 2
    term_say(win, AT_CI_T_USAGE, 2)
    ret
  end
  a = targ_s(1)
  e = targ_s(argc - 1) + targ_l(argc - 1)
  _so = a
  _sl = e - a
  s = slice in _so _sl
  r = agc_ask(s)
  o = static TOUT
  if r > 0
    p = term_circ_line(r - 1, 0)
    s2 = slice o 0 p
    term_msg(win, AT_CI_T_SENT, s2, 3)
    ret
  end
  if r < 0
    term_say(win, AT_CI_NOSTART, 2)
    ret
  end
  b = agc_best()
  if b < 0
    term_say(win, AT_CI_T_UNSURE0, 2)
    ret
  end
  term_say(win, AT_CI_T_UNSURE, 2)
  p = term_circ_line(b, 0)
  s2 = slice o 0 p
  term_print(win, s2, 0)
  b = agc_second()
  if b >= 0
    p = term_circ_line(b, 0)
    s2 = slice o 0 p
    term_print(win, s2, 0)
  end
  ; the Terminal asks no questions: the request is closed here, and `circuit <name>` starts the job that was meant
  agc_pick1(0)
endfn

fn term_ps win:i64
  term_say(win, AT_TERM_PSHDR, 3)
  tw_load()
  o = static TOUT
  nm = static TNAME
  for i 1 WMAXW
    if tw_get(i, W_USED) != 0
      p = uw_utoa(o, 0, i)
      while p < 5
        o[p] = 32
        p += 1
      end
      a = tw_get(i, W_APP)
      n = app_name(a, nm)
      for q 0 n
        o[p + q] = nm[q]
      end
      p += n
      if tw_get(i, W_MIN) != 0
        o[p] = 32
        o[p + 1] = 40
        o[p + 2] = 109
        o[p + 3] = 105
        o[p + 4] = 110
        o[p + 5] = 41
        p += 6
      end
      s = slice o 0 p
      term_print(win, s, 0)
    end
  end
endfn

fn term_free win:i64
  o = static TOUT
  b = static ATB
  n = atext(AT_TERM_FREE)
  for i 0 n
    o[i] = b[i]
  end
  t = slice o n 64
  n += fsize(vfs_used(), t)
  s = slice o 0 n
  term_print(win, s, 0)
endfn

fn term_uptime win:i64
  o = static TOUT
  b = static ATB
  n = atext(AT_TERM_UP)
  for i 0 n
    o[i] = b[i]
  end
  secs = tick_real() * 33 / 1000
  t = slice o n 64
  n += uw_utoa(t, 0, secs)
  m = atext(AT_TERM_SEC)
  for i 0 m
    o[n + i] = b[i]
  end
  _so = 0
  _sl = n + m
  s = slice o _so _sl
  term_print(win, s, 0)
endfn

; ---- calc: + - * / ( ) with the Calculator's fixed point arithmetic
fn tp_peek -> i64
  p = static ATP
  in = static ATIN
  pos = p.u64[0]
  if pos >= p.u64[1]
    ret 0
  end
  c = in[pos]
  while c == 32
    pos += 1
    p.u64[0] = pos
    if pos >= p.u64[1]
      ret 0
    end
    c = in[pos]
  end
  ret c
endfn

fn tp_factor -> i64
  p = static ATP
  in = static ATIN
  c = tp_peek()
  if c == 45
    p.u64[0] = p.u64[0] + 1
    ret 0 - tp_factor()
  end
  if c == 40
    p.u64[0] = p.u64[0] + 1
    v = tp_expr()
    if tp_peek() == 41
      p.u64[0] = p.u64[0] + 1
    else
      p.u64[2] = 1
    end
    ret v
  end
  v = 0
  seen = 0
  pos = p.u64[0]
  end2 = p.u64[1]
  while pos < end2
    d = in[pos]
    if d < 48
      break
    end
    if d > 57
      break
    end
    v = v * 10 + d - 48
    seen = 1
    pos += 1
  end
  v = v * CS
  if pos < end2
    if in[pos] == 46
      pos += 1
      sc = CS
      while pos < end2
        d = in[pos]
        if d < 48
          break
        end
        if d > 57
          break
        end
        sc = sc / 10
        v += (d - 48) * sc
        seen = 1
        pos += 1
      end
    end
  end
  p.u64[0] = pos
  if seen == 0
    p.u64[2] = 1
  end
  ret v
endfn

fn tp_term -> i64
  p = static ATP
  v = tp_factor()
  loop
    c = tp_peek()
    if c == 42
      p.u64[0] = p.u64[0] + 1
      v = calc_apply(0, v, 3, tp_factor())
    else
      if c == 47
        p.u64[0] = p.u64[0] + 1
        v = calc_apply(0, v, 4, tp_factor())
      else
        break
      end
    end
  end
  ret v
endfn

fn tp_expr -> i64
  p = static ATP
  v = tp_term()
  loop
    c = tp_peek()
    if c == 43
      p.u64[0] = p.u64[0] + 1
      v = v + tp_term()
    else
      if c == 45
        p.u64[0] = p.u64[0] + 1
        v = v - tp_term()
      else
        break
      end
    end
  end
  ret v
endfn

fn term_calc win:i64
  p = static ATP
  as_set(0, C_ERR, 0)
  p.u64[0] = targ_s(1)
  t = static TARGS
  last = targ_s(t.u64[TA_N] - 1) + targ_l(t.u64[TA_N] - 1)
  p.u64[1] = last
  p.u64[2] = 0
  if t.u64[TA_N] < 2
    term_say(win, AT_TERM_BADEXPR, 2)
    ret
  end
  v = tp_expr()
  if p.u64[2] != 0
    term_say(win, AT_TERM_BADEXPR, 2)
    ret
  end
  if as_get(0, C_ERR) != 0
    term_say(win, AT_CALC_OVF, 2)
    ret
  end
  o = static TOUT
  n = calc_fmt(v, o, 0, 0, 0)
  s = slice o 0 n
  term_print(win, s, 3)
endfn

; ---------------------------------------------------------------- the command loop
fn nsh_exec win:i64
  term_parse(win)
  t = static TARGS
  argc = t.u64[TA_N]
  if argc == 0
    ret
  end
  in = static ATIN
  cwd = as_get(win, T_CWD)
  if is_cmd(AT_T_C_HELP) != 0
    term_say(win, AT_TERM_HELP1, 3)
    term_say(win, AT_TERM_HELP2, 3)
    term_say(win, AT_TERM_HELP2B, 3)
    term_say(win, AT_TERM_HELP3, 3)
    term_say(win, AT_TERM_HELP4, 3)
    term_say(win, AT_TERM_HELP5, 3)
    ret
  end
  if is_cmd(AT_T_C_VER) != 0
    term_say(win, AT_TERM_VER, 0)
    ret
  end
  if is_cmd(AT_T_C_ABOUT) != 0
    term_say(win, AT_TERM_ABOUT1, 0)
    term_say(win, AT_TERM_ABOUT2, 0)
    ret
  end
  if is_cmd(AT_T_C_WHOAMI) != 0
    term_say(win, AT_TERM_WHOAMI, 0)
    ret
  end
  if is_cmd(AT_T_C_HOSTNAME) != 0
    term_say(win, AT_TERM_HOSTNAME, 0)
    ret
  end
  if is_cmd(AT_T_C_UNAME) != 0
    term_say(win, AT_TERM_UNAME, 0)
    ret
  end
  if is_cmd(AT_T_C_UPTIME) != 0
    term_uptime(win)
    ret
  end
  if is_cmd(AT_T_C_FREE) != 0
    term_free(win)
    ret
  end
  if is_cmd(AT_T_C_PS) != 0
    term_ps(win)
    ret
  end
  if is_cmd(AT_T_C_CLEAR) != 0
    as_set(win, T_CNT, 0)
    as_set(win, T_SCR, 0)
    ret
  end
  if is_cmd(AT_T_C_LOCK) != 0
    power_do(0)
    ret
  end
  if is_cmd(AT_T_C_PWD) != 0
    o = static TOUT
    n = vfs_path(cwd, o)
    s = slice o 0 n
    term_print(win, s, 0)
    ret
  end
  if is_cmd(AT_T_C_HISTORY) != 0
    hn = as_get(win, T_HN)
    h = static THIST
    o = static TOUT
    first = imax(hn - 16, 0)
    for i first hn
      base = (win * 16 + i % 16) * 96
      p = uw_utoa(o, 0, i + 1)
      o[p] = 32
      o[p + 1] = 32
      p += 2
      m = h[base + 95]
      for q 0 m
        o[p + q] = h[base + q]
      end
      _so = 0
      _sl = p + m
      s = slice o _so _sl
      term_print(win, s, 0)
    end
    ret
  end
  if is_cmd(AT_T_C_LS) != 0
    long = 0
    k = 1
    if argc > 1
      if targ_l(1) == 2
        if in[targ_s(1)] == 45
          long = 1
          k = 2
        end
      end
    end
    dir = cwd
    if argc > k
      dir = targ_ino(win, k)
    end
    if dir == 0
      _so = targ_s(k)
      _sl = targ_l(k)
      s = slice in _so _sl
      term_msg(win, AT_TERM_NOFILE, s, 2)
      ret
    end
    if vfs_kind(dir) != VKIND_DIR
      term_ls_one(win, dir)
      ret
    end
    term_ls(win, long, dir)
    ret
  end
  if is_cmd(AT_T_C_CD) != 0
    if argc == 1
      as_set(win, T_CWD, files_path(AT_P_HOME))
      ret
    end
    d = targ_ino(win, 1)
    _so = targ_s(1)
    _sl = targ_l(1)
    s = slice in _so _sl
    if d == 0
      term_msg(win, AT_TERM_NOFILE, s, 2)
      ret
    end
    if vfs_kind(d) != VKIND_DIR
      term_msg(win, AT_TERM_NOTDIR, s, 2)
      ret
    end
    as_set(win, T_CWD, d)
    ret
  end
  if is_cmd(AT_T_C_TREE) != 0
    td = cwd
    if argc > 1
      td = targ_ino(win, 1)
    end
    if td == 0
      term_say(win, AT_TERM_BADEXPR, 2)
      ret
    end
    term_tree(win, td, 0)
    ret
  end
  if is_cmd(AT_T_C_CAT) != 0
    if argc < 2
      term_say(win, AT_TERM_USAGE, 2)
      ret
    end
    f = targ_ino(win, 1)
    _so = targ_s(1)
    _sl = targ_l(1)
    s = slice in _so _sl
    if f == 0
      term_msg(win, AT_TERM_NOFILE, s, 2)
      ret
    end
    if vfs_kind(f) == VKIND_DIR
      term_msg(win, AT_TERM_ISDIR, s, 2)
      ret
    end
    term_cat(win, f)
    ret
  end
  if is_cmd(AT_T_C_ECHO) != 0
    term_echo(win)
    ret
  end
  if is_cmd(AT_T_C_MKDIR) != 0
    term_make(win, VKIND_DIR)
    ret
  end
  if is_cmd(AT_T_C_TOUCH) != 0
    term_make(win, VKIND_FILE)
    ret
  end
  if is_cmd(AT_T_C_RM) != 0
    term_rm(win)
    ret
  end
  if is_cmd(AT_T_C_PC) != 0
    term_pc(win)
    ret
  end
  if is_cmd(AT_T_C_IMPORT) != 0
    term_xfer(win, 1)
    ret
  end
  if is_cmd(AT_T_C_EXPORT) != 0
    term_xfer(win, 2)
    ret
  end
  if is_cmd(AT_T_C_CP) != 0
    term_cp(win, 0)
    ret
  end
  if is_cmd(AT_T_C_MV) != 0
    term_cp(win, 1)
    ret
  end
  if is_cmd(AT_T_C_OPEN) != 0
    term_open(win)
    ret
  end
  if is_cmd(AT_T_C_EDIT) != 0
    term_open_file(win, A_EDIT)
    ret
  end
  if is_cmd(AT_T_C_VIEW) != 0
    term_open_file(win, A_IMG)
    ret
  end
  if is_cmd(AT_T_C_CALC) != 0
    term_calc(win)
    ret
  end
  if is_cmd(AT_T_C_CHAT) != 0
    term_chat(win)
    ret
  end
  if is_cmd(AT_T_C_LOOK) != 0
    term_look(win)
    ret
  end
  if is_cmd(AT_T_C_RESTART) != 0
    power_do(1)
    ret
  end
  if is_cmd(AT_T_C_OFF) != 0
    power_do(2)
    ret
  end
  if is_cmd(AT_T_C_SLEEP) != 0
    term_say(win, AT_SLEEP_GO, 3)
    power_do(3)
    ret
  end
  if is_cmd(AT_T_C_BATTERY) != 0
    term_battery(win)
    ret
  end
  if is_cmd(AT_T_C_TPM) != 0
    term_tpm(win)
    ret
  end
  if is_cmd(AT_T_C_UPDATE) != 0
    ; the work is done by the system, not by this window (boot/upd.p); the first time asks, the next says what came of it
    u = sys_get(SYS_UPD)
    if u < 10
      sys_set(SYS_UPD, 1)
      term_say(win, AT_UPD_ASK, 3)
      ret
    end
    sys_set(SYS_UPD, 0)
    u = u - 10
    k = AT_UPD_R6
    if u == 1
      k = AT_UPD_R1
    end
    if u == 2
      k = AT_UPD_R2
    end
    if u == 3
      k = AT_UPD_R3
    end
    if u == 4
      k = AT_UPD_R4
    end
    if u == 5
      k = AT_UPD_R5
    end
    if u == 7
      k = AT_UPD_R7
    end
    if u == 8
      k = AT_UPD_R8
    end
    if u == 9
      k = AT_UPD_R9
    end
    term_say(win, k, 3)
    ret
  end
  sn = is_cmd(AT_T_C_SNAPSHOT)
  rs = is_cmd(AT_T_C_RESTORE)
  if sn + rs != 0
    ; the snapshot of the home folder is the system's (shell/persist.p): this window asks, and says what came of it
    u = sys_get(SYS_SNAP)
    if u >= 10
      sys_set(SYS_SNAP, 0)
      k = AT_SNP_FAIL
      if u == 20
        k = AT_SNP_TOOK
      end
      if u == 30
        k = AT_SNP_BACK
      end
      if u == 32
        k = AT_SNP_NONE
      end
      if u == 40
        k = AT_SNP_OFF
      end
      term_say(win, k, 3)
      ret
    end
    if sn != 0
      if argc < 2
        k = AT_SNP_HAVE0
        if sys_get(SYS_SNAPAT) != 0
          k = AT_SNP_HAVE
        end
        term_say(win, k, 3)
        term_say(win, AT_SNP_HELP, 3)
        ret
      end
      sys_set(SYS_SNAP, 1)
    else
      if argc < 2
        sys_set(SYS_SNAP, 2)
      else
        sys_set(SYS_SNAP, 3)
      end
    end
    term_say(win, AT_SNP_ASK, 3)
    ret
  end
  if is_cmd(AT_T_C_FETCH) != 0
    term_fetch(win, in)
    ret
  end
  if is_cmd(AT_T_C_DEVICES) != 0
    term_devices(win)
    ret
  end
  if is_cmd(AT_T_C_SERVICES) != 0
    term_services(win, in)
    ret
  end
  if is_cmd(AT_T_C_MODULES) != 0
    term_modules(win, in)
    ret
  end
  if is_cmd(AT_T_C_SOUND) != 0
    term_sound(win)
    ret
  end
  if is_cmd(AT_T_C_CIRCUIT) != 0
    term_circuit(win, in)
    ret
  end
  if is_cmd(AT_T_C_ASK) != 0
    term_ask(win, in)
    ret
  end
  if is_cmd(AT_T_C_CRASH) != 0
    ; for testing: the program in that window dies of a real fault
    if argc < 2
      term_say(win, AT_TERM_USAGE, 2)
      ret
    end
    _so = targ_s(1)
    _sl = targ_l(1)
    s = slice in _so _sl
    id = uw_atoi(s, len(s))
    ; crash this: the Terminal's own window, which is a program too. Any other word is the name of an app: its window
    if s.u8[0] == 116
      id = win
    else
      if s.u8[0] > 57
        id = 0
        a = term_app(s)
        if a > 0
          id = wm_find(a)
        end
      end
    end
    if ua_crash(id) != 0
      term_say(win, AT_TERM_DONE, 3)
    else
      term_say(win, AT_TERM_NOPROG, 2)
    end
    ret
  end
  if is_cmd(AT_T_C_AGENT) != 0
    ; an agent's task from here; crash, spin and grab make its process misbehave, for testing
    if argc < 2
      term_say(win, AT_TERM_AG_USAGE, 2)
      ret
    end
    _so = targ_s(1)
    _sl = targ_l(1)
    s = slice in _so _sl
    id = uw_atoi(s, len(s))
    c = s.u8[0]
    if _sl > 1
      if c == 99
        agx_fault(2)
        id = 1
      end
      if c == 115
        agx_fault(3)
        id = 1
      end
      if c == 103
        agx_fault(4)
        id = 1
      end
    end
    if _sl > 1
      if c == 108
        ; agent last: how the last task ended
        id = 0 - 1
      end
    end
    if id == 0
      id = 9
    end
    if id > 5
      term_say(win, AT_TERM_AG_USAGE, 2)
      ret
    end
    r = 5
    if id > 0
      r = agx_run(id - 1)
    else
      if agx_thinking() == 0
        r = agx_last()
      end
    end
    k = AT_TERM_AG_OTHER
    if r == 0
      k = AT_TERM_AG_R0
    end
    if r == 1
      k = AT_TERM_AG_R1
    end
    if r == 5
      k = AT_TERM_AG_BUSY
    end
    if r == 6
      k = AT_TERM_AG_FAULT
    end
    if r == 9
      if agx_proc_last() >= 2
        k = AT_TERM_AG_STOP
      end
    end
    term_say(win, k, 3)
    ret
  end
  if is_cmd(AT_T_C_KILL) != 0
    if argc < 2
      term_say(win, AT_TERM_USAGE, 2)
      ret
    end
    _so = targ_s(1)
    _sl = targ_l(1)
    s = slice in _so _sl
    id = uw_atoi(s, len(s))
    if id > 0
      if id < WMAXW
        if wget(id, W_USED) != 0
          wm_close(id)
          term_msg(win, AT_TERM_KILLED, s, 3)
        end
      end
    end
    ret
  end
  _so = targ_s(0)
  _sl = targ_l(0)
  s0 = slice in _so _sl
  term_msg(win, AT_TERM_NOTFOUND, s0, 2)
endfn

fn term_ls_one win:i64 ino:i64
  nm = static TNAME
  n = vfs_name(ino, nm)
  s = slice nm 0 n
  term_print(win, s, 0)
endfn

fn term_open_file win:i64 app:i64
  in = static ATIN
  if targ_l(1) == 0
    ret
  end
  _so = targ_s(1)
  _sl = targ_l(1)
  s = slice in _so _sl
  f = targ_ino(win, 1)
  if f == 0
    if app == A_EDIT
      f = vfs_make(as_get(win, T_CWD), s, VKIND_FILE)
    end
  end
  if f == 0
    term_msg(win, AT_TERM_NOFILE, s, 2)
    ret
  end
  if vfs_kind(f) == VKIND_DIR
    term_msg(win, AT_TERM_ISDIR, s, 2)
    ret
  end
  app_open_file(app, f)
endfn

fn term_make win:i64 kind:i64
  in = static ATIN
  if targ_l(1) == 0
    term_say(win, AT_TERM_USAGE, 2)
    ret
  end
  _so = targ_s(1)
  _sl = targ_l(1)
  s = slice in _so _sl
  dir = as_get(win, T_CWD)
  if files_writable(dir) == 0
    term_msg(win, AT_TERM_RO, s, 2)
    ret
  end
  if vfs_find(dir, s) != 0
    if kind == VKIND_DIR
      term_msg(win, AT_TERM_EXISTS, s, 2)
    end
    ret
  end
  if vfs_make(dir, s, kind) == 0
    term_msg(win, AT_TERM_NOFILE, s, 2)
  end
endfn

fn term_rm win:i64
  in = static ATIN
  k = 1
  if targ_l(1) == 2
    if in[targ_s(1)] == 45
      k = 2
    end
  end
  if targ_l(k) == 0
    term_say(win, AT_TERM_USAGE, 2)
    ret
  end
  _so = targ_s(k)
  _sl = targ_l(k)
  s = slice in _so _sl
  f = targ_ino(win, k)
  if f == 0
    term_msg(win, AT_TERM_NOFILE, s, 2)
    ret
  end
  if files_writable(f) == 0
    term_msg(win, AT_TERM_RO, s, 2)
    ret
  end
  if vfs_kind(f) == VKIND_DIR
    if k == 1
      term_msg(win, AT_TERM_ISDIR, s, 2)
      ret
    end
  end
  vfs_remove(f)
endfn

; cp a b / mv a b (b may be a folder)
fn term_cp win:i64 move:i64
  in = static ATIN
  if targ_l(2) == 0
    term_say(win, AT_TERM_USAGE, 2)
    ret
  end
  src = targ_ino(win, 1)
  _so = targ_s(1)
  _sl = targ_l(1)
  s1 = slice in _so _sl
  _so = targ_s(2)
  _sl = targ_l(2)
  s2 = slice in _so _sl
  if src == 0
    term_msg(win, AT_TERM_NOFILE, s1, 2)
    ret
  end
  dst = targ_ino(win, 2)
  dir = as_get(win, T_CWD)
  nm = static TNAME
  n = imin(targ_l(2), 40)
  for i 0 n
    nm[i] = in[targ_s(2) + i]
  end
  if dst != 0
    if vfs_kind(dst) == VKIND_DIR
      dir = dst
      n = vfs_name(src, nm)
    else
      term_msg(win, AT_TERM_EXISTS, s2, 2)
      ret
    end
  end
  name = slice nm 0 n
  if files_writable(dir) == 0
    term_msg(win, AT_TERM_RO, s2, 2)
    ret
  end
  if move != 0
    if files_writable(src) == 0
      term_msg(win, AT_TERM_RO, s1, 2)
      ret
    end
  end
  j = vfs_copy(src, dir, name)
  if j == 0
    ; nothing of that name there: no room, too deep, or a large file on its way out of /home
    k = AT_TERM_EXISTS
    if vfs_find(dir, name) == 0
      k = AT_TERM_CANNOT
    end
    term_msg(win, k, s2, 2)
    ret
  end
  if move != 0
    vfs_remove(src)
  end
endfn

fn term_submit win:i64
  in = static ATIN
  n = as_get(win, T_ILEN)
  ; echo the command line with its prompt
  o = static TOUT
  p = term_prompt(win, o)
  for i 0 n
    o[p + i] = in[win * 128 + i]
  end
  _so = 0
  _sl = p + n
  s = slice o _so _sl
  term_print(win, s, 1)
  if n > 0
    h = static THIST
    hn = as_get(win, T_HN)
    base = (win * 16 + hn % 16) * 96
    m = imin(n, 94)
    for i 0 m
      h[base + i] = in[win * 128 + i]
    end
    h[base + 95] = m
    as_set(win, T_HN, hn + 1)
    nsh_exec(win)
  end
  as_set(win, T_ILEN, 0)
  as_set(win, T_HSEL, 0 - 1)
  as_set(win, T_SCR, 0)
endfn

; "neo@neos:/path $ " into dst, returns the length
fn term_prompt win:i64 dst:buf -> i64
  b = static ATB
  n = atext(AT_TERM_PROMPT_USER)
  for i 0 n
    dst[i] = b[i]
  end
  dst[n] = 58
  n += 1
  t = slice dst n 120
  n += vfs_path(as_get(win, T_CWD), t)
  dst[n] = 32
  dst[n + 1] = 36
  dst[n + 2] = 32
  ret n + 3
endfn

fn term_recall win:i64 d:i64
  hn = as_get(win, T_HN)
  if hn == 0
    ret
  end
  sel = as_get(win, T_HSEL)
  if sel < 0
    sel = hn
  end
  sel += d
  if sel < imax(hn - 16, 0)
    sel = imax(hn - 16, 0)
  end
  if sel >= hn
    as_set(win, T_HSEL, 0 - 1)
    as_set(win, T_ILEN, 0)
    ret
  end
  as_set(win, T_HSEL, sel)
  h = static THIST
  in = static ATIN
  base = (win * 16 + sel % 16) * 96
  m = h[base + 95]
  for i 0 m
    in[win * 128 + i] = h[base + i]
  end
  as_set(win, T_ILEN, m)
endfn

; Tab: complete the last word from the names in the current folder
fn term_complete win:i64
  in = static ATIN
  n = as_get(win, T_ILEN)
  base = win * 128
  st = n
  while st > 0
    if in[base + st - 1] == 32
      break
    end
    st -= 1
  end
  wl = n - st
  if wl == 0
    ret
  end
  l = static TTREE
  s = slice l 0 65536
  cnt = vfs_list(as_get(win, T_CWD), s)
  nm = static TNAME
  hit = 0
  hl = 0
  for i 0 cnt
    ino = l.u64[i]
    k = vfs_name(ino, nm)
    if k >= wl
      ok = 1
      for q 0 wl
        a = nm[q]
        b = in[base + st + q]
        if a >= 65
          if a <= 90
            a += 32
          end
        end
        if b >= 65
          if b <= 90
            b += 32
          end
        end
        if a != b
          ok = 0
          break
        end
      end
      if ok != 0
        if hit == 0
          hit = ino
          hl = k
        end
      end
    end
  end
  if hit != 0
    k = vfs_name(hit, nm)
    if st + k < 120
      for q 0 k
        in[base + st + q] = nm[q]
      end
      as_set(win, T_ILEN, st + k)
    end
  end
endfn

; ---------------------------------------------------------------- handlers
fn nsh_key win:i64 c:i64 mods:i64
  in = static ATIN
  if c == 13
    term_submit(win)
    ret
  end
  if c == 9
    term_complete(win)
    ret
  end
  if c == 202
    term_recall(win, 0 - 1)
    ret
  end
  if c == 203
    term_recall(win, 1)
    ret
  end
  if c == 200
    as_set(win, T_SCR, imin(imin(as_get(win, T_SCR) + 6, 100), as_get(win, T_CNT)))
    ret
  end
  if c == 201
    as_set(win, T_SCR, imax(as_get(win, T_SCR) - 6, 0))
    ret
  end
  if mods == 4
    if c == 108
      as_set(win, T_CNT, 0)
    end
    if c == 118
      cb = static CLIP
      _so = win * 128
      _sl = 128
      b2 = slice in _so _sl
      for i 0 clip_len()
        ch = cb[i]
        if ch >= 32
          as_set(win, T_ILEN, uw_edit(b2, as_get(win, T_ILEN), 120, ch))
        end
      end
    end
    ret
  end
  _so = win * 128
  _sl = 128
  b = slice in _so _sl
  as_set(win, T_ILEN, uw_edit(b, as_get(win, T_ILEN), 120, c))
endfn

fn term_click win:i64 hit:i64 x:i64 y:i64
endfn

; a text of the Terminal and a number after it
fn term_msgn win:i64 k:i64 v:i64 attr:i64
  o = static TOUT
  b = static ATB
  n = atext(k)
  for i 0 n
    o[i] = b[i]
  end
  t = slice o n 64
  n += uw_utoa(t, 0, v)
  _so = 0
  s = slice o _so n
  term_print(win, s, attr)
endfn

; pc source result: P-Type's own compiler, as a program of its own (shell/pcrun.p). It is given these two files and nothing else
fn term_pc win:i64
  in = static ATIN
  if targ_l(2) == 0
    term_say(win, AT_TERM_PC_USAGE, 2)
    ret
  end
  _so = targ_s(1)
  _sl = targ_l(1)
  s1 = slice in _so _sl
  so = targ_s(2)
  sl = targ_l(2)
  s2 = slice in so sl
  src = targ_ino(win, 1)
  if src == 0
    term_msg(win, AT_TERM_NOFILE, s1, 2)
    ret
  end
  if vfs_kind(src) == VKIND_DIR
    term_msg(win, AT_TERM_ISDIR, s1, 2)
    ret
  end
  out = targ_ino(win, 2)
  fresh = 0
  if out != 0
    if vfs_kind(out) == VKIND_DIR
      term_msg(win, AT_TERM_ISDIR, s2, 2)
      ret
    end
    if out == src
      term_say(win, AT_TERM_PC_SAME, 2)
      ret
    end
    if files_writable(out) == 0
      term_msg(win, AT_TERM_RO, s2, 2)
      ret
    end
  else
    ; a new file: in the folder that stands before the last '/', or here
    cut = 0 - 1
    for i 0 sl
      if in[so + i] == 47
        cut = i
      end
    end
    dir = as_get(win, T_CWD)
    if cut == 0
      dir = 1
    end
    if cut > 0
      d = slice in so cut
      dir = afs_resolve(dir, d)
    end
    nl = sl - cut - 1
    if dir != 0
      if vfs_kind(dir) != VKIND_DIR
        dir = 0
      end
    end
    if nl < 1
      dir = 0
    end
    if nl > 40
      dir = 0
    end
    if dir == 0
      term_msg(win, AT_TERM_NOFILE, s2, 2)
      ret
    end
    if files_writable(dir) == 0
      term_msg(win, AT_TERM_RO, s2, 2)
      ret
    end
    no = so + cut + 1
    name = slice in no nl
    out = vfs_make(dir, name, VKIND_FILE)
    if out == 0
      term_msg(win, AT_TERM_RO, s2, 2)
      ret
    end
    fresh = 1
  end
  if pcx_ask(src, out, fresh) != 0
    if fresh != 0
      vfs_remove(out)
    end
    term_say(win, AT_TERM_PC_BUSY, 2)
    ret
  end
  as_set(win, T_PC, 1)
  term_msg(win, AT_TERM_PC_GO, s1, 3)
endfn

; import, export file: the transfer drive (shell/xfer.p)
fn term_xfer win:i64 what:i64
  ino = as_get(win, T_CWD)
  in = static ATIN
  if what == 2
    if targ_l(1) == 0
      term_say(win, AT_TERM_XF_USAGE, 2)
      ret
    end
    _so = targ_s(1)
    _sl = targ_l(1)
    s1 = slice in _so _sl
    ino = targ_ino(win, 1)
    if ino == 0
      term_msg(win, AT_TERM_NOFILE, s1, 2)
      ret
    end
    if vfs_kind(ino) == VKIND_DIR
      term_msg(win, AT_TERM_ISDIR, s1, 2)
      ret
    end
  else
    if files_writable(ino) == 0
      term_say(win, AT_TERM_RO, 2)
      ret
    end
  end
  if xf_ask(what, ino) != 0
    term_say(win, AT_TERM_XF_BUSY, 2)
    ret
  end
  as_set(win, T_XF, what)
  term_say(win, AT_TERM_XF_GO, 3)
endfn

; what the compiler and the transfer drive have to say once they are done
fn term_tick win:i64
  if as_get(win, T_PC) != 0
    o = static TPCO
    ob = slice o 0 500
    r = pcx_result(ob)
    if r != 0 - 1
      as_set(win, T_PC, 0)
      if r >= 0
        n = r >> 8
        code = r & 255
        ; without the end of its last line
        while n > 0
          if o[n - 1] != 10
            break
          end
          n -= 1
        end
        if n > 0
          _so = 0
          s = slice o _so n
          term_print(win, s, 2)
        end
        if code == 0
          term_msgn(win, AT_TERM_PC_OK, pcx_bytes(), 3)
        end
        if code == 254
          term_say(win, AT_TERM_PC_NONE, 2)
        end
        if code == 255
          term_say(win, AT_TERM_PC_FAIL, 2)
        end
      end
    end
  end
  what = as_get(win, T_XF)
  if what != 0
    r = xf_result()
    if r != 0 - 1
      as_set(win, T_XF, 0)
      if r >= 0
        code = r & 255
        done = (r >> 8) & 65535
        skip = r >> 24
        if code == 0
          if what == 1
            term_msgn(win, AT_TERM_XF_IN, done, 3)
          else
            term_say(win, AT_TERM_XF_OUT, 3)
          end
        else
          term_say(win, AT_TERM_XF_E1 + code - 1, 2)
        end
        if skip > 0
          term_msgn(win, AT_TERM_XF_SKIP, skip, 2)
        end
      end
    end
  end
endfn

fn term_draw win:i64 x:i64 y:i64 w:i64 h:i64
  bx = x + 8
  by = y + TITLEH
  bw = w - 16
  bh = h - TITLEH - 8
  rrect(bx, by, bw, bh, pk(8, th_deep(), 244))
  l = static TLINES
  lh = 20
  vis = (bh - 24) / lh
  cnt = as_get(win, T_CNT)
  scr = as_get(win, T_SCR)
  ; last visible line index (the prompt takes the final row). A window too low for a line has none: below 0 the loop would not end
  rows = imax(vis - 1, 0)
  ; scrolled further back than there are lines: nothing above the prompt
  last = imax(cnt - scr, 0)
  vc = imin(last, rows)
  first = last - vc
  o = static TOUT
  ; in a very low window the prompt moves up, so that what is typed shows
  ty = by + imax(imin(12, (bh - lh) / 2), 0)
  for r 0 vc
    idx = first + r
    if idx >= 0
      if idx < last
        if idx >= cnt - TROWS
          base = (win * TROWS + idx % TROWS) * TERM_STRIDE
          n = l[base + 1]
          base2 = base + 2
          s = slice l base2 n
          col = 0xf4e8ea
          a = l[base]
          if a == 1
            col = 0xff8a99
          end
          if a == 2
            col = 0xff6b6b
          end
          if a == 3
            col = 0xb9a2a8
          end
          ; a line printed when the window was wider ends at the edge
          dtf(F_MONO, x + 24, ty + r * lh, s, fit(w - 36, col))
        end
      end
    end
  end
  ; the prompt and the line being typed
  py = ty + imin(cnt, rows) * lh
  p = term_prompt(win, o)
  ps = slice o 0 p
  pw = dt(F_MONO, x + 24, py, ps, 0xff8a99)
  in = static ATIN
  n = as_get(win, T_ILEN)
  _so = win * 128
  _sl = n
  ; a long line shows its end, where the typing is
  while _sl > 0
    ins = slice in _so _sl
    if pw + dtw(F_MONO, ins) <= w - 48
      break
    end
    _so += 1
    _sl -= 1
  end
  ins = slice in _so _sl
  iw = dt(F_MONO, x + 24 + pw, py, ins, 0xf4e8ea)
  blink = (tick_real() / 18) % 2
  if blink == 0
    rrect(x + 24 + pw + iw + 1, py + 1, 9, 17, pk(1, 0xf4e8ea, 220))
  end
  hit(1, bx, by, bw, bh)
  cur_area(bx, by, bw, bh, CU_TEXT)
endfn

; its part of the File (1), Edit (2) and View (3) menus of the top bar
fn term_bar win:i64 m:i64
  ctx_new()
  if m == 2
    ctx_ctrl(AT_CX_PASTE, 75, 118, ctx_noclip())
  end
  if m == 3
    ctx_ctrl(AT_CX_CLEARS, 81, 108, 0)
  end
  ctx_show(win)
endfn
; the right button (apps/sdk.p, ctx_show)
fn term_right win:i64 hit:i64
  if ctx_bar(hit) != 0
    term_bar(win, ctx_bar(hit))
    ret
  end
  ctx_new()
  ctx_ctrl(AT_CX_PASTE, 75, 118, ctx_noclip())
  ctx_sep()
  ctx_ctrl(AT_CX_CLEARS, 81, 108, 0)
  ctx_show(win)
endfn
