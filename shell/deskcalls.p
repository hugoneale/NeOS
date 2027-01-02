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

; ---------------------------------------------------------------- the sealed box (prog/box.p) and its one file
; per pid: which process it is (P_GEN), the file, how far it has been read. A process that shares its memory with a stranger's program
; gets the file it was opened for, in order and once: when the last byte is out, so is the right to ask. The program starts after that
const MAY_BOX 16384
static UBX 1024
fn ud_box_give pid:i64 i:i64
  t = static UBX
  k = (pid & 31) * 4
  g = pget(pid, P_GEN)
  if t.u64[k] == g
    ret
  end
  t.u64[k] = g
  t.u64[k + 1] = i
  t.u64[k + 2] = 0
  ; what the user allowed exactly this file: its own folder is then all of the user's files there is for this process, held to by the
  ; same check as for every program with a folder (ud_ino)
  if ud_box_file(pid) != 0
    if bp_get(i) & BP_FILES != 0
      d = bp_dir(i, 1)
      if d != 0
        ud_root_set(pid, d)
        uv_set(pid, UV_MAY, uv_get(pid, UV_MAY) | 6)
      end
    end
  end
endfn

; may process pid add this many bytes and files to its folder? A stranger's program could otherwise fill the drive, and the memory
; the user's files are kept in: it may have 8 MiB in 200 files, less when the drive is nearly full. NeOS's own programs are not counted
const BOX_BYTES 8388608
const BOX_FILES 200
fn ud_fits pid:i64 more:i64 files:i64 -> i64
  if uv_get(pid, UV_MAY) & MAY_BOX == 0
    ret 1
  end
  r = ud_root(pid)
  if r == 0
    ret 0
  end
  for i 2 VMAXINO
    if vget(i, V_KIND) != 0
      if vfs_is_under(i, r) != 0
        ; a file that lives on the drive (shell/bigfile.p) holds no memory, and counts with its size
        if vfs_big(i) != 0
          more += afs_size(i)
        else
          more += vget(i, V_CAP)
        end
        files += 1
      end
    end
  end
  if more > BOX_BYTES
    ret 0
  end
  ; and never the last twentieth of the drive, where NeOS starts to warn. What the drive says of its room is a while old, so all that is in
  ; the folder counts as not written yet
  if sys_get(SYS_DISK) != 0
    if sys_get(SYS_DISKFREE) - more / 1024 < sys_get(SYS_DISK) / 20
      ret 0
    end
  end
  if files > BOX_FILES + 1
    ret 0
  end
  ret 1
endfn

; may process pid write n bytes at off of file i? Every program of NeOS's own may. A sealed box not past the file's end (what lies there
; in the store are the leavings of other files), and only as far as its folder may grow
fn ud_may_write pid:i64 i:i64 off:i64 n:i64 -> i64
  if uv_get(pid, UV_MAY) & MAY_BOX == 0
    ret 1
  end
  if off > afs_size(i)
    ret 0
  end
  have = vget(i, V_CAP)
  if vfs_big(i) != 0
    have = afs_size(i)
  end
  ret ud_fits(pid, imax(off + n - have, 0), 0)
endfn

; the file process pid may still read, or 0. Nothing starts out of Quarantine, whoever asks
fn ud_box_file pid:i64 -> i64
  t = static UBX
  k = (pid & 31) * 4
  if t.u64[k] != pget(pid, P_GEN)
    ret 0
  end
  i = t.u64[k + 1]
  if i < 2
    ret 0
  end
  if vfs_kind(i) != VKIND_FILE
    ret 0
  end
  q = files_path(AT_CK_QPATH)
  if q != 0
    if vfs_is_under(i, q) != 0
      ret 0
    end
  end
  ret i
endfn

fn ud_box_name pid:i64 o:buf -> i64
  i = ud_box_file(pid)
  if i == 0
    ret 0
  end
  if len(o) < 256
    ret 0
  end
  ret vfs_name(i, o)
endfn

; a stranger's program started with arguments (the Terminal's run): they are kept for the one window that opens for it, and only that
; window's process is told them. 0: the window, the file + 1, how many letters; the letters from byte 64
static UBA 320
fn box_start i:i64 s:buf -> i64
  n = len(s)
  if n > 240
    ret 0
  end
  t = static UBA
  t.u64[0] = 0
  app_open_file(A_BOX, i)
  w = gget(G_FOCUS)
  if wget(w, W_APP) != A_BOX
    ret 0
  end
  for k 0 n
    t[64 + k] = s[k]
  end
  t.u64[1] = i + 1
  t.u64[2] = n
  t.u64[0] = w
  ret 1
endfn

fn ud_box_args pid:i64 o:buf -> i64
  t = static UBA
  i = ud_box_file(pid)
  if i == 0
    ret 0
  end
  w = uw_of(pid)
  if w == 0
    ret 0
  end
  if t.u64[0] != w
    ret 0
  end
  if t.u64[1] != i + 1
    ret 0
  end
  t.u64[0] = 0
  n = t.u64[2]
  if len(o) < n
    ret 0
  end
  for k 0 n
    o[k] = t[64 + k]
  end
  ret n
endfn

; a program in a box has ended: X, how (WBW_, a digit) and its exit status on the debug console, for the tests
fn ud_box_done why:i64 st:i64 !hw
  outb 0xe9 88
  why = (why & 7) + 48
  outb 0xe9 why
  k = 28
  while k >= 0
    c = ((st >> k) & 15) + 48
    if c > 57
      c += 39
    end
    outb 0xe9 c
    k -= 4
  end
endfn

fn ud_box_size pid:i64 -> i64
  i = ud_box_file(pid)
  if i == 0
    ret 0
  end
  ret afs_size(i)
endfn

