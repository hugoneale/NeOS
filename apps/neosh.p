; apps/neosh.p (compact P-Type): the shell of the Terminal. It cuts a line into commands, fills in what stands for something else ($name, *.txt, ~,
; @place), hands what one command says to the next one (|) or to a file (>), and runs scripts. The commands themselves are apps/cm_*.p, and the older
; ones in apps/terminal.p; their names and their help come from apps/cmds.txt (tools/gencmds.py). docs/COMMANDS.md says how it is used.
; Everything here runs at once, in the round of the desktop that brought the key. What has to wait (wait, every, timer, ping) is a job of the
; Terminal (NSHW), looked at on every tick.

; what comes in and what goes out of a command: two halves, which change places between the commands of a pipe
const NSH_HALF 1048576
static NSHIO 2097152
; the words of the command being run: their letters one after the other, and where each one starts, how long it is, and 1 when it stood in quotes
static NSHAP 32768
const NSH_ARGS 400
static NSHAT 9608
; the lines being worked on, one for each level: a command in a loop, a nickname or a script is a level of its own
const NSH_LINE 1024
const NSH_DEEP 12
static NSHL 12288
static NSHLN 96
; the values of let, the nicknames and the places: 96 of 256 bytes. 0 kind (NV_), 1 letters of the name, 2 the name, 24 letters of the value (2 bytes), 26 it
const NV_LET 1
const NV_NICK 2
const NV_PLACE 3
const NV_N 96
static NSHV 24576
; the words an `each` goes through and the values loops put aside; the text of the scripts that run
static NSHES 65536
static NSHSC 131072
static NSHT 4096
static NSHQ 536
; what a script says on its way into a file or to another command
static NSHSK 1048576
const NQ_ON 0         ; 1: what an older command says goes into the output and not on the screen
const NQ_IN 1         ; the input: where it starts in NSHIO, and how long it is
const NQ_INL 2
const NQ_OUT 3        ; the output
const NQ_OUTL 4
const NQ_CUT 5        ; 1: there was more than fits
const NQ_FAIL 6       ; 1: the command went wrong, 2: it went well and the answer is no (nothing found, files that differ)
const NQ_PIPE 7       ; 1: something comes in
const NQ_TTY 8        ; 1: the output goes on the screen
const NQ_RICH 9       ; 1: it has pictures and colours in it (TLK_ in apps/terminal.p)
const NQ_DEEP 10
const NQ_STOP 11      ; 1: the script was told to end
const NQ_ROUNDS 12    ; how often a loop has gone round since the line was typed
const NQ_CMD 13       ; the number of the command being run
const NQ_AP 14        ; how much of NSHAP, NSHES and NSHSC is in use
const NQ_ES 15
const NQ_SC 16
const NQ_RED 17       ; 1: > a file, 2: >> ; then where its name stands
const NQ_REDS 18
const NQ_REDL 19
const NQ_LESS 20      ; where the name after < stands, + 1
const NQ_LESSL 21
const NQ_WAIT 22      ; the tick `wait` waits for, 0 none
const NQ_KEPT 23      ; 1: the nicknames and places were read from their file
const NQ_NS 24        ; the last part of a path: where it starts and how long it is (nsh_target)
const NQ_NL 25
const NQ_LAST 26      ; how the last command went, for `if ok`: 0 well
const NQ_BODY 27      ; a loop of a script: the part that is done, and the one after else
const NQ_BODYE 28
const NQ_ELSE 29
const NQ_ELSEE 30
const NQ_BACK 31      ; 31 to 62: the folder each part was in before, for `back`
const NQ_WIN 63       ; the part the command was typed in
const NQ_RAW 64       ; 1: files are put together as they are, without an end of line between them
const NQ_SINK 65      ; how much is in NSHSK, + 1; 0: what is said goes on the screen
const NQ_GIVEN 66     ; how much stands in the input before the first command of a pipe, + 1
const NSH_ROUNDS 20000
const NSH_FAR 0x4000000000000000   ; the tick `input` waits for: until a line is typed
; what a Terminal waits for: 32 of 512 bytes
const NJ_KIND 0      ; 0 nothing, 1 the rest of a line, 2 the rest of a script, 3 a command again and again, 4 a timer, 5 an answer of the network
const NJ_DUE 1
const NJ_STEP 2
const NJ_LEFT 3
const NJ_LEN 4
const NJ_INO 5
const NJ_POS 6
const NJ_ID 7        ; the number the part knows it by, 0 when nobody has it
const NJ_TEXT 64
static NSHW 16384
static NSHJ 8

fn nq k:i64 -> i64
  q = static NSHQ
  ret q.u64[k]
endfn
fn nq_set k:i64 v:i64
  q = static NSHQ
  q.u64[k] = v
endfn
; the place of the job whose number a Terminal carries in its cell T_JB, so that it goes with its tab; -1 when there is none
fn njob_at id:i64 -> i64
  if id == 0
    ret 0 - 1
  end
  w = static NSHW
  j = id & 31
  if w.u64[j * 64 + NJ_ID] != id
    ret 0 - 1
  end
  ret j
endfn
fn njob_get win:i64 k:i64 -> i64
  j = njob_at(tq_get(win, T_JB))
  if j < 0
    ret 0
  end
  w = static NSHW
  ret w.u64[j * 64 + k]
endfn
fn njob_set win:i64 k:i64 v:i64
  w = static NSHW
  j = njob_at(tq_get(win, T_JB))
  if j < 0
    if v == 0
      ret
    end
    ; a free place, or the one whose job should have gone on longest ago: its tab was closed
    j = 0
    for i 0 32
      if w.u64[i * 64 + NJ_KIND] == 0
        j = i
        break
      end
      if w.u64[i * 64 + NJ_DUE] < w.u64[j * 64 + NJ_DUE]
        j = i
      end
    end
    for i 0 NJ_ID
      w.u64[j * 64 + i] = 0
    end
    c = static NSHJ
    c.u64[0] = c.u64[0] + 1
    id = (tick_real() & 0xffffff) << 24 | (c.u64[0] & 0xffff) << 8 | 128 | j
    w.u64[j * 64 + NJ_ID] = id
    tq_set(win, T_JB, id)
  end
  w.u64[j * 64 + k] = v
  if k == NJ_KIND
    if v == 0
      w.u64[j * 64 + NJ_ID] = 0
      tq_set(win, T_JB, 0)
    end
  end
endfn
; is it time for the job with this number? A tab that does not show asks (apps/termwin.p)
fn nsh_due id:i64 -> i64
  j = njob_at(id)
  if j < 0
    ret 0
  end
  w = static NSHW
  if w.u64[j * 64 + NJ_KIND] == 5
    ret 1
  end
  ret is_ge(tick_real(), w.u64[j * 64 + NJ_DUE])
endfn

; The large rooms (NSHIO, CMW, CML, CMLX, NSHSK) are 6 MB in all, and every Terminal is a program of its own. So none of them is there at
; the start: tools/lateprog.py takes them out of the heading, and a command asks for what it needs just before it writes there. What a
; room has once it keeps. k: 0 both halves of NSHIO, 1 CMW, 2 CML, 3 CMLX, 4 NSHSK. n: how many bytes from its start. 0: no memory
static NSHM 40
const NSH_FEW 65536
fn nsh_need k:i64 n:i64 -> i64
  m = static NSHM
  if n <= m.u64[k]
    ret 1
  end
  ; the first 64 KB, then all there is: whoever needs more than a little often needs a lot
  z = NSH_FEW
  if n > z
    z = NSH_HALF
    if k == 1
      z = NSH_HALF * 2
    end
    if btw(k, 2, 3) != 0
      z = NSH_HALF / 2
    end
  end
  r = 0
  if k == 0
    o = static NSHIO
    r = mc_room(slice(o, 0, z), slice(o, z - 16, 16))
    if r != 0
      r = mc_room(slice(o, NSH_HALF, z), slice(o, NSH_HALF + z - 16, 16))
    end
  end
  if k == 1
    w = static CMW
    r = mc_room(slice(w, 0, z), slice(w, z - 16, 16))
  end
  if k == 2
    t = static CML
    r = mc_room(slice(t, 0, z), slice(t, z - 16, 16))
  end
  if k == 3
    x = static CMLX
    r = mc_room(slice(x, 0, z), slice(x, z - 16, 16))
  end
  if k == 4
    s = static NSHSK
    r = mc_room(slice(s, 0, z), slice(s, z - 16, 16))
  end
  if r == 0
    nq_set(NQ_CUT, 1)
    nsh_fail("the PC has no memory left for this")
    ret 0
  end
  m.u64[k] = z
  ret 1
endfn

; ---------------------------------------------------------------- what a command says
fn out s:buf
  q = static NSHQ
  o = static NSHIO
  at = q.u64[NQ_OUTL]
  n = len(s)
  if at + n > NSH_HALF
    q.u64[NQ_CUT] = 1
    n = NSH_HALF - at
  end
  if nsh_need(0, at + n) == 0
    ret
  end
  b = q.u64[NQ_OUT] + at
  for i 0 n
    o[b + i] = s[i]
  end
  q.u64[NQ_OUTL] = at + n
endfn
fn out_c c:i64
  q = static NSHQ
  o = static NSHIO
  at = q.u64[NQ_OUTL]
  if at >= NSH_HALF
    q.u64[NQ_CUT] = 1
    ret
  end
  if nsh_need(0, at + 1) == 0
    ret
  end
  o[q.u64[NQ_OUT] + at] = c
  q.u64[NQ_OUTL] = at + 1
endfn
fn out_nl
  out_c(10)
endfn
fn out_sp n:i64
  for i 0 n
    out_c(32)
  end
endfn
; a part of the input
fn out_in a:i64 n:i64
  o = static NSHIO
  out(slice(o, nq(NQ_IN) + a, n))
endfn
fn out_line s:buf
  out(s)
  out_c(10)
endfn
static NSHN 64
fn out_num v:i64
  b = static NSHN
  n = uw_itoa(b, 0, v)
  out(slice(b, 0, n))
endfn
; a number in w letters, at the right
fn out_numw v:i64 w:i64
  b = static NSHN
  n = uw_itoa(b, 0, v)
  out_sp(imax(w - n, 0))
  out(slice(b, 0, n))
endfn
; two digits
fn out_2 v:i64
  out_c(48 + v / 10 % 10)
  out_c(48 + v % 10)
endfn
; bytes as people say them, at the right of w letters
fn out_size v:i64 w:i64
  b = static NSHN
  n = fsize(v, b)
  out_sp(imax(w - n, 0))
  out(slice(b, 0, n))
endfn
; the colour of what follows, where the output is seen
fn out_col c:i64
  if nq(NQ_TTY) != 0
    nq_set(NQ_RICH, 1)
    out_c(c)
  end
endfn
; "name      value": the name quiet, the value from letter 16 on
fn out_key s:buf
  out_col(TLK_MUTED)
  out(s)
  out_sp(imax(16 - len(s), 1))
  out_col(TLK_INK)
endfn
fn out_kv s:buf v:buf
  out_key(s)
  out_line(v)
