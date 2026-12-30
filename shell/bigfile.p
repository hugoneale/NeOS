; Files kept on the drive, for the NeOS image: music, films and photos are larger than the memory the home folder is held in
; (apps/vfs.p, 32 MiB). A file of VBIGAT bytes or more under /home has its name, size and place in the apps' tree like any other, and
; its bytes on NeFS alone, under the same path. The tree marks it with VBIG (vfs_big).
;   reading, writing   a program's requests for such a file (prog/desk.txt: dkf_rd, dkf_wr, dkf_put, dkf_put_end, dkf_trunc) go to the
;                      drive, through one file held open between requests
;   growing            a file that passes VBIGAT, or that no longer fits in memory, is written to the drive once and kept there
;   names              renaming, moving and removing (dkf_ren, dkf_move, dkf_rm) are done on the drive in the same step, also for a
;                      folder with such files in it: shell/persist.p removes from the drive what the tree does not name
;   copies             a copy (vfs_copy) is an empty file marked with what it is a copy of: dkf_tick fills it, a piece at a time
; shell/persist.p leaves these files alone when it saves (pst_one) and lists them without reading them at start-up (pst_pull).
; Everything here is !hw, as shell/persist.p is, and uses its path buffer PST and its 64 KiB buffer PSD: neither runs inside the other.
static DKFA 1024
static DKFN 64
static DKFH 16
; the file held open: 0 its number in the tree + 1, 1 the kernel's number for it, 2 opened for writing, 3 ms of its last use,
; 4 5 where in it the bytes in DKFW belong and how many they are
static DKFC 64
; what a program wrote one request (4,032 bytes) at a time goes to the drive 64 KiB at a time: every write to the drive is a
; transaction of its own, and a film written in four thousand of them a megabyte takes minutes
static DKFW 65536

; a write to the drive that did not go in whole is told like a file that could not be saved (PSV word 7, shell/persist.p)
fn dkf_fail on:i64 !hw
  w = static PSV
  old = ld64 w 7
  if ne old on
    st64 w 7 on
    call pst_saved_fact
  end
endfn

; n bytes of b to the open file fd; how many went in. When the drive is full and a snapshot of the home folder holds room, the snapshot
; is given up for it, as when any other file is saved (shell/persist.p snap_drop, which uses PST)
fn dkf_out fd:i64 b:buf n:i64 -> i64 !hw
  put = call vfs_write fd b n
  if lt put 0
    put = 0
  end
  if eq put n
    ret n
  end
  v = static SNV
  o = ld64 v 0
  h = ld64 v 2
  if eq o 0
    ret put
  end
  if eq h 0
    ret put
  end
  call snap_drop
  m = sub n put
  t = slice b put m
  more = call vfs_write fd t m
  if gt more 0
    put = add put more
  end
  ret put
endfn

; the bytes that wait go to the drive
fn dkf_flush !hw
  c = static DKFC
  i = ld64 c 0
  ln = ld64 c 5
  if eq i 0
    ret
  end
  if eq ln 0
    ret
  end
  st64 c 5 0
  fd = ld64 c 1
  at = ld64 c 4
  w = static DKFW
  x = call vfs_seek fd at
  ws = slice w 0 ln
  put = call dkf_out fd ws ln
  if eq put ln
    call dkf_fail 0
    ret
  end
  ; the drive is full: the file ends where the drive took it
  call dkf_fail 1
  i = sub i 1
  e = add at ln
  sz = call vget i V_SIZE
  if eq sz e
    e = add at put
    call vset i V_SIZE e
    v = call pst_bump
    call vset i V_VER v
    sy = static PSY
    st64 sy i v
  end
endfn

fn dkf_close !hw
  c = static DKFC
  i = ld64 c 0
  if ne i 0
    call dkf_flush
    fd = ld64 c 1
    x = call vfs_close fd
    st64 c 0 0
  end
endfn

; is the drive there to keep files on
fn dkf_ready -> i64
  q = static PSQ
  r = ld64 q 2
  ret r
endfn

; is file or folder i /home or inside it: only there are files saved
fn dkf_inhome i:i64 -> i64
  a = static DKFH
  st64 a 0 0x656d6f682f
  sp = slice a 0 5
  h = call afs_resolve 1 sp
  if eq h 0
    ret 0
  end
  u = call vfs_is_under i h
  ret u
