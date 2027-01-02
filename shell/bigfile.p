; Files kept on the drive, for the NeOS image: music, films and photos are larger than the memory the home folder is held in
; (apps/vfs.p, 32 MiB). A file of VBIGAT bytes or more under /home has its name, size and place in the apps' tree like any other, and
; its bytes on NeFS alone, under the same path. The tree marks it with VBIG (vfs_big).
;   reading, writing   a program's requests for such a file (prog/desk.txt: dkf_rd, dkf_wr, dkf_put, dkf_put_end, dkf_trunc) go to the
;                      drive, through one file held open between requests
;   growing            a file that passes VBIGAT, or that no longer fits in memory, is written to the drive once and kept there
;   names              the tree notes each change of such a file's name (apps/vfs.p, VLG), whoever makes it: a program, Files' jobs or
;                      device sharing. dkf_names does the same on the drive before anything else happens there: shell/persist.p removes
;                      from the drive what the tree does not name
;   copies             a copy (vfs_copy) is an empty file marked with what it is a copy of: dkf_tick makes it, a piece at a time, under
;                      another name, and it can be read and written when it is whole
; shell/persist.p leaves these files alone when it saves (pst_one) and lists them without reading them at start-up (pst_pull).
; Everything here is !hw, as shell/persist.p is, and uses its path buffer PST and its 64 KiB buffer PSD: neither runs inside the other.
static DKFA 1024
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
  b = call vfs_big i
  if eq b 0
    ; removed since
    sz = 0
  end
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

; the folders of the path p[0..n) are on the drive
fn dkf_dirs p:buf n:i64 !hw
  for k 1 n
    b = ld8 p k
    if eq b 47
      x = call vfs_mkdir p k
    end
  end
endfn

; what is at a[0..al) on the drive goes to p[0..pl); 0 when the drive then agrees with the tree
fn dkf_mv a:buf al:i64 p:buf pl:i64 -> i64 !hw
  call dkf_dirs p pl
  rc = call vfs_rename a al p pl
  if eq rc -2
    ; not on the drive yet (a copy that has not begun): nothing to move
    ret 0
  end
  if eq rc 0
    ret 0
  end
  v = static SNV
  held = ld64 v 2
  if eq rc -28
    ; the drive is full: the snapshot gives way
    if ne held 0
      call snap_drop
    end
    call dkf_dirs p pl
    rc = call vfs_rename a al p pl
    ret rc
  end
  ; something old of another kind may be in the way: the tree has nothing of that name, so nobody wants it, unless the tree did not
  ; have room for all that is on the drive
  q = static PSQ
  kept = ld64 q 10
  if ne kept 0
    ret rc
  end
  s = call vfs_stat p pl
  if eq s 0
    ty = call vfs_stat_get 0
    o = static PST
    for k 0 pl
      b = ld8 p k
      st8 o k b
    end
    x = call pst_rmtree pl ty
  end
  call dkf_dirs p pl
  rc = call vfs_rename a al p pl
  ret rc
endfn

; the drive did not take the name at p: in the tree the file gets the one at a back. When that cannot be, nothing is removed from the
; drive until the next start, which finds the file under its old name
fn dkf_unname a:buf al:i64 p:buf pl:i64 !hw
  sp = slice p 0 pl
  i = call afs_resolve 1 sp
  cut = 0
  for k 1 al
    b = ld8 a k
    if eq b 47
      cut = k
    end
  end
  ds = slice a 0 cut
  d = call afs_resolve 1 ds
  c1 = add cut 1
  nl = sub al c1
  nm = slice a c1 nl
  ok = 0
  if ne i 0
    if ne d 0
      e = call vfs_find d nm
      u = call vfs_is_under d i
      e = or e u
      if eq e 0
        ok = 1
      end
    end
  end
  if eq ok 0
    q = static PSQ
    st64 q 10 1
    ret
  end
  call vset i V_PARENT d
  call vsetname i nm
  call pst_drop
  call vfs_touch i
endfn

; the changes of names that the tree noted are made on the drive, in their order; how many the drive did not take. Before anything else
; is read, written or removed there. A file that was removed is no longer the one held open
fn dkf_names -> i64 !hw
  x = static VX
  n = ld64 x 3
  g = ld64 x 4
  g = or g n
  if eq g 0
    ret 0
  end
  st64 x 4 0
  call dkf_close
  l = static VLG
  bad = 0
  for k 0 n
    w = mul k 256
    al = ld64 l w
    w = add w 1
    pl = ld64 l w
    o = mul k 2048
    o = add o 16
    a = slice l o 1000
    o = add o 1008
    p = slice l o 1000
    rc = call dkf_mv a al p pl
    if ne rc 0
      bad = add bad 1
      call dkf_unname a al p pl
    end
  end
  st64 x 3 0
  ret bad