endfn
fn out_kn s:buf v:i64
  out_key(s)
  out_num(v)
  out_nl()
endfn
fn out_name ino:i64
  b = static NSHN
  n = vfs_name(ino, b)
  out(slice(b, 0, n))
endfn
static NSHP 2048
fn out_path ino:i64
  b = static NSHP
  n = vfs_path(ino, b)
  out(slice(b, 0, n))
endfn
; the path of ino as seen from folder top: without what is above it
fn out_under ino:i64 top:i64
  b = static NSHP
  m = vfs_path(top, b)
  n = vfs_path(ino, b)
  if ino == top
    out(".")
    ret
  end
  if vfs_is_under(ino, top) != 0
    if m > 1
      m += 1
    end
    out(slice(b, m, n - m))
    ret
  end
  out(slice(b, 0, n))
endfn

; ---------------------------------------------------------------- what went wrong
; a then b, as an error on the screen, whatever the output goes to
fn nsh_err a:buf b:buf
  o = static NSHT
  n = imin(len(a), 400)
  for i 0 n
    o[i] = a[i]
  end
  m = imin(len(b), 400)
  for i 0 m
    o[n + i] = b[i]
  end
  s = slice(o, 0, n + m)
  term_print(nq(NQ_WIN), s, 2)
  nq_set(NQ_FAIL, 1)
endfn
fn nsh_fail a:buf
  nsh_err(a, slice(a, 0, 0))
endfn
fn nsh_note a:buf
  term_print(nq(NQ_WIN), a, 3)
endfn
; word k of the command in an error
fn nsh_errk a:buf k:i64
  p = static NSHAP
  nsh_err(a, slice(p, arg_s(k), arg_l(k)))
endfn
fn cmx c:i64 -> i64
  x = static CMOX
  ret x.u32[c]
endfn
fn nsh_usage
  h = static CMH
  a = cmx(nq(NQ_CMD))
  n = h[a] + h[a + 1] * 256
  nsh_err("usage: ", slice(h, a + 2, n))
endfn

; ---------------------------------------------------------------- the words of a command
fn arg_n -> i64
  t = static NSHAT
  ret t.u64[0]
endfn
fn arg_s k:i64 -> i64
  t = static NSHAT
  if k >= t.u64[0]
    ret 0
  end
  ret t.u64[1 + k * 3]
endfn
fn arg_l k:i64 -> i64
  t = static NSHAT
  if k >= t.u64[0]
    ret 0
  end
  ret t.u64[2 + k * 3]
endfn
fn arg_q k:i64 -> i64
  t = static NSHAT
  if k >= t.u64[0]
    ret 0
  end
  ret t.u64[3 + k * 3]
endfn
fn arg_is k:i64 s:buf -> i64
  p = static NSHAP
  if k >= arg_n()
    ret 0
  end
  n = arg_l(k)
  ret uw_eq(slice(p, arg_s(k), n), n, s, len(s))
endfn
fn arg_drop k:i64
  t = static NSHAT
  n = t.u64[0]
  from1 = k + 1
  for i from1 n
    for j 1 4
      t.u64[(i - 1) * 3 + j] = t.u64[i * 3 + j]
    end
  end
  t.u64[0] = n - 1
endfn
; where option s is, -1 when it was not given. An option is a word with - before it, and may be shortened: -long, -lon, -l
fn nsh_optk s:buf -> i64
  p = static NSHAP
  n = arg_n()
  for k 1 n
    a = arg_s(k)
    l = arg_l(k)
    if (arg_q(k) ^ 1) * is_gt(l, 1) * is_le(l, len(s) + 1) != 0
      if p[a] == 45
        ok = 1
        for i 1 l
          if p[a + i] != s[i - 1]
            ok = 0
            break
          end
        end
        if ok != 0
          ret k
        end
      end
    end
  end
  ret 0 - 1
endfn
fn nsh_opt s:buf -> i64
  k = nsh_optk(s)
  if k < 0
    ret 0
  end
  arg_drop(k)
  ret 1
endfn
; an option with a word after it: where that word stands << 16 | how long it is, -1 when the option was not given
fn nsh_optv s:buf -> i64
  k = nsh_optk(s)
  if k < 0
    ret 0 - 1
  end
  v = arg_s(k + 1) << 16 | arg_l(k + 1)
  if k + 1 < arg_n()
    arg_drop(k + 1)
  end
  arg_drop(k)
  ret v
endfn
; after the options were taken: are there from lo to hi words behind the command's name, and no option nobody knows? Says so when not
fn nsh_ok lo:i64 hi:i64 -> i64
  p = static NSHAP
  n = arg_n()
  for k 1 n
    a = arg_s(k)
    if (arg_q(k) ^ 1) * is_gt(arg_l(k), 1) != 0
      if p[a] == 45
        if btw(p[a + 1], 48, 57) + btw(p[a + 1], 46, 46) == 0
          nsh_errk("no such option: ", k)
          nsh_usage()
          ret 0
        end
      end
    end
  end
  if n - 1 < lo
    nsh_usage()
    ret 0
  end
  if n - 1 > hi
    nsh_usage()
    ret 0
  end
  ret 1
endfn
; 1 or 0, where a comparison is one part of a sum
fn is_eq a:i64 b:i64 -> i64
  if a == b
    ret 1
  end
  ret 0
endfn
fn is_ne a:i64 b:i64 -> i64
  if a != b
    ret 1
  end
  ret 0
endfn
fn is_lt a:i64 b:i64 -> i64
  if a < b
    ret 1
  end
  ret 0
endfn
fn is_gt a:i64 b:i64 -> i64
  ret is_lt(b, a)
endfn
fn is_le a:i64 b:i64 -> i64
  ret is_lt(b, a) ^ 1
endfn
fn is_ge a:i64 b:i64 -> i64
  ret is_lt(a, b) ^ 1
endfn
fn btw c:i64 lo:i64 hi:i64 -> i64
  if c < lo
    ret 0
  end
  if c > hi
    ret 0
  end
  ret 1
endfn
; word k is a whole number, with a minus if it has one
fn arg_isnum k:i64 -> i64
  p = static NSHAP
  a = arg_s(k)
  n = arg_l(k)
  i = 0
  if n > 1
    if p[a] == 45
      i = 1
    end
  end
  if i >= n
    ret 0
  end
  while i < n
    if btw(p[a + i], 48, 57) == 0
      ret 0
    end
    i += 1
  end
  ret is_lt(n, 19)
endfn
fn arg_num k:i64 -> i64
  p = static NSHAP
  a = arg_s(k)
  n = arg_l(k)
  ret nsh_num(slice(p, a, n))
endfn
fn nsh_num s:buf -> i64
  n = len(s)
  v = 0
  i = 0
  neg = 0
  if n > 0
    if s[0] == 45
      neg = 1
      i = 1
    end
  end
  while i < n
    c = s[i]
    if btw(c, 48, 57) == 0
      break
    end
    v = v * 10 + c - 48
    i += 1
  end
  if neg != 0
    ret 0 - v
  end
  ret v
endfn
; a size: 500, 10k, 2m, 1g; -1 when it is none
fn arg_size v:i64 -> i64
  p = static NSHAP
  a = v >> 16
  n = v & 65535
  if n == 0
    ret 0 - 1
  end
  if btw(p[a], 48, 57) == 0
    ret 0 - 1
  end
  r = nsh_num(slice(p, a, n))
  for i 0 n
    c = p[a + i] | 32
    if c == 'k'
      ret r * 1024
    end
    if c == 'm'
      ret r * 1048576
    end
    if c == 'g'
      ret r * 1073741824
    end
  end
  ret r
endfn
fn arg_v k:i64 -> i64
  ret arg_s(k) << 16 | arg_l(k)
endfn

; ---------------------------------------------------------------- files
fn nsh_cwd -> i64
  ret tq_get(nq(NQ_WIN), T_CWD)
endfn
fn nsh_at k:i64 -> i64
  p = static NSHAP
  n = arg_l(k)
  if n == 0
    ret 0
  end
  ret afs_resolve(nsh_cwd(), slice(p, arg_s(k), n))
endfn
; word k as something that is there, 0 and an error when it is not
fn nsh_ino k:i64 -> i64
  i = nsh_at(k)
  if i == 0
    nsh_errk("there is no ", k)
  end
  ret i
endfn
fn nsh_file k:i64 -> i64
  i = nsh_ino(k)
  if i == 0
    ret 0
  end
  if vfs_kind(i) == VKIND_DIR
    nsh_errk("this is a folder: ", k)
    ret 0
  end
  ret i
endfn
fn nsh_dir k:i64 -> i64
  i = nsh_ino(k)
  if i == 0
    ret 0
  end
  if vfs_kind(i) != VKIND_DIR
    nsh_errk("this is not a folder: ", k)
    ret 0
  end
  ret i
endfn
; where the new thing of path p[a..a+n] goes: its folder, or 0; the name it gets is then p[NQ_NS .. + NQ_NL]
fn nsh_target a:i64 n:i64 -> i64
  p = static NSHAP
  while n > 1
    if p[a + n - 1] != 47
      break
    end
    n -= 1
  end
  at = 0 - 1
  for i 0 n
    if p[a + i] == 47
      at = i
    end
  end
  d = nsh_cwd()
  if at == 0
    d = 1
  end
  if at > 0
    d = afs_resolve(d, slice(p, a, at))
  end
  nq_set(NQ_NS, a + at + 1)
  nq_set(NQ_NL, n - at - 1)
  if d != 0
    if vfs_kind(d) != VKIND_DIR
      d = 0
    end
  end
  ret d
endfn
; may something be written in folder or file i? Says so when not
fn nsh_may i:i64 -> i64
  if files_writable(i) != 0
    ret 1
  end
  b = static NSHP
  n = vfs_path(i, b)
  nsh_err("this belongs to NeOS and is not changed: ", slice(b, 0, n))
  ret 0
endfn
; the file of path p[a..a+n], made when it is not there; 0 and an error when that cannot be
fn nsh_mkfile a:i64 n:i64 -> i64
  p = static NSHAP
  s = slice(p, a, n)
  i = 0
  if n > 0
    i = afs_resolve(nsh_cwd(), s)
  end
  if i != 0
    if vfs_kind(i) == VKIND_DIR
      nsh_err("this is a folder: ", s)
      ret 0
    end
    if nsh_may(i) == 0
      ret 0
    end
    ret i
  end
  d = nsh_target(a, n)
  if d == 0
    nsh_err("there is no such folder: ", s)
    ret 0
  end
  if nsh_may(d) == 0
    ret 0
  end
  if nsh_goodname() == 0
    ret 0
  end
  i = vfs_make(d, slice(p, nq(NQ_NS), nq(NQ_NL)), VKIND_FILE)
  if i == 0
    nsh_err("this cannot be made: ", s)
  end
  ret i
endfn
; is the name nsh_target found one that a file may have?
fn nsh_goodname -> i64
  p = static NSHAP
  n = nq(NQ_NL)
  s = slice(p, nq(NQ_NS), n)
  if n == 0
    nsh_fail("a name is missing")
    ret 0
  end
  if n > 31
    nsh_err("a name has 31 letters at the most: ", s)
    ret 0
  end
  if s[0] == 46
    if n == 1
      nsh_err("not a name: ", s)
      ret 0
    end
    if is_eq(n, 2) * is_eq(s[1], 46) != 0
      nsh_err("not a name: ", s)
      ret 0
    end
  end
  ret 1