fn ud_box_read pid:i64 off:i64 o:buf -> i64
  i = ud_box_file(pid)
  if i == 0
    ret 0
  end
  t = static UBX
  k = (pid & 31) * 4
  if off != t.u64[k + 2]
    ret 0
  end
  r = afs_read(i, off, o, len(o))
  if r <= 0
    t.u64[k + 1] = 0
    ret 0
  end
  t.u64[k + 2] = off + r
  if off + r >= afs_size(i)
    t.u64[k + 1] = 0
  end
  ret r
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
; 16.. the 64 settings, 80.. the 32 values of the look, 112.. the 32 system numbers, 144 counts the changes to the clipboard,
; 145 its window stands at a side of the screen (a panel), 146 its app, 147 where the pointer is in it (x << 32 | y, + 1; 0 elsewhere),
; 148.. the values 32 to 43 of the look
const ENV_BYTES 1344
fn ud_env pid:i64 b:buf -> i64
  w = uw_of(pid)
  for i 0 160
    b.u64[i] = 0
  end
  b.u64[0] = w
  if w != 0
    ; tabs at the side: its window begins right of them (shell/tabside.p)
    side = ts_side(w)
    b.u64[1] = wget(w, W_W) - side
    b.u64[2] = wget(w, W_H)
    if gget(G_FOCUS) == w
      b.u64[3] = 1
    end
    b.u64[9] = wget(w, W_X) + side
    b.u64[10] = wget(w, W_Y)
    b.u64[145] = wm_docked(w)
    b.u64[146] = wget(w, W_APP)
    ; where the pointer is in its window, + 1, while nothing lies over it
    if wm_hit(gget(G_MX), gget(G_MY)) >> 8 == w
      if gget(G_MX) - wget(w, W_X) >= side
        b.u64[147] = ((gget(G_MX) - wget(w, W_X) - side) << 32) + gget(G_MY) - wget(w, W_Y) + 1
      end
    end
    f = ua_get(w, UA_FILE)
    if se_busy(w) != 0
      f = 0
    end
    if f != 0
      ua_set(w, UA_FILE, 0)
      if f - 1 < VMAXINO
        ; a sealed box is told of one file in its life, and may ask for that one only through d_box_read
        if (uv_get(pid, UV_MAY) & MAY_BOX) != 0
          ud_box_give(pid, f - 1)
        else
          ud_extra_set(pid, f - 1)
        end
        b.u64[13] = f
      end
    end
  end
  b.u64[4] = tick_real()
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
  sty_on(LS_APPW, b.u64[146], OF_WIN)
  for i 0 32
    v = 0 - 1
    if i < LK_N
      v = lk(i)
    end
    b.u64[80 + i] = v
    ; and 32 to 43 of them from 148 on
    if i < 12
      v = 0 - 1
      if 32 + i < LK_N
        v = lk(32 + i)
      end
      b.u64[148 + i] = v
    end
  end
  b.u64[160] = st_dark()
  if le_looks() != 0
    b.u64[161] = le_ver() + 1
  end
  b.u64[162] = lt_on()
  if le_count(LS_WIN + b.u64[146]) != 0
    b.u64[163] = le_ver() + 1
  end
  sty_off()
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

; the second form of what was just copied (clip_form in apps/sdk.p), a piece at a time. how: what it is | the look at its start << 8
fn ud_clip_form how:i64 off:i64 s:buf -> i64
  c = static CLIPN
  n = len(s)
  if off + n > 16384
    ret 0
  end
  ; a picture comes another way
  if how & 255 == 1
    ret 0
  end
  d = static CLIPR
  for i 0 n
    d[off + i] = s[i]
  end
  c.u64[1] = (how & 255) % 3
  c.u64[2] = off + n
  c.u64[3] = (how >> 8) & 0x1ffffffff
  cc = static UDCC
  cc.u64[0] = cc.u64[0] + 1
  ret 1
endfn
fn ud_clip_what -> i64
  c = static CLIPN
  ret c.u64[1] | c.u64[2] << 8 | c.u64[3] << 24
endfn
fn ud_clip_form_get off:i64 o:buf -> i64
  n = clip_rlen()
  d = static CLIPR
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
; a picture from a program, as a file's bytes: only one is on its way at a time, and it comes from who has the keys
fn ud_clip_pic_open w:i64 h:i64 -> i64
  ret clip_pic_open(w, h)
endfn
fn ud_clip_pic_put s:buf
  if cpg(2) == 2
    clip_pic_put(s)
  end
endfn
fn ud_clip_small off:i64 s:buf
  if cpg(2) == 2
    clip_pic_small(off, s)
  end
endfn
fn ud_clip_pic_into ino:i64 -> i64
  ret clip_pic_save(clip_pic_no(), ino)
endfn

; ---------------------------------------------------------------- settings and the system
fn ud_ss_put k:i64 v:i64
  ss_put(k, v)
endfn

; living colour for a program (apps/alive.p): it has not the sums, so it asks for each colour once and keeps the answer (prog/sdk.p)
fn ud_lc_own pid:i64 kind:i64 c:i64 bg:i64 -> i64
  ; for its own window, which may have colours of its own (shell/style.p)
  sty_on(LS_APPW, wget(uw_of(pid), W_APP), OF_WIN)
  v = ud_lc_col(kind, c, bg)
  sty_off()
  ret v
endfn
fn ud_lc_col kind:i64 c:i64 bg:i64 -> i64
  if kind == 0
    ret lc_tint(c & 0xffffff)
  end
  if kind == 1
    ret lc_ink(c & 0xffffff, bg & 0xffffff)
  end
  if kind == 2
    ret lc_hue()
  end
  ret lc_strip(clamp(c, 0, 59))
endfn

; the looks the buttons of the program's window were given, for bst_get in prog/sdk.p. In high contrast colours and shadows are left out
fn ud_bst pid:i64 o:buf -> i64
  s = LS_BTN + wget(uw_of(pid), W_APP)
  m = lec(6)
  n = 0
  for j 0 m
    w = le_rec(j, 0)
    k = 0xffffff
    if w == s
      k = le_rec(j, 1)
      w = LS_KIND
    else
      if le_rec(j, 1) != OF_BTN
        w = 0
      end
    end
    a = le_rec(j, 2)
    if ss_get(S_CONTRAST) != 0
      if (a - LP_FILL) * (a - LP_DEEP) == 0
        w = 0
      end
    end
    if w == LS_KIND
      if n < 128
        o.u64[n * 2] = (k & 0xffffff) | a << 24
        o.u64[n * 2 + 1] = le_rec(j, 3)
        n += 1
      end
    end
  end
  ret n
endfn
; what was moved, resized or hidden in what it laid out: for each the key | the kind of change << 24, and how much (prog/lay.p)
fn ud_lay pid:i64 o:buf -> i64
  s = LS_WIN + wget(uw_of(pid), W_APP)
  m = lec(6)
  n = 0
  for j 0 m
    if le_rec(j, 0) == s
      if n < 128
        o.u64[n * 2] = (le_rec(j, 1) & 0xffffff) | le_rec(j, 2) << 24
        o.u64[n * 2 + 1] = le_rec(j, 3)
        n += 1
      end
    end
  end
  ret n
