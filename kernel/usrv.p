; What a program outside the kernel can ask for beyond memory and time: a window, events, and the files it was given.
; The kernel owns no pixels and no paths here. It checks, copies, and queues; the shell's thread (shell/usrwin.p) opens the window, paints
; it and reads the files. So a program sees no address of the shell, and a dead one leaves nothing half drawn.
;
;   8 win_open(w << 16 | h, title, len)    -13 when it may not have a window
;   9 win_draw(list, bytes)                what the window shows from now on (the drawing list, docs/PROGRAMS.md); at most 16 KiB
;  10 event(ptr, 32, wait)                 1 and four words at ptr (kind and three values), or 0 when there is none and wait is 0
;  11 text_w(font, text, len)              width in pixels; fonts are the numbers of docs/PROGRAMS.md
;  12 open(path, len, how)                 handle 0 to 3; how: 1 read, 2 write, 3 both. -13 for a file it was not given, -2 for none there
;  13 read(h, ptr, len, off)               at most 4096 bytes, returns how many
;  14 write(h, ptr, len, off)
;  15 size(h)
;  16 args(ptr, len)                       the words it was started with
;  17 to 20                                messages between programs (kernel/umsg.p)
;  54, 55                                  a game's picture and its controllers (kernel/game.p)
;  56                                      the picture of the screen, for a program the person lets see it (apps/share.p)
;  21 desk(what, ptr, len)                 ask the desktop for something an app needs: a setting, one of the user's files, another app.
;                                          The words at ptr go there and its answer comes back in them, at most 4096 bytes. What a
;                                          program may ask is decided there, by the rights it was started with (shell/usrwin.p)
;
; A call that has to wait leaves its request here, and the thread sleeps. When it is woken the call is asked again with the same
; registers (syscall_dispatch steps back to the `int 0x80`) and finds the answer.
const E_ACCES -13
const E_BADF -9
const E_NOENT -2
const SYS_WINOPEN 8
const SYS_DRAW 9
const SYS_EVENT 10
const SYS_TEXTW 11
const SYS_OPEN 12
const SYS_READ 13
const SYS_FWRITE 14
const SYS_FSIZE 15
const SYS_ARGS 16
const SYS_DESK 21
; words of USV, 32 for each process
const UV_EVH 0
const UV_EVT 1
const UV_LLEN 2
const UV_LVER 3
const UV_MAY 4
const UV_RQ 5
const UV_RQNR 6
const UV_A1 7
const UV_A2 8
const UV_A3 9
const UV_RES 10
const UV_DN 11
const UV_OUTH 12
const UV_OUTT 13
const UV_ARGN 14
; when the program last asked for an event, in ticks: one that stops asking is hung
const UV_ASKED 15
; events it has not taken yet that matter (keys and clicks)
const UV_GRANTS 16
; rights of its four open files; their paths are in UHP
const UV_H0 20
const UV_HN0 24
; MAY_WINDOW and, from 2 up, what the program may ask of the desktop (tools/gendesk.py names them)
const MAY_WINDOW 1
const MAY_AGENT 1024
const EV_SIZE 1
const EV_KEY 2
const EV_CLICK 3
const EV_CLOSE 4
const EV_TICK 5
; 6: about a link (kernel/umsg.p); 8: the window is asked to close, the program may refuse
const EV_ASKCLOSE 8
; 13: a game is to make its next picture (kernel/game.p, shell/usrwin.p). 9 to 12 are the desktop's own for a window (apps/prog.p)
const EV_FRAME 13
const ULIST 65536
const UPATH 128
static USV 8192
static UEVQ 32768
static ULST 2097152
; the desktop's thread while it waits for the next request of a program it is answering, or 0 (shell/usrwin.p)
static UBELL 8
static URQD 131072
static UHP 16384
; four grants for each process: 128 bytes of path; lengths and rights in UGN (len | rights << 8)
static UGP 16384
static UGN 1024
static UOUT 131072
static UARG 8192
static UTX 256

fn uv_get p:i64 k:i64 -> i64
  b = static USV
  i = shl p 5
  i = add i k
  r = ld64 b i
  ret r
endfn

fn uv_set p:i64 k:i64 v:i64
  b = static USV
  i = shl p 5
  i = add i k
  st64 b i v
endfn

