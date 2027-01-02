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
; what goes on in this Terminal by itself (apps/neosh.p): the number of its job, 0 none
const T_JB 11
; what is selected of the lines it said: where it begins and where it ends, as line << 8 | letter, + 1; 0: nothing. Then how the page was
; drawn last, for the pointer: its first line, the line after its last, the top, the left edge, and where the line that is typed stands
const T_SA 8
const T_SZ 9
const T_PF 10
const T_PL 12
const T_PY 13
const T_PX 14
const T_PI 15
; where its part of the window lies, from the window's left edge, and how wide it is
const T_GX 16
const T_GW 17
; A window has one or two parts side by side, each a Terminal of its own. Everything below that is called win is one part: the number of the
; window, + 16 for the part on the right. Its cells are 0 to 63 of the window's own, or 64 to 127. What belongs to the whole window:
const TN_ON 40       ; 1: there are two
const TN_ACT 41      ; the part that has the keys: 0 left, 1 right
const TN_POS 42      ; how much of the width the left one has, in thousandths
const TN_POP 43      ; the page of styles is open: 1, or 2 while a colour is changed
const TN_PX 44       ; where the page lies, and how wide its sliders are
const TN_PW 45
const TN_PAPER 46    ; what the desktop was told of the ground
const TN_GRIP 47     ; 1 while the line between the two is held
const TN_WW 49        ; the width of the window and its left edge, as drawn last
const TN_WX 50
const TN_JOIN 48     ; a tab that is to come in beside this one, + 1, and the side: slot << 1 | side
fn tq_get v:i64 k:i64 -> i64
  ret as_get(v & 15, k + (v >> 4) * 64)
endfn
fn tq_set v:i64 k:i64 x:i64
  as_set(v & 15, k + (v >> 4) * 64, x)
endfn
const TCOLS 140
const TROWS 120
; a line: its kind, its length, its letters, then for a command how long its folder is and how it ended (1 well, 2 with an error)
const TERM_STRIDE 144
const TL_PATH 142
const TL_END 143
static TLINES 552960
; the kinds of line: 0 plain, 1 a command with its folder, 2 an error, 3 quiet, 4 one with pictures and colours in it, 5 the welcome
; What a line of kind 4 may hold beside letters. Each takes the room of one letter, so columns stay columns
const TLK_DIR 1      ; a folder's picture, over two letters; the name after it stands in the colour of folders
const TLK_FILE 2     ; a file's
const TLK_PIC 3      ; a picture file's
const TLK_BAR 16     ; the lines of a tree: straight down, a branch, the last branch. Three letters wide
const TLK_TEE 17
const TLK_END 18
const TLK_MUTED 20   ; the colour of what follows
const TLK_INK 21
const TLK_NAME 22
static THIST 49152
static ATIN 4096
; word 0 how many, then start and length of each: a line of 128 characters has at most 64 words
static TARGS 1056
static TOUT 256
static TNAME 64
static TONE 8
static TTREE 393216
static ATP 32
static TPCO 512
static TPATH 512
; where the command line being drawn stands: left edge, width, width of a letter
static TGEO 128
const TA_N 0
const TA_REDIR 130


; the width of a letter
fn tm_cw -> i64
  ch = static TONE
  ch[0] = 77
  one = slice ch 0 1
  ret imax(dtw(tms_font(), one), 1)
endfn

; a Terminal with nothing said in it yet
fn term_new win:i64
  for k 0 18
    tq_set(win, k, 0)
  end
  tq_set(win, T_CWD, files_path(AT_P_HOME))
  tq_set(win, T_HSEL, 0 - 1)
  term_say(win, AT_TERM_WELCOME, 5)
endfn
fn term_init win:i64
  tms_sync()
  for k TN_ON 64
    as_set(win, k, 0)
  end
  term_clean(win)
endfn
; one part, and nothing said in it
fn term_clean win:i64
  as_set(win, TN_ON, 0)
  as_set(win, TN_ACT, 0)
  as_set(win, TN_POS, 500)
  term_new(win + 16)
  term_new(win)
endfn

fn term_say win:i64 k:i64 attr:i64
  b = static ATB
  n = atext(k)
  s = slice b 0 n
  term_print(win, s, attr)
endfn

; letters that fit in a line of this window
fn term_cols win:i64 -> i64
  ; window 0 is nobody's: what the desktop prints there for the Terminal's program (shell/deskcalls.p) is broken into lines by
  ; that program, for the width of its own window
  if win == 0
    ret TCOLS
  end
  w = tq_get(win, T_GW)
  if w == 0
    w = wget(win & 15, W_W)
  end
  n = (w - 64) / tm_cw()
  ret imax(imin(n, TCOLS), 20)
endfn

; append s as one or more lines: a new line and the edge of the window split it
fn term_print win:i64 s:buf attr:i64
  ; what an old command says on its way to another one or into a file goes there (apps/neosh.p)
  if nsh_took(win, s, attr) != 0
    ret
  end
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
    while j > i + 4
      if j >= n
        break
      end
      if u8_in(s[j]) == 0
        break
      end
      j -= 1
    end
    ; sentences break between words
    if j < n
      if either(attr, 2, 3) != 0
        q = j
        while q > i + cols / 2
          if either(s[q], 32, 10) != 0
            j = q
            break
          end
          q -= 1
        end
      end
    end
    cnt = tq_get(win, T_CNT)
    base = (win * TROWS + cnt % TROWS) * TERM_STRIDE
    l[base] = attr
    l[base + 1] = j - i
    l[base + TL_PATH] = 0
    l[base + TL_END] = 0
    for k 0 TCOLS
      if k < j - i
        l[base + 2 + k] = s[i + k]
      end
    end
    tq_set(win, T_CNT, cnt + 1)
    i = j
    if i < n
      if s[i] == 10
        i += 1
      else
        if either(attr, 2, 3) != 0
          if s[i] == 32
            i += 1
          end
        end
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
  n = tq_get(win, T_ILEN)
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
  ret afs_resolve(tq_get(win, T_CWD), s)
endfn

; ---------------------------------------------------------------- commands
; the picture of a file or folder as a letter of a kind 4 line
fn term_pic ino:i64 -> i64
  if vfs_kind(ino) == VKIND_DIR
    ret TLK_DIR
  end
  if file_kind(ino) == 2
    ret TLK_PIC
  end
  ret TLK_FILE
