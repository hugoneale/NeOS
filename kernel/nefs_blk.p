; WS3: NeFS block layer. 4096-byte blocks over the NeSecure volume, a direct-mapped read cache of clean blocks, and a
; redo journal for metadata: every metadata change of one operation collects in a transaction of at most 16 blocks;
; commit writes the blocks and a checksummed header to the journal, applies them in place, then clears the header, so a
; crash leaves either the old state or the whole new state (replayed at mount). File data blocks are written before
; the commit that links them (ordered mode).
const NF_MAGIC 0x313030305346454e
const NF_JMAGIC 0x4c4e524a5346454e
const NF_TXMAX 16
static NFS 512
static TXD 65536
static CCH 32768
static NFZ 4096
; NFS words: 0 mounted, 1 nblocks, 2 bitmap start, 3 bitmap blocks, 4 inode table start, 5 inode blocks, 6 inodes,
;   7 data start, 8 journal start, 9 journal blocks, 10 free blocks, 11 generation, 12 txn count, 13 journal seq,
;   14 cache hits, 15 cache misses, 16 alloc hint, 17 inode hint, 18 commits, 19 replays,
;   22 the call in hand may use the reserve (kernel/nefs.p nf_alloc),
;   32..47 txn block numbers, 48..55 cache tags (block + 1)

fn nf_get w:i64 -> i64
  s = static NFS
  r = ld64 s w
  ret r
endfn

fn nf_set w:i64 v:i64
  s = static NFS
  st64 s w v
endfn

; copy one block between two physical addresses
fn nf_copy dst:i64 src:i64 !hw
  d = phys dst 4096
  s = phys src 4096
  for i 0 512
    x = ld64 s i
    st64 d i x
  end
endfn

; address of block bno's current content (transaction copy if it has one, else the cache), 0 on error
fn nf_ptr bno:i64 -> i64 !hw
  s = static NFS
  n = ld64 s 12
  t = static TXD
  tb = addr t
  for i 0 n
    k = add i 32
    x = ld64 s k
    if eq x bno
      a = shl i 12
      a = add a tb
      ret a
    end
  end
  c = static CCH
  cb = addr c
  slot = and bno 7
  a = shl slot 12
  a = add a cb
  tg = add slot 48
  x = ld64 s tg
  want = add bno 1
  if eq x want
    h = ld64 s 14
    h = add h 1
    st64 s 14 h
    ret a
  end
  m = ld64 s 15
  m = add m 1
  st64 s 15 m
  w = phys a 4096
  rc = call vol_read w bno
  if ne rc 0
    st64 s tg 0
    ret 0
  end
  st64 s tg want
  ret a
endfn

; address of a writable copy of block bno inside the transaction (0 when the transaction is full or the read fails)
fn nf_mod bno:i64 -> i64 !hw
  s = static NFS
  n = ld64 s 12
  t = static TXD
  tb = addr t
  for i 0 n
    k = add i 32
    x = ld64 s k
    if eq x bno
      a = shl i 12
      a = add a tb
      ret a
    end
  end
  if uge n NF_TXMAX
    ret 0
  end
  src = call nf_ptr bno
  if eq src 0
    ret 0
  end
  a = shl n 12
  a = add a tb
  call nf_copy a src
  k = add n 32
  st64 s k bno
  n = add n 1
  st64 s 12 n
  ret a
endfn

; a zero-filled block in the transaction (for blocks that are being created, so nothing is read from disk)
fn nf_new bno:i64 -> i64 !hw
  s = static NFS
  n = ld64 s 12
  t = static TXD
  tb = addr t
  for i 0 n
    k = add i 32
    x = ld64 s k
    if eq x bno
      a = shl i 12
      a = add a tb
      w = phys a 4096
      for j 0 512
        st64 w j 0
      end
      ret a
    end
  end
  if uge n NF_TXMAX
    ret 0
  end
  a = shl n 12
  a = add a tb
  w = phys a 4096
  for j 0 512
    st64 w j 0
  end
  k = add n 32
  st64 s k bno
  n = add n 1
  st64 s 12 n
  ret a
endfn

fn nf_rd bno:i64 idx:i64 -> i64 !hw
  a = call nf_ptr bno
  if eq a 0
    ret 0
  end
  w = phys a 4096
  v = ld64 w idx
  ret v
endfn

