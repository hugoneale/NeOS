; shell/xfer.p: files in and out of NeOS on a transfer drive (ROADMAP 5.14 needed it: the kernel's source has to get in, and what
; NeOS compiled from it has to get out to be compared). A transfer drive is any second drive that begins with the heading below;
; tools/xfer.py makes one from files and reads one back. Nothing is read from it unless the user asks (the Terminal's `import` and
; `export`), what comes in lands in the folder the user is in, under plain names, and never replaces a file that is there.
;   sector 0:  "NEOSXFR1", how many files (at most 7), then from byte 64 one entry of 64 bytes for each:
;              the name (40 bytes, the rest 0), its size in bytes, the sector its bytes start at
;   XF: 0 the state (0 nothing, 1 at work, 2 asked for, 3 done), 1 what (1 in, 2 out), 2 the folder (in) or the file (out),
;       3 the drive, 4 the entry, 5 bytes done of this file, 6 the file being written, 7 how it ended, 8 files done, 9 files left out,
;       10 its size, 11 its first sector
; The work is done a few pieces every round of the desktop, which goes on meanwhile.
const XF_PIECES 8
const XF_MAXFILE 8388608
static XF 128
static XFH 512
static XFB 8192
static XFN 64

; ---------------------------------------------------------------- what an app calls
; what 1: bring every file of the transfer drive into folder ino; 2: put file ino on it. 0 it will be done, 1 one is at work
fn xf_ask what:i64 ino:i64 -> i64
  ; 1 import, 2 export; anything else is not asked for at all
  if lt what 1
    ret 1
  end
  if gt what 2
    ret 1
  end
  x = static XF
  s = ld64 x 0
  if eq s 1
    ret 1
  end
  if eq s 2
    ret 1
  end
  st64 x 1 what
  st64 x 2 ino
  st64 x 0 2
  ret 0
endfn

; -2 nothing was asked, -1 not yet; otherwise how it ended in the low byte (0 done, 1 no transfer drive, 2 the drive could not be
; read or written, 3 no room, 4 the drive holds 7 files already, 5 it has a file of that name), files done in the next 16 bits,
; files left out above (a name NeOS does not take, or one that is there already)
fn xf_result -> i64
  x = static XF
  s = ld64 x 0
  if eq s 0
    ret -2
  end
  if ne s 3
    ret -1
  end
  st64 x 0 0
  r = ld64 x 9
  r = shl r 16
  d = ld64 x 8
  r = or r d
  r = shl r 8
  c = ld64 x 7
  r = or r c
  ret r
endfn

; ---------------------------------------------------------------- the desktop's side
fn xf_done code:i64 !hw
  x = static XF
  st64 x 7 code
  st64 x 0 3
  outb 0xe9 94
  c = add code 48
  outb 0xe9 c
endfn

; the drive with the heading, or -1; the heading is then in XFH
fn xf_find -> i64 !hw
  g = static GDEV
  me = ld64 g 0
  h = static XFH
  n = call blk_count
  for d 0 n
    if ne d me
      r = call blk_rw d 0 0 1 h
      if eq r 0
        v = ld64 h 0
        c = ld64 h 1
        if eq v 0x31524658534f454e
          if ule c 7
            ret d
          end
        end
      end
    end
  end
  ret -1
endfn

; the length of entry e's name when NeOS takes it: letters, digits and . - _ only, not starting with a dot, at most 40
fn xf_name e:i64 -> i64
  h = static XFH
  o = shl e 6
  o = add o 64
  n = 0
  for i 0 40
    j = add o i
    c = ld8 h j
    if eq c 0
      break
    end
    ok = 0
    x = sub c 48
    if ult x 10
      ok = 1
    end
    x = or c 32
    x = sub x 97
    if ult x 26
      ok = 1
    end
    if eq c 46
      if ne i 0
        ok = 1
      end
    end
    if eq c 45
      ok = 1
    end
    if eq c 95
      ok = 1
    end
    if eq ok 0
      ret 0
    end
    n = add n 1
  end
  ; nothing but zeros may follow
  for i n 40
    j = add o i
    c = ld8 h j
    if ne c 0
      ret 0
    end
  end
  ret n
endfn

