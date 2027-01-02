; shell/bigread.p: large pieces of the user's files for programs, through the buffers of kernel/lend.p. NeOS image only.
; Compact P-Type (lowered by `p op`).
; The desktop checks that the program may have the file (tools/gendesk.py) and asks: a file held in memory is copied at once, one that is
; kept on the drive (shell/bigfile.p) is read by a thread of its own, so neither the desktop nor the program waits for the drive.
;   LBT: 0 the thread + 1, 1 the turn given to the last request
;   LBP: for each buffer 1032 bytes: word 0 the length of the path, from byte 8 the path
static LBT 16
static LBP 7224

fn lb_thread arg:i64 !hw
  b = static LBD
  p = static LBP
  loop
    ; the one that was asked for first
    s = 0 - 1
    best = 0
    f = irq_save()
    for i 0 LB_N
      if lb_word(i, 0) == LB_ASKED
        w = lb_word(i, 6)
        if s < 0
          best = w
          s = i
        end
        if w < best
          best = w
          s = i
        end
      end
    end
    if s >= 0
      lb_put(s, 0, LB_BUSY)
    end
    irq_restore(f)
    if s < 0
      ; until lb_go wakes it
      sched_sleep(100)
    else
      off = lb_word(s, 4)
      n = lb_word(s, 5)
      pl = p.u64[s * 129]
      po = s * 1032 + 8
      path = slice p po 1024
      r = 0 - 2
      fd = vfs_open(path, pl, 1)
      if fd >= 0
        r = 0 - 5
        if vfs_seek(fd, off) >= 0
          bo = s * LB_SIZE
          d = slice b bo LB_SIZE
          r = vfs_read(fd, d, n)
          if r < 0
            r = 0 - 5
          end
        end
        x = vfs_close(fd)
      end
      lb_done(s, r)
    end
  end
endfn

fn lb_go !hw
  t = static LBT
  if t.u64[0] == 0
    e = fnaddr lb_thread
    h = call thread_create e 0 1
    t.u64[0] = h + 1
    ret
  end
  f = irq_save()
  h = t.u64[0] - 1
  if tget(h, T_STATE) == S_SLEEP
    sched_wake(h)
  end
  irq_restore(f)
endfn

; is buffer s this program's, with no read under way?
fn lb_idle pid:i64 s:i64 -> i64
  if lb_mine(pid, s) == 0
    ret 0
  end
  st = lb_word(s, 0)
  if st == LB_HELD
    ret 1
  end
  if st == LB_FULL
    ret 1
  end
  ret 0
endfn

; n bytes of file i from byte off on into buffer s. 1 when it is on its way or done: lend's op 1 and 2 tell
fn ud_lend_read pid:i64 s:i64 i:i64 off:i64 n:i64 -> i64 !hw
  if lb_idle(pid, s) == 0
    ret 0
  end
  if off < 0
    ret 0
  end
  if n < 1
    ret 0
  end
  n = imin(n, LB_SIZE)
  kv_file(pid, n)
  if vfs_big(i) == 0
    b = static LBD
    bo = s * LB_SIZE
    d = slice b bo LB_SIZE
    lb_done(s, ud_read(i, off, d, n))
    ret 1
  end
  if vget(i, V_CAP) != 0
    ; a copy that is still being made has no bytes yet (shell/bigfile.p)
    lb_done(s, 0)
    ret 1
  end
  ; what waits for the drive goes there first: names that changed, bytes of this file that were written
  x = dkf_names()
  dkf_flush()
  p = static LBP
  po = s * 1032 + 8
  path = slice p po 1024
  p.u64[s * 129] = vfs_path(i, path)
  t = static LBT
  t.u64[1] = t.u64[1] + 1
  lb_put(s, 4, off)
  lb_put(s, 5, n)
  lb_put(s, 6, t.u64[1])
  lb_put(s, 0, LB_ASKED)
  lb_go()
  ret 1
endfn

; the first n bytes of buffer s into file i at byte off: how many went in
fn ud_lend_write pid:i64 s:i64 i:i64 off:i64 n:i64 -> i64 !hw
  if lb_idle(pid, s) == 0
    ret 0
  end
  n = imin(n, lb_word(s, 2))
  b = static LBD
  done = 0
  while done < n
    m = imin(n - done, 65536)
    bo = s * LB_SIZE + done
    d = slice b bo m
    r = dkf_wr(pid, i, off + done, d, m)
    if r <= 0
      break
    end
    done += r
  end
  ret done
endfn