endfn

; ---------------------------------------------------------------- what comes in
fn inp_s -> i64
  ret nq(NQ_IN)
endfn
fn inp_l -> i64
  ret nq(NQ_INL)
endfn
; the letter after the last one of the line that starts at p
fn inp_eol p:i64 -> i64
  o = static NSHIO
  n = inp_l()
  s = slice(o, inp_s(), n)
  while p < n
    if s[p] == 10
      break
    end
    p += 1
  end
  ret p
endfn
fn inp_at p:i64 -> i64
  o = static NSHIO
  if p >= inp_l()
    ret 0
  end
  ret o[inp_s() + p]
endfn
; add file ino to what comes in. 0 and an error when it does not fit
fn inp_add ino:i64 -> i64
  o = static NSHIO
  at = nq(NQ_INL)
  n = afs_size(ino)
  if nsh_need(0, imin(at + n + 1, NSH_HALF)) == 0
    ret 0
  end
  if at > 0
    if is_ne(o[inp_s() + at - 1], 10) * is_eq(nq(NQ_RAW), 0) != 0
      if at < NSH_HALF
        o[inp_s() + at] = 10
        at += 1
      end
    end
  end
  if at + n > NSH_HALF
    nsh_fail("too large, a command takes 1 MB at a time: ")
    ret 0
  end
  if n > 0
    m = afs_read(ino, 0, slice(o, inp_s() + at, n), n)
    if m < n
      nsh_fail("could not be read to its end")
      ret 0
    end
  end
  nq_set(NQ_INL, at + n)
  ret 1
endfn
; the input of a command on text: the files from word k on, or what comes through the pipe. 0 and an error when there is neither
fn nsh_gather k:i64 -> i64
  n = arg_n()
  if k >= n
    if nq(NQ_PIPE) == 0
      nsh_fail("name a file, or let something come in with |")
      ret 0
    end
    ret 1
  end
  nq_set(NQ_INL, 0)
  for i k n
    f = nsh_file(i)
    if f == 0
      ret 0
    end
    if inp_add(f) == 0
      ret 0
    end
  end
  ret 1
endfn

; ---------------------------------------------------------------- values, nicknames, places
fn nv_eq i:i64 kind:i64 s:buf -> i64
  v = static NSHV
  b = i * 256
  if v[b] != kind
    ret 0
  end
  n = v[b + 1]
  ret uw_eq(slice(v, b + 2, n), n, s, len(s))
endfn
fn nv_find kind:i64 s:buf -> i64
  for i 0 NV_N
    if nv_eq(i, kind, s) != 0
      ret i
    end
  end
  ret 0 - 1
endfn
fn nv_len i:i64 -> i64
  v = static NSHV
  ret v[i * 256 + 24] + v[i * 256 + 25] * 256
endfn
fn nv_set kind:i64 s:buf x:buf -> i64
  v = static NSHV
  n = len(s)
  m = len(x)
  if n > 22
    nsh_err("too long a name: ", s)
    ret 0
  end
  if m > 230
    nsh_err("too long, 230 letters at the most: ", s)
    ret 0
  end
  i = nv_find(kind, s)
  if i < 0
    for j 0 NV_N
      if v[j * 256] == 0
        i = j
        break
      end
    end
  end
  if i < 0
    nsh_fail("no room for another name. forget takes one away")
    ret 0
  end
  b = i * 256
  v[b] = kind
  v[b + 1] = n
  for j 0 n
    v[b + 2 + j] = s[j]
  end
  v[b + 24] = m & 255
  v[b + 25] = m >> 8
  for j 0 m
    v[b + 26 + j] = x[j]
  end
  ret 1
endfn
fn nv_num kind:i64 s:buf x:i64 -> i64
  b = static NSHN
  n = uw_itoa(b, 0, x)
  ret nv_set(kind, s, slice(b, 0, n))
endfn
fn nsh_isname c:i64 -> i64
  if btw(c | 32, 'a', 'z') != 0
    ret 1
  end
  if btw(c, 48, 57) != 0
    ret 1
  end
  ret is_eq(c, 95)
endfn

; ---------------------------------------------------------------- from a line to words
fn nw_c c:i64
  p = static NSHAP
  a = nq(NQ_AP)
  if a < 32768
    p[a] = c
    nq_set(NQ_AP, a + 1)
  end
endfn
fn nw_s s:buf
  n = len(s)
  for i 0 n
    nw_c(s[i])
  end
endfn
; the word that began at a is done
fn arg_add a:i64 quoted:i64
  t = static NSHAT
  n = t.u64[0]
  if n >= NSH_ARGS
    ret
  end
  t.u64[1 + n * 3] = a
  t.u64[2 + n * 3] = nq(NQ_AP) - a
  t.u64[3 + n * 3] = quoted
  t.u64[0] = n + 1
endfn
; does name s fit pattern p, where * is any letters and ? is one? Large and small letters are the same
fn nsh_fits p:buf s:buf -> i64
  i = 0
  j = 0
  n = len(s)
  m = len(p)
  star = 0 - 1
  back = 0
  while i < n
    c = 0
    if j < m
      c = p[j]
    end
    if c == 42
      star = j
      back = i
      j += 1
    else
      hit = 0
      if j < m
        hit = is_eq(files_lower(c), files_lower(s[i]))
        if c == 63
          hit = 1
        end
      end
      if hit != 0
        i += 1
        j += 1
      else
        if star < 0
          ret 0
        end
        back += 1
        i = back
        j = star + 1
      end
    end
  end
  while j < m
    if p[j] != 42
      ret 0
    end
    j += 1
  end
  ret 1
endfn
static NSHG 65536
; the word from a on has a star in it: put the names that fit in its place, 0 when none does
fn arg_glob a:i64 -> i64
  p = static NSHAP
  g = static NSHG
  e = nq(NQ_AP)
  at = a - 1
  for i a e
    if p[i] == 47
      at = i
    end
  end
  d = nsh_cwd()
  if at == a
    d = 1
  end
  if at > a
    d = afs_resolve(d, slice(p, a, at - a))
  end
  if d == 0
    ret 0
  end
  n = vfs_list(d, slice(g, 0, 65536))
  found = 0
  nm = static NSHN
  for i 0 n
    l = vfs_name(g.u64[i], nm)
    ok = nsh_fits(slice(p, at + 1, e - at - 1), slice(nm, 0, l))
    ; what starts with a point is only meant when the pattern starts with one
    if nm[0] == 46
      if p[at + 1] != 46
        ok = 0
      end
    end
    if ok != 0
      b = nq(NQ_AP)
      to2 = at + 1
      for q a to2
        nw_c(p[q])
      end
      nw_s(slice(nm, 0, l))
      arg_add(b, 1)
      found += 1
    end
  end
  ret found
endfn
; $name in line d at i: its value goes to the word. Returns where the line goes on
fn nsh_dollar d:i64 i:i64 e:i64 -> i64
  l = static NSHL
  b = d * NSH_LINE
  j = i + 1
  while j < e
    if nsh_isname(l[b + j]) == 0
      break
    end
    j += 1
  end
  if j == i + 1
    nw_c(36)
    ret j
  end
  k = nv_find(NV_LET, slice(l, b + i + 1, j - i - 1))
  if k >= 0
    v = static NSHV
    nw_s(slice(v, k * 256 + 26, nv_len(k)))
    ret j
  end
  nsh_word(slice(l, b + i + 1, j - i - 1))
  ret j
endfn
; names that always have a value
fn nsh_word s:buf
  b = static NSHP
  n = len(s)
  if uw_eq(s, n, "here", 4) != 0
    nw_s(slice(b, 0, vfs_path(nsh_cwd(), b)))
  end
  if uw_eq(s, n, "home", 4) != 0
    nw_s(slice(b, 0, vfs_path(files_path(AT_P_HOME), b)))
  end
  if uw_eq(s, n, "today", 5) != 0
    nw_s(slice(b, 0, cm_ymd(b, 0, cm_today())))
  end
  if uw_eq(s, n, "ok", 2) != 0
    nw_c(49 - nq(NQ_LAST))
  end
endfn
; the letters a..e of line d as the words of a command. how: 1 a star stays a star, 2 > and < are words like others
fn nsh_args d:i64 a:i64 e:i64 how:i64
  l = static NSHL
  b = d * NSH_LINE
  nq_set(NQ_AP, 0)
  nq_set(NQ_RED, 0)
  nq_set(NQ_LESS, 0)
  t = static NSHAT
  t.u64[0] = 0
  red = 0
  i = a
  while i < e
    c = l[b + i]
    if either(c, 32, 9) != 0
      i += 1
      cont
    end
    if c == 35
      break
    end
    if how & 2 == 0
      if c == 62
        red = 1
        i += 1
        if i < e
          if l[b + i] == 62
            red = 2
            i += 1
          end
        end
        cont
      end
      if c == 60
        red = 3
        i += 1
        cont
      end
    end
    ; one word
    w = nq(NQ_AP)
    quoted = 0
    star = 0
    in = 0
    if c == 126
      i = nsh_home(d, i, e)
    end
    if c == 64
      i = nsh_place(d, i, e)
    end
    while i < e
      c = l[b + i]
      if in == 0
        if either(c, 32, 9) != 0
          break
        end
        if how & 2 == 0
          if either(c, 60, 62) != 0
            break
          end
        end
      end
      if c == 92
        ; \ takes the meaning of the sign after it away, and stays itself before anything else
        x = 0
        if i + 1 < e
          x = l[b + i + 1]
        end
        if nsh_sign(x) * is_ne(in, 39) != 0
          nw_c(x)
          i += 2
          cont
        end
      end
      if in == 0
        if either(c, 34, 39) != 0
          in = c
          quoted = 1
          i += 1
          cont
        end
        if either(c, 42, 63) != 0
          star = 1
        end
      else
        if c == in
          in = 0
          i += 1
          cont
        end
      end
      if is_eq(c, 36) * is_ne(in, 39) != 0
        i = nsh_dollar(d, i, e)
        cont
      end
      nw_c(c)
      i += 1
    end
    if red != 0
      if red == 3
        nq_set(NQ_LESS, w + 1)
        nq_set(NQ_LESSL, nq(NQ_AP) - w)
      else
        nq_set(NQ_RED, red)
        nq_set(NQ_REDS, w)
        nq_set(NQ_REDL, nq(NQ_AP) - w)
      end
      red = 0
      cont
    end
    if star * (quoted ^ 1) * ((how & 1) ^ 1) != 0
      if arg_glob(w) != 0
        cont
      end
    end
    arg_add(w, quoted)
  end
  if red != 0
    nsh_fail("the name of a file is missing after > or <")
  end
