; Messages between programs. A link joins two processes; each end is a small number (0 to 3) in its own process. A message is 1 to 256
; bytes, copied twice (into the kernel, out of it), so the two share no memory and neither can change what the other has read.
;
;  17 link(path, len)            an end of a new link to the program that answers to that name ("/run/<name>"); -13 when this one was
;                                not given the name, -2 when nobody answers to it, -12 when either has four links already
;  18 send(l, ptr, len, wait)    0, or -11 when eight messages wait on the other side (with wait: sleeps until there is room)
;  19 recv(l, ptr, len, wait)    bytes, or -11 when there is none (with wait: sleeps); -22 when the buffer is too short: it stays there
;  20 unlink(l)
;
; Both ends say -32 once the other has gone, by unlink or by dying; what it sent before that can still be read. Who may link to whom is
; the shell's decision, like files: usrv_grant with right 4 (may link to the name) or 8 (answers to it).
; `event` (10) tells of links too, when nothing else waits: kind 6, the end, what (1 a new link, 2 there is mail, 4 the other has gone),
; and for a new link the pid of who made it, with bit 32 set when the shell also let it listen through that name (right 16: the
; sound service asks for it before it gives out the microphone). Both come from the kernel, so they cannot be made up.
const SYS_LNEW 17
const SYS_SEND 18
const SYS_RECV 19
const SYS_UNLINK 20
const EV_LINK 6
const E_AGAIN -11
const E_PIPE -32
const MAY_LINK 4
const MAY_ANSWER 8
const MAY_HEAR 16
const UM_LINKS 4
const UM_MAX 256
; words of UMK, 8 for each end (pid * 4 + number)
const UM_ST 0
const UM_PEER 1
const UM_H 2
const UM_T 3
const UM_NOTE 4
; 1 at the end that answers when the program at the other may listen (MAY_HEAR)
const UM_HEAR 5
const UM_FREE 0
const UM_OPEN 1
const UM_GONE 2
; the kernel's own ends come after those of the processes: twelve, as if it were processes 0, MAXPROC and MAXPROC + 1
const KL_ENDS 12
static UMK 16384
; the mail of an end: 8 messages, their lengths in UMN
static UMB 278528
static UMN 16384
; the kernel's own ends, numbered 0 to 11 for its callers: the thread that waits at each (its number + 1)
static KLWT 96

; the process an end belongs to; 0 is the kernel, whichever of its ends it is
fn um_pid e:i64 -> i64
  p = shr e 2
  if uge p MAXPROC
    p = 0
  end
  ret p
endfn

; the kernel's end number k as an end of the table, and back
fn kl_e k:i64 -> i64
  if ult k 4
    ret k
  end
  e = shl MAXPROC 2
  e = add e k
  e = sub e 4
  ret e
endfn

fn kl_k e:i64 -> i64
  if ult e 4
    ret e
  end
  k = shl MAXPROC 2
  k = sub e k
  k = add k 4
  ret k
endfn

fn um_get e:i64 k:i64 -> i64
  b = static UMK
  i = shl e 3
  i = add i k
  r = ld64 b i
  ret r
endfn

fn um_set e:i64 k:i64 v:i64
  b = static UMK
  i = shl e 3
  i = add i k
  st64 b i v
endfn

fn um_note e:i64 bit:i64 !hw
  n = call um_get e UM_NOTE
  n = or n bit
  call um_set e UM_NOTE n
  p = call um_pid e
  if eq p 0
    call kl_wake e
    ret
  end
  call usrv_poke p
  call udev_poke p
endfn

; a free end of process p, or -1
fn um_new p:i64 -> i64
  e = shl p 2
  for i 0 UM_LINKS
    s = call um_get e UM_ST
    if eq s UM_FREE
      ret e
    end
    e = add e 1
  end
  ret -1
endfn

fn um_open e:i64 peer:i64
  call um_set e UM_PEER peer
  call um_set e UM_H 0
  call um_set e UM_T 0
  call um_set e UM_NOTE 0
  call um_set e UM_HEAR 0
  call um_set e UM_ST UM_OPEN
endfn

fn um_drop e:i64 !hw
  s = call um_get e UM_ST
  if eq s UM_OPEN
    o = call um_get e UM_PEER
    call um_set o UM_ST UM_GONE
    call um_note o 4
  end
  call um_set e UM_ST UM_FREE
  call um_set e UM_NOTE 0
endfn

; a process has ended, however it did
fn umsg_end pid:i64 !hw
  e = shl pid 2
  for i 0 UM_LINKS
    call um_drop e
    e = add e 1
  end
  call udev_end pid
endfn