endfn

; is i a file kept on the drive, or a folder with one in it
fn dkf_any i:i64 -> i64
  for c 2 VMAXINO
    b = call vfs_big c
    if ne b 0
      u = call vfs_is_under c i
      if ne u 0
        ret 1
      end
    end
  end
  ret 0
endfn

; the kernel's number for file i, opened for reading (wr 0) or for both; below 0 when it does not open
fn dkf_fd i:i64 wr:i64 -> i64 !hw
  c = static DKFC
  have = ld64 c 0
  want = add i 1
  now = call ms_now
  if eq have want
    w = ld64 c 2
    if uge w wr
      st64 c 3 now
      fd = ld64 c 1
      ret fd
    end
  end
  call dkf_close
  p = static DKFA
  n = call vfs_path i p
  fl = 1
  if ne wr 0
    fl = 7
  end
  fd = call vfs_open p n fl
  if lt fd 0
    ret fd
  end
  st64 c 0 want
  st64 c 1 fd
  st64 c 2 wr
  st64 c 3 now
  ret fd
endfn

; the tree learns of a change to file i that is on the drive already: a new version, and saved
fn dkf_changed i:i64 size:i64 !hw
  call vset i V_SIZE size
  t = call gget G_TICK
  call vset i V_TIME t
  v = call pst_bump
  call vset i V_VER v
  sy = static PSY
  st64 sy i v
endfn

fn dkf_read i:i64 off:i64 o:buf n:i64 -> i64 !hw
  cap = len o
  if ugt n cap
    n = cap
  end
  sz = call vget i V_SIZE
  if uge off sz
    ret 0
  end
  fd = call dkf_fd i 0
  if lt fd 0
    ret 0
  end
  call dkf_flush
  x = call vfs_seek fd off
  got = call vfs_read fd o n
  if lt got 0
    ret 0
  end
  ret got
endfn

fn dkf_write i:i64 off:i64 s:buf n:i64 -> i64 !hw
  cap = len s
  if ugt n cap
    n = cap
  end
  sz = call vget i V_SIZE
  ; no holes: a file grows at its end
  if ugt off sz
    ret 0
  end
  fd = call dkf_fd i 1
  if lt fd 0
    ret 0
  end
  if ugt n 4096
    n = 4096
  end
  ; it joins the bytes that wait when it follows them and there is room
  c = static DKFC
  ln = ld64 c 5
  at = ld64 c 4
  e = add at ln
  if ne off e
    call dkf_flush
    ln = 0
  end
  room = sub 65536 ln
  if ugt n room
    call dkf_flush
    ln = 0
  end
  if eq ln 0
    st64 c 4 off
  end
  w = static DKFW
  for k 0 n
    b = ld8 s k
    j = add ln k
    st8 w j b
  end
  ln = add ln n
  st64 c 5 ln
  e = add off n
  if ult e sz
    e = sz
  end
  call dkf_changed i e
  ret n
endfn

; the whole file becomes the n bytes of s
fn dkf_putb i:i64 s:buf n:i64 -> i64 !hw
  call dkf_close
  p = static DKFA
  pn = call vfs_path i p
  fd = call vfs_open p pn 14
  if lt fd 0
    ret 0
  end
  put = 0
  if ne n 0
    put = call dkf_out fd s n
  end
  x = call vfs_close fd
  if lt put 0
    put = 0
  end
  call dkf_changed i put
  if ne put n
    call dkf_fail 1
    ret 0
  end
  ret 1
endfn

; file i goes to the drive and stays there; 1 when it is there
fn dkf_to_drive i:i64 -> i64 !hw
  r = call dkf_ready
  if eq r 0
    ret 0
  end
  k = call vfs_kind i
  if ne k VKIND_FILE
    ret 0
  end
  h = call dkf_inhome i
  if eq h 0
    ret 0
  end
  rc = call pst_one i
  if ne rc 0
    ret 0
  end
  call vset i V_OFF VBIG
  call vset i V_CAP 0
  ret 1
endfn

