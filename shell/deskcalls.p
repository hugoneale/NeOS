; shell/deskcalls.p: the desktop's side of "ask the desktop" (system call 21, docs/PROGRAMS.md). NeOS image only; runs on the shell's thread.
; build/deskgen.p (tools/gendesk.py, from prog/desk.txt) has checked the program's right, the range of every number and that every file
; lies in the folder the program was given before anything here is called. What remains here is what one call still has to refuse.
; per pid: the folder it was given (its number in the user's files; 0: none), and one file outside it that it was asked to open
static UDR 256
static UDX 256
; a file written whole in parts: 0 the program that is sending, 1 bytes so far
static UDFS 16
static UDFB 131072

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
; 11 its rights, 12 its folder, 13 a file to open + 1 (told once), 14 how many windows there can be, 15 counts the changes to the
; user's files;
; 16.. the 64 settings, 80.. the 32 values of the look, 112.. the 32 system numbers, 144 counts the changes to the clipboard
const ENV_BYTES 1280
fn ud_env pid:i64 b:buf -> i64
  w = uw_of(pid)
  for i 0 160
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
  cc = static UDCC
  b.u64[144] = cc.u64[0]
  q = static PSQ
  b.u64[15] = q.u64[0]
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

; ---------------------------------------------------------------- the names, sizes and places of the program's files
; From file number `from` on, as many as fit: o word 0 says how many, then 14 words each: the number and its 13 fields. Returns the
; number to go on from, or 0 at the end. The folders above the program's own come too, by name only, so that a path can be written.
fn ud_vn_part pid:i64 from:i64 o:buf -> i64
  root = ud_root(pid)
  n = 0
  i = imax(from, 1)
  while i < VMAXINO
    full = ud_ino(pid, i)
    show = full
    if show == 0
      if root != 0
        if vget(i, V_KIND) != 0
          show = vfs_is_under(root, i)
        end
      end
    end
    if show != 0
      if n >= 35
        o.u64[0] = n
        ret i
      end
      at = 1 + n * 14
      o.u64[at] = i
      for k 0 VSTRIDE
        o.u64[at + 1 + k] = vget(i, k)
      end
      o.u64[at + 1 + V_OFF] = 0
      if full == 0
        o.u64[at + 1 + V_SIZE] = 0
        o.u64[at + 1 + V_CAP] = 0
      end
      n += 1
    end
    i += 1
  end
  o.u64[0] = n
  ret 0
endfn

; ---------------------------------------------------------------- the clipboard every text field shares (apps/sdk.p)
static UDCC 8
fn ud_clip_set off:i64 s:buf -> i64
  n = len(s)
  if off < 0
    ret 0
  end
  if off + n > 16384
    ret 0
  end
  d = static CLIP
  for i 0 n
    d[off + i] = s[i]
  end
  c = static CLIPN
  c.u64[0] = off + n
  cc = static UDCC
  cc.u64[0] = cc.u64[0] + 1
  ret 1
endfn

fn ud_clip_get off:i64 o:buf -> i64
  n = clip_len()
  d = static CLIP
  i = 0
  while off + i < n
    if i >= len(o)
      break
    end
    o[i] = d[off + i]
    i += 1
  end
  ret n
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

; ---------------------------------------------------------------- the Task Manager
fn ud_as_peek id:i64 k:i64 -> i64
  if id < 1
    ret 0
  end
  ret as_get(id, k)
endfn

fn ud_agx_report o:buf max:i64 -> i64
  if max < 0
    ret 0
  end
  ret agx_report(o, imin(max, len(o)))
endfn

; ---------------------------------------------------------------- the Image Viewer's picture: 640 x 480 pixels at most, in rows of 640
fn ud_pic_put off:i64 s:buf -> i64
  n = len(s)
  if off + n > 1228800
    ret 0
  end
  if off & 3 != 0
    ret 0
  end
  im = static VIMG
  for i 0 n
    im[off + i] = s[i]
  end
  vs = static VSER
  vs.u64[0] = vs.u64[0] + 1
  ret 1
endfn

; ---------------------------------------------------------------- Settings
fn ud_mo_speed sp:i64
  if sp >= 1
    mo_speed_set(sp)
  end
endfn

; the name on the account, or the one shown while it has none
fn ud_acct_name o:buf -> i64
  n = gget(G_NAMELEN)
  if n == 0
    n = text(T_NAME_DEF)
    t = static TXT
    for i 0 n
      o[i] = t[i]
    end
    ret n
  end
  b = static NB
  n = imin(n, 64)
  for i 0 n
    o[i] = b[i]
  end
  ret n
endfn

; ---------------------------------------------------------------- pages for the browser (right nw)
; A program with the right asks for one address at a time; the network thread fetches it (boot/web.p, webp_round) and the
; program reads the answer in parts. Only an https address is taken, and only its owner hears of a page or reads it.
fn ud_web_ask pid:i64 s:buf -> i64
  q = static WPQ
  u = q.u64[0]
  if u == 1
    ret 0
  end
  if u == 2
    ret 0
  end
  n = len(s)
  if n < 9
    ret 0
  end
  if n > 3000
    ret 0
  end
  ; "https://"
  if s.u64[0] != 0x2f2f3a7370747468
    ret 0
  end
  for i 0 n
    c = s[i]
    ; an address is one line of visible ASCII: nothing in it can start a second line of the request
    if c < 33
      ret 0
    end
    if c > 126
      ret 0
    end
    q[512 + i] = c
  end
  q.u64[1] = pid
  q.u64[2] = n
  q.u64[3] = 0
  q.u64[4] = 0
  q.u64[0] = 1
  ret 1
endfn

fn ud_web_state pid:i64 -> i64
  q = static WPQ
  if q.u64[1] != pid
    ret 0
  end
  ret q.u64[0]
endfn

fn ud_web_size pid:i64 -> i64
  q = static WPQ
  if q.u64[1] != pid
    ret 0
  end
  if q.u64[0] < 10
    ret 0
  end
  ret q.u64[4]
endfn

fn ud_web_part pid:i64 off:i64 o:buf -> i64
  q = static WPQ
  if q.u64[1] != pid
    ret 0
  end
  if q.u64[0] < 10
    ret 0
  end
  size = q.u64[4]
  if size > WPB_MAX
    size = WPB_MAX
  end
  if off < 0
    ret 0
  end
  if off >= size
    ret 0
  end
  n = len(o)
  if n > size - off
    n = size - off
  end
  b = static WPB
  for i 0 n
    o[i] = b[off + i]
  end
  ret n
endfn