endfn
fn nsh_sign c:i64 -> i64
  ; space " ' $ * ? | ; > < \ # & ~ @
  if either(c, 32, 34) + either(c, 39, 36) + either(c, 42, 63) + either(c, 124, 59) != 0
    ret 1
  end
  ret is_ne((either(c, 62, 60) + either(c, 92, 35) + either(c, 38, 126) + either(c, 64, 64)), 0)
endfn
; ~ at the start of a word is the home folder
fn nsh_home d:i64 i:i64 e:i64 -> i64
  l = static NSHL
  c = 32
  if i + 1 < e
    c = l[d * NSH_LINE + i + 1]
  end
  if either(c, 32, 47) == 0
    ret i
  end
  b = static NSHP
  nw_s(slice(b, 0, vfs_path(files_path(AT_P_HOME), b)))
  ret i + 1
endfn
; @name at the start of a word is a place, when there is one of that name
fn nsh_place d:i64 i:i64 e:i64 -> i64
  l = static NSHL
  b = d * NSH_LINE
  j = i + 1
  while j < e
    if nsh_isname(l[b + j]) == 0
      break
    end
    j += 1
  end
  k = nv_find(NV_PLACE, slice(l, b + i + 1, j - i - 1))
  if k < 0
    ret i
  end
  v = static NSHV
  nw_s(slice(v, k * 256 + 26, nv_len(k)))
  ret j
endfn

; ---------------------------------------------------------------- names of commands
; what s is the name of: the number of the command << 2 | what kind of name it is (tools/gencmds.py), -1 nothing
fn cm_find s:buf -> i64
  t = static CMNT
  n = len(t)
  m = len(s)
  p = 0
  while p < n
    l = t[p]
    if l == m
      ok = 1
      for i 0 m
        if t[p + 4 + i] != files_lower(s[i])
          ok = 0
          break
        end
      end
      if ok != 0
        ret (t[p + 1] + t[p + 2] * 256) << 2 | t[p + 3]
      end
    end
    p += 4 + l
  end
  ret 0 - 1
endfn
fn cm_how c:i64 -> i64
  k = static CMK
  ret k[c * 2 + 1]
endfn
; the name of command c (its kind 0 name) into dst
fn cm_name c:i64 dst:buf -> i64
  t = static CMNT
  n = len(t)
  p = 0
  while p < n
    l = t[p]
    if is_eq(t[p + 3], 0) * is_eq(t[p + 1] + t[p + 2] * 256, c) != 0
      for i 0 l
        dst[i] = t[p + 4 + i]
      end
      ret l
    end
    p += 4 + l
  end
  ret 0
endfn
; the name that command c has in apps/terminal.p
fn cm_old c:i64 dst:buf -> i64
  t = static CMO
  p = 0
  for i 0 c
    p += 1 + t[p]
  end
  l = t[p]
  for i 0 l
    dst[i] = t[p + 1 + i]
  end
  ret l
endfn
; is s the name of something that has nothing to do here? Then it is said why. NSHNO: the sentence starts there, its length
fn cm_none s:buf -> i64
  t = static CMNO
  e = len(t)
  p = 0
  while p < e
    a = p
    p += 1 + t[p]
    while t[p] != 0
      n = t[p]
      if uw_eq(slice(t, p + 1, n), n, s, len(s)) != 0
        nsh_fail(slice(t, a + 1, t[a]))
        ret 1
      end
      p += 1 + n
    end
    p += 1
  end
  ret 0
endfn
fn nsh_unknown s:buf r:i64
  if r < 0
    if cm_none(s) != 0
      ret
    end
    nsh_err("command not found: ", s)
    nsh_near(s)
    ret
  end
  ; a name from Windows or Linux
  o = static NSHP
  n = len(s)
  for i 0 n
    o[i] = s[i]
  end
  t = " is "
  for i 0 4
    o[n + i] = t[i]
  end
  m = n + 4
  m += cm_name(r >> 2, slice(o, m, 32))
  h = static CMH
  a = cmx(r >> 2)
  l = h[a] + h[a + 1] * 256
  t = " here:  "
  for i 0 8
    o[m + i] = t[i]
  end
  nsh_err(slice(o, 0, m + 8), slice(h, a + 2, l))
endfn
; a command whose name is one letter away from s, as a hint
fn nsh_near s:buf
  t = static CMNT
  n = len(t)
  m = len(s)
  if m < 3
    ret
  end
  p = 0
  while p < n
    l = t[p]
    if t[p + 3] < 2
      if nsh_close(slice(t, p + 4, l), s) != 0
        o = static NSHP
        w = "did you mean "
        for i 0 13
          o[i] = w[i]
        end
        for i 0 l
          o[13 + i] = t[p + 4 + i]
        end
        o[13 + l] = 63
        nsh_note(slice(o, 0, 14 + l))
        ret
      end
    end
    p += 4 + l
  end
endfn
; one letter more, less, other, or two changed places
fn nsh_close a:buf b:buf -> i64
  n = len(a)
  m = len(b)
  if is_gt(n, m + 1) + is_gt(m, n + 1) != 0
    ret 0
  end
  i = 0
  while i < imin(n, m)
    if a[i] != b[i]
      break
    end
    i += 1
  end
  j = 0
  while j < imin(n, m) - i
    if a[n - 1 - j] != b[m - 1 - j]
      break
    end
    j += 1
  end
  if imax(n, m) - i - j <= 1
    ret 1
  end
  if n == m
    if i + j == n - 2
      ret is_eq(a[i], b[i + 1]) * is_eq(a[i + 1], b[i])
    end
  end
  ret 0
endfn

; ---------------------------------------------------------------- running
; the end of what starts at p of line d: what 0 the next ; or && or ||, what 1 the next | of a pipe, outside quotes
fn nsh_sep d:i64 p:i64 e:i64 what:i64 -> i64
  l = static NSHL
  b = d * NSH_LINE
  in = 0
  start = 1
  while p < e
    c = l[b + p]
    x = 0
    if p + 1 < e
      x = l[b + p + 1]
    end
    if c == 92
      if in != 39
        p += 2
        start = 0
        cont
      end
    end
    if in != 0
      if c == in
        in = 0
      end
    else
      if either(c, 34, 39) != 0
        in = c
      end
      if c == 35
        if start != 0
          ret e
        end
      end
      if what == 0
        if c == 59
          ret p
        end
        if is_eq(c, 38) * is_eq(x, 38) != 0
          ret p
        end
        if is_eq(c, 124) * is_eq(x, 124) != 0
          ret p
        end
      else
        if c == 124
          ret p
        end
      end
    end
    start = either(c, 32, 9)
    p += 1
  end
  ret e
endfn
fn nsh_skip d:i64 p:i64 e:i64 -> i64
  l = static NSHL
  while p < e
    if either(l[d * NSH_LINE + p], 32, 9) == 0
      break
    end
    p += 1
  end
  ret p
endfn
fn nsh_wend d:i64 p:i64 e:i64 -> i64
  l = static NSHL
  while p < e
    if either(l[d * NSH_LINE + p], 32, 9) != 0
      break
    end
    p += 1
  end
  ret p
endfn
fn nl_is d:i64 a:i64 e:i64 s:buf -> i64
  l = static NSHL
  ret uw_eq(slice(l, d * NSH_LINE + a, e - a), e - a, s, len(s))
endfn
; where the word s stands by itself in line d from a on, -1 when it does not
fn nl_find d:i64 a:i64 e:i64 s:buf -> i64
  in = 0
  l = static NSHL
  p = a
  while p < e
    c = l[d * NSH_LINE + p]
    if in != 0
      if c == in
        in = 0
      end
      p += 1
      cont
    end
    if either(c, 34, 39) != 0
      in = c
      p += 1
      cont
    end
    if either(c, 32, 9) != 0
      p += 1
      cont
    end
    q = nsh_wend(d, p, e)
    if nl_is(d, p, q, s) != 0
      ret p
    end
    while p < q
      if either(l[d * NSH_LINE + p], 34, 39) != 0
        break
      end
      p += 1
    end
  end
  ret 0 - 1
endfn

; line d, one command after the other
fn nsh_do win:i64 d:i64
  l = static NSHL
  ln = static NSHLN
  e = ln.u64[d]
  b = d * NSH_LINE
  p = 0
  skip = 0
  while p < e
    p = nsh_skip(d, p, e)
    q = nsh_sep(d, p, e, 0)
    w = nsh_wend(d, p, q)
    if w > p
      r = cm_find(slice(l, b + p, w - p))
      if r >= 0
        if (r & 3) < 2
          if cm_how(r >> 2) == 2
            q = e
          end
        end
      end
    end
    if is_gt(q, p) * (skip ^ 1) != 0
      nq_set(NQ_FAIL, 0)
      nsh_stmt(win, d, p, q)
      nq_set(NQ_LAST, is_ne(nq(NQ_FAIL), 0))
      if nq(NQ_STOP) != 0
        ret
      end
      if nq(NQ_WAIT) != 0
        if d != 0
          ; a script looks after this itself (nsh_block)
          ret
        end
        ; the rest of the line waits
        x = q
        if x < e
          x += 1
        end
        njob_line(win, 1, d, x, e)
        njob_set(win, NJ_DUE, nq(NQ_WAIT))
        nq_set(NQ_WAIT, 0)
        ret
      end
    end
    if q >= e
      break
    end
    c = l[b + q]
    skip = 0
    if c == 38
      skip = nq(NQ_LAST)
      q += 1
    end
    if c == 124
      skip = nq(NQ_LAST) ^ 1
      q += 1
    end
    p = q + 1
  end
endfn
; a job for the part: the letters a..e of line d are kept for it
fn njob_line win:i64 kind:i64 d:i64 a:i64 e:i64
  w = static NSHW
  l = static NSHL
  n = clamp(e - a, 0, 440)
  njob_set(win, NJ_KIND, kind)
  njob_set(win, NJ_LEN, n)
  j = imax(njob_at(tq_get(win, T_JB)), 0)
  for i 0 n
    w[j * 512 + NJ_TEXT + i] = l[d * NSH_LINE + a + i]
  end
endfn
; the letters of s become line d
fn nsh_put d:i64 at:i64 s:buf -> i64
  l = static NSHL
  ln = static NSHLN
  n = len(s)
  if at + n > NSH_LINE
    nsh_fail("the line is too long")
    ln.u64[d] = 0
    ret at
  end
  for i 0 n
    l[d * NSH_LINE + at + i] = s[i]
  end
  ln.u64[d] = at + n
  ret at + n
endfn
fn nsh_deeper d:i64 -> i64
  if d + 1 < NSH_DEEP
    ret 1
  end
  nsh_fail("too many commands inside each other")
  ret 0
endfn
; once more round a loop: 0 when that has been enough
fn nsh_round -> i64
  n = nq(NQ_ROUNDS) + 1
  nq_set(NQ_ROUNDS, n)
  if n == NSH_ROUNDS
    nsh_fail("stopped: 20000 rounds are enough for one line")
  end
  if n >= NSH_ROUNDS
    nq_set(NQ_STOP, 1)
    ret 0
  end
  ret 1
