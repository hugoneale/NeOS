; WS3: virtual file system. Absolute paths, '.' and '..' resolved while walking, a 16-slot file table, and the calls the
; shell, services and the settings store use: open/close/read/write/seek/stat/mkdir/unlink/rename/readdir/sync. Every
; mutating call is one journaled NeFS transaction, so it either happened completely or not at all after a crash.
; NeFS is the only file system behind it today; the mount point is "/" and `vfs_mount` unlocks and mounts the
; NeSecure volume of a block device. One caller at a time: services take it through the file-system service thread
; (kernel threads that share it must serialise themselves).
; Errors are negative: -2 no such file, -5 I/O, -9 bad fd, -17 exists, -20 not a directory, -21 is a directory,
; -22 invalid, -23 too many open files, -28 no space, -36 name too long, -39 directory not empty.
const O_READ 1
const O_WRITE 2
const O_CREATE 4
const O_TRUNC 8
const O_APPEND 16
static VFD 512
static VSTK 128
static VSN 128
static VRES 64
static VMNT 16
; VFD: 16 slots x 4 words: 0 inode (0 = free), 1 offset, 2 flags, 3 one of the system's own files (vfs_sys_path).  VMNT words: 0 mounted
; VRES: stat result: 0 type, 1 size, 2 mtime, 3 uid, 4 nlink, 5 inode, 6 perm

fn vfs_mounted -> i64
  m = static VMNT
  r = ld64 m 0
  ret r
endfn

; attach the NeSecure volume on block device dev, unlock it with pw, mount NeFS. 1 on success, 0 wrong password,
; negative when the drive has no NeFS (the caller may format it)
fn vfs_mount dev:i64 pw:buf n:i64 -> i64 !hw
  a = call vol_attach dev
  if eq a 0
    ret -3
  end
  u = call vol_unlock pw n
  if eq u 0
    ret 0
  end
  rc = call nf_mount
  if ne rc 0
    ret rc
  end
  f = static VFD
  for i 0 64
    st64 f i 0
  end
  m = static VMNT
  st64 m 0 1
  ret 1
endfn

; seal an empty or foreign drive and put a fresh NeFS on it (destroys what was there). 1 on success
fn vfs_format dev:i64 pw:buf n:i64 rounds:i64 nsec:i64 -> i64 !hw
  ok = call vol_format dev pw n rounds nsec
  if eq ok 0
    ret -5
  end
  call vol2_on
  ni = shr nsec 5
  if ugt ni 8192
    ni = 8192
  end
  if ult ni 64
    ni = 64
  end
  rc = call nf_format ni
  if ne rc 0
    ret rc
  end
  rc = call vol2_mark
  if ne rc 0
    ret rc
  end
  f = static VFD
  for i 0 64
    st64 f i 0
  end
  m = static VMNT
  st64 m 0 1
  ret 1
endfn

; ---------------------------------------------------------------- paths
; parent = 0: the inode the path names (or a negative error).
; parent = 1: the directory that holds the last component, whose name is left in NM / NML (the entry need not exist)
fn vfs_resolve p:buf n:i64 parent:i64 -> i64 !hw
  stk = static VSTK
  sp = 0
  cur = NF_ROOT
  i = 0
  loop
    while ult i n
      c = ld8 p i
      if ne c 47
        break
      end
      i = add i 1
    end
    if uge i n
      break
    end
    st = i
    while ult i n
      c = ld8 p i
      if eq c 47
        break
      end
      i = add i 1
    end
    cl = sub i st
    j = i
    while ult j n
      c = ld8 p j
      if ne c 47
        break
      end
      j = add j 1
    end
    last = 0
    if uge j n
      last = 1
    end
    dot = 0
    if eq cl 1
      c = ld8 p st
      if eq c 46
        dot = 1
      end
    end
    if eq cl 2
      c = ld8 p st
      d = add st 1
      c2 = ld8 p d
      if eq c 46
        if eq c2 46
          dot = 2
        end
      end
    end
    if eq dot 1
      if ne last 0
        if ne parent 0
          ret -22
        end
      end
    end
    if eq dot 2
      if ne last 0
        if ne parent 0
          ret -22
        end
      end
      if gt sp 0
        sp = sub sp 1
        cur = ld64 stk sp
      end
    end
    if eq dot 0
      ok = call nf_setname p st cl
      if eq ok 0
        ret -36
      end
      if ne parent 0
        if ne last 0
          ty = call ino_type cur
          if ne ty NF_DIR
            ret -20
          end
          ret cur
        end
      end
      ty = call ino_type cur
      if ne ty NF_DIR
        ret -20
      end
      nx = call nf_dir_find cur
      if eq nx 0
        ret -2
      end
      if uge sp 15
        ret -36
      end
      st64 stk sp cur
      sp = add sp 1
      cur = nx
    end
  end
  if ne parent 0
    ret -22
  end
  ret cur