; a process starts with nothing: no window, no files, no words
fn usrv_reset p:i64
  for i 0 32
    call uv_set p i 0
  end
  g = static UGN
  o = shl p 2
  for i 0 4
    j = add o i
    st64 g j 0
  end
  call gm_reset p
endfn

; ---------------------------------------------------------------- copying to and from a program
; Both refuse before they touch anything: a length the kernel's own buffer cannot hold (E_INVAL; without this a program could stop the
; kernel with one large number), and a range that is not wholly the program's (urange in kernel/proc.p, E_FAULT).
fn ucopy_in pid:i64 va:i64 dst:buf n:i64 -> i64 !hw
  cap = len dst
  if ugt n cap
    ret E_INVAL
  end
  if eq n 0
    ret 0
  end
  ok = call urange va n
  if eq ok 0
    ret E_FAULT
  end
  root = call pget pid P_PML4
  i = 0
  while ult i n
    a = add va i
    pa = call as_user_pa root a
    if eq pa 0
      ret E_FAULT
    end
    k = and a 4095
    k = sub 4096 k
    left = sub n i
    if ugt k left
      k = left
    end
    w = phys pa k
    ; eight bytes at a time where both sides lie even
    z = or a i
    z = or z k
    z = and z 7
    if eq z 0
      q = shr k 3
      g = shr i 3
      for j 0 q
        c = ld64 w j
        d = add g j
        st64 dst d c
      end
    else
      for j 0 k
        c = ld8 w j
        d = add i j
        st8 dst d c
      end
    end
    i = add i k
  end
  ret 0
endfn

; the same the other way. The page must be one the program itself may write: the kernel's own view of memory would let it through
fn ucopy_out pid:i64 va:i64 src:buf n:i64 -> i64 !hw
  cap = len src
  if ugt n cap
    ret E_INVAL
  end
  if eq n 0
    ret 0
  end
  ok = call urange va n
  if eq ok 0
    ret E_FAULT
  end
  root = call pget pid P_PML4
  i = 0
  while ult i n
    a = add va i
    pa = call as_user_pa root a
    if eq pa 0
      ret E_FAULT
    end
    pt = call vm_pte_in root a 0
    if eq pt 0
      ret E_FAULT
    end
    ew = phys pt 8
    e = ld64 ew 0
    e = and e 2
    if eq e 0
      ret E_FAULT
    end
    k = and a 4095
    k = sub 4096 k
    left = sub n i
    if ugt k left
      k = left
    end
    w = phys pa k
    z = or a i
    z = or z k
    z = and z 7
    if eq z 0
      q = shr k 3
      g = shr i 3
      for j 0 q
        d = add g j
        c = ld64 src d
        st64 w j c
      end
    else
      for j 0 k
        d = add i j
        c = ld8 src d
        st8 w j c
      end
    end
    i = add i k
  end
  ret 0
endfn

; ---------------------------------------------------------------- the side the shell uses
; wake the program if it waits for anything; it looks again by itself
fn usrv_poke pid:i64 !hw
  s = call pget pid P_STATE
  if eq s PS_RUN
    t = call pget pid P_TID
    st = call tget t T_STATE
    if eq st S_BLOCKED
      call sched_wake t
    end
  end
endfn

; queue an event; 0 when the program has let 31 of them pile up
fn usrv_event pid:i64 k:i64 a:i64 b:i64 c:i64 -> i64 !hw
  f = call irq_save
  h = call uv_get pid UV_EVH
  t = call uv_get pid UV_EVT
  n = sub h t
  r = 0
  if ult n 31
    q = static UEVQ
    i = and h 31
    i = shl i 2
    o = shl pid 7
    i = add i o
    st64 q i k
    i = add i 1
    st64 q i a
    i = add i 1
    st64 q i b
    i = add i 1
    st64 q i c
    h = add h 1
    call uv_set pid UV_EVH h
    r = 1
  end
  call usrv_poke pid
  call irq_restore f
  ret r
endfn

; let the process use the path (a directory with its last "/": everything below it) with rights 1 read, 2 write; for
; the name of a program ("/run/<name>") 4 may link to it, 8 answers to it. 1 when noted
fn usrv_grant pid:i64 path:buf n:i64 rights:i64 -> i64
  if ugt n UPATH
    ret 0
  end
  g = static UGN
  p = static UGP
  o = shl pid 2
  for i 0 4
    j = add o i
    v = ld64 g j
    if eq v 0
      d = shl j 7
      for k 0 n
        c = ld8 path k
        q = add d k
        st8 p q c
      end
      v = shl rights 8
      v = or v n
      st64 g j v
      ret 1
    end
  end
  ret 0