; ---------------------------------------------------------------- what a program asks (prog/desk.txt)
fn dkf_rd i:i64 off:i64 o:buf n:i64 -> i64 !hw
  b = call vfs_big i
  if eq b 0
    r = call ud_read i off o n
    ret r
  end
  if lt off 0
    ret 0
  end
  if lt n 0
    ret 0
  end
  r = call dkf_read i off o n
  ret r
endfn

fn dkf_wr i:i64 off:i64 s:buf n:i64 -> i64 !hw
  if lt off 0
    ret 0
  end
  if le n 0
    ret 0
  end
  b = call vfs_big i
  if eq b 0
    e = add off n
    if ult e VBIGAT
      r = call ud_write i off s n
      if ne r 0
        ret r
      end
    end
    t = call dkf_to_drive i
    if eq t 0
      ; no drive to keep it on, or not a place that is saved: in memory, as far as there is room
      r = call ud_write i off s n
      ret r
    end
  end
  r = call dkf_write i off s n
  ret r
endfn

fn dkf_put i:i64 s:buf n:i64 -> i64 !hw
  b = call vfs_big i
  if eq b 0
    r = call ud_put i s n
    ret r
  end
  if lt n 0
    ret 0
  end
  cap = len s
  if ugt n cap
    n = cap
  end
  r = call dkf_putb i s n
  ret r
endfn

fn dkf_put_end pid:i64 i:i64 n:i64 -> i64 !hw
  b = call vfs_big i
  if eq b 0
    r = call ud_put_end pid i n
    ret r
  end
  st = static UDFS
  who = ld64 st 0
  if ne who pid
    ret 0
  end
  st64 st 0 0
  have = ld64 st 1
  if ne n have
    ret 0
  end
  d = static UDFB
  s = slice d 0 n
  r = call dkf_putb i s n
  ret r
endfn

; a file on the drive can be emptied; it is not cut to another length
fn dkf_trunc i:i64 n:i64 !hw
  b = call vfs_big i
  if eq b 0
    call ud_trunc i n
    ret
  end
  if eq n 0
    d = static DKFH
    s = slice d 0 0
    x = call dkf_putb i s 0
  end
endfn

; what is about to be removed may be what a copy is still being made of (a move done as copy and remove): the copy takes over the
; bytes on the drive, which are the ones it was going to get, and any other copy of the same file goes on from that one
fn dkf_heirs i:i64 !hw
  for j 2 VMAXINO
    big = call vfs_big j
    c = 0
    if ne big 0
      c = call vget j V_CAP
    end
    if ne c 0
      src = sub c 1
      u = call vfs_is_under src i
      sb = call vfs_big src
      if eq sb 0
        u = 0
      end
      if ne u 0
        par = call vfs_parent j
        x = call pst_one par
        a = static DKFA
        al = call vfs_path src a
        p = static PST
        pl = call vfs_path j p
        rc = call vfs_rename a al p pl
        if eq rc 0
          sz = call vget src V_SIZE
          call vset j V_CAP 0
          call dkf_changed j sz
          j1 = add j 1
          for k j1 VMAXINO
            kb = call vfs_big k
            if ne kb 0
              kc = call vget k V_CAP
              if eq kc c
                call vset k V_CAP j1
              end
            end
          end
        end
      end
    end
  end
endfn

fn dkf_rm pid:i64 i:i64 -> i64 !hw
  any = call dkf_any i
  if eq any 0
    r = call ud_remove pid i
    ret r
  end
  call dkf_close
  root = call ud_root pid
  if ne i root
    call dkf_heirs i
  end
  p = static PST
  n = call vfs_path i p
  k = call vfs_kind i
  r = call ud_remove pid i
  if ne r 0
    x = call pst_rmtree n k
    ; room came back
    call dkf_fail 0
  end
  ret r
endfn

; what is on the drive at DKFA[0..al) moves to PST[0..pl); 0 when the drive now agrees with the tree
fn dkf_mv al:i64 pl:i64 -> i64 !hw
  a = static DKFA
  p = static PST
  rc = call vfs_rename a al p pl
  if eq rc -2
    ; not on the drive yet (a copy that has not begun): nothing to move
    ret 0
  end
  if ne rc 0
    ; something old of another kind is in the way: the tree has nothing of that name, so nobody wants it
    s = call vfs_stat p pl
    if eq s 0
      ty = call vfs_stat_get 0
      x = call pst_rmtree pl ty
      rc = call vfs_rename a al p pl
    end
  end
  ret rc