endfn
; of the look a program may set two values: the accent of its own (64: by its hue) and how far the colours follow the sound
fn ud_lc_put k:i64 v:i64
  if k == 64
    lc_pick(v)
    ret
  end
  if k != LK_ACCENT
    if k != LK_PULSE
      ret
    end
  end
  lc_put(k, v)
endfn

; the numbers a program may set: the one that plays the test sound. The Terminal's program (right tm in prog/PROGS) may also set the
; switches its commands are: end a service by a fault of its own (for testing), take a driver out or load it, tie the
; drive to the TPM or undo that, look for an update, take a snapshot of the files or have it put back at the next start, and clear what
; an update, a snapshot or a fetch left once it has been read. Nothing else, and no other value
const MAY_TERM 2048
fn ud_sys_set pid:i64 k:i64 v:i64
  if k == SYS_SNDGO
    sys_set(k, 1)
    ret
  end
  if uv_get(pid, UV_MAY) & MAY_TERM == 0
    ret
  end
  cur = sys_get(k)
  ; a service made to stop, for testing: the network's, the disk's, the files', the sound's, USB's
  if k == SYS_SVCKILL
    ; 1 to 5 end a service by a fault of its own; 6 ends the network service and leaves it down (`services fail`, for the tests)
    if v >= 1
      if v <= 6
        sys_set(k, v)
      end
    end
  end
  ; a driver taken out (1) or loaded (2): the network's, plus 16 the sound card's, plus 32 USB's, plus 48 the trackpad's
  if k == SYS_MODCMD
    m = v & 15
    if m >= 1
      if m <= 2
        if v >> 4 <= 3
          if v >= 0
            sys_set(k, v)
          end
        end
      end
    end
  end
  ; what drivers learn: on, off, forget (shell/smartdrv.p)
  if k == SYS_LEARNGO
    if v >= 1
      if v <= 3
        sys_set(k, v)
      end
    end
  end
  ; tie the drive to this PC's TPM, or undo that: both happen at the next start (boot/main.p)
  if k == SYS_TPMGO
    if v >= 1
      if v <= 2
        sys_set(k, v)
      end
    end
  end
  if k == SYS_UPD
    if v == 1
      if cur < 10
        sys_set(k, 1)
      end
    end
    if v == 0
      if cur >= 10
        sys_set(k, 0)
      end
    end
  end
  ; the snapshot of the home folder (shell/persist.p): take one now (1), have it put back at the next start (2), call that off
  ; (3); and 0 once the answer has been read
  if k == SYS_SNAP
    if v >= 1
      if v <= 3
        if cur < 10
          sys_set(k, v)
        end
      end
    end
    if v == 0
      if cur >= 10
        sys_set(k, 0)
      end
    end
  end
  if k == SYS_WEB
    if v == 0
      if cur >= 10
        sys_set(k, 0)
      end
    end
  end
endfn

; the system's numbers past the 32 that every program is told with its state
fn ud_sysx k:i64 -> i64
  if k < 32
    ret 0
  end
  ret sys_get(k)
endfn

; ---------------------------------------------------------------- the Terminal's program
; the names of all apps in one answer: for each its length, then its letters
static UDNM 64
fn ud_app_names o:buf -> i64
  ret ud_app_part(0, o)
endfn

; the same from app number a0 on, as many as the answer has room for: a program asks again from where this one stopped.
; A number no app has is a name of no letters
fn ud_app_part a0:i64 o:buf -> i64
  nm = static UDNM
  p = 0
  a = a0
  while a < NAPPS
    n = imin(app_name(a, nm), 60)
    if p + 1 + n > len(o)
      ret p
    end
    o[p] = n
    for k 0 n
      o[p + 1 + k] = nm[k]
    end
    p += 1 + n
    a += 1
  end
  ret p
endfn

; the open windows in one answer, three bytes for each number a window can have: whether it is open, its app, whether it is minimised
fn ud_wins o:buf -> i64
  for i 0 WMAXW
    u = 0
    a = 0
    m = 0
    if i > 0
      if wget(i, W_USED) != 0
        u = 1
        a = wget(i, W_APP) & 255
        if wget(i, W_MIN) != 0
          m = 1
        end
      end
    end
    o[i * 3] = u
    o[i * 3 + 1] = a
    o[i * 3 + 2] = m
  end
  ret WMAXW * 3
endfn

; look, devices and chat steer parts of the desktop, so they stay with it. The Terminal's program sends the line that was typed and
; the folder it was typed in; the desktop's own copy of the command runs for window 0, which is nobody's, and what it printed there
; goes back as lines: one byte for the kind of line, one for its length, then its letters (apps/terminal.p)
fn ud_term_sys kind:i64 cwd:i64 s:buf o:buf -> i64
  n = imin(len(s), 120)
  in = static ATIN
  for i 0 n
    in[i] = s[i]
  end
  as_set(0, T_ILEN, n)
  as_set(0, T_CNT, 0)
  as_set(0, T_SCR, 0)
  as_set(0, T_CWD, cwd)
  term_parse(0)
  t = static TARGS
  if t.u64[TA_N] == 0
    ret 0
  end
  if kind == 0
    term_look(0)
  end
  if kind == 1
    term_devices(0)
  end
  if kind == 2
    term_chat(0)
  end
  l = static TLINES
  cnt = as_get(0, T_CNT)
  cap = len(o)
  p = 0
  first = imax(cnt - TROWS, 0)
  for idx first cnt
    base = (idx % TROWS) * TERM_STRIDE
    m = imin(l[base + 1], TCOLS)
    if p + 2 + m > cap
      break
    end
    o[p] = l[base]
    o[p + 1] = m
    for k 0 m
      o[p + 2 + k] = l[base + 2 + k]
    end
    p += 2 + m
  end
  as_set(0, T_CNT, 0)
  as_set(0, T_ILEN, 0)
  ret p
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

fn ud_write pid:i64 i:i64 off:i64 s:buf n:i64 -> i64
  if off < 0
    ret 0
  end
  if off > VARENA
    ret 0
  end
  if n < 0
    ret 0
  end
  n = imin(n, len(s))
  if uv_get(pid, UV_MAY) & MAY_BOX != 0
    ; not past its end: what lies there in the store are the leavings of other files
    if off > afs_size(i)
      ret 0
    end
    if ud_fits(pid, imax(off + n - vget(i, V_CAP), 0), 0) == 0
      ret 0
    end
  end
  ret afs_write(i, off, s, n)