endfn

fn usrv_args pid:i64 s:buf n:i64
  if ugt n 255
    n = 255
  end
  b = static UARG
  o = shl pid 8
  for i 0 n
    c = ld8 s i
    j = add o i
    st8 b j c
  end
  call uv_set pid UV_ARGN n
endfn

; the next process after `last` with a request the shell has to answer, or 0
fn usrv_next last:i64 -> i64
  a = add last 1
  for p a MAXPROC
    r = call uv_get p UV_RQ
    if eq r 1
      s = call pget p P_STATE
      if eq s PS_RUN
        ret p
      end
    end
  end
  ret 0
endfn

fn usrv_done pid:i64 res:i64 !hw
  f = call irq_save
  call uv_set pid UV_RES res
  call uv_set pid UV_RQ 2
  call usrv_poke pid
  call irq_restore f
endfn

; the desktop has answered what was asked and waits for the next request, one tick at most: a program that draws asks many things in a
; row, and each answer should not cost it a whole round of the desktop. Returns a process that asks, or 0
fn usrv_wait -> i64 !hw
  f = call irq_save
  p = call usrv_next 0
  if eq p 0
    bl = static UBELL
    t = call cur_tid
    st64 bl 0 t
    call sched_sleep 1
    st64 bl 0 0
    p = call usrv_next 0
  end
  call irq_restore f
  ret p
endfn

