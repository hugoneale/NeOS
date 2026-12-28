; shell/deskcalls.p: the desktop's side of "ask the desktop" (system call 21, docs/PROGRAMS.md). NeOS image only; runs on the shell's thread.
; build/deskgen.p (tools/gendesk.py, from prog/desk.txt) has checked the program's right, the range of every number and that every file
; lies in the folder the program was given before anything here is called. What remains here is what one call still has to refuse.
; per pid: the folder it was given (its number in the user's files; 0: none), and one file outside it that it was asked to open
static UDR 256
static UDX 256
; a file written whole in parts: 0 the program that is sending, 1 bytes so far
static UDFS 16
static UDFB 131072
static UDL 16384

fn ud_root pid:i64 -> i64
  t = static UDR
  ret t.u64[pid & 31]
endfn

fn ud_root_set pid:i64 i:i64
  t = static UDR
  t.u64[pid & 31] = i
  t = static UDX
  t.u64[pid & 31] = 0
endfn

fn ud_extra_set pid:i64 i:i64
  t = static UDX
  t.u64[pid & 31] = i
endfn

; may program pid touch file or folder i
fn ud_ino pid:i64 i:i64 -> i64
  if i < 1
    ret 0
  end
  if i >= VMAXINO
    ret 0
  end
  if vget(i, V_KIND) == 0
    ret 0
  end
  t = static UDX
  if t.u64[pid & 31] == i
    ret 1
  end
  r = ud_root(pid)
  if r == 0
    ret 0
  end
  ret vfs_is_under(i, r)
endfn

; ---------------------------------------------------------------- the state a program draws from
; words: 0 its window, 1 2 the window's size, 3 has the keys, 4 ticks, 5 clock, 6 day, 7 8 the screen, 9 10 the window's place,
; 11 its rights, 12 its folder, 13 a file to open + 1 (told once), 14 how many windows there can be;
; 16.. the 64 settings, 80.. the 32 values of the look, 112.. the 32 system numbers
const ENV_BYTES 1152
fn ud_env pid:i64 b:buf -> i64
  w = uw_of(pid)
  for i 0 144
    b.u64[i] = 0
  end
  b.u64[0] = w
  if w != 0
    b.u64[1] = wget(w, W_W)
    b.u64[2] = wget(w, W_H)
    if gget(G_FOCUS) == w
      b.u64[3] = 1
    end
    b.u64[9] = wget(w, W_X)
    b.u64[10] = wget(w, W_Y)
    f = ua_get(w, UA_FILE)
    if f != 0
      ua_set(w, UA_FILE, 0)
      if f - 1 < VMAXINO
        ud_extra_set(pid, f - 1)
        b.u64[13] = f
      end
    end
  end
  b.u64[4] = gget(G_TICK)
  b.u64[5] = gget(G_HM)
  b.u64[6] = gget(G_DAY)
  b.u64[7] = gget(G_W)
  b.u64[8] = gget(G_H)
  b.u64[11] = uv_get(pid, UV_MAY)
  b.u64[12] = ud_root(pid)
  b.u64[14] = WMAXW
  for i 0 64
    b.u64[16 + i] = ss_get(i)
  end
  for i 0 32
    v = 0 - 1
    if i < LK_N
      v = lk(i)
    end
    b.u64[80 + i] = v
  end
  for i 0 32
    b.u64[112 + i] = sys_get(i)
  end
  ret 1
endfn

; ---------------------------------------------------------------- settings and the system
fn ud_ss_put k:i64 v:i64
  ss_put(k, v)
endfn

; the numbers a program may set: only the one that plays the test sound
fn ud_sys_set k:i64 v:i64
  if k == SYS_SNDGO
    sys_set(k, 1)
  end
endfn

; ---------------------------------------------------------------- the user's files
fn ud_vget i:i64 k:i64 -> i64
  ret vget(i, k)
endfn

; the one field an app sets itself: where a file lay before it went to the bin
fn ud_vset i:i64 k:i64 v:i64
  if k != V_FROM
    ret
  end
  if v < 0
    ret
  end
  if v >= VMAXINO
    ret
  end
  vset(i, V_FROM, v)
endfn

fn ud_read i:i64 off:i64 o:buf n:i64 -> i64
  if off < 0
    ret 0
  end
  if n < 0
    ret 0
  end
  ret afs_read(i, off, o, imin(n, len(o)))
endfn

fn ud_write i:i64 off:i64 s:buf n:i64 -> i64
  if off < 0
    ret 0
  end
  if off > VARENA
    ret 0
  end
  if n < 0
    ret 0
  end
  ret afs_write(i, off, s, imin(n, len(s)))
endfn

fn ud_put i:i64 s:buf n:i64 -> i64
  if n < 0
    ret 0
  end
  ret afs_put(i, s, imin(n, len(s)))
endfn

; a file larger than one request: its bytes are gathered here and put in place whole, so that a full drive keeps the old contents
fn ud_put_part pid:i64 off:i64 s:buf -> i64
  st = static UDFS
  if off == 0
    st.u64[0] = pid
    st.u64[1] = 0
  end
  if st.u64[0] != pid
    ret 0
  end
  if off != st.u64[1]
    ret 0
  end
  n = len(s)
  if off + n > 131072
    ret 0
  end
  d = static UDFB
  for k 0 n
    d[off + k] = s[k]
  end
  st.u64[1] = off + n
  ret 1
endfn

fn ud_put_end pid:i64 i:i64 n:i64 -> i64
  st = static UDFS
  if st.u64[0] != pid
    ret 0
  end
  st.u64[0] = 0
  if n != st.u64[1]
    ret 0
  end
  d = static UDFB
  s = slice d 0 n
  ret afs_put(i, s, n)
endfn

fn ud_trunc i:i64 n:i64
  if n >= 0
    vfs_trunc(i, n)
  end
endfn

; a program cannot remove the folder it was given, only what is in it
fn ud_remove pid:i64 i:i64 -> i64
  if i == ud_root(pid)
    ret 0
  end
  ret vfs_remove(i)
endfn

fn ud_make dir:i64 name:buf kind:i64 -> i64
  if kind < 1
    ret 0
  end
  if kind > 2
    ret 0
  end
  ret vfs_make(dir, name, kind)
endfn

; a path may lead anywhere: what it names must still be the program's
fn ud_resolve pid:i64 cwd:i64 p:buf -> i64
  r = afs_resolve(cwd, p)
  if ud_ino(pid, r) == 0
    ret 0
  end
  ret r
endfn

; the folder's entries in order, from entry `off`, as many as fit; returns how many there are in all
fn ud_list dir:i64 off:i64 o:buf -> i64
  l = static UDL
  n = vfs_list(dir, l)
  if off < 0
    ret n
  end
  m = len(o) / 8
  k = 0
  while off + k < n
    if k >= m
      break
    end
    o.u64[k] = l.u64[off + k]
    k += 1
  end
  ret n
endfn

; ---------------------------------------------------------------- windows and other apps
; what a program may know about the desktop beyond what it is told with every picture
fn ud_gget k:i64 -> i64
  if k == G_FOCUS
    ret gget(k)
  end
  if k == G_STAGE
    ret gget(k)
  end
  if k == G_NET
    ret gget(k)
  end
  ret 0
endfn

fn ud_wget id:i64 f:i64 -> i64
  if id < 1
    ret 0
  end
  ret wget(id, f)
endfn

fn ud_wm_close id:i64
  if id < 1
    ret
  end
  if wget(id, W_USED) != 0
    wm_close(id)
  end
endfn

fn ud_raise id:i64
  if id < 1
    ret
  end
  if wget(id, W_USED) != 0
    wm_raise(id)
  end
endfn

fn ud_restore id:i64
  if id < 1
    ret
  end
  if wget(id, W_USED) != 0
    wm_restore(id)
  end
endfn

; its own window: whether it holds unsaved work, and its answer to "may this window close" (1: it stays)
fn ud_dirty w:i64 v:i64
  if w != 0
    ua_set(w, UA_DIRTY, v & 1)
  end
endfn

fn ud_stay w:i64
  if w != 0
    ua_set(w, UA_ASKED, 0)
  end
endfn