endfn

fn ud_put pid:i64 i:i64 s:buf n:i64 -> i64
  if n < 0
    ret 0
  end
  if ud_fits(pid, n, 0) == 0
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
  if ud_fits(pid, n, 0) == 0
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

; nor move it or give it another name
fn ud_rename pid:i64 i:i64 name:buf -> i64
  if i == ud_root(pid)
    ret 0
  end
  ret afs_rename(i, name)
endfn

fn ud_move pid:i64 i:i64 dir:i64 name:buf -> i64
  if i == ud_root(pid)
    ret 0
  end
  ret vfs_move(i, dir, name)
endfn

; a box has no use for this, and a copy of a folder could grow past what it may have
fn ud_copy pid:i64 i:i64 dir:i64 name:buf -> i64
  if uv_get(pid, UV_MAY) & MAY_BOX != 0
    ret 0
  end
  ret vfs_copy(i, dir, name)
endfn

fn ud_make pid:i64 dir:i64 name:buf kind:i64 -> i64
  if ud_fits(pid, 0, 1) == 0
    ret 0
  end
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
    tk_stale()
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

; the program in window w saved file i: a step of the user's work, when they asked for that to be noticed (apps/traces.p)
fn ud_tr_saved w:i64 i:i64
  if w != 0
    tr_step(2, wget(w, W_APP), i)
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

; ---------------------------------------------------------------- pictures (the sheet: apps/pic.p, apps/viewer.p)
; the Image Viewer's own, 640 x 480 pixels at most: off counts in rows of 640, and one call stays within a row
fn ud_pic_put off:i64 s:buf -> i64
  n = len(s)
  if off + n > 1228800
    ret 0
  end
  if off & 3 != 0
    ret 0
  end
  y = off / 2560
  xb = off % 2560
  if xb + n > 2560
    ret 0
  end
  if pix_room() == 0
    ret 0
  end
  im = static VIMG
  o = y * PIX_W * 4 + xb
  for i 0 n
    im[o + i] = s[i]
  end
  pix_touch(0, y, y + 1)
  ret 1
endfn

; a picture of w x h for the asking window: its slot, 0 when there is no room
fn ud_pix_new win:i64 w:i64 h:i64 -> i64
  ret pix_new(win, w, h)
endfn

; 1 when the slot is one of window win's own
fn ud_pix_mine win:i64 sl:i64 -> i64
  if sl < 1
    ret 0
  end
  if sl >= PIX_N
    ret 0
  end
  if win < 1
    ret 0
  end
  if pix_g(sl, 0) != win + 1
    ret 0
  end
  ret 1
endfn

; bytes into a slot of its own: off counts in the slot's own rows, (y * w + x) * 4, and the bytes may run over the ends of rows
fn ud_pix_put win:i64 sl:i64 off:i64 s:buf -> i64
  if ud_pix_mine(win, sl) == 0
    ret 0
  end
  n = len(s)
  w = pix_w(sl)
  h = pix_h(sl)
  if off < 0
    ret 0
  end
  if (off | n) & 3 != 0
    ret 0
  end
  if off + n > w * h * 4
    ret 0
  end
  im = static VIMG
  base = pix_at(sl)
  p = off / 4
  m = n / 4
  y = p / w
  x = p % w
  y0 = y
  for i 0 m
    im.u32[base + y * PIX_W + x] = s.u32[i] & 0xffffff
    x += 1
    if x >= w
      x = 0
      y += 1
    end
  end
  pix_touch(sl, y0, y + 1)
  ret 1
endfn

; bytes into a box of a slot of its own: rw pixels wide from x y on (xy = x << 16 | y), row after row. What a stroke changed is
; small, and a request for each whole row would take long
fn ud_pix_box win:i64 sl:i64 xy:i64 rw:i64 s:buf -> i64
  if ud_pix_mine(win, sl) == 0
    ret 0
  end
  n = len(s)
  if n & 3 != 0
    ret 0
  end
  m = n / 4
  x0 = (xy >> 16) & 0xffff
  y = xy & 0xffff
  if rw < 1
    ret 0
  end
  if x0 + rw > pix_w(sl)
    ret 0
  end
  if y + (m + rw - 1) / rw > pix_h(sl)
    ret 0
  end
  im = static VIMG
  base = pix_at(sl)
  y0 = y
  x = 0
  for i 0 m
    im.u32[base + y * PIX_W + x0 + x] = s.u32[i] & 0xffffff
    x += 1
    if x >= rw
      x = 0
      y += 1
    end
  end
  pix_touch(sl, y0, y + 1)
  ret 1
endfn

fn ud_pix_free win:i64 sl:i64 -> i64
  if ud_pix_mine(win, sl) == 0
    ret 0
  end
  pix_free(sl)
  ret 1
endfn

; the slot whose pixels change all the time: the kernel copies its pixels from now on (system call 54, kernel/game.p)
fn ud_pix_fast pid:i64 win:i64 sl:i64 -> i64 !hw
  if ud_pix_mine(win, sl) == 0
    ret 0
  end
  if gf_pic(win, sl) == 0
    ret 0
  end
  im = static VIMG
  a = addr im
  gm_bind(pid, a + pix_at(sl) * 4, PIX_W * 4, (pix_w(sl) << 16) | pix_h(sl), sl)
  ; 2: and it is a game, which will be told of every round
  ret 1 + gm_plays(pid)
endfn

fn ud_scr_full win:i64 on:i64 -> i64
  ret gf_ask(win, on)
endfn

; every round of the desktop (shell/usrwin.p): what games have finished is shown, and the one in front gets the controllers. The
; middle button of any of them brings the desktop back
fn ud_games !hw
  ; the controllers move about in a mode as the arrow keys do (shell/modegame.p)
  st = 0
  np = 0
  for i 0 4
    if pad_get(i, 0) != 0
      np += 1
      st = st | mgh_cross(pad_get(i, 1))
    end
  end
  mds_pads(st, np)
  fw = gf_win()
  if fw != 0
    for i 0 4
      if pad_get(i, 0) != 0
        if pad_get(i, 1) & 0x4000 != 0
          gf_off()
          fw = 0
        end
      end
    end
  end
  w = gget(G_FOCUS)
  p = 0
  how = 0
  x = 0
  y = 0
  if gf_front(w) != 0
    if gf_slot(w) != 0
      p = ua_get(w, UA_PID)
      how = 1
      s = static GFS
      if fw == w
        how = 3
        z = imax(s.u64[4], 1)
        x = (gget(G_MX) - s.u64[2]) * 100 / z
        y = (gget(G_MY) - s.u64[3]) * 100 / z
      end
    end
  end
  m = static MST
  bt = 0
  if how == 3
    bt = m.u64[M_BT]
  end
  gm_front(p, how, x, y, bt)
  for q 1 MAXPROC
    sl = gm_news(q)
    if sl != 0
      pix_touch(sl, 0, pix_h(sl))
    end
  end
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