; returns 0 on success, -1 when the transaction is full
fn nf_wr bno:i64 idx:i64 v:i64 -> i64 !hw
  a = call nf_mod bno
  if eq a 0
    ret -1
  end
  w = phys a 4096
  st64 w idx v
  ret 0
endfn

fn nf_sum w:buf n:i64 seed:i64 -> i64 !hw
  h = seed
  for i 0 n
    x = ld64 w i
    h = xor h x
    h = mul h 0x100000001b3
    h = rotl h 29
  end
  ret h
endfn

; write the journal and the blocks in place, then retire the journal. 0 on success
fn nf_commit -> i64 !hw
  s = static NFS
  n = ld64 s 12
  if eq n 0
    ret 0
  end
  t = static TXD
  tb = addr t
  js = ld64 s 8
  seq = ld64 s 13
  seq = add seq 1
  st64 s 13 seq
  z = static NFZ
  zb = addr z
  hw = phys zb 4096
  for i 0 512
    st64 hw i 0
  end
  sum = 0x84222325
  for i 0 n
    a = shl i 12
    a = add a tb
    w = phys a 4096
    j = add i 1
    j = add j js
    rc = call vol_write w j
    if ne rc 0
      ret rc
    end
    sm = call nf_sum w 512 sum
    sum = sm
    k = add i 32
    x = ld64 s k
    q = add i 8
    st64 hw q x
  end
  st64 hw 0 NF_JMAGIC
  st64 hw 1 seq
  st64 hw 2 n
  st64 hw 3 sum
  ; file data and journal must be on the drive before the header that makes them count, and the header before the blocks change
  call blk_flush
  rc = call vol_write hw js
  if ne rc 0
    ret rc
  end
  call blk_flush
  ; test hook: stop right after the journal commit, as a crash would (kernel command line nefs=crash)
  cr = ld64 s 20
  if ne cr 0
    call kexit 5
  end
  for i 0 n
    a = shl i 12
    a = add a tb
    w = phys a 4096
    k = add i 32
    x = ld64 s k
    rc = call vol_write w x
    if ne rc 0
      ret rc
    end
    slot = and x 7
    cc = static CCH
    cb = addr cc
    ca = shl slot 12
    ca = add ca cb
    call nf_copy ca a
    tg = add slot 48
    tv = add x 1
    st64 s tg tv
  end
  ; and the blocks before the journal goes
  call blk_flush
  for i 0 512
    st64 hw i 0
  end
  rc = call vol_write hw js
  if ne rc 0
    ret rc
  end
  st64 s 12 0
  c = ld64 s 18
  c = add c 1
  st64 s 18 c
  ret 0
endfn

; drop the transaction without writing it
fn nf_abort !hw
  s = static NFS
  st64 s 12 0
  for i 0 8
    k = add i 48
    st64 s k 0
  end
endfn

; at mount: a complete journal is applied again (its blocks are the new state), an incomplete one is ignored
fn nf_replay -> i64 !hw
  s = static NFS
  js = ld64 s 8
  z = static NFZ
  zb = addr z
  hw = phys zb 4096
  rc = call vol_read hw js
  if eq rc VOL_BAD
    ; the header was being written when the power went: that transaction never committed
    ret 0
  end
  if ne rc 0
    ret rc
  end
  m = ld64 hw 0
  if ne m NF_JMAGIC
    ret 0
  end
  n = ld64 hw 2
  if ugt n NF_TXMAX
    ret 0
  end
  sum = 0x84222325
  t = static TXD
  tb = addr t
  for i 0 n
    a = shl i 12
    a = add a tb
    w = phys a 4096
    j = add i 1
    j = add j js
    rc = call vol_read w j
    if eq rc VOL_BAD
      ; half written: the sum below cannot match, so the transaction is dropped
      rc = 0
      for q 0 512
        st64 w q 0
      end
      sum = xor sum 1
    end
    if ne rc 0
      ret rc
    end
    sm = call nf_sum w 512 sum
    sum = sm
  end
  want = ld64 hw 3
  if eq sum want
    for i 0 n
      a = shl i 12
      a = add a tb
      w = phys a 4096
      q = add i 8
      x = ld64 hw q
      rc = call vol_write w x
      if ne rc 0
        ret rc
      end
    end
    r = ld64 s 19
    r = add r 1
    st64 s 19 r
  end
  for i 0 512
    st64 hw i 0
  end
  rc = call vol_write hw js
  ret rc
endfn