endfn

fn vfs_savename !hw
  m = static NM
  s = static VSN
  for i 0 8
    x = ld64 m i
    st64 s i x
  end
  l = static NML
  x = ld64 l 0
  st64 s 8 x
endfn

fn vfs_restorename !hw
  m = static NM
  s = static VSN
  for i 0 8
    x = ld64 s i
    st64 m i x
  end
  l = static NML
  x = ld64 s 8
  st64 l 0 x
endfn

fn vfs_fail rc:i64 -> i64 !hw
  call nf_abort
  ret rc
endfn

; 1 when the path is one of the system's own, which may use the blocks NeFS keeps back (nf_reserve): /etc and what is in it, and
; /devices. A path with ".." in it is never one, wherever it ends: the test is on the letters, and such a path could start in /etc
; and end elsewhere
fn vfs_sys_path p:buf n:i64 -> i64
  if ult n 4
    ret 0
  end
  for i 1 n
    c = ld8 p i
    if eq c 46
      j = sub i 1
      d = ld8 p j
      if eq d 46
        ret 0
      end
    end
  end
  ; "/etc" or "/etc/..."
  w = 0
  for i 0 4
    c = ld8 p i
    k = shl i 3
    c = shl c k
    w = or w c
  end
  if eq w 0x6374652f
    if eq n 4
      ret 1
    end
    c = ld8 p 4
    if eq c 47
      ret 1
    end
    ret 0
  end
  ; "/devices"
  if ne n 8
    ret 0
  end
  w = 0
  for i 0 8
    c = ld8 p i
    k = shl i 3
    c = shl c k
    w = or w c
  end
  if eq w 0x736563697665642f
    ret 1
  end
  ret 0
endfn

; say before a call that may take blocks whether it is for one of the system's own files
fn vfs_sys_set p:buf n:i64
  y = call vfs_sys_path p n
  call nf_set 22 y
endfn

; ---------------------------------------------------------------- directories and names
fn vfs_mkdir p:buf n:i64 -> i64 !hw
  call vfs_sys_set p n
  d = call vfs_resolve p n 1
  if le d 0
    ret d
  end
  x = call nf_dir_find d
  if ne x 0
    ret -17
  end
  ino = call nf_mkinode NF_DIR 0 0x1ed
  if eq ino 0
    fr = call vfs_fail -28
    ret fr
  end
  rc = call nf_dir_add d ino NF_DIR
  if ne rc 0
    fr = call vfs_fail -28
    ret fr
  end
  rc = call nf_commit
  if ne rc 0
    ret -5
  end
  ret 0
endfn

; free an inode and everything it owns (inside the open transaction)
fn vfs_release ino:i64 -> i64 !hw
  rc = call nf_trunc ino
  if ne rc 0
    ret rc
  end
  rc = call ino_wr ino 0 0
  ret rc
endfn

fn vfs_unlink p:buf n:i64 -> i64 !hw
  d = call vfs_resolve p n 1
  if le d 0
    ret d
  end
  ino = call nf_dir_find d
  if eq ino 0
    ret -2
  end
  l = static NML
  ty = ld64 l 1
  call vfs_savename
  if eq ty NF_DIR
    e = call nf_dir_nth ino 0
    if ne e 0
      ret -39
    end
  end
  call vfs_restorename
  x = call nf_dir_del d
  rc = call vfs_release ino
  if ne rc 0
    fr = call vfs_fail -28
    ret fr
  end
  rc = call nf_commit
  if ne rc 0
    ret -5
  end
  ret 0
endfn