; bring in a few pieces. 0 go on next round
fn xf_in !hw
  x = static XF
  h = static XFH
  b = static XFB
  d = ld64 x 3
  total = call blk_sectors d
  for piece 0 XF_PIECES
    dir = ld64 x 2
    k = call vfs_kind dir
    if ne k VKIND_DIR
      call xf_done 3
      ret
    end
    f = ld64 x 6
    e = ld64 x 4
    if eq f 0
      cnt = ld64 h 1
      if uge e cnt
        call xf_done 0
        ret
      end
      ew = shl e 3
      ew = add ew 8
      i = add ew 5
      size = ld64 h i
      i = add ew 6
      lba = ld64 h i
      nl = call xf_name e
      ok = 1
      if eq nl 0
        ok = 0
      end
      if ugt size XF_MAXFILE
        ok = 0
      end
      if eq lba 0
        ok = 0
      end
      if uge lba total
        ok = 0
      end
      ns = add size 511
      ns = shr ns 9
      stop = add lba ns
      if ugt stop total
        ok = 0
      end
      no = shl ew 3
      nm = slice h no nl
      if ne ok 0
        ex = call vfs_find dir nm
        if ne ex 0
          ok = 0
        end
      end
      if ne ok 0
        f = call vfs_make dir nm VKIND_FILE
        if eq f 0
          call xf_done 3
          ret
        end
        st64 x 5 0
        st64 x 10 size
        st64 x 11 lba
        if eq size 0
          f = 0
          v = ld64 x 8
          v = add v 1
          st64 x 8 v
        end
        st64 x 6 f
      else
        v = ld64 x 9
        v = add v 1
        st64 x 9 v
      end
      if eq f 0
        e = add e 1
        st64 x 4 e
      end
    else
      k = call vfs_kind f
      if ne k VKIND_FILE
        call xf_done 3
        ret
      end
      off = ld64 x 5
      size = ld64 x 10
      lba = ld64 x 11
      nb = sub size off
      if ugt nb 8192
        nb = 8192
      end
      ns = add nb 511
      ns = shr ns 9
      s = shr off 9
      s = add s lba
      r = call blk_rw d 0 s ns b
      if ne r 0
        v = call vfs_remove f
        call xf_done 2
        ret
      end
      w = slice b 0 nb
      ; 0: the desktop's own writing, on the user's word in the Terminal
      g = call dkf_wr 0 f off w nb
      if ne g nb
        v = call vfs_remove f
        call xf_done 3
        ret
      end
      off = add off nb
      st64 x 5 off
      if uge off size
        st64 x 6 0
        e = add e 1
        st64 x 4 e
        v = ld64 x 8
        v = add v 1
        st64 x 8 v
      end
    end
  end
endfn

; where file ino goes on the drive: checks, and the place after the last file. 0 when it may go
fn xf_out_begin !hw
  x = static XF
  h = static XFH
  nb = static XFN
  d = ld64 x 3
  f = ld64 x 2
  k = call vfs_kind f
  if ne k VKIND_FILE
    call xf_done 3
    ret
  end
  cnt = ld64 h 1
  if uge cnt 7
    call xf_done 4
    ret
  end
  for z 0 8
    st64 nb z 0
  end
  nl = call vfs_name f nb
  if ugt nl 40
    call xf_done 3
    ret
  end
  next = 1
  for e 0 cnt
    ew = shl e 3
    ew = add ew 8
    q = add ew 5
    size = ld64 h q
    q = add ew 6
    lba = ld64 h q
    ns = add size 511
    ns = shr ns 9
    stop = add lba ns
    if ugt stop next
      next = stop
    end
    same = 1
    for m 0 5
      j = add ew m
      a = ld64 h j
      c = ld64 nb m
      if ne a c
        same = 0
      end
    end
    if ne same 0
      call xf_done 5
      ret
    end
  end
  size = call afs_size f
  total = call blk_sectors d
  ns = add size 511
  ns = shr ns 9
  stop = add next ns
  if ugt stop total
    call xf_done 3
    ret
  end
  st64 x 5 0
  st64 x 10 size
  st64 x 11 next
  st64 x 6 f
endfn

fn xf_out !hw
  x = static XF
  h = static XFH
  b = static XFB
  d = ld64 x 3
  f = ld64 x 6
  size = ld64 x 10
  lba = ld64 x 11
  for piece 0 XF_PIECES
    k = call vfs_kind f
    if ne k VKIND_FILE
      call xf_done 3
      ret
    end
    off = ld64 x 5
    if uge off size
      ; all of it is there: now the heading names it
      nb = static XFN
      cnt = ld64 h 1
      ew = shl cnt 3
      ew = add ew 8
      for i 0 5
        j = add ew i
        v = ld64 nb i
        st64 h j v
      end
      j = add ew 5
      st64 h j size
      j = add ew 6
      st64 h j lba
      j = add ew 7
      st64 h j 0
      cnt = add cnt 1
      st64 h 1 cnt
      r = call blk_rw d 1 0 1 h
      if ne r 0
        call xf_done 2
        ret
      end
      st64 x 8 1
      call xf_done 0
      ret
    end
    n = sub size off
    if ugt n 8192
      n = 8192
    end
    for i 0 1024
      st64 b i 0
    end
    w = slice b 0 n
    g = call dkf_rd f off w n
    if ne g n
      call xf_done 3
      ret
    end
    ns = add n 511
    ns = shr ns 9
    s = shr off 9
    s = add s lba
    r = call blk_rw d 1 s ns b
    if ne r 0
      call xf_done 2
      ret
    end
    off = add off n
    st64 x 5 off
  end
endfn

; every round of the desktop (uw_tick)
fn xf_pump !hw
  x = static XF
  s = ld64 x 0
  if eq s 0
    ret
  end
  if eq s 3
    ret
  end
  what = ld64 x 1
  if eq s 2
    st64 x 4 0
    st64 x 5 0
    st64 x 6 0
    st64 x 8 0
    st64 x 9 0
    d = call xf_find
    if lt d 0
      call xf_done 1
      ret
    end
    st64 x 3 d
    st64 x 0 1
    if eq what 2
      call xf_out_begin
    end
    ret
  end
  if eq what 1
    call xf_in
  else
    call xf_out
  end
endfn