endfn

; the kernel's number for file i, opened for reading (wr 0) or for both; below 0 when it does not open
fn dkf_fd i:i64 wr:i64 -> i64 !hw
  x = call dkf_names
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
  ; a copy has no bytes to read before it is whole
  cp = call vget i V_CAP
  if ne cp 0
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
  ; no holes: a file grows at its end. And a copy that is still being made is not written to
  if ugt off sz
    ret 0
  end
  cp = call vget i V_CAP
  if ne cp 0
    ret 0
  end
  fd = call dkf_fd i 1
  if lt fd 0
    ret 0
  end
  if ugt n 65536
    n = 65536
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
  x = call dkf_names
  call dkf_close
  p = static DKFA
  pn = call vfs_path i p
  call dkf_dirs p pn
  fd = call vfs_open p pn 14
  if lt fd 0
    ret 0
  end
  ; it is no copy of anything any more
  call vset i V_CAP 0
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
  x = call dkf_names
  rc = call pst_one i
  if ne rc 0
    ret 0
  end
  call vset i V_OFF VBIG
  call vset i V_CAP 0
  ret 1
endfn

; ---------------------------------------------------------------- what a program asks (prog/desk.txt)
; the bytes are counted for the program that asked (kernel/prfev.p)
fn dkf_rd i:i64 off:i64 o:buf n:i64 -> i64 !hw
  r = call dkf_rd_do i off o n
  w = call kv_get PV_WHO
  call kv_file w r
  ret r
endfn

fn dkf_rd_do i:i64 off:i64 o:buf n:i64 -> i64 !hw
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

fn dkf_wr pid:i64 i:i64 off:i64 s:buf n:i64 -> i64 !hw
  r = call dkf_wr_do pid i off s n
  w = call kv_get PV_WHO
  call kv_file w r
  ret r
endfn

fn dkf_wr_do pid:i64 i:i64 off:i64 s:buf n:i64 -> i64 !hw
  if lt off 0
    ret 0
  end
  if le n 0
    ret 0
  end
  ; a sealed box stays within what it may have, on the drive as in memory (shell/deskcalls.p)
  ok = call ud_may_write pid i off n
  if eq ok 0
    ret 0
  end
  b = call vfs_big i
  if eq b 0
    e = add off n
    if ult e VBIGAT
      r = call ud_write pid i off s n
      if ne r 0
        ret r
      end
    end
    t = call dkf_to_drive i
    if eq t 0
      ; no drive to keep it on, or not a place that is saved: in memory, as far as there is room
      r = call ud_write pid i off s n
      ret r
    end
  end
  r = call dkf_write i off s n
  ret r
endfn

fn dkf_put pid:i64 i:i64 s:buf n:i64 -> i64 !hw
  r = call dkf_put_do pid i s n
  w = call kv_get PV_WHO
  call kv_file w n
  ret r
endfn

fn dkf_put_do pid:i64 i:i64 s:buf n:i64 -> i64 !hw
  b = call vfs_big i
  if eq b 0
    r = call ud_put pid i s n
    ret r
  end
  if lt n 0
    ret 0
  end
  ok = call ud_fits pid n 0
  if eq ok 0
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
  ok = call ud_fits pid n 0
  if eq ok 0
    ret 0
  end
  d = static UDFB
  s = slice d 0 n
  r = call dkf_putb i s n
  ret r
endfn

; file i becomes empty, on the drive too, and starts again as a file in memory; 1 when it did
fn dkf_empty i:i64 -> i64 !hw
  d = static DKFH
  s = slice d 0 0
  r = call dkf_putb i s 0
  if ne r 0
    call vset i V_OFF 0
    call vset i V_CAP 0
  end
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
    x = call dkf_empty i
  end
endfn