; ---------------------------------------------------------------- the panels as programs (prog/panel.p)
; one of the desktop's own texts (shell/text.p): a panel says what the desktop says, in the same words. A number that is no text
; gives none
fn ud_text k:i64 o:buf -> i64
  n = imin(text(k), 256)
  t = static TXT
  for i 0 n
    o[i] = t[i]
  end
  ret n
endfn

; the two choices of the first-time guide: the moving background and the tips. The count of wrong passwords kept beside them is
; not a program's to read or to change
fn ud_pref_ok k:i64 -> i64
  if k == P_NOLAVA
    ret 1
  end
  if k == P_NOTIPS
    ret 1
  end
  ret 0
endfn

fn ud_pref_get k:i64 -> i64
  if ud_pref_ok(k) == 0
    ret 0
  end
  ret pref_get(k)
endfn

fn ud_pref_flip k:i64
  if ud_pref_ok(k) != 0
    toggle_pref(k)
  end
endfn

; the network in a word: 0 no adapter, 1 not connected, 2 connected (to a paired computer counts), 3 online (apps/panels.p)
fn ud_pn_net -> i64
  ret pn_net()
endfn

; everything that runs, for a panel that is a program: the table of apps/tasks.p (8 words, then 8 a row) and after it the names,
; 32 bytes each; the last word of a row says how long its name is. One answer, so that rows and names are of the same moment
static UDTN 256
fn ud_tasks o:buf -> i64
  n = imin(tk_count(), TK_MAX)
  t = static TKT
  m = 8 + n * 8
  for i 0 m
    o.u64[i] = t.u64[i]
  end
  o.u64[0] = n
  nm = static UDTN
  base = (8 + n * 8) * 8
  for i 0 n
    l = clamp(tk_name(i, nm), 0, 32)
    o.u64[8 + i * 8 + 7] = l
    for j 0 l
      o[base + i * 32 + j] = nm[j]
    end
  end
  ret base + n * 32
endfn

; ---------------------------------------------------------------- the Devices panel's program (prog/dev.p)
; a figure of paired device r: only words 0 to 11, the figures (prog/desk.txt holds the bound). The name and the two keys lie in
; the same record after them and are not a program's to read
fn ud_dv_get r:i64 f:i64 -> i64
  ret dv_get(r, f)
endfn

; what was said with device r: the end of it, from a message's first line, as much as one answer holds
; the end of the n bytes of a conversation in b, from a message's first line, as much as one answer holds
fn ud_tail b:buf n:i64 o:buf -> i64
  room = imin(len(o), 4000)
  a = 0
  if n > room
    a = n - room
    while a < n
      if b[a - 1] == 10
        if b[a] != 32
          break
        end
      end
      a += 1
    end
  end
  m = n - a
  for i 0 m
    o[i] = b[a + i]
  end
  ret m
endfn

fn ud_dev_talk r:i64 o:buf -> i64
  b = static CHTX
  n = dev_talk(r, b)
  ret ud_tail(b, n, o)
endfn

fn ud_dv_send r:i64 s:buf -> i64
  if len(s) > 200
    ret 0
  end
  ret dv_send(r, s)
endfn

; ---------------------------------------------------------------- the Hive panel's program (prog/hive.p)
; an entry of the agents' record: only one that is there
fn ud_agx_led k:i64 f:i64 -> i64
  if k < 0
    ret 0
  end
  if k >= agx_ledger()
    ret 0
  end
  ret agx_led(k, f)
endfn

; a conversation is named by the number of its file, and only a number that is one of the conversations is taken
fn ud_ch_who f:i64 -> i64
  if ch_is(f) == 0
    ret 0
  end
  ret ch_who(f)
endfn

; 3, as when another answer is still coming: nothing was sent
fn ud_ch_send f:i64 s:buf -> i64
  if ch_is(f) == 0
    ret 3
  end
  if len(s) > 200
    ret 3
  end
  ret ch_send(f, s)
endfn

; with VEGA (0) or with one of the agents there are
fn ud_ch_new w:i64 -> i64
  if w > agx_count()
    ret 0
  end
  ret ch_new(w)
endfn

fn ud_ch_text f:i64 o:buf -> i64
  if ch_is(f) == 0
    ret 0
  end
  b = static CHTX
  n = ch_text(f, b)
  ret ud_tail(b, n, o)
endfn

; ---------------------------------------------------------------- pages for the browser (right nw)
; What goes with the program's next request besides its address, in parts of what a call can carry: k 0 nothing (it starts
; afresh, and until it has asked no other window's request gets in between), 1 more of the line of cookies, 2 the origin of the
; page a form stands on, which makes the request a POST, 3 more of that form's fields, 4 the method a script of the page wants, 5 one
; line "name: value" of the script's, 6 more of what it sends. Every byte of 1 to 5 is visible ASCII (in a line of cookies and of a
; script also a space), so nothing in it can start a line of its own in the request; 6 is behind the lines, and its length is one of them
; a program has taken what is in a tab. What it drew up to now was without that: only its next picture is shown
fn ud_ts_took w:i64 t:i64
  if ts_waits(w) != 0
    ua_set(w, UA_VER, uv_get(ua_get(w, UA_PID), UV_LVER))
  end
  ts_took(w, t)
endfn

; another window of the program in window w, when the person is at that one: nothing in the background opens windows
fn ud_win_more w:i64
  if gget(G_FOCUS) == w
    k = wm_open(wget(w, W_APP))
  end
endfn

