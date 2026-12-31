; NeOS kernel, buffers lent to programs: a large piece of a file goes between the file system and a program without passing through the
; 4 KiB request page (kernel/usrv.p). There are LB_N of them, 128 KiB each; a program holds at most LB_EACH. It takes one, the desktop
; checks which file it may have and has the buffer filled by a thread (shell/bigread.p), and the program copies the bytes out itself:
; that needs no round of the desktop, and the program draws and plays meanwhile.
;   system call 22   lend(op | buffer << 8, ptr, n, off)
;     op 0  take a buffer: its number, or -11 when none is free or this program has enough
;        1  how it stands: 0 it is empty, -11 a read is under way, more: that many bytes came, -2 the file is gone, -5 it cannot be read.
;           A read at or behind the end of the file gives 0
;        2  the same, but waits while a read is under way
;        3  copy n bytes from byte off of the buffer to ptr: how many (fewer when fewer came)
;        4  copy n bytes from ptr into the buffer at byte off, where the bytes put there before end or earlier; off 0 starts afresh
;        5  give the buffer back; a read under way is forgotten
; A buffer is its holder's alone: every other program is answered -9. Bytes that were not put there for the holder are never handed out:
; what a buffer still holds from another program lies behind its count.
const SYS_LEND 22
const LB_N 7
const LB_EACH 3
const LB_SIZE 131072
const LB_FREE 0
const LB_HELD 1
const LB_ASKED 2
const LB_BUSY 3
const LB_FULL 4
const LB_GONE 5
; for each buffer 8 words: 0 its state, 1 the process, 2 bytes in it, 3 how the read ended, 4 where in the file, 5 how many bytes,
; 6 the turn in which it was asked for, 7 a file held in memory (1): nothing to read
static LBS 512
static LBD 917504

fn lb_word s:i64 k:i64 -> i64
  t = static LBS
  i = shl s 3
  i = add i k
  v = ld64 t i
  ret v
endfn

fn lb_put s:i64 k:i64 v:i64
  t = static LBS
  i = shl s 3
  i = add i k
  st64 t i v
endfn

; does process pid hold buffer s?
fn lb_mine pid:i64 s:i64 -> i64
  if uge s LB_N
    ret 0
  end
  st = call lb_word s 0
  if eq st LB_FREE
    ret 0
  end
  if eq st LB_GONE
    ret 0
  end
  p = call lb_word s 1
  if ne p pid
    ret 0
  end
  ret 1
endfn

fn lb_take pid:i64 -> i64
  own = 0
  s = -1
  for i 0 LB_N
    m = call lb_mine pid i
    own = add own m
    st = call lb_word i 0
    if eq st LB_FREE
      s = i
    end
  end
  if uge own LB_EACH
    ret E_AGAIN
  end
  if lt s 0
    ret E_AGAIN
  end
  call lb_put s 1 pid
  call lb_put s 2 0
  call lb_put s 3 0
  call lb_put s 0 LB_HELD
  ret s
endfn

fn lb_drop pid:i64 s:i64
  m = call lb_mine pid s
  if eq m 0
    ret
  end
  st = call lb_word s 0
  if eq st LB_BUSY
    ; the thread that reads into it frees it
    call lb_put s 0 LB_GONE
    ret
  end
  call lb_put s 0 LB_FREE
endfn

; the process has ended
fn lb_end pid:i64
  for i 0 LB_N
    call lb_drop pid i
  end
endfn

; the desktop's side: a read into buffer s has ended with r, bytes or an error
fn lb_done s:i64 r:i64 !hw
  f = call irq_save
  st = call lb_word s 0
  if eq st LB_GONE
    call lb_put s 0 LB_FREE
  else
    n = r
    if lt n 0
      n = 0
    end
    call lb_put s 2 n
    call lb_put s 3 r
    call lb_put s 0 LB_FULL
    pid = call lb_word s 1
    call usrv_poke pid
  end
  call irq_restore f
endfn

fn lb_call pid:i64 a1:i64 va:i64 n:i64 off:i64 -> i64 !hw
  op = and a1 255
  s = shr a1 8
  if eq op 0
    r = call lb_take pid
    ret r
  end
  m = call lb_mine pid s
  if eq m 0
    ret E_BADF
  end
  st = call lb_word s 0
  if eq op 5
    call lb_drop pid s
    ret 0
  end
  if ule op 2
    if eq st LB_HELD
      ret 0
    end
    if eq st LB_FULL
      r = call lb_word s 3
      ret r
    end
    if eq op 2
      ret E_WAIT
    end
    ret E_AGAIN
  end
  if eq st LB_ASKED
    ret E_AGAIN
  end
  if eq st LB_BUSY
    ret E_AGAIN
  end
  if ugt off LB_SIZE
    ret E_INVAL
  end
  if ugt n LB_SIZE
    ret E_INVAL
  end
  have = call lb_word s 2
  d = static LBD
  o = shl s 17
  o = add o off
  if eq op 3
    if uge off have
      ret 0
    end
    left = sub have off
    if ugt n left
      n = left
    end
    w = slice d o n
    e = call ucopy_out pid va w n
    if lt e 0
      ret e
    end
    ret n
  end
  if eq op 4
    left = sub LB_SIZE off
    if ugt n left
      ret E_INVAL
    end
    if eq off 0
      have = 0
    end
    if ugt off have
      ret E_INVAL
    end
    ; until the bytes are in, none count that are about to be written over
    call lb_put s 2 off
    call lb_put s 0 LB_HELD
    w = slice d o n
    e = call ucopy_in pid va w n
    if lt e 0
      ret e
    end
    h = add off n
    call lb_put s 2 h
    ret n
  end
  ret E_INVAL
endfn