; the same, waiting for one process only (an agent's task, shell/agentproc.p)
fn usrv_wait_for pid:i64 !hw
  f = call irq_save
  r = call uv_get pid UV_RQ
  if ne r 1
    bl = static UBELL
    t = call cur_tid
    st64 bl 0 t
    call sched_sleep 1
    st64 bl 0 0
  end
  call irq_restore f
endfn

; copy the drawing list the program sent last into dst; returns its length in bytes
fn usrv_list pid:i64 dst:buf -> i64 !hw
  f = call irq_save
  n = call uv_get pid UV_LLEN
  l = static ULST
  o = mul pid 8192
  m = shr n 3
  for i 0 m
    j = add o i
    v = ld64 l j
    st64 dst i v
  end
  call irq_restore f
  ret n
endfn

; output of a program for the Terminal that started it: a ring of 4096 bytes, the oldest go first
fn uout_put pid:i64 c:i64
  b = static UOUT
  h = call uv_get pid UV_OUTH
  i = and h 4095
  o = shl pid 12
  i = add i o
  st8 b i c
  h = add h 1
  call uv_set pid UV_OUTH h
  t = call uv_get pid UV_OUTT
  n = sub h t
  if ugt n 4096
    t = sub h 4096
    call uv_set pid UV_OUTT t
  end
endfn

; the next byte of it, or -1
fn uout_get pid:i64 -> i64 !hw
  f = call irq_save
  h = call uv_get pid UV_OUTH
  t = call uv_get pid UV_OUTT
  r = -1
  if ne h t
    b = static UOUT
    i = and t 4095
    o = shl pid 12
    i = add i o
    r = ld8 b i
    t = add t 1
    call uv_set pid UV_OUTT t
  end
  call irq_restore f
  ret r
endfn

; ---------------------------------------------------------------- the side the programs use
; may the process use the path of n bytes in UTX with these rights
fn usrv_may pid:i64 n:i64 rights:i64 -> i64
  u = static UTX
  if eq n 0
    ret 0
  end
  c = ld8 u 0
  if ne c 47
    ret 0
  end
  ; plain paths only: no "//", no "/.", no control characters, so that what is compared is what is opened
  last = 0
  for i 0 n
    c = ld8 u i
    if ult c 32
      ret 0
    end
    if eq last 47
      if eq c 47
        ret 0
      end
      if eq c 46
        ret 0
      end
    end
    last = c
  end
  g = static UGN
  p = static UGP
  o = shl pid 2
  for i 0 4
    j = add o i
    v = ld64 g j
    ln = and v 255
    rt = shr v 8
    ok = and rt rights
    if ne v 0
      if eq ok rights
        d = shl j 7
        same = 0
        if ule ln n
          same = 1
          for k 0 ln
            a = ld8 u k
            q = add d k
            b = ld8 p q
            if ne a b
              same = 0
            end
          end
          if ne ln n
            ; longer than the grant: only below a directory
            q = add d ln
            q = sub q 1
            b = ld8 p q
            if ne b 47
              same = 0
            end
          end
        end
        if ne same 0
          ret 1
        end
      end
    end
  end
  ret 0
endfn

; leave a request for the shell
fn usrv_ask pid:i64 nr:i64 a1:i64 a2:i64 a3:i64 -> i64
  call uv_set pid UV_RQNR nr
  call uv_set pid UV_A1 a1
  call uv_set pid UV_A2 a2
  call uv_set pid UV_A3 a3
  call uv_set pid UV_RQ 1
  ; the desktop is answering a run of requests and sleeps between them: this is the next
  bl = static UBELL
  t = ld64 bl 0
  if ne t 0
    st = call tget t T_STATE
    if eq st S_SLEEP
      call sched_wake t
    end
  end
  ret E_WAIT
endfn

fn usrv_call pid:i64 nr:i64 f:buf -> i64 !hw
  a1 = ld64 f 8
  a2 = ld64 f 9
  a3 = ld64 f 12
  a4 = ld64 f 5
  rq = call uv_get pid UV_RQ
  rqd = static URQD
  o = shl pid 12
  dat = slice rqd o 4096
  if eq rq 1
    ret E_WAIT
  end
  if eq rq 2
    call uv_set pid UV_RQ 0
    r = call uv_get pid UV_RES
    if eq nr SYS_READ
      if gt r 0
        e = call ucopy_out pid a2 dat r
        if lt e 0
          ret e
        end
      end
    end
    if eq nr SYS_DESK
      if ule a3 4096
        e = call ucopy_out pid a2 dat a3
        if lt e 0
          ret e
        end
      end
    end
    if eq nr SYS_OPEN
      ; the shell found the file: a handle for it
      if ge r 0
        r = call uv_get pid UV_A1
        h = add r UV_H0
        call uv_set pid h a3
      end
    end
    ret r
  end
  if eq nr SYS_DESK
    if ugt a3 4096
      ret E_INVAL
    end
    if ult a3 64
      ret E_INVAL
    end
    e = call ucopy_in pid a2 dat a3
    if lt e 0
      ret e
    end
    r = call usrv_ask pid nr a1 a3 0
    ret r
  end
  if uge nr 48
    ; a guest of the hypervisor (kernel/hvcall.p)
    if ule nr 53
      r = call hvc_call pid nr f dat
      ret r
    end
  end
  if eq nr SYS_LEND
    r = call lb_call pid a1 a2 a3 a4
    ret r
  end
  if uge nr SYS_PIXROWS
    if ule nr SYS_SEE
      r = call gm_call pid nr f
      ret r
    end
  end
  if uge nr SYS_LNEW
    r = call umsg_call pid nr f
    ret r
  end
  if eq nr SYS_WINOPEN
    m = call uv_get pid UV_MAY
    m = and m MAY_WINDOW
    if eq m 0
      ret E_ACCES
    end
    if ugt a3 63
      ret E_INVAL
    end
    e = call ucopy_in pid a2 dat a3
    if lt e 0
      ret e
    end
    r = call usrv_ask pid nr a1 0 a3
    ret r
  end
  if eq nr SYS_DRAW
    if ugt a2 ULIST
      ret E_INVAL
    end
    x = and a2 7
    if ne x 0
      ret E_INVAL
    end
    l = static ULST
    lo = shl pid 16
    dst = slice l lo ULIST
    call uv_set pid UV_LLEN 0
    e = call ucopy_in pid a1 dst a2
    if lt e 0
      ret e
    end
    call uv_set pid UV_LLEN a2
    v = call uv_get pid UV_LVER
    v = add v 1
    call uv_set pid UV_LVER v
    ret 0
  end
  if eq nr SYS_EVENT
    tk = call ticks_now
    call uv_set pid UV_ASKED tk
    h = call uv_get pid UV_EVH
    t = call uv_get pid UV_EVT
    if ult a2 32
      ret E_INVAL
    end
    if eq h t
      u = static UTX
      n = call umsg_event pid u
      if ne n 0
        e = call ucopy_out pid a1 u 32
        if lt e 0
          ret e
        end
        ret 1
      end
      if eq a3 0
        ret 0
      end
      ret E_WAIT
    end
    q = static UEVQ
    i = and t 31
    i = shl i 5
    x = shl pid 10
    i = add i x
    ev = slice q i 32
    e = call ucopy_out pid a1 ev 32
    if lt e 0
      ret e
    end
    t = add t 1
    call uv_set pid UV_EVT t
    ret 1
  end
  if eq nr SYS_TEXTW
    u = static UTX
    if ugt a3 256
      ret E_INVAL
    end
    e = call ucopy_in pid a2 u a3
    if lt e 0
      ret e
    end
    r = call usrv_textw a1 u a3
    ret r
  end
  if eq nr SYS_ARGS
    n = call uv_get pid UV_ARGN
    if ugt n a2
      n = a2
    end
    b = static UARG
    x = shl pid 8
    s = slice b x 256
    e = call ucopy_out pid a1 s n
    if lt e 0
      ret e
    end
    ret n
  end
  if eq nr SYS_OPEN
    if ugt a2 UPATH
      ret E_INVAL
    end
    x = sub a3 1
    if ugt x 2
      ret E_INVAL
    end
    u = static UTX
    e = call ucopy_in pid a1 u a2
    if lt e 0
      ret e
    end
    ok = call usrv_may pid a2 a3
    if eq ok 0
      ret E_ACCES
    end
    hd = -1
    for i 0 4
      k = add i UV_H0
      v = call uv_get pid k
      if eq v 0
        if lt hd 0
          hd = i
        end
      end
    end
    if lt hd 0
      ret E_NOMEM
    end
    p = static UHP
    x = shl pid 2
    x = add x hd
    x = shl x 7
    for i 0 a2
      c = ld8 u i
      j = add x i
      st8 p j c
    end
    k = add hd UV_HN0
    call uv_set pid k a2
    r = call usrv_ask pid nr hd a3 0
    ret r
  end
  if ule nr SYS_FSIZE
    ; read, write and size of an open file
    if ugt a1 3
      ret E_BADF
    end
    k = add a1 UV_H0
    rt = call uv_get pid k
    if eq rt 0
      ret E_BADF
    end
    if eq nr SYS_FSIZE
      r = call usrv_ask pid nr a1 0 0
      ret r
    end
    need = 1
    if eq nr SYS_FWRITE
      need = 2
    end
    rt = and rt need
    if eq rt 0
      ret E_ACCES
    end
    if ugt a3 4096
      ret E_INVAL
    end
    if ugt a4 0x40000000
      ret E_INVAL
    end
    if eq nr SYS_FWRITE
      e = call ucopy_in pid a2 dat a3
      if lt e 0
        ret e
      end
    end
    r = call usrv_ask pid nr a1 a3 a4
    ret r
  end
  ret E_NOSYS
endfn

; ---------------------------------------------------------------- answering the file requests: on the shell's thread, which owns the file system
fn usrv_file pid:i64 -> i64 !hw
  nr = call uv_get pid UV_RQNR
  hd = call uv_get pid UV_A1
  n = call uv_get pid UV_A2
  off = call uv_get pid UV_A3
  p = static UHP
  x = shl pid 2
  x = add x hd
  x = shl x 7
  k = add hd UV_HN0
  pn = call uv_get pid k
  path = slice p x UPATH
  rc = call vfs_stat path pn
  if eq nr SYS_OPEN
    if eq rc 0
      ret 0
    end
    ; a file that is to be written may be new
    m = and n 2
    if eq m 0
      ret E_NOENT
    end
    fl = or O_WRITE O_CREATE
    fd = call vfs_open path pn fl
    if lt fd 0
      ret fd
    end
    cc = call vfs_close fd
    ret 0
  end
  flags = O_READ
  if eq nr SYS_FWRITE
    flags = O_WRITE
  end
  fd = call vfs_open path pn flags
  if lt fd 0
    ret fd
  end
  r = 0
  if eq nr SYS_FSIZE
    r = call vfs_size fd
  else
    rqd = static URQD
    o = shl pid 12
    dat = slice rqd o 4096
    r = call vfs_size fd
    if ult r off
      if eq nr SYS_FWRITE
        ; no holes
        cc = call vfs_close fd
        ret E_INVAL
      end
    end
    r = call vfs_seek fd off
    if ge r 0
      if eq nr SYS_READ
        r = call vfs_read fd dat n
      else
        r = call vfs_write fd dat n
      end
    end
  end
  cc = call vfs_close fd
  ret r
endfn
