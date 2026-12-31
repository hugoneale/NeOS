; WS3: NeFS v1. Layout (4096-byte blocks): 0 superblock, 1..17 journal (header + up to 16 blocks), bitmap, inode table
; (128-byte inodes, 32 per block), data. Inode 1 is the root directory. An inode has 10 direct pointers, one indirect and
; one double-indirect block (so files up to about 1 GiB). A directory is a file of 64-byte entries: inode, type |
; name length << 8, 48 bytes of name. All numbers little-endian u64.
;   inode words: 0 type | perm << 8 | nlink << 16 | uid << 32 (type 0 = free), 1 size, 2 mtime (ticks since boot),
;                3..12 direct, 13 indirect, 14 double indirect, 15 generation
const NF_FILE 1
const NF_DIR 2
const NF_ROOT 1
static NM 64
static NML 16
static DBUF 4096
; NML words: 0 name length, 1 entry type found

fn nf_fresh -> i64
  r = call nf_get 21
  ret r
endfn

; ------------------------------------------------------------------ bitmap
fn nf_super_free d:i64 !hw
  f = call nf_get 10
  f = add f d
  call nf_set 10 f
  call nf_wr 0 10 f
endfn

; The last blocks of the volume are kept for what the system itself must always be able to save (settings, accounts, the keys of
; paired devices: kernel/vfs.p says which paths). Anything else is told the volume is full while they are still free, so a drive
; filled with files can still take a changed setting, which is written as a second copy before the first is let go.
; 8 blocks, or a 32nd of a very small volume
fn nf_reserve -> i64
  r = call nf_get 1
  r = shr r 5
  if ugt r 8
    r = 8
  end
  ret r
endfn

; blocks an ordinary file can still take
fn nf_free_user -> i64
  f = call nf_get 10
  r = call nf_reserve
  f = sub f r
  if lt f 0
    f = 0
  end
  ret f
endfn