; move or rename; an existing file at the destination is replaced in the same transaction (atomic replace)
fn vfs_rename a:buf an:i64 b:buf bn:i64 -> i64 !hw
  call vfs_sys_set b bn
  sd = call vfs_resolve a an 1
  if le sd 0
    ret sd
  end
  ino = call nf_dir_find sd
  if eq ino 0
    ret -2
  end
  l = static NML
  ty = ld64 l 1
  call vfs_savename
  dd = call vfs_resolve b bn 1
  if le dd 0
    ret dd
  end
  old = call nf_dir_find dd
  if ne old 0
    if eq old ino
      ret 0
    end
    ot = ld64 l 1
    if eq ot NF_DIR
      ret -21
    end
    if eq ty NF_DIR
      ret -20
    end
    x = call nf_dir_del dd
    rc = call vfs_release old
    if ne rc 0
      fr = call vfs_fail -28
      ret fr
    end
  end
  rc = call nf_dir_add dd ino ty
  if ne rc 0
    fr = call vfs_fail -28
    ret fr
  end
  call vfs_restorename
  x = call nf_dir_del sd
  rc = call nf_commit
  if ne rc 0
    ret -5
  end
  ret 0
endfn

; ---------------------------------------------------------------- stat and readdir
fn vfs_fill_stat ino:i64 !hw
  r = static VRES
  w0 = call ino_rd ino 0
  ty = and w0 255
  st64 r 0 ty
  sz = call ino_rd ino 1
  st64 r 1 sz
  t = call ino_rd ino 2
  st64 r 2 t
  u = shr w0 32
  st64 r 3 u
  nl = shr w0 16
  nl = and nl 0xffff
  st64 r 4 nl
  st64 r 5 ino
  pm = shr w0 8
  pm = and pm 0xff
  st64 r 6 pm
endfn

; result in VRES (see vfs_stat_get)
fn vfs_stat p:buf n:i64 -> i64 !hw
  ino = call vfs_resolve p n 0
  if le ino 0
    ret ino
  end
  call vfs_fill_stat ino
  ret 0
endfn

fn vfs_stat_get w:i64 -> i64
  r = static VRES
  v = ld64 r w
  ret v
endfn

; the idx-th entry of the directory: its name is left in NM / NML (vfs_name_*), returns its type, or 0 past the end
fn vfs_readdir p:buf n:i64 idx:i64 -> i64 !hw
  d = call vfs_resolve p n 0
  if le d 0
    ret d
  end
  ty = call ino_type d
  if ne ty NF_DIR
    ret -20
  end
  e = call nf_dir_nth d idx
  if eq e 0
    ret 0
  end
  l = static NML
  t = ld64 l 1
  ret t
endfn

fn vfs_name_len -> i64
  l = static NML
  r = ld64 l 0
  ret r
endfn

fn vfs_name_byte i:i64 -> i64
  m = static NM
  r = ld8 m i
  ret r
endfn

; ---------------------------------------------------------------- open files
fn vfs_open p:buf n:i64 flags:i64 -> i64 !hw
  f = static VFD
  slot = -1
  for i 0 16
    k = shl i 2
    x = ld64 f k
    if eq x 0
      if lt slot 0
        slot = i
      end
    end
  end
  if lt slot 0
    ret -23
  end
  call vfs_sys_set p n
  sy = call nf_get 22
  ino = call vfs_resolve p n 0
  if lt ino 0
    if ne ino -2
      ret ino
    end
    c = and flags O_CREATE
    if eq c 0
      ret -2
    end
    d = call vfs_resolve p n 1
    if le d 0
      ret d
    end
    ino = call nf_mkinode NF_FILE 0 0x1a4
    if eq ino 0
      fr = call vfs_fail -28
      ret fr
    end
    rc = call nf_dir_add d ino NF_FILE
    if ne rc 0
      fr = call vfs_fail -28
      ret fr
    end
    rc = call nf_commit
    if ne rc 0
      ret -5
    end
  else
    ty = call ino_type ino
    w = and flags O_WRITE
    if eq ty NF_DIR
      if ne w 0
        ret -21
      end
    end
    t = and flags O_TRUNC
    if ne t 0
      if ne w 0
        rc = call nf_trunc ino
        if ne rc 0
          fr = call vfs_fail -28
          ret fr
        end
        rc = call nf_commit
        if ne rc 0
          ret -5
        end
      end
    end
  end
  k = shl slot 2
  st64 f k ino
  k1 = add k 1
  st64 f k1 0
  k2 = add k 2
  st64 f k2 flags
  k3 = add k 3
  st64 f k3 sy
  ret slot
endfn

fn vfs_fd_ok fd:i64 -> i64
  if uge fd 16
    ret 0
  end
  f = static VFD
  k = shl fd 2
  x = ld64 f k
  if eq x 0
    ret 0
  end
  ret 1