endfn
; what a loop does: letters a..e of line d, or with kind 1 the lines a..e of the script
fn nsh_body win:i64 d:i64 kind:i64 a:i64 e:i64
  if kind != 0
    nsh_block(win, d + 1, a, e, 0)
    ret
  end
  l = static NSHL
  if nsh_deeper(d) == 0
    ret
  end
  nsh_put(d + 1, 0, slice(l, d * NSH_LINE + a, e - a))
  nsh_do(win, d + 1)
endfn

; one command with its pipe
fn nsh_stmt win:i64 d:i64 a:i64 e:i64
  l = static NSHL
  b = d * NSH_LINE
  w = nsh_wend(d, a, e)
  s = slice(l, b + a, w - a)
  k = nv_find(NV_NICK, s)
  if k >= 0
    ; a nickname: its command, and what stood behind it. Inside itself it means the command of that name
    if nsh_deeper(d) != 0
      v = static NSHV
      n = nsh_put(d + 1, 0, slice(v, k * 256 + 26, nv_len(k)))
      n = nsh_put(d + 1, n, slice(l, b + w, e - w))
      v[k * 256] = 99
      nsh_do(win, d + 1)
      if v[k * 256] == 99
        v[k * 256] = NV_NICK
      end
    end
    ret
  end
  r = cm_find(s)
  if r >= 0
    if (r & 3) < 2
      c = r >> 2
      nq_set(NQ_CMD, c)
      how = cm_how(c)
      if how == 3
        nsh_own(win, d, w, e)
        ret
      end
      if how == 2
        nsh_raw(win, d, w, e)
        ret
      end
    end
  end
  nsh_pipe(win, d, a, e)
endfn
; a command of apps/terminal.p that gets its line as it was typed; inside a loop or a script the values are filled in first
fn nsh_raw win:i64 d:i64 w:i64 e:i64
  p = static NSHAP
  l = static NSHL
  nq_set(NQ_AP, 0)
  t = static NSHT
  n = cm_old(nq(NQ_CMD), t)
  nw_s(slice(t, 0, n))
  i = w
  while i < e
    c = l[d * NSH_LINE + i]
    if is_eq(c, 36) * is_gt(d, 0) != 0
      i = nsh_dollar(d, i, e)
    else
      nw_c(c)
      i += 1
    end
  end
  nq_set(NQ_ON, 0)
  nsh_oldrun(win, nq(NQ_AP))
endfn
; the first n letters of NSHAP are a line for apps/terminal.p
fn nsh_oldrun win:i64 n:i64
  p = static NSHAP
  in = static ATIN
  if n > 126
    nsh_fail("the line is too long for this command")
    ret
  end
  for i 0 n
    in[win * 128 + i] = p[i]
  end
  tq_set(win, T_ILEN, n)
  nsh_exec(win)
  tq_set(win, T_ILEN, 0)
endfn
fn nsh_old win:i64
  ; its words again with one blank between them
  p = static NSHAP
  t = static NSHT
  n = cm_old(nq(NQ_CMD), t)
  m = arg_n()
  for k 1 m
    a = arg_s(k)
    l = arg_l(k)
    if n + l + 1 < 400
      t[n] = 32
      for i 0 l
        t[n + 1 + i] = p[a + i]
      end
      n += l + 1
    end
  end
  for i 0 n
    p[i] = t[i]
  end
  nq_set(NQ_ON, nq(NQ_TTY) ^ 1)
  nsh_oldrun(win, n)
  nq_set(NQ_ON, 0)
endfn
; a star that is meant for the command itself
fn nsh_noglob c:i64 -> i64
  if either(c, CM_SEEK, CM_RENAME) + either(c, CM_MATH, CM_CALC) + either(c, CM_LET, CM_NICK) != 0
    ret 1
  end
  ret either(c, CM_HELP, CM_NOTHING)
endfn
fn nsh_pipe win:i64 d:i64 a:i64 e:i64
  l = static NSHL
  p = static NSHAP
  nq_set(NQ_IN, 0)
  nq_set(NQ_OUT, NSH_HALF)
  nq_set(NQ_INL, 0)
  nq_set(NQ_PIPE, 0)
  nq_set(NQ_CUT, 0)
  if nq(NQ_GIVEN) > 0
    nq_set(NQ_INL, nq(NQ_GIVEN) - 1)
    nq_set(NQ_PIPE, 1)
    nq_set(NQ_GIVEN, 0)
  end
  loop
    q = nsh_sep(d, a, e, 1)
    a = nsh_skip(d, a, q)
    w = nsh_wend(d, a, q)
    nq_set(NQ_OUTL, 0)
    nq_set(NQ_RICH, 0)
    r = 0 - 1
    if w > a
      r = cm_find(slice(l, d * NSH_LINE + a, w - a))
    end
    how = 0
    if r >= 0
      how = nsh_noglob(r >> 2)
    end
    nq_set(NQ_CMD, imax(r, 0) >> 2)
    nsh_args(d, a, q, how)
    if arg_n() == 0
      if nq(NQ_FAIL) == 0
        nsh_fail("there is no command between the | signs")
      end
      ret
    end
    if nq(NQ_FAIL) != 0
      ret
    end
    if is_lt(r, 0) + is_gt((r & 3), 1) != 0
      nsh_unknown(slice(p, arg_s(0), arg_l(0)), r)
      ret
    end
    c = r >> 2
    if cm_how(c) > 1
      nsh_errk("this one works only at the start of a command: ", 0)
      ret
    end
    if nq(NQ_LESS) != 0
      f = afs_resolve(nsh_cwd(), slice(p, nq(NQ_LESS) - 1, nq(NQ_LESSL)))
      if f == 0
        nsh_err("there is no ", slice(p, nq(NQ_LESS) - 1, nq(NQ_LESSL)))
        ret
      end
      nq_set(NQ_INL, 0)
      if inp_add(f) == 0
        ret
      end
      nq_set(NQ_PIPE, 1)
    end
    red = nq(NQ_RED)
    rs = nq(NQ_REDS) << 16 | nq(NQ_REDL)
    nq_set(NQ_TTY, 0)
    if is_ge(q, e) * is_eq(red, 0) * is_eq(nq(NQ_SINK), 0) != 0
      nq_set(NQ_TTY, 1)
    end
    if red != 0
      ; the older commands use the same letters: the name of the file is put at the end of them
      x = 32768 - (rs & 65535)
      to3 = rs & 65535
      for i 0 to3
        p[x + i] = p[(rs >> 16) + i]
      end
      rs = x << 16 | (rs & 65535)
    end
    if cm_how(c) == 1
      nsh_old(win)
    else
      cm_do(win, c)
    end
    if nq(NQ_CUT) != 0
      nsh_fail("that is more than 1 MB: the end is missing")
      nq_set(NQ_CUT, 0)
    end
    if red != 0
      if nq(NQ_FAIL) * is_eq(nq(NQ_OUTL), 0) == 0
        nsh_tofile(red, rs >> 16, rs & 65535)
      end
      nq_set(NQ_OUTL, 0)
    end
    if q >= e
      break
    end
    ; one that went wrong and said nothing ends it. Otherwise it is the last command that counts, as how it went
    if is_eq(nq(NQ_FAIL), 1) * is_eq(nq(NQ_OUTL), 0) != 0
      ret
    end
    nq_set(NQ_FAIL, 0)
    ; what it said comes into the next one
    x = nq(NQ_IN)
    nq_set(NQ_IN, nq(NQ_OUT))
    nq_set(NQ_OUT, x)
    nq_set(NQ_INL, nq(NQ_OUTL))
    nq_set(NQ_PIPE, 1)
    a = q + 1
  end
  if nq(NQ_OUTL) > 0
    nsh_show(win)
  end
endfn
fn nsh_tofile how:i64 a:i64 n:i64
  o = static NSHIO
  f = nsh_mkfile(a, n)
  if f == 0
    ret
  end
  m = nq(NQ_OUTL)
  s = slice(o, nq(NQ_OUT), m)
  if how == 1
    if m == 0
      vfs_trunc(f, 0)
      ret
    end
    if afs_put(f, s, m) == 0
      nsh_fail("the drive has no room for it")
    end
    ret
  end
  if m > 0
    if afs_write(f, afs_size(f), s, m) < m
      nsh_fail("the drive has no room for it")
    end
  end
endfn
; A colour (TLK_) takes the room of a letter on the screen, and every line begins in the colour of ink. So a colour is only given where a letter
; needs it, in the place of a blank; where there is none, a longer gap behind it gives the blank back, and columns stay under each other.
; NSHR: 0 blanks that wait, 1 the colour asked for, 2 the colour there is, 3 letters to give back
static NSHR 32
fn nsh_rich c:i64 m:i64 -> i64
  r = static NSHR
  o = static NSHIO
  b = nq(NQ_IN)
  if m + 64 > NSH_HALF
    ret m
  end
  if c == 32
    r.u64[0] = r.u64[0] + 1
    ret m
  end
  if c == 10
    o[b + m] = 10
    r.u64[0] = 0
    r.u64[2] = 0
    r.u64[3] = 0
    if r.u64[1] == 1
      r.u64[1] = 0
    end
    ret m + 1
  end
  if btw(c, TLK_MUTED, TLK_NAME) != 0
    r.u64[1] = c
    if c == TLK_INK
      r.u64[1] = 0
    end
    ret m
  end
  n = r.u64[0]
  if n > 1
    k = imin(r.u64[3], n - 1)
    n -= k
    r.u64[3] = r.u64[3] - k
  end
  if r.u64[1] != r.u64[2]
    k = r.u64[1]
    r.u64[2] = k
    if k == 0
      k = TLK_INK
    end
    if n > 0
      o[b + m + n - 1] = k
      n -= 1
      for i 0 n
        o[b + m + i] = 32
      end
      m += n + 1
      n = 0
    else
      o[b + m] = k
      m += 1
      r.u64[3] = r.u64[3] + 1
    end
  end
  n = imin(n, NSH_HALF - m - 2)
  for i 0 n
    o[b + m + i] = 32
  end
  r.u64[0] = 0
  m += n
  o[b + m] = c
  ; the name behind a picture has a colour of its own
  if c < 16
    r.u64[1] = 1
    r.u64[2] = 1
  end
  ret m + 1