; allocate one block: returns its number, 0 when the volume is full or the transaction is full
; (NFS word 22 is 1 while the call that allocates is for one of the system's own files)
fn nf_alloc -> i64 !hw
  sy = call nf_get 22
  if eq sy 0
    fu = call nf_free_user
    if eq fu 0
      ret 0
    end
  end
  bm = call nf_get 2
  nb = call nf_get 1
  nw = add nb 63
  nw = shr nw 6
  hint = call nf_get 16
  for k 0 nw
    wi = add hint k
    if uge wi nw
      wi = sub wi nw
    end
    blk = shr wi 9
    blk = add blk bm
    ix = and wi 511
    w = call nf_rd blk ix
    if ne w -1
      for b 0 64
        m = shl 1 b
        u = and w m
        if eq u 0
          bno = shl wi 6
          bno = add bno b
          if ult bno nb
            w = or w m
            rc = call nf_wr blk ix w
            if ne rc 0
              ret 0
            end
            call nf_super_free -1
            call nf_set 16 wi
            ret bno
          end
        end
      end
    end
  end
  ret 0
endfn

fn nf_free bno:i64 -> i64 !hw
  bm = call nf_get 2
  wi = shr bno 6
  blk = shr wi 9
  blk = add blk bm
  ix = and wi 511
  w = call nf_rd blk ix
  b = and bno 63
  m = shl 1 b
  nm = xor m -1
  w = and w nm
  rc = call nf_wr blk ix w
  if ne rc 0
    ret rc
  end
  call nf_super_free 1
  ret 0
endfn

; ------------------------------------------------------------------ inodes
fn ino_blk ino:i64 -> i64
  it = call nf_get 4
  b = shr ino 5
  b = add b it
  ret b
endfn

fn ino_idx ino:i64 w:i64 -> i64
  i = and ino 31
  i = shl i 4
  i = add i w
  ret i
endfn

fn ino_rd ino:i64 w:i64 -> i64 !hw
  b = call ino_blk ino
  i = call ino_idx ino w
  v = call nf_rd b i
  ret v
endfn

fn ino_wr ino:i64 w:i64 v:i64 -> i64 !hw
  b = call ino_blk ino
  i = call ino_idx ino w
  rc = call nf_wr b i v
  ret rc
endfn

fn ino_type ino:i64 -> i64 !hw
  v = call ino_rd ino 0
  v = and v 255
  ret v
endfn

; new inode of the given type; returns its number or 0
fn nf_mkinode ty:i64 uid:i64 perm:i64 -> i64 !hw
  n = call nf_get 6
  hint = call nf_get 17
  for k 0 n
    ino = add hint k
    if uge ino n
      ino = sub ino n
    end
    if ugt ino 1
      v = call ino_rd ino 0
      if eq v 0
        w = or ty 0x10000
        p = shl perm 8
        w = or w p
        u = shl uid 32
        w = or w u
        rc = call ino_wr ino 0 w
        if ne rc 0
          ret 0
        end
        for j 1 16
          call ino_wr ino j 0
        end
        t = call kst_get 0
        call ino_wr ino 2 t
        nx = add ino 1
        call nf_set 17 nx
        ret ino
      end
    end
  end
  ret 0
endfn

; ------------------------------------------------------------------ block map
; the pointer stored at word idx of block blk; allocate when zero and alloc is set (meta: zero-fill the new block)
fn nf_ptr_at blk:i64 idx:i64 alloc:i64 meta:i64 -> i64 !hw
  call nf_set 21 0
  v = call nf_rd blk idx
  if ne v 0
    ret v
  end
  if eq alloc 0
    ret 0
  end
  p = call nf_alloc
  if eq p 0
    ret -1
  end
  if ne meta 0
    a = call nf_new p
    if eq a 0
      ret -1
    end
  end
  rc = call nf_wr blk idx p
  if ne rc 0
    ret -1
  end
  call nf_set 21 1
  ret p
endfn

; physical block of logical block lbn of a file: 0 for a hole, -1 on error. alloc: create it (and the pointer blocks)
fn nf_bmap ino:i64 lbn:i64 alloc:i64 -> i64 !hw
  ib = call ino_blk ino
  if ult lbn 10
    ix = add lbn 3
    ix = call ino_idx ino ix
    r = call nf_ptr_at ib ix alloc 0
    ret r
  end
  l = sub lbn 10
  if ult l 512
    ix = call ino_idx ino 13
    ind = call nf_ptr_at ib ix alloc 1
    if le ind 0
      ret ind
    end
    r = call nf_ptr_at ind l alloc 0
    ret r
  end
  l = sub l 512
  if uge l 262144
    ret -1
  end
  ix = call ino_idx ino 14
  d1 = call nf_ptr_at ib ix alloc 1
  if le d1 0
    ret d1
  end
  i1 = shr l 9
  d2 = call nf_ptr_at d1 i1 alloc 1
  if le d2 0
    ret d2
  end
  i2 = and l 511
  r = call nf_ptr_at d2 i2 alloc 0
  ret r
endfn

fn nf_free_ptrs blk:i64 depth:i64 -> i64 !hw
  for i 0 512
    p = call nf_rd blk i
    if ne p 0
      if gt depth 0
        d = sub depth 1
        rc = call nf_free_ptrs p d
        if ne rc 0
          ret rc
        end
      end
      rc = call nf_free p
      if ne rc 0
        ret rc
      end
    end
  end
  ret 0
endfn

; free every data block of the file and set its size to 0
fn nf_trunc ino:i64 -> i64 !hw
  for i 0 10
    w = add i 3
    p = call ino_rd ino w
    if ne p 0
      rc = call nf_free p
      if ne rc 0
        ret rc
      end
      call ino_wr ino w 0
    end
  end
  p = call ino_rd ino 13
  if ne p 0
    rc = call nf_free_ptrs p 0
    if ne rc 0
      ret rc
    end
    rc = call nf_free p
    call ino_wr ino 13 0
  end
  p = call ino_rd ino 14
  if ne p 0
    rc = call nf_free_ptrs p 1
    if ne rc 0
      ret rc
    end
    rc = call nf_free p
    call ino_wr ino 14 0
  end
  call ino_wr ino 1 0
  ret 0
endfn

; ------------------------------------------------------------------ names and directories
; copy n bytes of s (from byte offset off) into NM, zero padded to 48 bytes; false when too long
fn nf_setname s:buf off:i64 n:i64 -> i64 !hw
  if ugt n 47
    ret 0
  end
  if eq n 0
    ret 0
  end
  m = static NM
  for i 0 8
    st64 m i 0
  end
  for i 0 n
    j = add i off
    b = ld8 s j
    st8 m i b
  end
  l = static NML
  st64 l 0 n
  ret 1
endfn

fn nf_dir_blocks dir:i64 -> i64 !hw
  sz = call ino_rd dir 1
  n = add sz 4095
  n = shr n 12
  ret n
endfn

; inode of the entry named NM in directory dir, 0 if absent. NML[1] gets its type.
fn nf_dir_find dir:i64 -> i64 !hw
  m = static NM
  l = static NML
  nl = ld64 l 0
  nb = call nf_dir_blocks dir
  for lb 0 nb
    p = call nf_bmap dir lb 0
    if gt p 0
      for e 0 64
        ix = shl e 3
        ino = call nf_rd p ix
        if ne ino 0
          ix1 = add ix 1
          tw = call nf_rd p ix1
          tl = shr tw 8
          if eq tl nl
            same = 1
            for k 0 6
              a = ld64 m k
              j = add ix 2
              j = add j k
              b = call nf_rd p j
              if ne a b
                same = 0
              end
            end
            if ne same 0
              ty = and tw 255
              st64 l 1 ty
              ret ino
            end
          end
        end
      end
    end
  end
  ret 0
endfn

; add the entry NM -> ino (type ty) to dir; 0 on success
fn nf_dir_add dir:i64 ino:i64 ty:i64 -> i64 !hw
  m = static NM
  l = static NML
  nl = ld64 l 0
  nb = call nf_dir_blocks dir
  p = 0
  slot = 0
  for lb 0 nb
    if eq p 0
      q = call nf_bmap dir lb 0
      if gt q 0
        for e 0 64
          ix = shl e 3
          x = call nf_rd q ix
          if eq x 0
            if eq p 0
              p = q
              slot = ix
            end
          end
        end
      end
    end
  end
  if eq p 0
    p = call nf_bmap dir nb 1
    if le p 0
      ret -1
    end
    a = call nf_new p
    if eq a 0
      ret -1
    end
    sz = shl nb 12
    sz = add sz 4096
    call ino_wr dir 1 sz
    slot = 0
  end
  call nf_wr p slot ino
  tw = shl nl 8
  tw = or tw ty
  s1 = add slot 1
  call nf_wr p s1 tw
  for k 0 6
    a = ld64 m k
    j = add s1 1
    j = add j k
    rc = call nf_wr p j a
    if ne rc 0
      ret -1
    end
  end
  t = call kst_get 0
  call ino_wr dir 2 t
  ret 0
endfn

; remove the entry NM from dir; returns the inode it pointed to (0 if none)
fn nf_dir_del dir:i64 -> i64 !hw
  m = static NM
  l = static NML
  nl = ld64 l 0
  nb = call nf_dir_blocks dir
  for lb 0 nb
    p = call nf_bmap dir lb 0
    if gt p 0
      for e 0 64
        ix = shl e 3
        ino = call nf_rd p ix
        if ne ino 0
          ix1 = add ix 1
          tw = call nf_rd p ix1
          tl = shr tw 8
          if eq tl nl
            same = 1
            for k 0 6
              a = ld64 m k
              j = add ix 2
              j = add j k
              b = call nf_rd p j
              if ne a b
                same = 0
              end
            end
            if ne same 0
              call nf_wr p ix 0
              ret ino
            end
          end
        end
      end
    end
  end
  ret 0
endfn

; the n-th live entry of dir: name into NM (length NML[0], type NML[1]), returns its inode, 0 past the end
fn nf_dir_nth dir:i64 n:i64 -> i64 !hw
  m = static NM
  l = static NML
  nb = call nf_dir_blocks dir
  seen = 0
  for lb 0 nb
    p = call nf_bmap dir lb 0
    if gt p 0
      for e 0 64
        ix = shl e 3
        ino = call nf_rd p ix
        if ne ino 0
          if eq seen n
            ix1 = add ix 1
            tw = call nf_rd p ix1
            tl = shr tw 8
            st64 l 0 tl
            ty = and tw 255
            st64 l 1 ty
            for k 0 6
              j = add ix 2
              j = add j k
              b = call nf_rd p j
              st64 m k b
            end
            ret ino
          end
          seen = add seen 1
        end
      end
    end
  end
  ret 0
endfn

; ------------------------------------------------------------------ file data
fn nf_read ino:i64 off:i64 n:i64 dst:buf -> i64 !hw
  sz = call ino_rd ino 1
  if uge off sz
    ret 0
  end
  e = add off n
  if ugt e sz
    n = sub sz off
  end
  d = static DBUF
  db = addr d
  dw = phys db 4096
  done = 0
  while ult done n
    pos = add off done
    lb = shr pos 12
    bo = and pos 4095
    c = sub 4096 bo
    r = sub n done
    if ugt c r
      c = r
    end
    p = call nf_bmap ino lb 0
    if le p 0
      for i 0 c
        j = add done i
        st8 dst j 0
      end
    else
      rc = call vol_read dw p
      if ne rc 0
        ret -1
      end
      for i 0 c
        j = add bo i
        b = ld8 dw j
        k = add done i
        st8 dst k b
      end
    end
    done = add done c
  end
  ret done
endfn

; write n bytes of src at off; returns the byte count written (short when the volume is full) or negative on error
fn nf_write ino:i64 off:i64 n:i64 src:buf -> i64 !hw
  d = static DBUF
  db = addr d
  dw = phys db 4096
  done = 0
  err = 0
  while ult done n
    cnt = call nf_get 12
    if ugt cnt 7
      sz = call ino_rd ino 1
      ne1 = add off done
      if ugt ne1 sz
        call ino_wr ino 1 ne1
      end
      rc = call nf_commit
      if ne rc 0
        ret -1
      end
    end
    pos = add off done
    lb = shr pos 12
    bo = and pos 4095
    c = sub 4096 bo
    r = sub n done
    if ugt c r
      c = r
    end
    p = call nf_bmap ino lb 1
    if le p 0
      err = 1
      break
    end
    fr = call nf_fresh
    if ne c 4096
      if ne fr 0
        for i 0 512
          st64 dw i 0
        end
      else
        rc = call vol_read dw p
        if ne rc 0
          call nf_abort
          ret -1
        end
      end
    end
    for i 0 c
      k = add done i
      b = ld8 src k
      j = add bo i
      st8 dw j b
    end
    rc = call vol_write dw p
    if ne rc 0
      call nf_abort
      ret -1
    end
    done = add done c
  end
  sz = call ino_rd ino 1
  ne1 = add off done
  if ugt ne1 sz
    call ino_wr ino 1 ne1
  end
  t = call kst_get 0
  call ino_wr ino 2 t
  rc = call nf_commit
  if ne rc 0
    ret -1
  end
  ret done
endfn

; ------------------------------------------------------------------ format and mount
fn nf_zero_block bno:i64 -> i64 !hw
  z = static NFZ
  zb = addr z
  w = phys zb 4096
  for i 0 512
    st64 w i 0
  end
  rc = call vol_write w bno
  ret rc
endfn

; lay out a fresh file system over the whole unlocked volume. 0 on success
fn nf_format ninodes:i64 -> i64 !hw
  nb = call vol_blocks
  if ult nb 64
    ret -1
  end
  bmb = add nb 32767
  bmb = shr bmb 15
  itb = add ninodes 31
  itb = shr itb 5
  js = 1
  jb = 17
  bm = add js jb
  it = add bm bmb
  ds = add it itb
  if ugt ds nb
    ret -2
  end
  s = static NFS
  for i 0 64
    st64 s i 0
  end
  st64 s 1 nb
  st64 s 2 bm
  st64 s 3 bmb
  st64 s 4 it
  st64 s 5 itb
  st64 s 6 ninodes
  st64 s 7 ds
  st64 s 8 js
  st64 s 9 jb
  st64 s 11 1
  z = static NFZ
  zb = addr z
  w = phys zb 4096
  ; journal header, bitmap and inode table start out zero
  for b 1 ds
    rc = call nf_zero_block b
    if ne rc 0
      ret rc
    end
  end
  ; bitmap: metadata and data start used, bits past the end used
  used = ds
  for k 0 bmb
    for i 0 512
      st64 w i 0
    end
    base = shl k 15
    for bit 0 32768
      g = add base bit
      if ult g used
        wi = shr bit 6
        bb = and bit 63
        x = ld64 w wi
        m = shl 1 bb
        x = or x m
        st64 w wi x
      end
      if uge g nb
        wi = shr bit 6
        bb = and bit 63
        x = ld64 w wi
        m = shl 1 bb
        x = or x m
        st64 w wi x
      end
    end
    bn = add bm k
    rc = call vol_write w bn
    if ne rc 0
      ret rc
    end
  end
  free = sub nb ds
  st64 s 10 free
  call nf_set 0 1
  call nf_set 16 0
  call nf_set 17 2
  ; root directory inode, written through a transaction like any other change
  w0 = or NF_DIR 0x20000
  p = shl 0x1ed 8
  w0 = or w0 p
  call ino_wr NF_ROOT 0 w0
  rc = call nf_write_super
  if ne rc 0
    call nf_abort
    ret rc
  end
  rc = call nf_commit
  ret rc
endfn

fn nf_write_super -> i64 !hw
  s = static NFS
  a = call nf_new 0
  if eq a 0
    ret -1
  end
  w = phys a 4096
  st64 w 0 NF_MAGIC
  for i 1 12
    x = ld64 s i
    st64 w i x
  end
  ret 0
endfn

; 1 when block 0 of the volume opens and is a NeFS superblock
fn nf_probe -> i64 !hw
  z = static NFZ
  zb = addr z
  w = phys zb 4096
  rc = call vol_read w 0
  if ne rc 0
    ret 0
  end
  m = ld64 w 0
  if eq m NF_MAGIC
    ret 1
  end
  ret 0
endfn

fn nf_mount -> i64 !hw
  s = static NFS
  z = static NFZ
  zb = addr z
  w = phys zb 4096
  st64 s 12 0
  for i 0 8
    k = add i 48
    st64 s k 0
  end
  rc = call vol_read w 0
  if eq rc VOL_BAD
    ; a power cut in the middle of writing the superblock: the journal still has it (always at block 1), so replay it first
    st64 s 8 1
    rc = call nf_replay
    if eq rc 0
      rc = call vol_read w 0
    end
  end
  if ne rc 0
    ret -1
  end
  m = ld64 w 0
  if ne m NF_MAGIC
    ret -2
  end
  for i 1 12
    x = ld64 w i
    st64 s i x
  end
  st64 s 0 1
  st64 s 16 0
  st64 s 17 2
  st64 s 12 0
  rc = call nf_replay
  if ne rc 0
    ret rc
  end
  ; the replay may have changed the superblock: reload the counters
  rc = call vol_read w 0
  for i 1 12
    x = ld64 w i
    st64 s i x
  end
  st64 s 12 0
  ret 0
endfn