; two windows of the Browser are two programs, and there is one way out. 1 while another one still has to fetch its answer, or is just now
; putting its request together: then this one asks again in a moment. A third of a second is enough for the first, a tenth for the second
static WQH 16
fn ud_web_held pid:i64 -> i64
  q = static WPQ
  x = static WPX
  h = static WQH
  now = tick_real()
  if x.u64[0] != pid
    if h.u64[1] != 0
      if now - h.u64[1] < 3
        ret 1
      end
    end
  end
  if q.u64[0] >= 10
    if q.u64[1] != pid
      if h.u64[0] == 0
        h.u64[0] = now | 1
      end
      if now - h.u64[0] < 10
        ret 1
      end
    end
  end
  ret 0
endfn

fn ud_web_add pid:i64 k:i64 s:buf -> i64
  q = static WPQ
  u = q.u64[0]
  if u == 1
    ret 0
  end
  if u == 2
    ret 0
  end
  x = static WPX
  if k == 0
    if ud_web_held(pid) != 0
      ret 0
    end
    h = static WQH
    h.u64[1] = tick_real() | 1
    x.u64[0] = pid
    for i 1 7
      x.u64[i] = 0
    end
    ret 1
  end
  if x.u64[0] != pid
    ret 0
  end
  at = HX_COOK
  mx = 8000
  low = 32
  high = 126
  w = k
  if k == 2
    at = HX_ORIG
    mx = 300
    low = 33
  end
  if k == 3
    at = HX_BODY
    mx = 65536
    low = 33
  end
  if k == 4
    if ud_web_method(s) == 0
      ret 0
    end
    at = HX_METH
    mx = 16
    low = 65
  end
  if k == 5
    r = ud_web_line(s)
    if r == 0
      ret 0
    end
    if r == 2
      x.u64[6] = 1
    end
    at = HX_LINE
    mx = 8190
  end
  if k == 6
    at = HX_BODY
    mx = 262144
    low = 0
    high = 255
    w = 3
  end
  if k > 6
    ret 0
  end
  if k < 0
    ret 0
  end
  n = len(s)
  h = x.u64[w]
  if h + n > mx
    ret 0
  end
  for i 0 n
    c = s[i]
    if c < low
      ret 0
    end
    if c > high
      ret 0
    end
    x[at + h + i] = c
  end
  h += n
  if k == 5
    x[at + h] = 13
    x[at + h + 1] = 10
    h += 2
  end
  x.u64[w] = h
  ret 1
endfn

; 1 for a method a page's script may use: capital letters, and none that reaches past the site (CONNECT) or shows it its own request (TRACE)
fn ud_web_method s:buf -> i64
  n = len(s)
  if n < 3
    ret 0
  end
  if n > 16
    ret 0
  end
  for i 0 n
    if s[i] < 65
      ret 0
    end
    if s[i] > 90
      ret 0
    end
  end
  if s[0] == 84
    ret 0
  end
  if s[0] == 67
    if s[1] == 79
      ret 0
    end
  end
  ret 1
endfn

; a line "name: value" of a script: 0 when it is none or says what only the browser and the network may say, 2 for Accept, else 1.
; The name is in small letters. Closed to scripts: host, connection, cookie, origin, referer, user-agent, content-length, te, trailer,
; transfer-encoding, upgrade, expect, keep-alive, via, and all that begins with proxy- or sec-
fn ud_web_line s:buf -> i64
  n = len(s)
  k = 0
  h = 0xcbf29ce484222325
  p4 = 0
  while k < n
    c = s[k]
    if c == 58
      break
    end
    ok = 0
    if c >= 97
      if c <= 122
        ok = 1
      end
    end
    if c >= 48
      if c <= 57
        ok = 1
      end
    end
    if c == 45
      ok = 1
    end
    if c == 95
      ok = 1
    end
    if ok == 0
      ret 0
    end
    h = (h ^ c) * 0x100000001b3
    if k < 4
      p4 = p4 | (c << (k * 8))
    end
    k += 1
  end
  if k == 0
    ret 0
  end
  if k + 2 > n
    ret 0
  end
  if s[k + 1] != 32
    ret 0
  end
  if p4 == 0x2d636573
    ret 0
  end
  if p4 == 0x786f7270
    ret 0
  end
  for i 0 WLN_N
    if h == ud_web_closed(i)
      ret 0
    end
  end
  if h == WLN_ACCEPT
    ret 2
  end
  ret 1
endfn

const WLN_N 14
const WLN_ACCEPT 0x7e5f7abe09509b09
; the numbers of the closed names, in the order above
fn ud_web_closed i:i64 -> i64
  if i == 0
    ret 0x4077f8cc7eaf4d6f
  end
  if i == 1
    ret 0xc7f597ea639b1b59
  end
  if i == 2
    ret 0x46726d6ad9e9607f
  end
  if i == 3
    ret 0xb9eae4fe785a14cf
  end
  if i == 4
    ret 0x27533bf66e695e66
  end
  if i == 5
    ret 0x32b391bbfc9f96ae
  end
  if i == 6
    ret 0x2d69a1e6ee916e7d
  end
  if i == 7
    ret 0x8c83307b56ab672
  end
  if i == 8
    ret 0xdac5827ce61e8e00
  end
  if i == 9
    ret 0x8640bd735e9d802c
  end
  if i == 10
    ret 0x7f7d77d7c2a03db7
  end
  if i == 11
    ret 0x208ad7977190aad8
  end
  if i == 12
    ret 0x9b912fcf8da69be0
  end
  if i == 13
    ret 0x68e8f7194eba5d73
  end
  ret 0
endfn
; random bytes for a page's scripts (crypto.getRandomValues, Math.random). Returns how many
fn ud_web_random pid:i64 o:buf -> i64 !hw
  n = imin(len(o), 1024)
  a = addr o
  rng_bytes(a, n)
  ret n
endfn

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
  ; ud_web_add comes first, so that what goes with the request is this program's and meant for this address
  x = static WPX
  if x.u64[0] != pid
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
  h = static WQH
  h.u64[0] = 0
  h.u64[1] = 0
  q.u64[1] = pid
  q.u64[2] = n
  q.u64[3] = 0
  q.u64[4] = 0
  q.u64[5] = 0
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
    ; still on its way: how much has come so far
    if q.u64[0] == 2
      ret https_info(3)
    end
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

; what the search's web row was given, once: the browser asks for it when it starts and while it stands idle. It is what
; the person typed there and nothing else (shell/find.p, dr_web)
fn ud_web_first pid:i64 o:buf -> i64
  d = static DRWEB
  n = d.u64[0]
  if n == 0
    ret 0
  end
  if n > len(o)
    n = len(o)
  end
  for i 0 n
    o[i] = d[8 + i]
  end
  d.u64[0] = 0
  ret n