endfn
; the output on the screen. A Terminal keeps its last 120 lines; of more than that the end is shown, and it says so
const NSH_SEEN 110
fn nsh_show win:i64
  o = static NSHIO
  a = nq(NQ_OUT)
  if nq(NQ_SINK) > 0
    k = static NSHSK
    at = nq(NQ_SINK) - 1
    n = imin(nq(NQ_OUTL), NSH_HALF - at)
    if nsh_need(4, at + n) == 0
      ret
    end
    for i 0 n
      k[at + i] = o[a + i]
    end
    nq_set(NQ_SINK, at + n + 1)
    ret
  end
  b = nq(NQ_IN)
  n = nq(NQ_OUTL)
  ; colours and tabs make it longer
  if nsh_need(0, imin(n * 9 + 1024, NSH_HALF)) == 0
    ret
  end
  rich = nq(NQ_RICH)
  if o[a + n - 1] == 10
    n -= 1
  end
  cols = term_cols(win)
  rows = 1
  for i 0 n
    if o[a + i] == 10
      rows += 1
    end
  end
  from = 0
  i = n
  seen = 0
  w = 0
  while i > 0
    i -= 1
    w += 1
    if is_eq(o[a + i], 10) + is_gt(w, cols) != 0
      w = 0
      seen += 1
      if seen >= NSH_SEEN
        from = i + 1
        break
      end
    end
  end
  if from > 0
    t = static NSHT
    k = uw_utoa(t, 0, rows)
    s = " lines in all, here is the end. > file.txt behind the command keeps everything"
    for j 0 len(s)
      t[k + j] = s[j]
    end
    term_print(win, slice(t, 0, k + len(s)), 3)
  end
  m = 0
  at = 0
  i = from
  gap = static NSHR
  for k 0 4
    gap.u64[k] = 0
  end
  while i < n
    c = o[a + i]
    i += 1
    if c == 13
      cont
    end
    if is_eq(c, 9) * is_lt(m + 8, NSH_HALF) != 0
      k = 4 - at % 4
      for j 0 k
        o[b + m + j] = 32
      end
      m += k
      at += k
      cont
    end
    if rich != 0
      m = nsh_rich(c, m)
      cont
    end
    if is_lt(c, 32) * is_ne(c, 10) != 0
      c = 46
    end
    if m < NSH_HALF
      o[b + m] = c
      m += 1
    end
    at += 1
    if c == 10
      at = 0
    end
  end
  kind = 0
  if rich != 0
    kind = 4
  end
  if m > 0
    term_print(win, slice(o, b, m), kind)
  else
    term_print(win, " ", 0)
  end
endfn
; apps/terminal.p hands every line it is about to show here first: 1 when it was taken
fn nsh_took win:i64 s:buf attr:i64 -> i64
  if attr == 2
    nq_set(NQ_FAIL, 1)
    ret 0
  end
  if nq(NQ_ON) == 0
    ret 0
  end
  n = len(s)
  i = 0
  while i < n
    c = s[i]
    if attr == 4
      if btw(c, 1, 3) != 0
        ; a picture is as wide as three letters
        i += 3
        cont
      end
      if btw(c, 16, 18) != 0
        if c == 16
          out("|")
        end
        if c == 17
          out("+")
        end
        if c == 18
          out("`")
        end
        i += 1
        cont
      end
    end
    if is_ge(c, 32) + is_eq(c, 10) != 0
      if is_ne(attr, 4) + is_gt(i, 0) + is_ne(c, 32) != 0
        out_c(c)
      end
    else
      if i > 0
        out_c(32)
      end
    end
    i += 1
  end
  out_nl()
  ret 1
endfn

; ---------------------------------------------------------------- commands that run commands
; a question, letters a..e of line d: 1 yes, 0 no
fn nsh_ask d:i64 a:i64 e:i64 -> i64
  nsh_args(d, a, e, 3)
  p = static NSHAP
  no = 0
  if arg_is(0, "not") != 0
    no = 1
    arg_drop(0)
  end
  n = arg_n()
  r = 0
  if n == 1
    r = is_gt(arg_l(0), 0)
    if (arg_is(0, "0") + arg_is(0, "no") + arg_is(0, "off")) != 0
      r = 0
    end
    if arg_is(0, "ok") != 0
      r = nq(NQ_LAST) ^ 1
    end
  end
  if n == 2
    i = nsh_at(1)
    known = 0
    if arg_is(0, "exists") != 0
      r = is_ne(i, 0)
      known = 1
    end
    if arg_is(0, "file") != 0
      r = is_ne(i, 0) * is_eq(vfs_kind(i), VKIND_FILE)
      known = 1
    end
    if arg_is(0, "folder") != 0
      r = is_ne(i, 0) * is_eq(vfs_kind(i), VKIND_DIR)
      known = 1
    end
    if arg_is(0, "empty") != 0
      r = 1
      if i != 0
        r = is_eq(afs_size(i), 0)
        if vfs_kind(i) == VKIND_DIR
          g = static NSHG
          r = is_eq(vfs_list(i, slice(g, 0, 64)), 0)
        end
      end
      known = 1
    end
    if known == 0
      nsh_errk("a question is: exists, file, folder or empty and a name, or two things with = != > < >= <= has between. Not: ", 0)
    end
  end
  if n == 3
    la = arg_l(0)
    lb = arg_l(2)
    sa = slice(p, arg_s(0), la)
    sb = slice(p, arg_s(2), lb)
    c = 0
    if arg_isnum(0) * arg_isnum(2) != 0
      x = arg_num(0)
      y = arg_num(2)
      c = is_gt(x, y) - is_lt(x, y)
    else
      c = nsh_cmp(sa, sb)
    end
    known = 0
    if arg_is(1, "=") + arg_is(1, "==") + arg_is(1, "is") != 0
      r = is_eq(c, 0)
      known = 1
    end
    if arg_is(1, "!=") != 0
      r = is_ne(c, 0)
      known = 1
    end
    if arg_is(1, ">") != 0
      r = is_gt(c, 0)
      known = 1
    end
    if arg_is(1, "<") != 0
      r = is_lt(c, 0)
      known = 1
    end
    if arg_is(1, ">=") != 0
      r = is_ge(c, 0)
      known = 1
    end
    if arg_is(1, "<=") != 0
      r = is_le(c, 0)
      known = 1
    end
    if arg_is(1, "has") != 0
      r = is_ge(uw_find(sa, la, sb, lb), 0)
      known = 1
    end
    if known == 0
      nsh_errk("between two things stands = != > < >= <= or has. Not: ", 1)
    end
  end
  if n > 3
    nsh_fail("too many words in the question. Put words that belong together in quotes")
  end
  ret r ^ no
endfn
fn nsh_cmp a:buf b:buf -> i64
  n = len(a)
  m = len(b)
  to4 = imin(n, m)
  for i 0 to4
    if a[i] != b[i]
      if a[i] < b[i]
        ret 0 - 1
      end
      ret 1
    end
  end
  ret is_gt(n, m) - is_lt(n, m)
endfn
; $it is put aside while a loop uses it: where it was put
fn nsh_hold -> i64
  s = static NSHES
  v = static NSHV
  at = nq(NQ_ES)
  k = nv_find(NV_LET, "it")
  n = 0
  if k >= 0
    n = nv_len(k) + 1
  end
  if at + n + 1 > 65536
    ret at
  end
  s[at] = n
  for i 1 n
    s[at + i] = v[k * 256 + 25 + i]
  end
  nq_set(NQ_ES, at + 1 + imax(n - 1, 0))
  ret at
endfn
fn nsh_unhold at:i64
  s = static NSHES
  if s[at] == 0
    k = nv_find(NV_LET, "it")
    if k >= 0
      v = static NSHV
      v[k * 256] = 0
    end
  else
    r = nv_set(NV_LET, "it", slice(s, at + 1, s[at] - 1))
  end
  nq_set(NQ_ES, at)
endfn
; letters a..e of line d come after the command's name. Its loop's lines in a script are in NQ_BODY, or 0
fn nsh_own win:i64 d:i64 a:i64 e:i64
  c = nq(NQ_CMD)
  a = nsh_skip(d, a, e)
  bx = nq(NQ_BODY)
  by = nq(NQ_BODYE)
  ex = nq(NQ_ELSE)
  ey = nq(NQ_ELSEE)
  nq_set(NQ_BODY, 0)
  kind = is_ne(bx, 0)
  p = static NSHAP
  if c == CM_STOP
    nq_set(NQ_STOP, 1)
    ret
  end
  if c == CM_AGAIN
    nsh_again(win, d, a, e)
    ret
  end
  if c == CM_SCRIPT
    nsh_caught(win, d, a, e)
    ret
  end
  if c == CM_CLOCK
    if a >= e
      nsh_usage()
      ret
    end
    t = tick_real()
    nsh_body(win, d, 0, a, e)
    t = (tick_real() - t) * 33
    b = static NSHN
    n = uw_utoa(b, 0, t / 1000)
    b[n] = 46
    b[n + 1] = 48 + t / 100 % 10
    sb = " seconds"
    for i 0 8
      b[n + 2 + i] = sb[i]
    end
    nsh_note(slice(b, 0, n + 10))
    ret
  end
  if c == CM_EVERY
    nsh_every(win, d, a, e)
    ret
  end
  if c == CM_REPEAT
    w = nsh_wend(d, a, e)
    nsh_args(d, a, w, 0)
    if is_eq(arg_n(), 1) * arg_isnum(0) * is_gt(is_lt(w, e) + kind, 0) == 0
      nq_set(NQ_CMD, c)
      nsh_usage()
      ret
    end
    n = arg_num(0)
    if kind == 0
      bx = nsh_skip(d, w, e)
      by = e
    end
    h = nsh_hold()
    i = 1
    while i <= n
      if nsh_round() == 0
        break
      end
      r = nv_num(NV_LET, "it", i)
      nsh_body(win, d, kind, bx, by)
      if nq(NQ_STOP) + nq(NQ_WAIT) != 0
        break
      end
      i += 1
    end
    nsh_unhold(h)
    ret
  end
  if c == CM_IF
    w = nl_find(d, a, e, "then")
    if w < 0
      nsh_usage()
      ret
    end
    yes = nsh_ask(d, a, w)
    if nq(NQ_FAIL) != 0
      ret
    end
    if kind == 0
      bx = nsh_skip(d, w + 4, e)
      by = e
      ex = nl_find(d, bx, e, "else")
      ey = e
      if ex >= 0
        by = ex
        ex = nsh_skip(d, ex + 4, e)
      else
        ex = e
      end
    end
    if yes != 0
      nsh_body(win, d, kind, bx, by)
    else
      if ex < ey
        nsh_body(win, d, kind, ex, ey)
      end
    end
    ret
  end
  ; each and while: up to do, then what is done
  w = nl_find(d, a, e, "do")
  if w < 0
    nsh_usage()
    ret
  end
  if kind == 0
    bx = nsh_skip(d, w + 2, e)
    by = e
  end
  if c == CM_WHILE
    loop
      if nsh_ask(d, a, w) == 0
        break
      end
      if nq(NQ_FAIL) != 0
        break
      end
      if nsh_round() == 0
        break
      end
      nsh_body(win, d, kind, bx, by)
      if nq(NQ_STOP) + nq(NQ_WAIT) != 0
        break
      end
      nq_set(NQ_FAIL, 0)
    end
    ret
  end
  ; each: its words are put aside, because every command uses the same room for its own
  nsh_args(d, a, w, 0)
  s = static NSHES
  h = nsh_hold()
  at = nq(NQ_ES)
  n = arg_n()
  m = at
  cnt = 0
  for k 0 n
    l = imin(arg_l(k), 230)
    if m + l + 1 <= 65536
      s[m] = l
      for i 0 l
        s[m + 1 + i] = p[arg_s(k) + i]
      end
      m += l + 1
      cnt += 1
    end
  end
  nq_set(NQ_ES, m)
  for k 0 cnt
    if nsh_round() == 0
      break
    end
    r = nv_set(NV_LET, "it", slice(s, at + 1, s[at]))
    at += s[at] + 1
    nsh_body(win, d, kind, bx, by)
    if nq(NQ_STOP) + nq(NQ_WAIT) != 0
      break
    end
  end
  nsh_unhold(h)