endfn

; blanks into the line being built, from p up to column q
fn term_pad p:i64 q:i64 -> i64
  o = static TOUT
  while p < q
    o[p] = 32
    p += 1
  end
  ret p
endfn

; a picture and a name at column p
fn term_name p:i64 ino:i64 -> i64
  o = static TOUT
  nm = static TNAME
  o[p] = term_pic(ino)
  o[p + 1] = 32
  o[p + 2] = 32
  k = vfs_name(ino, nm)
  for q 0 k
    o[p + 3 + q] = nm[q]
  end
  ret p + 3 + k
endfn

; the line being built, as far as p
fn term_put win:i64 p:i64
  o = static TOUT
  s = slice o 0 p
  term_print(win, s, 4)
endfn

fn term_ls win:i64 long:i64 dir:i64
  l = static TTREE
  s = slice l 0 65536
  n = vfs_list(dir, s)
  o = static TOUT
  nm = static TNAME
  if n == 0
    term_say(win, AT_TERM_EMPTY, 3)
    ret
  end
  if long != 0
    for i 0 n
      ino = l.u64[i]
      ; how large, at the right of nine letters, then the name
      p = 0
      if vfs_kind(ino) != VKIND_DIR
        t = slice o 16 32
        k = fsize(afs_size(ino), t)
        p = term_pad(1, imax(10 - k, 1))
        for q 0 k
          o[p + q] = o[16 + q]
        end
        p += k
      end
      p = term_pad(imax(p, 1), 12)
      o[0] = TLK_MUTED
      o[11] = TLK_INK
      term_put(win, term_name(12, ino))
    end
    ret
  end
  ; columns as wide as the longest name
  w = 0
  for i 0 n
    w = imax(w, vfs_name(l.u64[i], nm))
  end
  w += 6
  cols = term_cols(win)
  per = imax(cols / w, 1)
  p = 0
  for i 0 n
    p = term_name(p, l.u64[i])
    if either(i, n - 1, i - i % per + per - 1) != 0
      term_put(win, imin(p, 220))
      p = 0
    else
      p = term_pad(p, (i % per + 1) * w)
    end
  end
endfn