endfn

; ---------------------------------------------------------------- a file from the web into Downloads
; The browser has no folder. What it asks for is that the answer it was just given is kept: the desktop writes it, into
; Downloads and nowhere else, under a name of its own making, never over a file that is there, and once for each key or
; click the person gave that window: a page that took the program over could not fill the drive by itself.
; UDPR: the program whose window the last key or click went to, 0 once that press has been used
static UDPR 8

; a key (2) or a click (3) went to program pid
fn ud_pressed pid:i64 k:i64
  if k == 2
    u = static UDPR
    u.u64[0] = pid
  end
  if k == 3
    v = static UDPR
    v.u64[0] = pid
  end
endfn

; n bytes of the answer from off on belong to the file: they join what was gathered before them (a body sent in chunks has
; other bytes in between). Only ever towards the front, so nothing outside the answer is touched
fn ud_web_keep pid:i64 off:i64 n:i64 -> i64
  q = static WPQ
  if q.u64[1] != pid
    ret 0
  end
  if q.u64[0] != 10
    ret 0
  end
  size = imin(q.u64[4], WPB_MAX)
  to = q.u64[5]
  if off < to
    ret 0
  end
  if off > size
    ret 0
  end
  if n < 0
    ret 0
  end
  if n > size - off
    ret 0
  end
  b = static WPB
  for i 0 n
    b[to + i] = b[off + i]
  end
  q.u64[5] = to + n
  ret 1
endfn

; ---------------------------------------------------------------- the browser's bookmarks and history
; Two text files in the folder Browser of the home folder, 32 KiB at most each. The browser says which of the two and nothing
; else: no name, no folder. What it hands over is text, visible ASCII with tabs and line ends.
; UBS: the new text as it is gathered; UBSN words: 0 the program, 1 which file, 2 bytes so far
const UBS_MAX 32768
static UBS 32768
static UBSN 24

; the file k, made when it is not there and mk is 1; 0 when there is none
fn ud_shelf_file k:i64 mk:i64 -> i64
  pn = atext(AT_P_HOME)
  b = static ATB
  s = slice b 0 pn
  h = afs_resolve(1, s)
  if h == 0
    ret 0
  end
  n = atext(AT_F_BROWSER)
  s = slice b 0 n
  d = vfs_find(h, s)
  if d == 0
    if mk == 0
      ret 0
    end
    d = vfs_make(h, s, VKIND_DIR)
    if d == 0
      ret 0
    end
  end
  n = atext(AT_F_BMARKS + k)
  s = slice b 0 n
  f = vfs_find(d, s)
  if f == 0
    if mk != 0
      f = vfs_make(d, s, VKIND_FILE)
    end
  end
  ret f
endfn

fn ud_web_shelf k:i64 off:i64 o:buf -> i64
  if k u> 1
    ret 0
  end
  if off u>= UBS_MAX
    ret 0
  end
  f = ud_shelf_file(k, 0)
  if f == 0
    ret 0
  end
  ret afs_read(f, off, o, len(o))
endfn

fn ud_web_shelve pid:i64 k:i64 off:i64 s:buf -> i64
  if k u> 1
    ret 0
  end
  w = static UBSN
  if off < 0
    w.u64[0] = pid
    w.u64[1] = k
    w.u64[2] = 0
    ret 1
  end
  if w.u64[0] != pid
    ret 0
  end
  if w.u64[1] != k
    ret 0
  end
  if w.u64[2] != off
    ret 0
  end
  n = len(s)
  if off + n > UBS_MAX
    ret 0
  end
  b = static UBS
  for i 0 n
    c = s[i]
    if c > 126
      ret 0
    end
    if c < 32
      if c != 9
        if c != 10
          ret 0
        end
      end
    end
    b[off + i] = c
  end
  w.u64[2] = off + n
  ret 1
endfn

fn ud_web_shelved pid:i64 k:i64 -> i64
  w = static UBSN
  if w.u64[0] != pid
    ret 0
  end
  if w.u64[1] != k
    ret 0
  end
  w.u64[0] = 0
  f = ud_shelf_file(k, 1)
  if f == 0
    ret 0
  end
  b = static UBS
  ret afs_put(f, b, w.u64[2])
endfn

; ---------------------------------------------------------------- what sites left in the browser
; Cookies that have an end in time, and what sites store: /etc/browser.jar on the sealed drive, next to the shell's own state. No folder
; shows it, and only a program with the right to ask for pages (the browser) gets it. The desktop looks at none of it.
; UJB: the file as it is read or gathered; UJN words: 0 the program that gathers, 1 bytes so far, 2 bytes that were read
const UJB_MAX 983040
static UJB 983040
static UJN 24
static UJP 64

; the file's path, or with k 1 that of the copy it is written to first; 16 bytes
fn ud_jar_name k:i64
  p = static UJP
  p.u64[0] = 0x6f72622f6374652f
  p.u64[1] = 0x72616a2e72657377
  if k != 0
    p.u64[1] = 0x706d742e72657377
  end
endfn

fn ud_web_sites off:i64 o:buf -> i64 !hw
  w = static UJN
  b = static UJB
  q = static PSQ
  if q.u64[2] == 0
    ret 0
  end
  if off == 0
    w.u64[0] = 0
    w.u64[2] = 0
    p = static UJP
    ud_jar_name(0)
    fd = vfs_open(p, 16, 1)
    if fd < 0
      ret 0
    end
    n = vfs_read(fd, b, UJB_MAX)
    vfs_close(fd)
    if n < 0
      n = 0
    end
    w.u64[2] = n
  end
  if w.u64[0] != 0
    ret 0
  end
  if off u>= w.u64[2]
    ret 0
  end
  n = imin(len(o), w.u64[2] - off)
  for i 0 n
    o[i] = b[off + i]
  end
  ret n
endfn

fn ud_web_site pid:i64 off:i64 s:buf -> i64 !hw
  w = static UJN
  b = static UJB
  q = static PSQ
  if q.u64[2] == 0
    ret 0
  end
  if off == 0 - 1
    w.u64[0] = pid
    w.u64[1] = 0
    ret 1
  end
  if w.u64[0] != pid
    ret 0
  end
  if off == 0 - 2
    w.u64[0] = 0
    w.u64[2] = 0
    ret ud_jar_write(w.u64[1])
  end
  n = len(s)
  if off != w.u64[1]
    ret 0
  end
  if off + n > UJB_MAX
    ret 0
  end
  for i 0 n
    b[off + i] = s[i]
  end
  w.u64[1] = off + n
  ret 1