endfn
fn nsh_again win:i64 d:i64 a:i64 e:i64
  nsh_args(d, a, e, 0)
  hn = tq_get(win, T_HN)
  n = hn - 1
  if arg_n() > 0
    n = arg_num(0)
  end
  ; the newest entry is this line itself
  if is_lt(n, 1) + is_ge(n, hn) + is_le(n, hn - 16) != 0
    nsh_fail("history has no such command")
    ret
  end
  h = static THIST
  b = (win * 16 + (n - 1) % 16) * 96
  m = h[b + 95]
  s = slice(h, b, m)
  if uw_find(s, m, "again", 5) >= 0
    nsh_fail("that one says again itself")
    ret
  end
  nsh_note(s)
  if nsh_deeper(d) != 0
    nsh_put(d + 1, 0, s)
    nsh_do(win, d + 1)
  end
endfn
; every 5 [3x] command
fn nsh_every win:i64 d:i64 a:i64 e:i64
  l = static NSHL
  w = nsh_wend(d, a, e)
  nsh_args(d, a, w, 0)
  n = arg_num(0)
  x = nsh_skip(d, w, e)
  left = 0 - 1
  y = nsh_wend(d, x, e)
  if y > x + 1
    c = l[d * NSH_LINE + y - 1]
    t = nsh_num(slice(l, d * NSH_LINE + x, y - x))
    if is_eq(c, 'x') * is_gt(t, 0) != 0
      left = t
      x = nsh_skip(d, y, e)
    end
  end
  if is_lt(n, 1) + is_gt(n, 86400) + is_ge(x, e) != 0
    nq_set(NQ_CMD, CM_EVERY)
    nsh_usage()
    ret
  end
  if d > 0
    nsh_fail("every works on a line that is typed, not inside a script or a loop")
    ret
  end
  njob_line(win, 3, d, x, e)
  njob_set(win, NJ_STEP, n * 30)
  njob_set(win, NJ_LEFT, left)
  njob_set(win, NJ_DUE, 1)
  nsh_note("Ctrl+C stops it")
endfn

; ---------------------------------------------------------------- scripts
; word 0 of the command is the file, the others are $1, $2 ...; its text is kept in NSHSC while it runs
; script and what stands behind it. With > or | there, what the script says is caught first (NSHSK: the name of the file, then what was said)
fn nsh_caught win:i64 d:i64 a:i64 e:i64
  q = nsh_sep(d, a, e, 1)
  nsh_args(d, a, q, 0)
  red = nq(NQ_RED)
  if is_ge(q, e) * is_eq(red, 0) != 0
    nsh_script(win, d)
    ret
  end
  k = static NSHSK
  p = static NSHAP
  was = nq(NQ_SINK)
  at = imax(was, 1) - 1
  nl = 0
  if red != 0
    nl = nq(NQ_REDL)
    if at + nl > NSH_HALF
      ret
    end
    if nsh_need(4, at + nl) == 0
      ret
    end
    for i 0 nl
      k[at + i] = p[nq(NQ_REDS) + i]
    end
  end
  nq_set(NQ_SINK, at + nl + 1)
  nsh_script(win, d)
  n = nq(NQ_SINK) - 1 - at - nl
  nq_set(NQ_SINK, was)
  o = static NSHIO
  to = 0
  if red != 0
    to = NSH_HALF
  end
  if nsh_need(0, n) == 0
    ret
  end
  for i 0 n
    o[to + i] = k[at + nl + i]
  end
  if red != 0
    for i 0 nl
      p[i] = k[at + i]
    end
    nq_set(NQ_OUT, NSH_HALF)
    nq_set(NQ_OUTL, n)
    nsh_tofile(red, 0, nl)
    nq_set(NQ_OUTL, 0)
    ret
  end
  nq_set(NQ_GIVEN, n + 1)
  nsh_pipe(win, d, q + 1, e)
endfn
fn nsh_script win:i64 d:i64
  p = static NSHAP
  if arg_n() < 1
    nsh_usage()
    ret
  end
  f = nsh_file(0)
  if f == 0
    ret
  end
  nm = static NSHN
  nm[0] = 48
  for k 0 10
    nm[0] = 48 + k
    if k < arg_n()
      r = nv_set(NV_LET, slice(nm, 0, 1), slice(p, arg_s(k), imin(arg_l(k), 230)))
    else
      r = nv_set(NV_LET, slice(nm, 0, 1), slice(nm, 1, 0))
    end
  end
  nsh_runfile(win, d, f, 0)
endfn
fn nsh_runfile win:i64 d:i64 f:i64 from:i64
  t = static NSHSC
  at = nq(NQ_SC)
  n = afs_size(f)
  if at + n + 1 > 131072
    nsh_fail("too long a script, 128 KB at the most")
    ret
  end
  ; place 0 is never the start of a loop's lines, so that 0 can mean there are none
  at = imax(at, 1)
  if n > 0
    n = afs_read(f, 0, slice(t, at, n), n)
  end
  nq_set(NQ_SC, at + n)
  root = 0
  if d + nq(NQ_SINK) == 0
    root = f << 20 | at
  end
  nsh_block(win, d + 1, at + imin(from, n), at + n, root)
  nq_set(NQ_SC, at)
  ; stop ends the script, not the line it stands on
  if nq(NQ_ROUNDS) < NSH_ROUNDS
    nq_set(NQ_STOP, 0)
  end
endfn
fn ns_eol p:i64 e:i64 -> i64
  t = static NSHSC
  while p < e
    if t[p] == 10
      break
    end
    p += 1
  end
  ret p
endfn
; line p of the script without its blanks, into line d
fn ns_line d:i64 p:i64 e:i64
  t = static NSHSC
  q = ns_eol(p, e)
  while p < q
    if t[p] > 32
      break
    end
    p += 1
  end
  while q > p
    if t[q - 1] > 32
      break
    end
    q -= 1
  end
  r = nsh_put(d, 0, slice(t, p, q - p))
endfn
; does the line open a block (1), is it else (2) or end (3)?
fn ns_kind d:i64 -> i64
  ln = static NSHLN
  l = static NSHL
  e = ln.u64[d]
  w = nsh_wend(d, 0, e)
  if nl_is(d, 0, e, "end") != 0
    ret 3
  end
  if nl_is(d, 0, e, "else") != 0
    ret 2
  end
  if nl_is(d, 0, w, "if") != 0
    if e > 7
      if nl_is(d, e - 5, e, " then") != 0
        ret 1
      end
    end
  end
  if nl_is(d, 0, w, "each") + nl_is(d, 0, w, "while") + nl_is(d, 0, w, "repeat") != 0
    if e > 5
      if nl_is(d, e - 3, e, " do") != 0
        ret 1
      end
    end
  end
  ret 0
endfn
; the lines a..e of the script, each as line d. root: the script's file << 20 | where its text begins, when it was typed and may wait
fn nsh_block win:i64 d:i64 a:i64 e:i64 root:i64
  if nsh_deeper(d - 1) == 0
    ret
  end
  p = a
  while p < e
    ns_line(d, p, e)
    nx = ns_eol(p, e) + 1
    k = ns_kind(d)
    if k >= 2
      nsh_fail("else or end without an if, repeat, each or while before it")
      nq_set(NQ_STOP, 1)
      ret
    end
    if k == 1
      ; where its lines end
      deep = 1
      x = nx
      el = 0
      ele = 0
      fin = 0
      while x < e
        ns_line(d, x, e)
        y = ns_eol(x, e) + 1
        k = ns_kind(d)
        if k == 1
          deep += 1
        end
        if is_eq(k, 2) * is_eq(deep, 1) != 0
          el = x
          ele = y
        end
        if k == 3
          deep -= 1
          if deep == 0
            fin = x
            break
          end
        end
        x = y
      end
      if fin == 0
        nsh_fail("an if, repeat, each or while has no end")
        nq_set(NQ_STOP, 1)
        ret
      end
      ns_line(d, p, e)
      nq_set(NQ_BODY, nx)
      nq_set(NQ_BODYE, fin)
      nq_set(NQ_ELSE, fin)
      nq_set(NQ_ELSEE, fin)
      if el != 0
        nq_set(NQ_BODYE, el)
        nq_set(NQ_ELSE, ele)
      end
      nx = imin(ns_eol(fin, e) + 1, e)
    end
    nsh_do(win, d)
    nq_set(NQ_BODY, 0)
    if nq(NQ_STOP) != 0
      ret
    end
    if nq(NQ_WAIT) != 0
      if k != 0
        root = 0
      end
      if root == 0
        ret
      end
      njob_set(win, NJ_KIND, 2)
      njob_set(win, NJ_DUE, nq(NQ_WAIT))
      njob_set(win, NJ_INO, root >> 20)
      njob_set(win, NJ_POS, nx - (root & 0xfffff))
      nq_set(NQ_WAIT, 0)
      nq_set(NQ_STOP, 1)
      ret
    end
    p = nx
  end
endfn

; ---------------------------------------------------------------- from the Terminal
fn nsh_begin win:i64
  nq_set(NQ_WIN, 0)
  for k 0 27
    if k != NQ_KEPT
      if k != NQ_LAST
        nq_set(k, 0)
      end
    end
  end
  nq_set(NQ_BODY, 0)
  nq_set(NQ_SINK, 0)
  nq_set(NQ_GIVEN, 0)
  nq_set(NQ_WIN, win)
  ; a command may look at its input before there is any
  r = nsh_need(0, 1)
  if nq(NQ_KEPT) == 0
    nq_set(NQ_KEPT, 1)
    nsh_kept()
  end
endfn
; the line that was typed in part win
fn nsh_line win:i64
  in = static ATIN
  nsh_begin(win)
  n = tq_get(win, T_ILEN)
  if njob_get(win, NJ_DUE) >= NSH_FAR
    ; input waits for this line
    r = nv_set(NV_LET, "answer", slice(in, win * 128, n))
    njob_set(win, NJ_DUE, 1)
    ret
  end
  r = nsh_put(0, 0, slice(in, win * 128, n))
  nsh_do(win, 0)
  nsh_late()
endfn
; something still waits that nobody took: wait stood where it cannot
fn nsh_late
  if nq(NQ_WAIT) != 0
    nq_set(NQ_WAIT, 0)
    nsh_fail("wait works in a typed line and between the lines of a script, not inside a loop or another script")
  end
endfn
; nicknames and places are kept in Interface/neosh.txt, in the words they are made with. Nothing else in that file is done
fn nsh_keptfile make:i64 -> i64
  h = files_path(AT_P_HOME)
  d = vfs_find(h, "Interface")
  if d == 0
    if make == 0
      ret 0
    end
    d = vfs_make(h, "Interface", VKIND_DIR)
    if d == 0
      ret 0
    end
  end
  f = vfs_find(d, "neosh.txt")
  if f == 0
    if make != 0
      f = vfs_make(d, "neosh.txt", VKIND_FILE)
    end
  end
  ret f