; at: how deep, and from bit 8 on which of the folders above are the last of theirs (no line goes on under those)
fn term_tree win:i64 dir:i64 at:i64
  depth = at & 255
  if depth > 4
    ret
  end
  l = static TTREE
  _so = depth * VMAXINO * 8
  _sl = 65536
  s = slice l _so _sl
  n = vfs_list(dir, s)
  o = static TOUT
  for i 0 n
    ino = l.u64[depth * VMAXINO + i]
    p = term_pad(0, depth * 3 + 3)
    for q 0 depth
      if (at >> (8 + q)) & 1 == 0
        o[q * 3] = TLK_BAR
      end
    end
    o[depth * 3] = TLK_TEE
    below = at + 1
    if i == n - 1
      o[depth * 3] = TLK_END
      below += 1 << (8 + depth)
    end
    term_put(win, term_name(p, ino))
    if vfs_kind(ino) == VKIND_DIR
      term_tree(win, ino, below)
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
  dir = tq_get(win, T_CWD)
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
  m = tq_get(win, T_ILEN) - (a - win * 128)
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
      m = tq_get(win, T_ILEN) - (a - win * 128)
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
      m = tq_get(win, T_ILEN) - (a - win * 128)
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
      m = tq_get(win, T_ILEN) - (from - win * 128)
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
  if launch(found) == 0
    term_msg(win, AT_TERM_FULL, s, 2)
    ret
  end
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
; network's; `sound`, `usb` and `touch` name the others
; the line for module i (0 the network's, 1 the sound card's, 2 USB's, 3 the trackpad's and touch screen's): 0 loaded, 1 out, 2 no device, 3 going out, 4 going in,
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
  if i == 3
    ; only known on a laptop that has one, so there is no line for a PC without
    if what == 0
      ret AT_MODT_IN
    end
    if what == 3
      ret AT_MODT_GOOUT
    end
    if what == 4
      ret AT_MODT_GOIN
    end
    ret AT_MODT_OUT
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

; modules learned: what the network's driver has learned, and the user's say in it (docs/SMART.md)
fn term_learned win:i64 in:buf
  t = static TARGS
  if t.u64[TA_N] > 2
    c = in[targ_s(2)]
    if c == 102
      sys_set(SYS_LEARNGO, 3)
      term_say(win, AT_LRN_GOFORGET, 3)
      ret
    end
    if c == 111
      if targ_l(2) == 2
        sys_set(SYS_LEARNGO, 1)
        term_say(win, AT_LRN_GOON, 3)
        ret
      end
      sys_set(SYS_LEARNGO, 2)
      term_say(win, AT_LRN_GOOFF, 3)
      ret
    end
  end
  st = sys_get(SYS_LEARN) & 15
  sn = sys_get(SYS_LEARNSND) & 15
  any = st | sn
  if any == 0
    term_say(win, AT_LRN_NONE, 3)
    ret
  end
  k = AT_LRN_ON
  if st == 2
    k = AT_LRN_TRY
  end
  if st == 4
    k = AT_LRN_FIX
  end
  if st == 3
    k = AT_LRN_OFF
  end
  if st != 0
    term_say(win, k, 3)
  end
  o = static TNAME
  said = st & 3
  if said != 0
    n = lrn_text(o, 0)
    s = slice o 0 n
    term_msg(win, AT_LRN_USE, s, 3)
    n = lrn_text(o, 1)
    s = slice o 0 n
    term_print(win, s, 3)
  end
  if sn != 0
    k = AT_LRN_SON
    if sn == 2
      k = AT_LRN_STRY
    end
    ; that learning is off was said above
    if sn == 3
      k = AT_LRN_OFF
    end
    both = st * 4 + sn
    if both != 15
      term_say(win, k, 3)
    end
    n = lrn_text(o, 2)
    s = slice o 0 n
    term_msg(win, AT_LRN_SUSE, s, 3)
    n = lrn_text(o, 3)
    s = slice o 0 n
    term_print(win, s, 3)
  end
  term_say(win, AT_LRN_HOW, 3)
endfn

fn term_modules win:i64 in:buf
  t = static TARGS
  if t.u64[TA_N] > 1
    if in[targ_s(1)] == 108
      term_learned(win, in)
      ret
    end
    i = 0
    if t.u64[TA_N] > 2
      if in[targ_s(2)] == 115
        i = 1
      end
      if in[targ_s(2)] == 117
        i = 2
      end
      if in[targ_s(2)] == 116
        i = 3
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
  for i 0 4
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
      ; its number, as `kill` takes it, then what it is
      o[0] = TLK_NAME
      p = uw_utoa(o, 1, i)
      p = term_pad(p, 9)
      o[8] = TLK_INK
      a = tw_get(i, W_APP)
      n = app_name(a, nm)
      for q 0 n
        o[p + q] = nm[q]
      end
      p += n
      if tw_get(i, W_MIN) != 0
        o[p] = TLK_MUTED
        o[p + 1] = 40
        o[p + 2] = 109
        o[p + 3] = 105
        o[p + 4] = 110
        o[p + 5] = 41
        p += 6
      end
      s = slice o 0 p
      term_print(win, s, 4)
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

; nothing in the desktop itself; the Terminal as a program has its own (prog/terminal.p)
fn term_past i:i64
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
  cwd = tq_get(win, T_CWD)
  if is_cmd(AT_T_C_HELP) != 0
    term_help(win)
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
    tq_set(win, T_CNT, 0)
    tq_set(win, T_SCR, 0)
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
    hn = tq_get(win, T_HN)
    h = static THIST
    o = static TOUT
    first = imax(hn - 16, 0)
    for i first hn
      base = (win * 16 + i % 16) * 96
      o[0] = TLK_MUTED
      p = uw_utoa(o, 1, i + 1)
      p = term_pad(p, 5)
      o[p] = TLK_INK
      p += 1
      m = h[base + 95]
      for q 0 m
        o[p + q] = h[base + q]
      end
      _so = 0
      _sl = p + m
      s = slice o _so _sl
      term_print(win, s, 4)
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
      tq_set(win, T_CWD, files_path(AT_P_HOME))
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
    tq_set(win, T_CWD, d)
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
  if is_cmd(AT_T_C_RUN) != 0
    term_run(win)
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
    ; crash line: the Terminal reads past the end of a buffer, so that its report names a line of its source (docs/REPORTS.md)
    if s.u8[0] == 108
      if len(s) == 4
        term_past(argc + 200)
        ret
      end
    end
    ; crash this: the Terminal's own window, which is a program too. Any other word is the name of an app: its window
    if s.u8[0] == 116
      id = win & 15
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
  term_put(win, term_name(0, ino))
endfn

; text k in two columns: what stands before its first two blanks, then the rest from column at on, broken between words and kept there.
; how: the colour of the first column and of the second (first << 8 | second)
fn term_two win:i64 k:i64 at:i64 how:i64
  b = static ATB
  o = static TOUT
  n = atext(k)
  e = 0
  while e + 1 < n
    if b[e] == 32
      if b[e + 1] == 32
        break
      end
    end
    e += 1
  end
  o[0] = how >> 8
  for q 0 e
    o[1 + q] = b[q]
  end
  p = e + 1
  if p + 2 > at
    term_put(win, p)
    p = 1
    o[0] = 32
  end
  room = imax(term_cols(win) - at, 12)
  i = e + 2
  while i < n
    p = term_pad(p, at)
    o[at - 1] = how & 255
    j = imin(i + room, n)
    if j < n
      q = j
      while q > i
        if b[q] == 32
          j = q
          break
        end
        q -= 1
      end
    end
    for q i j
      o[p] = b[q]
      p += 1
    end
    term_put(win, p)
    p = 1
    o[0] = 32
    i = j
    while i < n
      if b[i] != 32
        break
      end
      i += 1
    end
  end
endfn

; `help`: what there is, by what it is for. `help <command>`: how that one is used. `help all`: all of them
fn term_help win:i64
  t = static TARGS
  in = static ATIN
  b = static ATB
  if t.u64[TA_N] < 2
    for k AT_TERM_HG1 AT_TERM_HGN
      term_two(win, k, 14, (TLK_MUTED << 8) | TLK_NAME)
    end
    term_say(win, AT_TERM_HGN, 3)
    ret
  end
  a = targ_s(1)
  n = targ_l(1)
  c = slice in a n
  m = atext(AT_TERM_ALL)
  all = uw_eq(b, m, c, n)
  found = 0
  for k AT_TERM_H1 AT_TERM_HEND
    m = atext(k)
    e = 0
    while e < m
      if b[e] == 32
        break
      end
      e += 1
    end
    if all + uw_eq(b, e, c, n) != 0
      term_two(win, k, 28, (TLK_NAME << 8) | TLK_INK)
      found = 1
    end
  end
  if found == 0
    term_msg(win, AT_TERM_NOTFOUND, c, 2)
  end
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
      f = vfs_make(tq_get(win, T_CWD), s, VKIND_FILE)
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
  dir = tq_get(win, T_CWD)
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
  dir = tq_get(win, T_CWD)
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
  n = tq_get(win, T_ILEN)
  ; the command stays above what it says, with the folder it was given in
  o = static TOUT
  p = term_path(win, o)
  for i 0 n
    if p + i < TCOLS
      o[p + i] = in[win * 128 + i]
    end
  end
  l = static TLINES
  at = tq_get(win, T_CNT)
  base = (win * TROWS + at % TROWS) * TERM_STRIDE
  m = imin(p + n, TCOLS)
  l[base] = 1
  l[base + 1] = m
  l[base + TL_PATH] = p
  l[base + TL_END] = 0
  for i 0 m
    l[base + 2 + i] = o[i]
  end
  tq_set(win, T_CNT, at + 1)
  if n > 0
    h = static THIST
    hn = tq_get(win, T_HN)
    hb = (win * 16 + hn % 16) * 96
    m = imin(n, 94)
    for i 0 m
      h[hb + i] = in[win * 128 + i]
    end
    h[hb + 95] = m
    tq_set(win, T_HN, hn + 1)
    nsh_line(win)
    ; an error among what it said marks the command. One that said more than is kept, or cleared the screen, has no line left to mark
    cnt = tq_get(win, T_CNT)
    if cnt > at
      if cnt - at <= TROWS
        e = 1
        from = at + 1
        for i from cnt
          if l[(win * TROWS + i % TROWS) * TERM_STRIDE] == 2
            e = 2
          end
        end
        l[base + TL_END] = e
      end
    end
  end
  tq_set(win, T_ILEN, 0)
  tq_set(win, T_HSEL, 0 - 1)
  tq_set(win, T_SCR, 0)
endfn

; the folder as the command line shows it, into dst: ~ for home, and of a long path its end. Returns the length, 24 at the most
fn term_path win:i64 dst:buf -> i64
  w = static TPATH
  hb = slice w 256 256
  c = tq_get(win, T_CWD)
  home = files_path(AT_P_HOME)
  n = vfs_path(c, w)
  at = 0
  if home != 0
    in = vfs_is_under(c, home)
    if c == home
      in = 1
    end
    if in != 0
      at = vfs_path(home, hb) - 1
      w[at] = 126
    end
  end
  m = n - at
  if m > 24
    at = n - 24
    ; the sign for "something is left out" (apps/gentexts.py)
    w[at] = 133
    m = 24
  end
  for i 0 m
    dst[i] = w[at + i]
  end
  ret m
endfn

fn term_recall win:i64 d:i64
  hn = tq_get(win, T_HN)
  if hn == 0
    ret
  end
  sel = tq_get(win, T_HSEL)
  if sel < 0
    sel = hn
  end
  sel += d
  if sel < imax(hn - 16, 0)
    sel = imax(hn - 16, 0)
  end
  if sel >= hn
    tq_set(win, T_HSEL, 0 - 1)
    tq_set(win, T_ILEN, 0)
    ret
  end
  tq_set(win, T_HSEL, sel)
  h = static THIST
  in = static ATIN
  base = (win * 16 + sel % 16) * 96
  m = h[base + 95]
  for i 0 m
    in[win * 128 + i] = h[base + i]
  end
  tq_set(win, T_ILEN, m)
endfn

; Tab: complete the last word from the names in the current folder
fn term_complete win:i64
  if nsh_complete(win) != 0
    ret
  end
  in = static ATIN
  n = tq_get(win, T_ILEN)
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
  cnt = vfs_list(tq_get(win, T_CWD), s)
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
      tq_set(win, T_ILEN, st + k)
    end
  end
endfn

; ---------------------------------------------------------------- handlers
fn nsh_key win:i64 c:i64 mods:i64
  in = static ATIN
  _so = win * 128
  b = slice in _so 128
  n = tq_get(win, T_ILEN)
  if mods & 4 != 0
    if tq_get(win, T_SA) != tq_get(win, T_SZ)
      if c == 99
        term_copy(win)
        ret
      end
    end
    if c == 99
      if nsh_stop(win) != 0
        ret
      end
    end
    if c == 97
      if n == 0
        ; nothing is typed: all it has said
        cnt = tq_get(win, T_CNT)
        if cnt > 0
          tq_set(win, T_SA, (imax(cnt - TROWS, 0) << 8) + 1)
          tq_set(win, T_SZ, (cnt - 1) << 8 | 255)
        end
        ret
      end
    end
  end
  if c != 212
    if c != 213
      tq_set(win, T_SA, 0)
      tq_set(win, T_SZ, 0)
    end
  end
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
  ; back and forward through what was said: left and right, Page Up and Page Down, the wheel (its turns in the modifiers)
  d = 0
  ; while something is typed, left and right go through that
  if n * either(c, 200, 201) != 0
    tq_set(win, T_ILEN, ln_edit(b, n, 120, c))
    ret
  end
  if either(c, 200, 210) != 0
    d = 6
  end
  if either(c, 201, 211) != 0
    d = 0 - 6
  end
  if c == 212
    d = (mods >> 8) * 3
  end
  if c == 213
    d = 0 - (mods >> 8) * 3
  end
  if d != 0
    tq_set(win, T_SCR, imax(imin(tq_get(win, T_SCR) + d, imin(tq_get(win, T_CNT), TROWS)), 0))
    ret
  end
  if mods == 4
    if c == 108
      tq_set(win, T_CNT, 0)
      ret
    end
  end
  tq_set(win, T_ILEN, ln_edit(b, n, 120, c))
endfn

; the line and the letter under the pointer, as line << 8 | letter, + 1; 0 when the page holds none
fn term_at win:i64 x:i64 y:i64 -> i64
  l = static TLINES
  first = tq_get(win, T_PF)
  last = tq_get(win, T_PL)
  if last <= first
    ret 0
  end
  tm_geo(win, tq_get(win, T_PX) - 24)
  cw1 = tm_g(2)
  i = first
  ty = tq_get(win, T_PY)
  while i < last - 1
    if y < ty + term_h(win, i)
      break
    end
    ty += term_h(win, i)
    i += 1
  end
  base = (win * TROWS + i % TROWS) * TERM_STRIDE
  n = l[base + 1]
  px = x - tq_get(win, T_PX)
  if y < ty
    px = 0
  end
  if y > ty + term_h(win, i)
    ret (i << 8 | n) + 1
  end
  if l[base] == 1
    p = l[base + TL_PATH]
    r = clamp((y - ty - tm_cy()) / tm_g(4), 0, 20)
    k = imax(px - tm_cx(p) + cw1 / 2, 0) / cw1
    b = base + 2
    s = slice l b n
    a = term_row(s, p, r)
    ret (i << 8 | mono_at(s, a, n, imin(k, term_ccols(p)))) + 1
  end
  b = base + 2
  s = slice l b n
  px -= tm_dx(s, l[base])
  ret (i << 8 | mono_at(s, 0, n, imax(px + cw1 / 2, 0) / cw1)) + 1
endfn

; the button went down on the page (hit >> 12 is 1), moved while it was held (2), came up (3)
fn term_press win:i64 hit:i64 x:i64 y:i64
  ph = hit >> 12
  if ph == 0
    ret
  end
  if ph == 1
    tq_set(win, T_SA, 0)
    tq_set(win, T_SZ, 0)
    if y >= tq_get(win, T_PI)
      ; on the line that is typed: the caret goes there
      in = static ATIN
      _so = win * 128
      b = slice in _so 128
      tm_geo(win, tq_get(win, T_PX) - 24)
      w = static TOUT
      p = term_path(win, w)
      n = tq_get(win, T_ILEN)
      cw1 = tm_g(2)
      k = imax(x - tq_get(win, T_PX) - tm_cx(p) + cw1 / 2, 0) / cw1
      a = 0
      cc = term_ccols(p)
      r = clamp((y - tq_get(win, T_PI) - tm_cy() + 8) / tm_g(4), 0, 20)
      for i 0 r
        a = mono_at(b, a, n, cc)
      end
      k = mono_at(b, a, n, imin(k, cc))
      ln_go(b, n, k)
      ret
    end
    tq_set(win, T_SA, term_at(win, x, y))
    tq_set(win, T_SZ, tq_get(win, T_SA))
    ret
  end
  if tq_get(win, T_SA) != 0
    tq_set(win, T_SZ, term_at(win, x, y))
  end
endfn

; the letters of line i that are selected: from << 8 | to, 0 when none is
fn term_part win:i64 i:i64 -> i64
  a = tq_get(win, T_SA)
  z = tq_get(win, T_SZ)
  if a == z
    ret 0
  end
  lo = imin(a, z) - 1
  hi = imax(a, z) - 1
  if i < lo >> 8
    ret 0
  end
  if i > hi >> 8
    ret 0
  end
  l = static TLINES
  base = (win * TROWS + i % TROWS) * TERM_STRIDE
  f = 0
  t = l[base + 1]
  if i == lo >> 8
    f = lo & 255
  end
  if i == hi >> 8
    t = imin(t, hi & 255)
  end
  if l[base] == 1
    ; the folder before a command is not a part of it
    f = imax(f, l[base + TL_PATH])
  end
  if f >= t
    ret 0
  end
  ret f << 8 | t
endfn
; the ground under what is selected of line i, whose letters begin at x; y is the top of its first row
fn tm_soft -> i64
  if tms(TMS_STYLE) == 0
    ret th_soft()
  end
  ret tmc(TC_ACC)
endfn
fn term_mark win:i64 i:i64 x:i64 y:i64
  v = term_part(win, i)
  if v == 0
    ret
  end
  g = static TGEO
  cw1 = g.u64[2]
  l = static TLINES
  base = (win * TROWS + i % TROWS) * TERM_STRIDE
  f = v >> 8
  t = v & 255
  if l[base] == 5
    rrect(x, y + 4, g.u64[1] - 10, term_h(win, i) - 8, pk(3, tm_soft(), 90))
    ret
  end
  if l[base] != 1
    b = base + 2
    s = slice l b t
    rrect(x + tm_dx(s, l[base]) + mono_w(s, 0, f) * cw1, y, mono_w(s, f, t) * cw1, g.u64[4], pk(3, tm_soft(), 90))
    ret
  end
  p = l[base + TL_PATH]
  n = l[base + 1]
  b = base + 2
  s = slice l b n
  cc = term_ccols(p)
  a = p
  r = 0
  while a < t
    e = mono_at(s, a, n, cc)
    u = imax(f, a)
    v = imin(e, t)
    if u < v
      rrect(x + tm_cx(p) + mono_w(s, a, u) * cw1, y + tm_cy() - 1 + r * g.u64[4], mono_w(s, u, v) * cw1, g.u64[4], pk(3, tm_soft(), 90))
    end
    if e == a
      break
    end
    a = e
    r += 1
  end
endfn

; what is selected goes to the clipboard, its signs and pictures left out
static TCP 16384
fn term_copy win:i64
  o = static TCP
  l = static TLINES
  a = tq_get(win, T_SA) - 1
  z = tq_get(win, T_SZ) - 1
  from = imax(imin(a, z) >> 8, tq_get(win, T_CNT) - TROWS)
  to = (imax(a, z) >> 8) + 1
  n = 0
  for i from to
    if i >= tq_get(win, T_CNT)
      break
    end
    if n > 0
      o[n] = 10
      n += 1
    end
    base = (win * TROWS + i % TROWS) * TERM_STRIDE
    v = term_part(win, i)
    f = v >> 8
    e = v & 255
    more = 0
    while f < e
      c = l[base + 2 + f]
      f += 1
      if c >= 32
        if n < 16300
          ; a byte that goes on with a letter is no sign of its own
          if more > 0
            o[n] = c
            n += 1
            more -= 1
          else
            u = slice o n 4
            n += sign_put(u, c)
            more = u8_more(c)
          end
        end
      else
        if c <= TLK_PIC
          ; the room a picture takes
          if l[base + 2 + f] == 32
            f += 1
          end
        end
      end
    end
  end
  if n > 0
    s = slice o 0 n
    clip_set(s)
  end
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

; run program.exe and what follows it, as it was typed: a Windows program in a sealed box, which is a window of its own (prog/box.p)
fn term_run win:i64
  in = static ATIN
  if targ_l(1) == 0
    term_say(win, AT_TERM_RUN_USAGE, 2)
    ret
  end
  so = targ_s(1)
  sl = targ_l(1)
  s = slice in so sl
  f = targ_ino(win, 1)
  if f == 0
    term_msg(win, AT_TERM_NOFILE, s, 2)
    ret
  end
  if vfs_kind(f) == VKIND_DIR
    term_msg(win, AT_TERM_ISDIR, s, 2)
    ret
  end
  at = so + sl
  end_i = at
  if targ_l(2) != 0
    at = targ_s(2)
    end_i = win * 128 + tq_get(win, T_ILEN)
  end
  n = end_i - at
  a = slice in at n
  if box_start(f, a) == 0
    term_say(win, AT_TERM_RUN_USAGE, 2)
  end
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
    dir = tq_get(win, T_CWD)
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
  tq_set(win, T_PC, 1)
  term_msg(win, AT_TERM_PC_GO, s1, 3)
endfn

; import, export file: the transfer drive (shell/xfer.p)
fn term_xfer win:i64 what:i64
  ino = tq_get(win, T_CWD)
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
  tq_set(win, T_XF, what)
  term_say(win, AT_TERM_XF_GO, 3)
endfn

; what the compiler and the transfer drive have to say once they are done
fn term_tick win:i64
  nsh_tick(win)
  if tq_get(win, T_PC) != 0
    o = static TPCO
    ob = slice o 0 500
    r = pcx_result(ob)
    if r != 0 - 1
      tq_set(win, T_PC, 0)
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
  what = tq_get(win, T_XF)
  if what != 0
    r = xf_result()
    if r != 0 - 1
      tq_set(win, T_XF, 0)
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

; ---------------------------------------------------------------- how it looks (docs/DESIGN.md, section 8, command)
; letters of a command that fit on one row, beside a folder of p letters
; where the part win stands and with which letters, for everything that draws it or asks where something is:
; 0 left edge, 1 width, 2 width of a letter, 3 the caret, 4 from line to line, 5 font, 6 classic, 7 this part has the keys, 8 letters before
; the folder in classic
fn tm_geo win:i64 x:i64
  g = static TGEO
  c = tms(TMS_CLASSIC)
  g.u64[0] = x + 14 - c * 2
  g.u64[1] = tq_get(win, T_GW) - 32 - c * 12
  g.u64[2] = tm_cw()
  g.u64[4] = tms_rh()
  g.u64[5] = tms_font()
  g.u64[6] = c
  g.u64[7] = 0
  if as_get(win & 15, TN_ACT) == win >> 4
    g.u64[7] = 1
  end
  g.u64[8] = c * atext(AT_TST_HOST)
endfn
fn tm_g k:i64 -> i64
  g = static TGEO
  ret g.u64[k]
endfn
; from the left edge of what is said to what is typed, behind a folder of p letters; and from the top of a command to its letters
fn tm_cx p:i64 -> i64
  if tm_g(6) != 0
    ret (tm_g(8) + p + 2) * tm_g(2)
  end
  ret 52 + p * tm_g(2)
endfn
fn tm_cy -> i64
  if tm_g(6) != 0
    ret 1
  end
  ret 15
endfn
; the height of a command of n rows, without the air around it
fn tm_ch n:i64 -> i64
  if tm_g(6) != 0
    ret n * tm_g(4)
  end
  ret n * tm_g(4) + 12
endfn
; a line that begins with a picture has no room for it in the classic view
fn tm_dx s:buf kind:i64 -> i64
  if tm_g(6) == 0
    ret 0
  end
  if kind != 4
    ret 0
  end
  if len(s) == 0
    ret 0
  end
  if s[0] > TLK_PIC
    ret 0
  end
  ret 0 - 3 * tm_g(2)
endfn
fn term_ccols p:i64 -> i64
  g = static TGEO
  if g.u64[6] != 0
    ret imax(g.u64[1] / g.u64[2] - g.u64[8] - p - 2, 8)
  end
  ret imax((g.u64[1] - 90) / g.u64[2] - p, 8)
endfn

; the byte of s where row r of a command begins; its folder takes the first p
fn term_row s:buf p:i64 r:i64 -> i64
  cc = term_ccols(p)
  for i 0 r
    p = mono_at(s, p, len(s), cc)
  end
  ret p
endfn
; how many rows the command s takes; the caret needs a place too (typed 1)
fn term_crows s:buf p:i64 typed:i64 -> i64
  cc = term_ccols(p)
  n = len(s)
  rows = 1
  loop
    q = mono_at(s, p, n, cc)
    if q >= n
      if mono_w(s, p, n) + typed > cc
        rows += 1
      end
      break
    end
    p = q
    rows += 1
  end
  ret rows
endfn

; a command: its folder, a sign, and what was typed. st: 0 not ended, 1 ended well, 2 with an error, 3 being typed. Returns its height
fn term_cmd s:buf p:i64 y:i64 st:i64 -> i64
  g = static TGEO
  x = g.u64[0]
  w = g.u64[1]
  cw1 = g.u64[2]
  n = len(s) - p
  cc = term_ccols(p)
  typed = 0
  if st == 3
    typed = 1
  end
  rows = term_crows(s, p, typed)
  h = tm_ch(rows)
  fnt = g.u64[5]
  rh = g.u64[4]
  cl = g.u64[6]
  ps = slice s 0 p
  ty = y + tm_cy() - 8
  cx = x
  if cl != 0
    ty = y + 1
    hb = static ATB
    hn = atext(AT_TST_HOST)
    hs = slice hb 0 hn
    dt(fnt, x + 12, ty, hs, tmc(TC_CMD))
    px = x + 12 + hn * cw1
    dt(fnt, px, ty, ps, tmc(TC_DIR))
    one = static TONE
    one[0] = 36
    os = slice one 0 1
    dt(fnt, px + p * cw1, ty, os, tmc(TC_INK))
    cx = px + (p + 2) * cw1
  else
    my = (h - 18) / 2
    if rows > 1
      my = (rh - 6) / 2
    end
    if typed != 0
      if tms(TMS_STYLE) != 0
        ring = tmc(TC_ACC)
        if g.u64[7] == 0
          ring = mix(tmc(TC_BG), tmc(TC_MUT), 90)
        end
        rrect(x, y, w, h, pk(8, ring, 200))
        rrect(x + 1, y + 1, w - 2, h - 2, pk(7, tmc(TC_FLD), 256))
      else
        ring = th_acc()
        if g.u64[7] == 0
          ring = th_outline()
        end
        rrect(x, y, w, h, pk(8, ring, 200))
        rrect(x + 1, y + 1, w - 2, h - 2, pk(7, th_card(), 256))
        rrect(x + 1, y + 1, w - 2, h - 2, pk(7, th_field(), 256))
      end
    else
      if tms(TMS_STYLE) != 0
        rrect(x, y, w, h, pk(8, tmc(TC_BAR), 256))
      else
        rrect(x, y, w, h, pk(8, th_ink(), 16))
      end
    end
    icon(1, x + 10, y + my, 18, PU_AMBER)
    dt(fnt, x + 34, ty, ps, tmc(TC_MUT))
    cx = x + 34 + p * cw1 + 6
    sc = tmc(TC_ACC)
    if st == 1
      sc = tmc(TC_CMD)
    end
    if st == 2
      ic(54, cx, y + my + 2, 14, tmc(TC_ERR))
    else
      ic(86, cx, y + my + 2, 14, sc)
    end
    cx += 22
  end
  cc1 = tmc(TC_CMD)
  if cl != 0
    cc1 = tmc(TC_INK)
  end
  ; the command itself stands out from what it is given
  e = 0
  while e < n
    if s[p + e] == 32
      break
    end
    e += 1
  end
  b = 0
  for r 0 rows
    a = b
    b = mono_at(s, p + a, p + n, cc) - p
    if typed != 0
      c0 = g.u64[3] >> 32
      a0 = g.u64[3] & 0xffffffff
      sa = imax(imin(c0, a0), a)
      sz = imin(imax(c0, a0), b)
      if sz > sa
        rrect(cx + mono_w(s, p + a, p + sa) * cw1, ty - 1 + r * rh, mono_w(s, p + sa, p + sz) * cw1, rh, pk(3, tm_soft(), 90))
      end
    end
    m = imin(imax(e, a), b)
    ry = ty + r * rh
    if m > a
      _so = p + a
      _sl = m - a
      t = slice s _so _sl
      dt(fnt, cx, ry, t, cc1)
    end
    if b > m
      _so = p + m
      _sl = b - m
      t = slice s _so _sl
      dt(fnt, cx + mono_w(s, p + a, p + m) * cw1, ry, t, tmc(TC_INK))
    end
  end
  ; the caret stands only in the part that has the keys
  if typed * g.u64[7] != 0
    if (tick_real() / 18) % 2 == 0
      at = p + (g.u64[3] >> 32)
      a = p
      r = 0
      while mono_w(s, a, at) >= cc
        a = mono_at(s, a, p + n, cc)
        r += 1
      end
      px = cx + mono_w(s, a, at) * cw1
      cy = ty + r * rh
      k = tms_cursor()
      col = tmc(TC_ACC)
      if tms(TMS_STYLE) == 0
        col = th_acc()
      end
      if k == 0
        rrect(px, cy, 2, rh - 3, pk(1, col, 256))
      end
      if k == 1
        if cl != 0
          col = tmc(TC_INK)
        end
        rrect(px, cy, cw1, rh - 3, pk(0, col, 256))
        ; the letter under it is seen in the colour of the ground
        if at < p + n
          e = mono_at(s, at, p + n, 1)
          if e == at
            e = p + n
          end
          _sl = e - at
          t = slice s at _sl
          dt(fnt, px, cy, t, tmc(TC_BG))
        end
      end
      if k == 2
        rrect(px, cy + rh - 5, cw1, 2, pk(0, col, 256))
      end
    end
  end
  ret h
endfn

; a line with pictures and colours in it
fn term_rich s:buf x:i64 y:i64
  g = static TGEO
  cw1 = g.u64[2]
  n = len(s)
  col = tmc(TC_INK)
  line = mix(tmc(TC_BG), tmc(TC_MUT), 128)
  rh = g.u64[4]
  py = y + (rh - 20) / 2
  pics = 1 - g.u64[6]
  a = 0
  past = n + 1
  for i 0 past
    c = 0
    if i < n
      c = s[i]
    end
    ; letters stay together up to the next sign
    if c < 32
      if i > a
        _sl = i - a
        t = slice s a _sl
        dt(g.u64[5], x + mono_w(s, 0, a) * cw1, y, t, col)
      end
      a = i + 1
      px = x + mono_w(s, 0, i) * cw1
      if c == TLK_DIR
        if pics != 0
          icon(1, px, py, 18, PU_AMBER)
        end
        col = tmc(TC_DIR)
      end
      if c == TLK_FILE
        if pics != 0
          icon(71, px, py, 18, PU_SLATE)
        end
        col = tmc(TC_INK)
      end
      if c == TLK_PIC
        if pics != 0
          icon(8, px, py, 18, PU_ROSE)
        end
        col = tmc(TC_INK)
      end
      if either(c, TLK_BAR, TLK_TEE) != 0
        rrect(px + 8, y - 1, 1, rh, pk(0, line, 256))
      end
      if c == TLK_END
        rrect(px + 8, y - 1, 1, rh / 2 + 1, pk(0, line, 256))
      end
      if either(c, TLK_TEE, TLK_END) != 0
        rrect(px + 9, y + rh / 2 - 1, 11, 1, pk(0, line, 256))
      end
      if c == TLK_MUTED
        col = tmc(TC_MUT)
      end
      if c == TLK_INK
        col = tmc(TC_INK)
      end
      if c == TLK_NAME
        col = tmc(TC_CMD)
      end
    end
  end
endfn

; the height of line i of a window
fn term_h win:i64 i:i64 -> i64
  l = static TLINES
  base = (win * TROWS + i % TROWS) * TERM_STRIDE
  if l[base] == 1
    p = l[base + TL_PATH]
    n = l[base + 1]
    base += 2
    s = slice l base n
    h = tm_ch(term_crows(s, p, 0))
    if tm_g(6) != 0
      ret h
    end
    ret h + 16
  end
  if l[base] == 5
    if tm_g(6) != 0
      ret tm_g(4) * 2
    end
    ret 68
  end
  ret tm_g(4)
endfn
; lines longer than the window is wide are broken again, as after it became narrower or was split: a listing before one of its files, other
; lines between words. The lines of a tree stay whole
static TLNEW 17280
fn term_fold win:i64
  cols = (tq_get(win, T_GW) - 56) / tm_g(2)
  if cols < 20
    ret
  end
  l = static TLINES
  cnt = tq_get(win, T_CNT)
  lo = imax(cnt - TROWS, 0)
  long = 0
  for i lo cnt
    base = (win * TROWS + i % TROWS) * TERM_STRIDE
    if l[base + 1] > cols
      if term_break(win, i, 0, cols) < l[base + 1]
        long = 1
      end
    end
  end
  if long == 0
    ret
  end
  t = static TLNEW
  m = 0
  for i lo cnt
    base = (win * TROWS + i % TROWS) * TERM_STRIDE
    n = l[base + 1]
    a = 0
    loop
      b = term_break(win, i, a, cols)
      o = m % TROWS * TERM_STRIDE
      t[o] = l[base]
      t[o + 1] = b - a
      t[o + TL_PATH] = l[base + TL_PATH]
      t[o + TL_END] = l[base + TL_END]
      for k 0 TCOLS
        if k < b - a
          t[o + 2 + k] = l[base + 2 + a + k]
        end
      end
      m += 1
      a = b
      while a < n
        if l[base + 2 + a] != 32
          break
        end
        if b == n
          break
        end
        a += 1
      end
      if a >= n
        break
      end
    end
  end
  top = imin(m, TROWS) * TERM_STRIDE
  base = win * TROWS * TERM_STRIDE
  for k 0 top
    l[base + k] = t[k]
  end
  tq_set(win, T_CNT, m)
  tq_set(win, T_SCR, 0)
  tq_set(win, T_SA, 0)
  tq_set(win, T_SZ, 0)
endfn
; where the part of line i that begins at letter a ends
fn term_break win:i64 i:i64 a:i64 cols:i64 -> i64
  l = static TLINES
  base = (win * TROWS + i % TROWS) * TERM_STRIDE + 2
  k = l[base - 2]
  n = l[base - 1]
  if n - a <= cols
    ret n
  end
  if either(k, 1, 5) != 0
    ret n
  end
  q = a + cols
  if k == 4
    while q > a
      if l[base + q] - TLK_DIR u<= TLK_PIC - TLK_DIR
        ret q
      end
      q -= 1
    end
    ret n
  end
  while q > a + cols / 2
    if l[base + q] == 32
      ret q
    end
    q -= 1
  end
  q = a + cols
  while q > a + 1
    if u8_in(l[base + q]) == 0
      break
    end
    q -= 1
  end
  ret q
endfn

fn term_part_draw win:i64 x:i64 y:i64 w:i64 h:i64
  tq_set(win, T_GW, w)
  tm_geo(win, x)
  term_fold(win)
  g = static TGEO
  fnt = g.u64[5]
  rh = g.u64[4]
  cl = g.u64[6]
  l = static TLINES
  ; the line being typed, with its folder before it
  o = static TOUT
  in = static ATIN
  p = term_path(win, o)
  n = tq_get(win, T_ILEN)
  for i 0 n
    o[p + i] = in[win * 128 + i]
  end
  k = p + n
  so = slice o 0 k
  ih = tm_ch(term_crows(so, p, 1))
  top = y + 8
  bottom = y + h - 14 - ih
  room = bottom - 8 - top
  cnt = tq_get(win, T_CNT)
  lo = imax(cnt - TROWS, 0)
  last = imax(cnt - tq_get(win, T_SCR), lo)
  first = last
  used = 0
  while first > lo
    lh = term_h(win, first - 1)
    if used + lh > room
      break
    end
    used += lh
    first -= 1
  end
  ; back at the first line: the page is filled from there, and there is no going further back
  if first == lo
    while last < cnt
      lh = term_h(win, last)
      if used + lh > room
        break
      end
      used += lh
      last += 1
    end
    tq_set(win, T_SCR, cnt - last)
  end
  ty = top
  if first - lo + cnt - last > 0
    ty = bottom - 8 - used
  end
  cols = (w - 56) / g.u64[2]
  tx = x + 24
  tq_set(win, T_PF, first)
  tq_set(win, T_PL, last)
  tq_set(win, T_PY, ty)
  tq_set(win, T_PX, tx)
  for i first last
    base = (win * TROWS + i % TROWS) * TERM_STRIDE
    _so = base + 2
    a = l[base]
    _sl = l[base + 1]
    if a != 1
      _sl = imin(_sl, cols)
    end
    s = slice l _so _sl
    if a == 1
      term_cmd(s, l[base + TL_PATH], ty + 8 - cl * 8, l[base + TL_END])
      term_mark(win, i, tx, ty)
    else
      term_mark(win, i, tx, ty)
    end
    if a == 5
      ab = static ATB
      if cl != 0
        dt(fnt, tx, ty + 1, s, tmc(TC_INK))
      else
        app_tile(A_TERM, tx - 2, ty + 6, 44)
        dtf(F_ROWT, tx + 56, ty + 5, s, fit(imax(w - 100, 1), tmc(TC_INK)))
      end
      k = atext(AT_TERM_HINT)
      hs = slice ab 0 k
      if cl != 0
        dtf(fnt, tx, ty + rh + 1, hs, fit(imax(w - 48, 1), tmc(TC_MUT)))
      else
        dtf(F_SMALL, tx + 56, ty + 30, hs, fit(imax(w - 100, 1), tmc(TC_MUT)))
      end
    end
    if a == 4
      term_rich(s, tx + tm_dx(s, 4), ty + 1)
    end
    if a == 0
      dt(fnt, tx, ty + 1, s, tmc(TC_INK))
    end
    if a == 2
      if cl == 0
        col = tmc(TC_ERR)
        if tms(TMS_STYLE) == 0
          col = pu_bar(PU_ROSE)
        end
        rrect(x + 15, ty + 2, 3, rh - 4, pk(1, col, 256))
      end
      dt(fnt, tx, ty + 1, s, tmc(TC_ERR))
    end
    if a == 3
      dt(fnt, tx, ty + 1, s, tmc(TC_MUT))
    end
    ty += term_h(win, i)
  end
  _so = win * 128
  ib = slice in _so 128
  ; the caret of what is typed, and what is selected of it
  c0 = n
  a0 = n
  if ln_is(ib, n) != 0
    c0 = ln(1)
    a0 = ln(2)
  end
  g.u64[3] = c0 << 32 | a0
  tq_set(win, T_PI, ty + 8 - cl * 8)
  _sl = p + n
  so = slice o 0 _sl
  term_cmd(so, p, ty + 8 - cl * 8, 3)
  ; where in all of it this page stands
  if first - lo + cnt - last > 0
    sh = bottom - top - 8
    all = cnt - lo
    th = imax(sh * (last - first) / all, 24)
    sy = top + 4 + (sh - th) * (first - lo) / imax(all - (last - first), 1)
    rrect(x + w - 11, sy, 5, th, pk(2, tmc(TC_INK), 90))
  end
  drag_area(1 + (win >> 4), x + 8, y, w - 16, h - 8)
  cur_area(x + 8, y, w - 16, h - 8, CU_TEXT)
endfn

; its part of the File (1), Edit (2) and View (3) menus of the top bar
; cut, copy, paste and select all: for what is typed, or for what it said when some of that is selected
fn term_edit win:i64
  in = static ATIN
  _so = win * 128
  b = slice in _so 128
  ln_use(b, tq_get(win, T_ILEN))
  ctx_edit(ctx_if(tq_get(win, T_SA) - tq_get(win, T_SZ), T_W_NOSEL))
endfn