endfn

fn dkf_ren i:i64 name:buf -> i64 !hw
  any = call dkf_any i
  if eq any 0
    r = call afs_rename i name
    ret r
  end
  call dkf_close
  a = static DKFA
  al = call vfs_path i a
  on = static DKFN
  ol = call vfs_name i on
  r = call afs_rename i name
  if eq r 0
    ret 0
  end
  p = static PST
  pl = call vfs_path i p
  rc = call dkf_mv al pl
  if ne rc 0
    os = slice on 0 ol
    x = call afs_rename i os
    ret 0
  end
  ret 1
endfn

fn dkf_move i:i64 dir:i64 name:buf -> i64 !hw
  any = call dkf_any i
  if eq any 0
    r = call vfs_move i dir name
    ret r
  end
  ; out of /home nothing is saved, and these files are nowhere but on the drive
  h = call dkf_inhome dir
  if eq h 0
    ret 0
  end
  call dkf_close
  a = static DKFA
  al = call vfs_path i a
  on = static DKFN
  ol = call vfs_name i on
  od = call vfs_parent i
  r = call vfs_move i dir name
  if eq r 0
    ret 0
  end
  ; the folder it goes to may be new
  x = call pst_one dir
  p = static PST
  pl = call vfs_path i p
  rc = call dkf_mv al pl
  if ne rc 0
    os = slice on 0 ol
    x = call vfs_move i od os
    ret 0
  end
  ret 1
endfn

; ---------------------------------------------------------------- copies, a piece at a time
; the copy that waits, or 0
fn dkf_waiting -> i64
  x = static VX
  w = ld64 x 2
  if eq w 0
    ret 0
  end
  for j 2 VMAXINO
    b = call vfs_big j
    if ne b 0
      c = call vget j V_CAP
      if ne c 0
        ret j
      end
    end
  end
  st64 x 2 0
  ret 0
endfn

; from shell/persist.p's tick: half a megabyte of the copy under way, and the open file is closed when nothing has asked for it for
; two seconds, so that what was written is on the drive
fn dkf_tick !hw
  c = static DKFC
  i = ld64 c 0
  if ne i 0
    now = call ms_now
    t = ld64 c 3
    d = sub now t
    if ugt d 2000
      call dkf_close
      x = call vfs_sync
    end
  end
  j = call dkf_waiting
  if eq j 0
    ret
  end
  r = call dkf_ready
  src = call vget j V_CAP
  src = sub src 1
  ok = call vfs_big src
  par = call vfs_parent j
  h = call dkf_inhome par
  if eq r 0
    h = 0
  end
  if eq h 0
    ; a copy to a place that is not saved cannot be made
    x = call vfs_remove j
    ret
  end
  if eq ok 0
    ; what it was a copy of is gone: it stays as far as it got
    call vset j V_CAP 0
    ret
  end
  call dkf_close
  off = call vget j V_SIZE
  fl = 6
  if eq off 0
    x = call pst_one par
    fl = 14
  end
  a = static DKFA
  al = call vfs_path src a
  p = static PST
  pl = call vfs_path j p
  fs = call vfs_open a al 1
  if lt fs 0
    call vset j V_CAP 0
    ret
  end
  fd = call vfs_open p pl fl
  if lt fd 0
    x = call vfs_close fs
    x = call vfs_remove j
    call dkf_fail 1
    ret
  end
  x = call vfs_seek fs off
  x = call vfs_seek fd off
  buf = static PSD
  done = 0
  bad = 0
  k = 0
  while ult k 8
    k = add k 1
    n = call vfs_read fs buf 65536
    if le n 0
      done = 1
      break
    end
    bs = slice buf 0 n
    w = call dkf_out fd bs n
    if ne w n
      bad = 1
      break
    end
    off = add off n
  end
  x = call vfs_close fs
  x = call vfs_close fd
  if ne bad 0
    pl = call vfs_path j p
    x = call vfs_remove j
    x = call vfs_unlink p pl
    call dkf_fail 1
    ret
  end
  call dkf_changed j off
  if ne done 0
    call vset j V_CAP 0
  end
endfn