endfn
fn nsh_kept
  f = nsh_keptfile(0)
  if f == 0
    ret
  end
  t = static NSHSC
  n = imin(afs_size(f), 32768)
  if n == 0
    ret
  end
  n = afs_read(f, 0, slice(t, 1, n), n)
  p = 1
  e = n + 1
  while p < e
    ns_line(0, p, e)
    ln = static NSHLN
    m = ln.u64[0]
    w = nsh_wend(0, 0, m)
    kind = nl_is(0, 0, w, "nick") * NV_NICK + nl_is(0, 0, w, "place") * NV_PLACE
    if kind != 0
      a = nsh_skip(0, w, m)
      b = nsh_wend(0, a, m)
      x = nsh_skip(0, b, m)
      if kind == NV_NICK
        x = nsh_skip(0, x + 1, m)
      end
      if is_lt(x, m) * is_gt(b, a) != 0
        l = static NSHL
        r = nv_set(kind, slice(l, a, b - a), slice(l, x, m - x))
      end
    end
    p = ns_eol(p, e) + 1
  end
endfn
fn nsh_keep
  ; the scripts' room is used behind what runs now
  t = static NSHSC
  v = static NSHV
  at = nq(NQ_SC)
  n = at
  for i 0 NV_N
    b = i * 256
    k = v[b]
    if k == 99
      k = NV_NICK
    end
    if either(k, NV_NICK, NV_PLACE) != 0
      if n + 300 < 131072
        w = "place "
        if k == NV_NICK
          w = "nick "
        end
        for j 0 len(w)
          t[n + j] = w[j]
        end
        n += len(w)
        m = v[b + 1]
        for j 0 m
          t[n + j] = v[b + 2 + j]
        end
        n += m
        t[n] = 32
        n += 1
        if k == NV_NICK
          t[n] = 61
          t[n + 1] = 32
          n += 2
        end
        m = nv_len(i)
        for j 0 m
          t[n + j] = v[b + 26 + j]
        end
        n += m
        t[n] = 10
        n += 1
      end
    end
  end
  f = nsh_keptfile(is_gt(n, at))
  if f == 0
    if n > at
      nsh_fail("it could not be kept for the next Terminal")
    end
    ret
  end
  if n == at
    vfs_trunc(f, 0)
    ret
  end
  if afs_put(f, slice(t, at, n - at), n - at) == 0
    nsh_fail("it could not be kept for the next Terminal")
  end
endfn
; time has passed: what the part waits for
fn nsh_tick win:i64
  k = njob_get(win, NJ_KIND)
  if k == 0
    ret
  end
  now = tick_real()
  if k == 5
    nsh_begin(win)
    cm_netdone(win)
    ret
  end
  if now < njob_get(win, NJ_DUE)
    ret
  end
  ; what was typed meanwhile stays
  in = static ATIN
  kt = static NSHK
  n = tq_get(win, T_ILEN)
  for i 0 n
    kt[i] = in[win * 128 + i]
  end
  w = static NSHW
  nsh_begin(win)
  s = slice(w, imax(njob_at(tq_get(win, T_JB)), 0) * 512 + NJ_TEXT, njob_get(win, NJ_LEN))
  if k == 1
    njob_set(win, NJ_KIND, 0)
    r = nsh_put(0, 0, s)
    nsh_do(win, 0)
  end
  if k == 2
    f = njob_get(win, NJ_INO)
    at = njob_get(win, NJ_POS)
    njob_set(win, NJ_KIND, 0)
    if vfs_kind(f) == VKIND_FILE
      nsh_runfile(win, 0, f, at)
    end
  end
  if k == 3
    njob_set(win, NJ_DUE, now + njob_get(win, NJ_STEP))
    l = njob_get(win, NJ_LEFT)
    if l > 0
      njob_set(win, NJ_LEFT, l - 1)
      if l == 1
        njob_set(win, NJ_KIND, 0)
      end
    end
    r = nsh_put(0, 0, s)
    nsh_do(win, 0)
  end
  if k == 4
    njob_set(win, NJ_KIND, 0)
    sys_set(SYS_SNDGO, 1)
    nsh_note("the time is over")
  end
  nsh_late()
  for i 0 n
    in[win * 128 + i] = kt[i]
  end
  tq_set(win, T_ILEN, n)
endfn
static NSHK 128
; Ctrl+C: 1 when there was something to stop
fn nsh_stop win:i64 -> i64
  k = njob_get(win, NJ_KIND)
  if k == 0
    ret 0
  end
  njob_set(win, NJ_KIND, 0)
  nsh_begin(win)
  nsh_note("stopped")
  ret 1
endfn

; ---------------------------------------------------------------- Tab
static NSHC 4096
; one more word that could be meant: NSHC word 0 how many, 1 how many letters all of them share, then the first one from byte 16
fn ns_add s:buf
  c = static NSHC
  n = len(s)
  k = c.u64[0]
  c.u64[0] = k + 1
  if k == 0
    c.u64[1] = n
    for i 0 n
      c[16 + i] = s[i]
    end
    ret
  end
  m = imin(c.u64[1], n)
  i = 0
  while i < m
    if files_lower(c[16 + i]) != files_lower(s[i])
      break
    end
    i += 1
  end
  c.u64[1] = i
endfn
fn nsh_starts s:buf w:buf -> i64
  n = len(w)
  if len(s) < n
    ret 0
  end
  for i 0 n
    if files_lower(s[i]) != files_lower(w[i])
      ret 0
    end
  end
  ret 1
endfn
; the word before the caret is completed: the first one is a command, any other a file. When several fit, as far as they agree, and then they are listed
fn nsh_complete win:i64 -> i64
  in = static ATIN
  c = static NSHC
  nsh_begin(win)
  b = win * 128
  n = tq_get(win, T_ILEN)
  st = 0
  q = 0
  first = 1
  want = 1
  for i 0 n
    x = in[b + i]
    if q != 0
      if x == q
        q = 0
      end
    else
      if either(x, 34, 39) != 0
        q = x
        st = i
      end
      if either(x, 32, 32) != 0
        if i > st
          want = 0
        end
        st = i + 1
      end
      if either(x, 59, 124) + either(x, 38, 38) != 0
        want = 1
        st = i + 1
      end
      if either(x, 62, 60) != 0
        want = 0
        st = i + 1
      end
    end
  end
  first = want
  a = st
  if a < n
    if either(in[b + a], 34, 39) != 0
      a += 1
    end
  end
  if n > a
    if either(in[b + n - 1], 34, 39) != 0
      ret 1
    end
  end
  w = slice(in, b + a, n - a)
  c.u64[0] = 0
  c.u64[1] = 0
  if first != 0
    if a >= n
      ret 1
    end
    t = static CMNT
    p = 0
    while p < len(t)
      if t[p + 3] < 2
        if nsh_starts(slice(t, p + 4, t[p]), w) != 0
          ns_add(slice(t, p + 4, t[p]))
        end
      end
      p += 4 + t[p]
    end
    v = static NSHV
    for i 0 NV_N
      if v[i * 256] == NV_NICK
        if nsh_starts(slice(v, i * 256 + 2, v[i * 256 + 1]), w) != 0
          ns_add(slice(v, i * 256 + 2, v[i * 256 + 1]))
        end
      end
    end
    nsh_filled(win, st, a, 0, 1)
    ret 1
  end
  ; a path: what stands up to the last / is the folder
  at = a
  for i a n
    if in[b + i] == 47
      at = i + 1
    end
  end
  d = tq_get(win, T_CWD)
  if at > a
    pa = a
    if in[b + a] == 126
      d = files_path(AT_P_HOME)
      pa = a + 2
    end
    if at > pa
      if at - pa == 1
        d = 1
      else
        d = afs_resolve(d, slice(in, b + pa, at - pa))
      end
    end
  end
  if d == 0
    ret 1
  end
  w = slice(in, b + at, n - at)
  g = static NSHG
  m = vfs_list(d, slice(g, 0, 65536))
  c.u64[500] = m
  nm = static NSHN
  one = 0
  for i 0 m
    l = vfs_name(g.u64[i], nm)
    hid = is_eq(nm[0], 46) * is_eq(n, at)
    if (nsh_starts(slice(nm, 0, l), w)) * (hid ^ 1) != 0
      ns_add(slice(nm, 0, l))
      one = g.u64[i]
    end
  end
  dir = 0
  if one != 0
    dir = is_eq(vfs_kind(one), VKIND_DIR)
  end
  nsh_filled(win, st, at, dir, 0)
  ret 1
endfn
; put what was found in the line: the word starts at st (with its quote), the part that was looked for at a
fn nsh_filled win:i64 st:i64 a:i64 dir:i64 cmd:i64
  c = static NSHC
  in = static ATIN
  b = win * 128
  k = c.u64[0]
  n = tq_get(win, T_ILEN)
  if k == 0
    ret
  end
  m = c.u64[1]
  if is_gt(k, 1) * is_le(a + m, n) != 0
    nsh_choices(win, slice(in, b + a, n - a), cmd)
    ret
  end
  if a + m + 3 > 120
    ret
  end
  ; a name with a blank in it needs quotes
  blank = 0
  for i 0 m
    if c[16 + i] == 32
      blank = 1
    end
  end
  quoted = 0
  if st < n
    quoted = either(in[b + st], 34, 39)
  end
  if blank * (quoted ^ 1) != 0
    i = n
    while i > st
      in[b + i] = in[b + i - 1]
      i -= 1
    end
    in[b + st] = 34
    a += 1
    quoted = 1
  end
  for i 0 m
    in[b + a + i] = c[16 + i]
  end
  n = a + m
  if k == 1
    if dir != 0
      in[b + n] = 47
      n += 1
    else
      if quoted != 0
        in[b + n] = in[b + st]
        n += 1
      end
      in[b + n] = 32
      n += 1
    end
  end
  tq_set(win, T_ILEN, n)
endfn
; everything that fits, as quiet lines
fn nsh_choices win:i64 w:buf cmd:i64
  o = static NSHP
  p = 0
  room = term_cols(win) - 34
  nm = static NSHN
  if cmd != 0
    t = static CMNT
    q = 0
    while q < len(t)
      if t[q + 3] < 1
        if nsh_starts(slice(t, q + 4, t[q]), w) != 0
          to5 = t[q]
          for i 0 to5
            o[p + i] = t[q + 4 + i]
          end
          p += t[q] + 2
          o[p - 2] = 32
          o[p - 1] = 32
          if p > room
            nsh_note(slice(o, 0, p))
            p = 0
          end
        end
      end
      q += 4 + t[q]
    end
  else
    g = static NSHG
    c = static NSHC
    i = 0
    while i < c.u64[500]
      l = vfs_name(g.u64[i], nm)
      if nsh_starts(slice(nm, 0, l), w) != 0
        for j 0 l
          o[p + j] = nm[j]
        end
        p += l + 2
        o[p - 2] = 32
        o[p - 1] = 32
        if p > room
          nsh_note(slice(o, 0, p))
          p = 0
        end
      end
      i += 1
    end
  end
  if p > 0
    nsh_note(slice(o, 0, p))
  end
endfn
