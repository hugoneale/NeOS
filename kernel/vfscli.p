; kernel/vfscli.p: the file system as the kernel's threads see it, in the system image in place of kernel/nefs_blk.p,
; kernel/nefs.p and kernel/vfs.p. The file system is a process outside the kernel (svc/files.p); every call here has the name
; and the meaning it has in kernel/vfs.p and becomes one request to that process. Paths and file contents go through the
; service's transfer buffer, copied by the kernel.
;
; When the service is gone the caller waits here. The watcher starts a new one, the volume links to it (kernel/volsrv.p), and
; this side mounts again, which replays the journal, opens the files that were open again at the places they were at, and
; asks again. Every change is one journal transaction in the service, so it happened whole or not at all, and a write at a
; known place can be asked twice. The caller only sees a pause. One caller at a time, as before: the shell's thread.
; how a file is opened: the numbers of kernel/vfs.p
const O_READ 1
const O_WRITE 2
const O_CREATE 4
const O_TRUNC 8
const O_APPEND 16
const FC_WAIT 3000
const FC_TRIES 60
const FC_CHUNK 65536
static FCS 160
; FCS: 0 link end + 1, 1 lock, 2 the service's transfer buffer, 3 its size, 4 mounted, 5 the service's number + 1, 6 requests,
;      7 times the service was looked for again, 8 times left to end the service in the middle of a request (the test),
;      9 requests since that was asked for, 10 blocks, 11 free blocks, 12 adopted, 13 times it was found, 14 name length,
;      15 when the two sizes were last asked for
static FCQ 64
static FCA 256
static FCN 16
static FCT 2048
; the files that are open: 16 x 4 words (in use, the service's number for it, how it was opened, where it is at), and their paths
static FCF 512
static FCP 4096
static FCL 128
static FCR 64
static FCM 64

fn fc_take !hw
  s = static FCS
  loop
    f = call irq_save
    l = ld64 s 1
    if eq l 0
      st64 s 1 1
      call irq_restore f
      ret
    end
    call irq_restore f
    call sched_sleep 1
  end
endfn

fn fc_give
  s = static FCS
  st64 s 1 0
endfn

fn fc_drop !hw
  s = static FCS
  e = ld64 s 0
  if ne e 0
    e = sub e 1
    call kl_unlink e
    st64 s 0 0
  end
endfn

; one request, its answer in FCA: the bytes that came, negative when the service did not answer
fn fc_ask op:i64 a1:i64 a2:i64 a3:i64 -> i64 !hw
  s = static FCS
  q = static FCQ
  a = static FCA
  e = ld64 s 0
  if eq e 0
    ret -1
  end
  e = sub e 1
  st64 q 0 op
  st64 q 1 a1
  st64 q 2 a2
  st64 q 3 a3
  st64 q 4 0
  x = ld64 s 6
  x = add x 1
  st64 s 6 x
  r = call kl_send e q 40 100
  left = ld64 s 8
  if ne left 0
    if ugt op 3
      c = ld64 s 9
      c = add c 1
      st64 s 9 c
      c = urem c 40
      if eq c 20
        left = sub left 1
        st64 s 8 left
        sv = ld64 s 5
        sv = sub sv 1
        call svc_kill sv 0
      end
    end
  end
  if eq r 0
    r = call kl_recv e a 256 FC_WAIT
  end
  if lt r 8
    call fc_drop
    ret -1
  end
  ret r
endfn

; copy n bytes between b and the service's transfer buffer at off; 0 when done
fn fc_copy out:i64 b:buf off:i64 n:i64 -> i64 !hw
  s = static FCS
  e = ld64 s 0
  if eq e 0
    ret -1
  end
  e = sub e 1
  va = ld64 s 2
  va = add va off
  f = call irq_save
  pid = call kl_peer e
  r = -1
  if gt pid 0
    if ne out 0
      r = call ucopy_out pid va b n
    else
      r = call ucopy_in pid va b n
    end
  end
  call irq_restore f
  ret r
endfn

; a request that has to wait for the volume (-11) is asked again a moment later; the first word of the answer, or -1
fn fc_ask11 op:i64 a1:i64 a2:i64 a3:i64 -> i64 !hw
  a = static FCA
  for k 0 400
    r = call fc_ask op a1 a2 a3
    if lt r 0
      ret -1
    end
    r = ld64 a 0
    if ne r -11
      ret r
    end
    call sched_sleep 2
  end
  call fc_drop
  ret -1
endfn

; find the service; when the file system was mounted before, mount it again and open the open files again. 0 when it is there
fn fc_up !hw -> i64
  s = static FCS
  a = static FCA
  call fc_drop
  nm = static FCN
  st64 nm 0 0x6c69662f6e75722f
  st8 nm 8 101
  st8 nm 9 115
  e = call kl_link nm 10
  if lt e 0
    ret -1
  end
  e = add e 1
  st64 s 0 e
  r = call fc_ask 1 0 0 0
  if lt r 24
    call fc_drop
    ret -1
  end
  va = ld64 a 1
  st64 s 2 va
  sz = ld64 a 2
  st64 s 3 sz
  x = ld64 s 13
  x = add x 1
  st64 s 13 x
  ad = ld64 s 12
  if eq ad 0
    ret 0
  end
  r = call fc_ask11 3 0 0 0
  if ne r 1
    call fc_drop
    ret -1
  end
  f = static FCF
  p = static FCP
  l = static FCL
  for i 0 16
    k = shl i 2
    u = ld64 f k
    if ne u 0
      n = ld64 l i
      o = shl i 8
      pb = slice p o n
      r = call fc_copy 1 pb 0 n
      if ne r 0
        ret -1
      end
      k2 = add k 2
      fl = ld64 f k2
      fl = and fl 7
      r = call fc_ask11 4 n fl 0
      if lt r 0
        ; the file is not there any more: the handle is dead, the caller gets -9 from the service
        r = 99
      end
      k1 = add k 1
      st64 f k1 r
      k3 = add k 3
      pos = ld64 f k3
      if ne r 99
        r = call fc_ask11 8 r pos 0
      end
    end
  end
  ret 0
endfn

; one call, asked until the service has answered it. op, three values (for 5 to 9 a1 is the caller's file number), and b: the
; bytes that go with it (a path, what to write) or the room for what comes back (what was read). nin bytes of b go, in 16 bits
; above a3: FCS has no room for a seventh value. The first word of the answer; -5 when the service stays away
fn fc_do op:i64 a1:i64 a2:i64 a3:i64 b:buf -> i64 !hw
  s = static FCS
  a = static FCA
  f = static FCF
  nin = shr a3 32
  a3 = and a3 0xffffffff
  for t 0 FC_TRIES
    e = ld64 s 0
    ok = 0
    if eq e 0
      x = ld64 s 7
      x = add x 1
      st64 s 7 x
      ok = call fc_up
    end
    if eq ok 0
      v1 = a1
      if uge op 5
        if ule op 9
          k = shl a1 2
          k = add k 1
          v1 = ld64 f k
        end
      end
      r = 0
      if ne nin 0
        r = call fc_copy 1 b 0 nin
      end
      if eq r 0
        r = call fc_ask11 op v1 a2 a3
        if ne r -1
          if eq op 6
            if gt r 0
              c = call fc_copy 0 b 0 r
              if ne c 0
                r = -1
              end
            end
          end
        end
        if ne r -1
          ret r
        end
        ; -1 is also a real answer of some calls; it was the service's when the link is still there
        e = ld64 s 0
        if ne e 0
          ret r
        end
      else
        call fc_drop
      end
    end
    call sched_sleep 25
  end
  ret -5
endfn

fn fc_nin n:i64 -> i64
  r = shl n 32
  ret r
endfn

; ---------------------------------------------------------------- the calls of kernel/vfs.p
fn vfs_mounted -> i64
  s = static FCS
  r = ld64 s 4
  ret r
endfn

; start the files service and the volume's thread, then mount what NeBoot unlocked on block device dev. 1 when it is up
fn vfs_adopt dev:i64 -> i64 !hw
  s = static FCS
  z = static FCT
  call fc_take
  sv = ld64 s 5
  if eq sv 0
    call volsrv_dev dev
    sv = call svc_add SVI_FILES -1 0x73656c6966
    if lt sv 0
      call fc_give
      ret -5
    end
    x = add sv 1
    st64 s 5 x
    pid = call svc_start sv
    th = fnaddr vol_thread
    t = call thread_create th 0 1
  end
  zb = slice z 0 8
  r = call fc_do 3 0 0 0 zb
  if eq r 1
    st64 s 4 1
    st64 s 12 1
  end
  call fc_give
  ret r
endfn

fn vfs_open p:buf n:i64 flags:i64 -> i64 !hw
  f = static FCF
  pp = static FCP
  l = static FCL
  k = sub n 1
  if uge k 255
    ret -36
  end
  call fc_take
  slot = -1
  for i 0 16
    j = shl i 2
    u = ld64 f j
    if eq u 0
      if lt slot 0
        slot = i
      end
    end
  end
  if lt slot 0
    call fc_give
    ret -23
  end
  nin = call fc_nin n
  r = call fc_do 4 n flags nin p
  if lt r 0
    call fc_give
    ret r
  end
  j = shl slot 2
  st64 f j 1
  j1 = add j 1
  st64 f j1 r
  j2 = add j 2
  st64 f j2 flags
  j3 = add j 3
  st64 f j3 0
  st64 l slot n
  o = shl slot 8
  for i 0 n
    c = ld8 p i
    q = add o i
    st8 pp q c
  end
  ; a file opened to add to its end: where the end is has to be known here, to be found again
  ap = and flags 16
  if ne ap 0
    z = static FCT
    zb = slice z 0 8
    sz = call fc_do 9 slot 0 0 zb
    if gt sz 0
      st64 f j3 sz
    end
  end
  call fc_give
  ret slot
endfn

fn fc_fd fd:i64 -> i64
  if uge fd 16
    ret 0
  end
  f = static FCF
  j = shl fd 2
  u = ld64 f j
  ret u
endfn

fn vfs_close fd:i64 -> i64 !hw
  ok = call fc_fd fd
  if eq ok 0
    ret -9
  end
  call fc_take
  z = static FCT
  zb = slice z 0 8
  r = call fc_do 5 fd 0 0 zb
  f = static FCF
  j = shl fd 2
  st64 f j 0
  call fc_give
  ret r
endfn

fn vfs_read fd:i64 b:buf n:i64 -> i64 !hw
  ok = call fc_fd fd
  if eq ok 0
    ret -9
  end
  call fc_take
  f = static FCF
  j3 = shl fd 2
  j3 = add j3 3
  done = 0
  r = 0
  while ult done n
    c = sub n done
    if ugt c FC_CHUNK
      c = FC_CHUNK
    end
    w = slice b done c
    r = call fc_do 6 fd c 0 w
    if le r 0
      break
    end
    pos = ld64 f j3
    pos = add pos r
    st64 f j3 pos
    done = add done r
    if ult r c
      break
    end
  end
  call fc_give
  if lt r 0
    if eq done 0
      ret r
    end
  end
  ret done
endfn

fn vfs_write fd:i64 b:buf n:i64 -> i64 !hw
  ok = call fc_fd fd
  if eq ok 0
    ret -9
  end
  call fc_take
  f = static FCF
  j3 = shl fd 2
  j3 = add j3 3
  done = 0
  r = 0
  while ult done n
    c = sub n done
    if ugt c FC_CHUNK
      c = FC_CHUNK
    end
    w = slice b done c
    nin = call fc_nin c
    r = call fc_do 7 fd c nin w
    if le r 0
      break
    end
    pos = ld64 f j3
    pos = add pos r
    st64 f j3 pos
    done = add done r
    if ult r c
      break
    end
  end
  call fc_give
  if lt r 0
    if eq done 0
      ret r
    end
  end
  ret done
endfn

fn vfs_seek fd:i64 off:i64 -> i64 !hw
  ok = call fc_fd fd
  if eq ok 0
    ret -9
  end
  call fc_take
  z = static FCT
  zb = slice z 0 8
  r = call fc_do 8 fd off 0 zb
  if ge r 0
    f = static FCF
    j3 = shl fd 2
    j3 = add j3 3
    st64 f j3 off
  end
  call fc_give
  ret r
endfn

fn vfs_size fd:i64 -> i64 !hw
  ok = call fc_fd fd
  if eq ok 0
    ret -9
  end
  call fc_take
  z = static FCT
  zb = slice z 0 8
  r = call fc_do 9 fd 0 0 zb
  call fc_give
  ret r
endfn

; a call on one path; what stat and readdir bring back is kept for vfs_stat_get and vfs_name_len
fn fc_path op:i64 p:buf n:i64 a2:i64 -> i64 !hw
  k = sub n 1
  if uge k 1023
    ret -36
  end
  call fc_take
  nin = call fc_nin n
  r = call fc_do op n a2 nin p
  a = static FCA
  if eq op 10
    v = static FCR
    for i 0 7
      j = add i 1
      x = ld64 a j
      st64 v i x
    end
  end
  if eq op 14
    s = static FCS
    m = static FCM
    nl = 0
    if gt r 0
      nl = ld64 a 1
      if ugt nl 64
        nl = 64
      end
      for i 0 nl
        j = add i 64
        c = ld8 a j
        st8 m i c
      end
    end
    st64 s 14 nl
  end
  call fc_give
  ret r
endfn

fn vfs_stat p:buf n:i64 -> i64 !hw
  r = call fc_path 10 p n 0
  ret r
endfn

fn vfs_stat_get w:i64 -> i64
  v = static FCR
  r = ld64 v w
  ret r
endfn

fn vfs_mkdir p:buf n:i64 -> i64 !hw
  r = call fc_path 11 p n 0
  ret r
endfn

fn vfs_unlink p:buf n:i64 -> i64 !hw
  r = call fc_path 12 p n 0
  ret r
endfn

fn vfs_readdir p:buf n:i64 idx:i64 -> i64 !hw
  r = call fc_path 14 p n idx
  ret r
endfn

fn vfs_name_len -> i64
  s = static FCS
  r = ld64 s 14
  ret r
endfn

fn vfs_name_byte i:i64 -> i64
  m = static FCM
  if uge i 64
    ret 0
  end
  r = ld8 m i
  ret r
endfn

fn vfs_rename a:buf an:i64 b:buf bn:i64 -> i64 !hw
  k = sub an 1
  if uge k 1023
    ret -36
  end
  k = sub bn 1
  if uge k 1023
    ret -36
  end
  call fc_take
  t = static FCT
  for i 0 an
    c = ld8 a i
    st8 t i c
  end
  for i 0 bn
    c = ld8 b i
    j = add i 1024
    st8 t j c
  end
  tot = add 1024 bn
  tb = slice t 0 tot
  nin = call fc_nin tot
  r = call fc_do 13 an bn nin tb
  call fc_give
  ret r
endfn

fn vfs_sync -> i64 !hw
  call fc_take
  z = static FCT
  zb = slice z 0 8
  r = call fc_do 15 0 0 0 zb
  call fc_give
  ret r
endfn

; how large the file system is and how much of it is free, in blocks of 4096 bytes: asked once a second at most by the shell
fn fc_info !hw
  s = static FCS
  a = static FCA
  now = call ticks_now
  was = ld64 s 15
  d = sub now was
  if ult d 100
    ret
  end
  st64 s 15 now
  call fc_take
  z = static FCT
  zb = slice z 0 8
  r = call fc_do 16 0 0 0 zb
  if ge r 0
    x = ld64 a 1
    st64 s 10 x
    x = ld64 a 2
    st64 s 11 x
  end
  call fc_give
endfn

fn vfs_free_blocks -> i64 !hw
  call fc_info
  s = static FCS
  r = ld64 s 11
  ret r
endfn

; the two numbers of the file system anyone outside it reads: 1 its blocks, 10 the free ones
fn nf_get w:i64 -> i64 !hw
  call fc_info
  s = static FCS
  r = 0
  if eq w 1
    r = ld64 s 10
  end
  if eq w 10
    r = ld64 s 11
  end
  ret r
endfn

; Bedrock: does everything the file system stands on open with its tags? Reads only. Starts the service when it is not there
fn vfs_check dev:i64 -> i64 !hw
  s = static FCS
  call fc_take
  sv = ld64 s 5
  if eq sv 0
    call volsrv_dev dev
    sv = call svc_add SVI_FILES -1 0x73656c6966
    if lt sv 0
      call fc_give
      ret 0
    end
    x = add sv 1
    st64 s 5 x
    pid = call svc_start sv
    th = fnaddr vol_thread
    t = call thread_create th 0 1
  end
  z = static FCT
  zb = slice z 0 8
  r = call fc_do 17 0 0 0 zb
  call fc_give
  if ne r 1
    r = 0
  end
  ret r
endfn

; the test: end the service in the middle of the next n requests that are 40 apart (0: stop that)
fn fc_arm n:i64
  s = static FCS
  st64 s 8 n
  st64 s 9 0
endfn

; 0 requests, 1 times the service was looked for again, 2 times it was found
fn fc_stat i:i64 -> i64
  s = static FCS
  k = 6
  if eq i 1
    k = 7
  end
  if eq i 2
    k = 13
  end
  r = ld64 s k
  ret r
endfn