endfn

; n bytes of UJB to the drive: into a copy first, which takes the file's place when all of it is there
fn ud_jar_write n:i64 -> i64 !hw
  p = static UJP
  b = static UJB
  ud_jar_name(1)
  fd = vfs_open(p, 16, 14)
  if fd < 0
    ret 0
  end
  a = 0
  while a < n
    m = imin(65536, n - a)
    s = slice b a m
    if vfs_write(fd, s, m) != m
      break
    end
    a += m
  end
  vfs_close(fd)
  if a < n
    vfs_unlink(p, 16)
    ret 0
  end
  t = static UJP
  t2 = slice t 32 16
  t2.u64[0] = 0x6f72622f6374652f
  t2.u64[1] = 0x72616a2e72657377
  if vfs_rename(p, 16, t2, 16) != 0
    ret 0
  end
  ret 1
endfn

; the name a file is saved under, into UDN: letters, digits and . - _ stay, anything else becomes _, no dot in front, 26
; bytes at most with the ending kept, and before the ending -2, -3 ... for the k-th try. Returns its length
static UDN 64
fn ud_down_name s:buf k:i64 -> i64
  d = static UDN
  n = imin(len(s), 200)
  dot = n
  for i 1 n
    if s[i] == 46
      dot = i
    end
  end
  if n - dot > 8
    dot = n
  end
  m = imin(dot, 26 - (n - dot))
  w = 0
  for i 0 m
    d[w] = ud_down_c(s[i])
    w += 1
  end
  if w == 0
    d[0] = 95
    w = 1
  end
  if d[0] == 46
    d[0] = 95
  end
  if k > 1
    d[w] = 45
    w += 1
    if k > 9
      d[w] = 48 + k / 10
      w += 1
    end
    d[w] = 48 + k % 10
    w += 1
  end
  for i dot n
    d[w] = ud_down_c(s[i])
    w += 1
  end
  ret w
endfn

fn ud_down_c c:i64 -> i64
  r = 95
  if c >= 48
    if c <= 57
      r = c
    end
  end
  if c >= 65
    if c <= 90
      r = c
    end
  end
  if c >= 97
    if c <= 122
      r = c
    end
  end
  if c == 45
    r = c
  end
  if c == 46
    r = c
  end
  ret r
endfn

; what was gathered becomes a file in Downloads, named after s. Its name goes to o; returns the name's length, 0 when it was
; not saved
fn ud_web_save pid:i64 s:buf o:buf -> i64
  q = static WPQ
  if q.u64[1] != pid
    ret 0
  end
  if q.u64[0] != 10
    ret 0
  end
  u = static UDPR
  if u.u64[0] != pid
    ret 0
  end
  u.u64[0] = 0
  pn = atext(AT_P_DOWN)
  pb = static ATB
  ps = slice pb 0 pn
  dir = afs_resolve(1, ps)
  if dir == 0
    ret 0
  end
  d = static UDN
  k = 1
  id = 0
  n = 0
  while k < 100
    n = ud_down_name(s, k)
    nm = slice d 0 n
    if vfs_find(dir, nm) == 0
      id = vfs_make(dir, nm, 1)
      break
    end
    k += 1
  end
  if id == 0
    ret 0
  end
  m = q.u64[5]
  b = static WPB
  if afs_put(id, b, m) == 0
    ; no room on the drive: no empty file is left behind
    x = vfs_remove(id)
    ret 0
  end
  if n > len(o)
    n = len(o)
  end
  for i 0 n
    o[i] = d[i]
  end
  ret n
endfn

; a file job for the n files the program picked: each has to be one it may change
fn ud_fop_batch pid:i64 win:i64 kind:i64 n:i64 dir:i64 -> i64
  q = static FOQ
  for i 0 n
    if vget(q.u16[i] & 8191, V_KIND) != 0
      if ud_ino(pid, q.u16[i] & 8191) == 0
        ret 0
      end
    end
  end
  ret fop_batch(win, kind, n, dir)
endfn

; the same for a job that sorts them into folders
fn ud_fop_sort pid:i64 win:i64 n:i64 ng:i64 dir:i64 -> i64
  q = static FOQ
  if ud_ino(pid, dir) == 0
    ret 0
  end
  for i 0 n
    if ud_ino(pid, q.u16[i] & 8191) == 0
      ret 0
    end
  end
  ret fop_sort(win, n, ng, dir)
endfn

; the list of the program in window w for the menu of the right button. Its entries may only be keys and controls of its own window, or a
; paste into it: the shell's own deeds are not for programs, and words and reasons are strings of NeOS
fn ud_ctx w:i64 s:buf
  if len(s) < 392
    ret
  end
  if w == 0
    ret
  end
  n = s.u64[0]
  if n < 0
    ret
  end
  if n > CTX_MAX
    ret
  end
  ctx_new()
  for i 0 n
    k = s.u64[1 + i * 3]
    d = s.u64[2 + i * 3]
    why = s.u64[3 + i * 3]
    if (k >> 40) & 1 != 0
      ctx_sep()
    end
    kind = d >> 32
    ok = 0
    if kind >= CT_KEY
      if kind <= CT_PASTE
        ok = 1
      end
    end
    if ok != 0
      ctx_put(k & 0xfffff, (k >> 20) & 127, d & 0x30000ffff, why & 1023)
    end
  end
  ctx_take(w)
endfn

; ---------------------------------------------------------------- the screen for a program that shows or records it (apps/share.p)
fn ud_share_ask pid:i64 win:i64 kind:i64 -> i64 !hw
  if share_ask(pid, win, kind) == 0
    ret 0
  end
  ; the kernel copies from here and for this process alone (system call 56, kernel/game.p). Nothing is in it before the person agreed
  b = static SSHB
  a = addr b
  see_bind(pid, a, len(b))
  ret 1
endfn
fn ud_share_state pid:i64 -> i64
  ret share_state(pid)
endfn
fn ud_share_next pid:i64 -> i64
  ret share_next(pid)
endfn
fn ud_share_stop pid:i64 -> i64
  if share_pid() != pid
    ret 0
  end
  share_end(SH_LEFT)
  ret 1
endfn