; the next thing to tell process pid about its links, into the four words at ev; 1 when there was one
fn umsg_event pid:i64 ev:buf -> i64
  e = shl pid 2
  for i 0 UM_LINKS
    n = call um_get e UM_NOTE
    if ne n 0
      m = sub 0 n
      m = and m n
      n = xor n m
      call um_set e UM_NOTE n
      p = call um_get e UM_PEER
      p = call um_pid p
      if eq m 1
        h = call um_get e UM_HEAR
        h = shl h 32
        p = or p h
      end
      st64 ev 0 EV_LINK
      st64 ev 1 i
      st64 ev 2 m
      st64 ev 3 p
      ret 1
    end
    e = add e 1
  end
  ret 0
endfn

; link process pid to whoever answers to the name of n bytes in UTX
fn um_link pid:i64 n:i64 -> i64 !hw
  ; the kernel (process 0) may link to any name: it is the one that hands the names out
  ok = 1
  if ne pid 0
    ok = call usrv_may pid n MAY_LINK
  end
  if eq ok 0
    ret E_ACCES
  end
  for q 1 MAXPROC
    s = call pget q P_STATE
    ok = 0
    if eq s PS_RUN
      if ne q pid
        ok = call usrv_may q n MAY_ANSWER
      end
    end
    if ne ok 0
      a = call um_new pid
      if eq pid 0
        ; the kernel has more ends than a process
        if lt a 0
          a = call um_new MAXPROC
        end
        if lt a 0
          x = add MAXPROC 1
          a = call um_new x
        end
      end
      b = call um_new q
      if lt a 0
        ret E_NOMEM
      end
      if lt b 0
        ret E_NOMEM
      end
      call um_open a b
      call um_open b a
      if ne pid 0
        h = call usrv_may pid n MAY_HEAR
        call um_set b UM_HEAR h
      end
      call um_note b 1
      r = and a 3
      if eq pid 0
        r = call kl_k a
      end
      ret r
    end
  end
  ret E_NOENT
endfn

fn umsg_call pid:i64 nr:i64 f:buf -> i64 !hw
  a1 = ld64 f 8
  a2 = ld64 f 9
  a3 = ld64 f 12
  a4 = ld64 f 5
  if eq nr SYS_LNEW
    if ugt a2 UPATH
      ret E_INVAL
    end
    u = static UTX
    r = call ucopy_in pid a1 u a2
    if lt r 0
      ret r
    end
    r = call um_link pid a2
    ret r
  end
  ; a sign of life for the watcher of the services (kernel/svc.p)
  now = call ticks_now
  call ud_set pid UD_SEEN now
  if uge nr SYS_DEVGET
    r = call udev_call pid nr f
    ret r
  end
  if ugt nr SYS_UNLINK
    ret E_NOSYS
  end
  if uge a1 UM_LINKS
    ret E_BADF
  end
  e = shl pid 2
  e = add e a1
  st = call um_get e UM_ST
  if eq st UM_FREE
    ret E_BADF
  end
  if eq nr SYS_UNLINK
    call um_drop e
    ret 0
  end
  o = call um_get e UM_PEER
  ; whose mail this is about: the other's when sending, one's own when receiving
  m = e
  if eq nr SYS_SEND
    if eq st UM_GONE
      ret E_PIPE
    end
    x = sub a3 1
    if uge x UM_MAX
      ret E_INVAL
    end
    m = o
  end
  h = call um_get m UM_H
  t = call um_get m UM_T
  i = h
  if eq nr SYS_RECV
    i = t
  end
  i = and i 7
  j = shl m 3
  i = add i j
  j = shl i 8
  b = static UMB
  w = slice b j UM_MAX
  l = static UMN
  n = sub h t
  if eq nr SYS_SEND
    if uge n 8
      if eq a4 0
        ret E_AGAIN
      end
      ret E_WAIT
    end
    r = call ucopy_in pid a2 w a3
    if lt r 0
      ret r
    end
    st64 l i a3
    h = add h 1
    call um_set m UM_H h
    call um_note m 2
    ret 0
  end
  if eq n 0
    if eq st UM_GONE
      ret E_PIPE
    end
    if eq a4 0
      ret E_AGAIN
    end
    ret E_WAIT
  end
  k = ld64 l i
  if ult a3 k
    ret E_INVAL
  end
  r = call ucopy_out pid a2 w k
  if lt r 0
    ret r
  end
  t = add t 1
  call um_set m UM_T t
  if eq st UM_OPEN
    ; there was no room before: the other may be waiting for it
    if eq n 8
      p = call um_pid o
      if eq p 0
        call kl_wake o
      else
        call usrv_poke p
        call udev_poke p
      end
    end
  end
  ret k