endfn

fn vfs_close fd:i64 -> i64 !hw
  ok = call vfs_fd_ok fd
  if eq ok 0
    ret -9
  end
  f = static VFD
  k = shl fd 2
  st64 f k 0
  ret 0
endfn

fn vfs_read fd:i64 b:buf n:i64 -> i64 !hw
  ok = call vfs_fd_ok fd
  if eq ok 0
    ret -9
  end
  f = static VFD
  k = shl fd 2
  ino = ld64 f k
  k1 = add k 1
  off = ld64 f k1
  k2 = add k 2
  fl = ld64 f k2
  r = and fl O_READ
  if eq r 0
    ret -9
  end
  ty = call ino_type ino
  if eq ty NF_DIR
    ret -21
  end
  got = call nf_read ino off n b
  if lt got 0
    ret -5
  end
  off = add off got
  st64 f k1 off
  ret got
endfn

fn vfs_write fd:i64 b:buf n:i64 -> i64 !hw
  ok = call vfs_fd_ok fd
  if eq ok 0
    ret -9
  end
  f = static VFD
  k = shl fd 2
  ino = ld64 f k
  k1 = add k 1
  off = ld64 f k1
  k2 = add k 2
  fl = ld64 f k2
  w = and fl O_WRITE
  if eq w 0
    ret -9
  end
  a = and fl O_APPEND
  if ne a 0
    off = call ino_rd ino 1
  end
  k3 = add k 3
  sy = ld64 f k3
  call nf_set 22 sy
  put = call nf_write ino off n b
  if lt put 0
    ret -5
  end
  off = add off put
  st64 f k1 off
  if lt put n
    if eq put 0
      ret -28
    end
  end
  ret put
endfn

fn vfs_seek fd:i64 off:i64 -> i64 !hw
  ok = call vfs_fd_ok fd
  if eq ok 0
    ret -9
  end
  f = static VFD
  k = shl fd 2
  k1 = add k 1
  st64 f k1 off
  ret off
endfn

fn vfs_size fd:i64 -> i64 !hw
  ok = call vfs_fd_ok fd
  if eq ok 0
    ret -9
  end
  f = static VFD
  k = shl fd 2
  ino = ld64 f k
  r = call ino_rd ino 1
  ret r
endfn

; metadata is committed by every call; sync only has to make sure nothing is pending
fn vfs_sync -> i64 !hw
  rc = call nf_commit
  ret rc
endfn

; blocks a file can still take: without the ones kept back for the system's own files
fn vfs_free_blocks -> i64
  r = call nf_free_user
  ret r
endfn

; put a fresh NeFS on an already unlocked volume (a drive sealed by NeBoot has the volume but no file system yet)
; the volume grows to fill its drive or partition first, with an inode for every 16 KiB up to 8192 (at least ninodes)
fn vfs_mkfs ninodes:i64 -> i64 !hw
  call vol_grow
  call vol2_on
  ns = call vol_word 2
  ni = shr ns 5
  if ugt ni 8192
    ni = 8192
  end
  if ugt ni ninodes
    ninodes = ni
  end
  rc = call nf_format ninodes
  if ne rc 0
    ret rc
  end
  rc = call vol2_mark
  if ne rc 0
    ret rc
  end
  f = static VFD
  for i 0 64
    st64 f i 0
  end
  m = static VMNT
  st64 m 0 1
  ret 1
endfn

; mount NeFS on the volume NeBoot unlocked, on block device dev. 1 on success
; A volume without NeFS gets a fresh one, but only when it certainly has none: the header says so, block 0 does not open as
; format 2 (the mark is written last, so a drive can be complete without it), and it is no format 1 NeFS. A sealed volume that
; does not open is damaged or changed: it is reported and left alone, never formatted over.
fn vfs_adopt dev:i64 -> i64 !hw
  a = call vol_adopt dev
  fm = call vol_word 7
  if ne fm 2
    call vol_grow
    call vol2_on
    rc = call nf_probe
    if eq rc 1
      rc = call vol2_mark
      fm = 2
    else
      call vol2_off
    end
  end
  rc = call nf_mount
  if ne fm 2
    if eq rc -2
      rc = call vfs_mkfs 128
      ret rc
    end
  end
  if ne rc 0
    ret rc
  end
  f = static VFD
  for i 0 64
    st64 f i 0
  end
  m = static VMNT
  st64 m 0 1
  ret 1
endfn