fn dkf_rm pid:i64 i:i64 -> i64 !hw
  any = call vfs_bigin i
  if eq any 0
    r = call ud_remove pid i
    ret r
  end
  x = call dkf_names
  a = static DKFA
  n = call vfs_path i a
  k = call vfs_kind i
  ; again when there was no room to note more files that copies take over (vfs_heir)
  g = 0
  r = 0
  while ult g 256
    g = add g 1
    r = call ud_remove pid i
    v = static VX
    m = ld64 v 3
    x = call dkf_names
    if ne r 0
      break
    end
    if ult m VLOGN
      break
    end
  end
  ; a folder is left to shell/persist.p: small files that were moved out of it are written to their new place first
  if ne k VKIND_FILE
    ret r
  end
  if ne r 0
    p = static PST
    for q 0 n
      b = ld8 a q
      st8 p q b
    end
    x = call pst_rmtree n k
    ; room came back
    call dkf_fail 0
  end
  ret r
endfn

fn dkf_ren pid:i64 i:i64 name:buf -> i64 !hw
  r = call ud_rename pid i name
  bad = call dkf_names
  if ne bad 0
    ret 0
  end
  ret r
endfn

fn dkf_move pid:i64 i:i64 dir:i64 name:buf -> i64 !hw
  r = call ud_move pid i dir name
  bad = call dkf_names
  if ne bad 0
    ret 0
  end
  ret r
endfn

; ---------------------------------------------------------------- copies, a piece at a time
; A copy is written as /.copies and gets its name when it is whole: a PC that goes off in between has no half file under a good name.
; VX cell 6: the copy that is being written there
static DKFT 16

fn dkf_tmp
  t = static DKFT
  st64 t 0 0x736569706f632e2f
endfn

; what is left of a copy nobody waits for goes away
fn dkf_scrap !hw
  call dkf_tmp
  t = static DKFT
  x = call vfs_unlink t 8
  v = static VX
  st64 v 6 0
endfn

; the copy that is next, or 0: the one under way first, and none whose source is itself still being made
fn dkf_waiting -> i64
  x = static VX
  w = ld64 x 2
  if eq w 0
    ret 0
  end
  first = 0
  some = 0
  cur = ld64 x 6
  for j 2 VMAXINO
    b = call vfs_big j
    c = 0
    if ne b 0
      c = call vget j V_CAP
    end
    if ne c 0
      some = 1
      s = sub c 1
      sb = call vfs_big s
      sc = 0
      if ne sb 0
        sc = call vget s V_CAP
      end
      if eq sc 0
        if eq j cur
          ret j
        end
        if eq first 0
          first = j
        end
      end
    end
  end
  if eq some 0
    st64 x 2 0
  end
  ret first
endfn

; copy j cannot be made
fn dkf_nocopy j:i64 !hw
  x = call vfs_remove j
  call dkf_scrap
  call dkf_fail 1
endfn

; from shell/persist.p's tick: half a megabyte of the copy under way, and the open file is closed when nothing has asked for it for
; two seconds, so that what was written is on the drive
fn dkf_tick !hw
  x = call dkf_names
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
  v = static VX
  j = call dkf_waiting
  cur = ld64 v 6
  if eq j 0
    if ne cur 0
      call dkf_scrap
    end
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
  if eq ok 0
    ; what it was a copy of is gone, or is no such file any more
    h = 0
  end
  if eq h 0
    call dkf_nocopy j
    ret
  end
  call dkf_close
  off = call vget j V_SIZE
  if ne cur j
    ; it begins
    off = 0
    st64 v 6 j
  end
  fl = 6
  if eq off 0
    fl = 14
  end
  a = static DKFA
  al = call vfs_path src a
  fs = call vfs_open a al 1
  if lt fs 0
    call dkf_nocopy j
    ret
  end
  call dkf_tmp
  tp = static DKFT
  fd = call vfs_open tp 8 fl
  if lt fd 0
    x = call vfs_close fs
    call dkf_nocopy j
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
    if lt n 0
      bad = 1
      break
    end
    if eq n 0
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
    call dkf_nocopy j
    ret
  end
  call dkf_changed j off
  if eq done 0
    ret
  end
  ; whole: it gets its name
  p = static DKFA
  pl = call vfs_path j p
  rc = call dkf_mv tp 8 p pl
  if ne rc 0
    call dkf_nocopy j
    ret
  end
  st64 v 6 0
  call vset j V_CAP 0
endfn

; before the machine goes off: copies under way are finished, for ten seconds at most. What is not whole then is not there at the next start
fn dkf_final !hw
  t0 = call ms_now
  loop
    call dkf_tick
    j = call dkf_waiting
    if eq j 0
      break
    end
    now = call ms_now
    d = sub now t0
    if ugt d 10000
      break
    end
  end
endfn