endfn

; ---------------------------------------------------------------- the kernel's side of a link
; The desktop still runs in the kernel's address space. It talks to a service the way a program would, over a link whose other end
; belongs to process 0. Same rules: 256 bytes a message, eight waiting on each side, -32 once the service has gone.
fn kl_wake e:i64 !hw
  w = static KLWT
  i = call kl_k e
  t = ld64 w i
  if ne t 0
    t = sub t 1
    st = call tget t T_STATE
    if eq st S_SLEEP
      call sched_wake t
    end
  end
endfn

; an end (0 to 11) of a new link to the program that answers to the name, or negative
fn kl_link name:buf n:i64 -> i64 !hw
  if ugt n UPATH
    ret E_INVAL
  end
  f = call irq_save
  u = static UTX
  for i 0 n
    c = ld8 name i
    st8 u i c
  end
  r = call um_link 0 n
  call irq_restore f
  ret r
endfn

fn kl_unlink e:i64 !hw
  f = call irq_save
  if ult e KL_ENDS
    e = call kl_e e
    call um_drop e
  end
  call irq_restore f
endfn

; 0, -32 when the other side has gone, -11 when its mailbox stayed full for `ticks`
; the process at the other end of the kernel's link end e, or -1 when nobody is there. Call it with the kernel's lock held and
; the answer holds until the lock is given back
fn kl_peer e:i64 -> i64
  if uge e KL_ENDS
    ret -1
  end
  e = call kl_e e
  st = call um_get e UM_ST
  if ne st UM_OPEN
    ret -1
  end
  o = call um_get e UM_PEER
  p = shr o 2
  ret p
endfn

fn kl_send e:i64 src:buf n:i64 ticks:i64 -> i64 !hw
  if uge e KL_ENDS
    ret E_BADF
  end
  e = call kl_e e
  x = sub n 1
  if uge x UM_MAX
    ret E_INVAL
  end
  t0 = call ticks_now
  loop
    f = call irq_save
    st = call um_get e UM_ST
    if ne st UM_OPEN
      call irq_restore f
      if eq st UM_FREE
        ret E_BADF
      end
      ret E_PIPE
    end
    o = call um_get e UM_PEER
    h = call um_get o UM_H
    t = call um_get o UM_T
    d = sub h t
    if ult d 8
      i = and h 7
      j = shl o 3
      i = add i j
      j = shl i 8
      b = static UMB
      w = slice b j UM_MAX
      for k 0 n
        c = ld8 src k
        st8 w k c
      end
      l = static UMN
      st64 l i n
      h = add h 1
      call um_set o UM_H h
      call um_note o 2
      call irq_restore f
      ret 0
    end
    call irq_restore f
    now = call ticks_now
    dt = sub now t0
    if uge dt ticks
      ret E_AGAIN
    end
    call sched_sleep 1
  end
  ret E_AGAIN
endfn

; the next message into dst (at most max bytes): its length, -11 when none came within `ticks`, -32 when the other side has gone
; and nothing is left to read
fn kl_recv k0:i64 dst:buf max:i64 ticks:i64 -> i64 !hw
  if uge k0 KL_ENDS
    ret E_BADF
  end
  e = call kl_e k0
  t0 = call ticks_now
  kw = static KLWT
  loop
    f = call irq_save
    st = call um_get e UM_ST
    if eq st UM_FREE
      call irq_restore f
      ret E_BADF
    end
    h = call um_get e UM_H
    t = call um_get e UM_T
    if ne h t
      i = and t 7
      j = shl e 3
      i = add i j
      l = static UMN
      n = ld64 l i
      if ugt n max
        call irq_restore f
        ret E_INVAL
      end
      j = shl i 8
      b = static UMB
      w = slice b j UM_MAX
      for k 0 n
        c = ld8 w k
        st8 dst k c
      end
      d = sub h t
      t = add t 1
      call um_set e UM_T t
      call um_set e UM_NOTE 0
      if eq st UM_OPEN
        if eq d 8
          o = call um_get e UM_PEER
          p = shr o 2
          call usrv_poke p
          call udev_poke p
        end
      end
      call irq_restore f
      ret n
    end
    if eq st UM_GONE
      call irq_restore f
      ret E_PIPE
    end
    now = call ticks_now
    dt = sub now t0
    if uge dt ticks
      call irq_restore f
      ret E_AGAIN
    end
    ; sleep until the time is up; a message wakes this thread earlier (kl_wake)
    left = sub ticks dt
    me = call cur_tid
    me = add me 1
    st64 kw k0 me
    call sched_sleep left
    st64 kw k0 0
    call irq_restore f
  end
  ret E_AGAIN
endfn
