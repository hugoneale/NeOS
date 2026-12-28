; WS3: the NeSecure volume on a block device. Same on-disk format NeBoot writes (see boot/crypto.p): header in sector 0
; (magic NESECV01, KDF rounds, sector count, salt, verifier, wrapped master key); volume sector s (1-based) lives at LBA
; VOL_LBA + s - 1 and is XORed with ChaCha20 keyed by the master key, nonce (s, 0). The kernel unlocks it with the same
; KDF, so a drive sealed by NeBoot opens here and the other way round.
; The file system sees 4096-byte blocks: block b is volume sectors 8b+1 .. 8b+8.
static VHDR 512
static VBUF 4112
static VSEC 512
static VST 64
static VBASE 16
; VBASE word 0: first sector of the drive image on the device (0 for a whole drive; the installer sets the NeOS partition's start)
fn vol_base b:i64 !hw
  v = static VBASE
  st64 v 0 b
endfn

; how many sectors the drive image has from its first sector on (word 1; 0: not known, the volume keeps the size in its header)
fn vol_extent n:i64 !hw
  v = static VBASE
  st64 v 1 n
endfn

; before a fresh file system: let the volume take everything up to the end of the drive or partition. NeBoot seals only the
; first 4096 sectors of it; the rest has never held anything
fn vol_grow !hw
  b = static VBASE
  v = static VST
  e = ld64 b 1
  if ule e VOL_LBA
    ret
  end
  ns = sub e VOL_LBA
  ns = and ns -8
  was = ld64 v 2
  if ugt ns was
    st64 v 2 ns
  end
endfn

fn vol_lba l:i64 -> i64 !hw
  v = static VBASE
  b = ld64 v 0
  r = add b l
  ret r
endfn
; VST words: 0 device, 1 unlocked, 2 volume sectors, 3 blocks, 4 reads, 5 writes, 6 entropy counter, 7 format (0: NeBoot's, 2: sealed)
; a block that no key and tag in its entry opens: changed on the drive, or never written
const VOL_BAD -7

fn vol_attach dev:i64 -> i64 !hw
  v = static VST
  h = static VHDR
  st64 v 0 dev
  st64 v 1 0
  l0 = call vol_lba 0
  rc = call blk_rw dev 0 l0 1 h
  if ne rc 0
    ret 0
  end
  m = ld64 h 0
  if ne m 0x313056434553454e
    ret 0
  end
  ret 1
endfn

fn vol_unlocked -> i64
  v = static VST
  r = ld64 v 1
  ret r
endfn

; the drive's key was destroyed: nothing is read or written through it any more
fn vol_forget !hw
  v = static VST
  h = static VHDR
  st64 v 1 0
  st64 v 3 0
  for i 0 64
    st64 h i 0
  end
endfn

; a word of the volume's state (VST): 2 its sectors, 7 the format of its sealing. The file system asks through here, so that
; it reads the same where the volume is not in its own program (svc/files.p)
fn vol_word w:i64 -> i64
  v = static VST
  r = ld64 v w
  ret r
endfn

fn vol_blocks -> i64
  v = static VST
  r = ld64 v 3
  ret r
endfn

fn vol_wipe_secrets !hw
  p = static PW
  for i 0 8
    st64 p i 0
  end
  k = static KEK
  for i 0 4
    st64 k i 0
  end
  n = static PWN
  st64 n 0 0
endfn

; pw is the password bytes (n <= 63); returns 1 when it opens the volume
fn vol_unlock pw:buf n:i64 -> i64 !hw
  v = static VST
  h = static VHDR
  g = static HDR
  p = static PW
  pn = static PWN
  if ugt n 63
    ret 0
  end
  for i 0 64
    x = ld64 h i
    st64 g i x
  end
  for i 0 n
    b = ld8 pw i
    st8 p i b
  end
  st64 pn 0 n
  rounds = ld64 h 1
  call kdf rounds
  vv = static VFY
  hv = slice h 48 32
  ok = call bufeq vv hv 32
  if eq ok 0
    call vol_wipe_secrets
    ret 0
  end
  mk = static MASTER
  kk = static KEK
  for i 0 32
    j = add i 80
    a = ld8 h j
    b = ld8 kk i
    c = xor a b
    st8 mk i c
  end
  call vol_wipe_secrets
  ns = ld64 h 2
  st64 v 2 ns
  nb = shr ns 3
  st64 v 3 nb
  st64 v 1 1
  st64 v 7 0
  f = ld64 h 14
  if eq f 2
    call vol2_on
  end
  ret 1
endfn

; the volume NeBoot already unlocked (the master key is in memory): use block device dev without asking for the password again
fn vol_adopt dev:i64 -> i64 !hw
  v = static VST
  g = static HDR
  st64 v 0 dev
  ns = ld64 g 2
  st64 v 2 ns
  nb = shr ns 3
  st64 v 3 nb
  st64 v 1 1
  st64 v 7 0
  f = ld64 g 14
  if eq f 2
    call vol2_on
  end
  ret 1
endfn

; ---------------------------------------------------------------- the sealed format (2): a fresh nonce and a tag for every write
; Format 1 (what NeBoot writes, crypt_sector) reuses its keystream when a sector is rewritten and cannot see tampering. NeFS
; therefore lives in format 2, inside the same volume sectors. Every 33 blocks of 4096 bytes are one block of entries and
; the 32 data blocks it describes. A data block has two slots of 64 bytes in its entry (4 entries to a sector):
;   words 0-1 mount id, 2 write number in that mount, 3 generation of this block, 4-5 Poly1305 tag, 6-7 zero
; Key: K2 = SHA-256(master key, "NeOS volume v2"). A mount draws a random id and seals with HChaCha20(K2, id); the nonce is the
; write number, so no (key, nonce) pair ever comes back (this is XChaCha20-Poly1305 with the nonce split that way). The block
; number and generation are authenticated too: a block moved elsewhere does not open.
; A write puts the new slot over the OLDER one, then the data. After a power cut in between, the data still matches the other slot.
; Not detected: someone putting back an older copy of the whole drive, or of one block together with its entry sector.
; Header word 14 is 2 once the file system in this format is complete.
static V2K 32
static V2ID 16
static V2SUB 32
static V2RID 16
static V2RSUB 32
static V2X 64
static V2M 512
static V2N 16
static V2A 16
static V2D 64
static V2S 64
static V2PT 4096
; V2S words: 0 next write number, 1 LBA of the entry sector in V2M plus one (0: none), 2 V2RSUB is valid, 3 failed blocks

; HChaCha20: a 32-byte key and 16 bytes of input give a new 32-byte key
fn hchacha out:buf key:buf id:buf
  x = static V2X
  st32 x 0 0x61707865
  st32 x 1 0x3320646e
  st32 x 2 0x79622d32
  st32 x 3 0x6b206574
  for i 0 8
    v = ld32 key i
    j = add i 4
    st32 x j v
  end
  for i 0 4
    v = ld32 id i
    j = add i 12
    st32 x j v
  end
  for r 0 10
    call ccqr x 0 4 8 12
    call ccqr x 1 5 9 13
    call ccqr x 2 6 10 14
    call ccqr x 3 7 11 15
    call ccqr x 0 5 10 15
    call ccqr x 1 6 11 12
    call ccqr x 2 7 8 13
    call ccqr x 3 4 9 14
  end
  for i 0 4
    v = ld32 x i
    st32 out i v
    j = add i 12
    v = ld32 x j
    j = add i 4
    st32 out j v
  end
endfn

; switch this volume to format 2 for reads and writes (the master key is in memory)
fn vol2_on !hw
  v = static VST
  t = static V2S
  m = static SHM
  mk = static MASTER
  d = static DIG
  k = static V2K
  for i 0 4
    x = ld64 mk i
    st64 m i x
  end
  st64 m 4 0x6c6f7620534f654e
  st32 m 10 0x20656d75
  st32 m 11 0x3276
  call sha_msg 46
  for i 0 4
    x = ld64 d i
    st64 k i x
  end
  st64 v 7 2
  ns = ld64 v 2
  np = shr ns 3
  g = udiv np 33
  nb = shl g 5
  r = urem np 33
  if ugt r 1
    nb = add nb r
    nb = sub nb 1
  end
  st64 v 3 nb
  st64 t 0 0
  st64 t 1 0
  st64 t 2 0
  ; the mount id: timing, hashed with the key and with the superblock's entries, which change with every mount that wrote
  id = static V2ID
  call vol_random id 0
  e = call v2_entries 0
  em = static V2M
  for i 0 2
    x = ld64 id i
    st64 m i x
    j = shl i 3
    g1 = add j 3
    x = ld64 em g1
    j = add i 2
    st64 m j x
  end
  for i 0 2
    x = ld64 k i
    j = add i 4
    st64 m j x
  end
  call sha_msg 48
  for i 0 2
    x = ld64 d i
    st64 id i x
  end
  for i 0 8
    st64 m i 0
  end
  sk = static V2SUB
  call hchacha sk k id
endfn

fn vol2_off !hw
  v = static VST
  st64 v 7 0
  g = static HDR
  ns = ld64 g 2
  st64 v 2 ns
  nb = shr ns 3
  st64 v 3 nb
endfn

; record in the header that this volume holds a complete format 2 file system (other header words stay)
fn vol2_mark !hw -> i64
  v = static VST
  h = static VHDR
  dev = ld64 v 0
  l0 = call vol_lba 0
  rc = call blk_rw dev 0 l0 1 h
  if ne rc 0
    ret rc
  end
  ns = ld64 v 2
  st64 h 14 2
  st64 h 2 ns
  st64 h 3 ns
  g = static HDR
  st64 g 14 2
  st64 g 2 ns
  st64 g 3 ns
  rc = call blk_rw dev 1 l0 1 h
  ret rc
endfn

fn v2_data_lba bno:i64 -> i64 !hw
  g = shr bno 5
  r = and bno 31
  p = mul g 33
  p = add p r
  p = add p 1
  p = shl p 3
  p = add p VOL_LBA
  p = call vol_lba p
  ret p
endfn

; load the sector of V2M that holds block bno's entry
fn v2_entries bno:i64 -> i64 !hw
  v = static VST
  t = static V2S
  m = static V2M
  l = call v2_entry_lba bno
  k = add l 1
  c = ld64 t 1
  if eq c k
    ret 0
  end
  st64 t 1 0
  dev = ld64 v 0
  rc = call blk_rw dev 0 l 1 m
  if eq rc 0
    st64 t 1 k
  end
  ret rc
endfn

fn v2_entry_lba bno:i64 -> i64 !hw
  g = shr bno 5
  p = mul g 33
  p = shl p 3
  r = and bno 31
  r = shr r 2
  p = add p r
  p = add p VOL_LBA
  p = call vol_lba p
  ret p
endfn

; generation in the slot that starts at word w (whatever was on the drive before counts as at most 2^62)
fn v2_gen w:i64 -> i64
  m = static V2M
  j = add w 3
  g = ld64 m j
  g = and g 0x3fffffffffffffff
  ret g
endfn

; fill the AEAD descriptor: key, write number, block, generation, input, output
fn v2_desc key:i64 seq:i64 bno:i64 gen:i64 inp:i64 out:i64 !hw
  n = static V2N
  a = static V2A
  d = static V2D
  st64 n 0 0
  lo = and seq 0xffffffff
  st32 n 1 lo
  hi = shr seq 32
  st32 n 2 hi
  st64 a 0 bno
  st64 a 1 gen
  st64 d 0 key
  x = addr n
  st64 d 1 x
  x = addr a
  st64 d 2 x
  st64 d 3 16
  st64 d 4 inp
  st64 d 5 4096
  st64 d 6 out
endfn

; does the slot at word w open the 4096 bytes in VBUF as block bno? The clear text goes to V2PT. 1 or 0
fn v2_try w:i64 bno:i64 -> i64 !hw
  m = static V2M
  t = static V2S
  vb = static VBUF
  rid = static V2RID
  sub = static V2RSUB
  i0 = ld64 m w
  j = add w 1
  i1 = ld64 m j
  c0 = ld64 rid 0
  c1 = ld64 rid 1
  a = xor i0 c0
  b = xor i1 c1
  a = or a b
  ok = ld64 t 2
  if ne a 0
    ok = 0
  end
  if eq ok 0
    st64 rid 0 i0
    st64 rid 1 i1
    k = static V2K
    call hchacha sub k rid
    st64 t 2 1
  end
  j = add w 2
  seq = ld64 m j
  j = add w 3
  gen = ld64 m j
  for i 0 2
    j = add w 4
    j = add j i
    x = ld64 m j
    q = add i 512
    st64 vb q x
  end
  ka = addr sub
  ia = addr vb
  pt = static V2PT
  oa = addr pt
  call v2_desc ka seq bno gen ia oa
  d = static V2D
  da = addr d
  f = call irq_save
  r = call aead_open da
  call irq_restore f
  ret r
endfn

fn vol2_read dst:buf bno:i64 -> i64 !hw
  v = static VST
  t = static V2S
  vb = static VBUF
  dev = ld64 v 0
  rc = call v2_entries bno
  if ne rc 0
    ret rc
  end
  lba = call v2_data_lba bno
  rc = call blk_rw dev 0 lba 8 vb
  if ne rc 0
    ret rc
  end
  w = and bno 3
  w = shl w 4
  w2 = add w 8
  g1 = call v2_gen w
  g2 = call v2_gen w2
  if ugt g2 g1
    x = w
    w = w2
    w2 = x
  end
  ok = call v2_try w bno
  if eq ok 0
    ok = call v2_try w2 bno
  end
  if eq ok 0
    x = ld64 t 3
    x = add x 1
    st64 t 3 x
    ret VOL_BAD
  end
  pt = static V2PT
  for i 0 512
    x = ld64 pt i
    st64 dst i x
  end
  ret 0
endfn

fn vol2_write src:buf bno:i64 -> i64 !hw
  v = static VST
  t = static V2S
  m = static V2M
  vb = static VBUF
  id = static V2ID
  dev = ld64 v 0
  rc = call v2_entries bno
  if ne rc 0
    ret rc
  end
  w = and bno 3
  w = shl w 4
  w2 = add w 8
  g1 = call v2_gen w
  g2 = call v2_gen w2
  gen = add g1 1
  if ugt g1 g2
    w = w2
  else
    gen = add g2 1
  end
  seq = ld64 t 0
  s1 = add seq 1
  st64 t 0 s1
  pt = static V2PT
  for i 0 512
    x = ld64 src i
    st64 pt i x
  end
  sk = static V2SUB
  ka = addr sk
  ia = addr pt
  oa = addr vb
  call v2_desc ka seq bno gen ia oa
  d = static V2D
  da = addr d
  f = call irq_save
  call aead_seal da
  call irq_restore f
  x = ld64 id 0
  st64 m w x
  j = add w 1
  x = ld64 id 1
  st64 m j x
  j = add w 2
  st64 m j seq
  j = add w 3
  st64 m j gen
  for i 0 2
    q = add i 512
    x = ld64 vb q
    j = add w 4
    j = add j i
    st64 m j x
    j = add j 2
    st64 m j 0
  end
  l = call v2_entry_lba bno
  rc = call blk_rw dev 1 l 1 m
  if ne rc 0
    st64 t 1 0
    ret rc
  end
  lba = call v2_data_lba bno
  rc = call blk_rw dev 1 lba 8 vb
  ret rc
endfn

; block bno (0-based) into dst (4096 bytes)
fn vol_read dst:buf bno:i64 -> i64 !hw
  v = static VST
  vb = static VBUF
  s = static SEC
  dev = ld64 v 0
  nb = ld64 v 3
  if uge bno nb
    ret -3
  end
  f = ld64 v 7
  if eq f 2
    r = ld64 v 4
    r = add r 1
    st64 v 4 r
    rc = call vol2_read dst bno
    ret rc
  end
  lba = shl bno 3
  sec0 = add lba 1
  lba = add lba VOL_LBA
  lba = call vol_lba lba
  rc = call blk_rw dev 0 lba 8 vb
  if ne rc 0
    ret rc
  end
  for k 0 8
    o = shl k 6
    for i 0 64
      j = add o i
      x = ld64 vb j
      st64 s i x
    end
    sc = add sec0 k
    call crypt_sector sc
    for i 0 64
      j = add o i
      x = ld64 s i
      st64 dst j x
    end
  end
  r = ld64 v 4
  r = add r 1
  st64 v 4 r
  ret 0
endfn

fn vol_write src:buf bno:i64 -> i64 !hw
  v = static VST
  vb = static VBUF
  s = static SEC
  dev = ld64 v 0
  nb = ld64 v 3
  if uge bno nb
    ret -3
  end
  f = ld64 v 7
  if eq f 2
    r = ld64 v 5
    r = add r 1
    st64 v 5 r
    rc = call vol2_write src bno
    ret rc
  end
  lba = shl bno 3
  sec0 = add lba 1
  lba = add lba VOL_LBA
  lba = call vol_lba lba
  for k 0 8
    o = shl k 6
    for i 0 64
      j = add o i
      x = ld64 src j
      st64 s i x
    end
    sc = add sec0 k
    call crypt_sector sc
    for i 0 64
      j = add o i
      x = ld64 s i
      st64 vb j x
    end
  end
  rc = call blk_rw dev 1 lba 8 vb
  if ne rc 0
    ret rc
  end
  r = ld64 v 5
  r = add r 1
  st64 v 5 r
  ret 0
endfn

; 16 bytes of randomness into out at off: the processor's random source (kernel/hwrng.p) with the time-stamp counter and a running
; counter, hashed with SHA-256. On a processor without that source the entropy is timing only.
fn vol_random out:buf off:i64 !hw
  m = static SHM
  v = static VST
  c = ld64 v 6
  for i 0 6
    e = rdtsc
    c = add c 1
    e = xor e c
    r = call hw_random
    e = xor e r
    e = mul e 0x9e3779b97f4a7c15
    st64 m i e
  end
  st64 v 6 c
  call sha_msg 48
  d = static DIG
  for i 0 16
    b = ld8 d i
    j = add off i
    st8 out j b
  end
endfn

; seal a drive: new header with a fresh master key, volume of nsec sectors (a multiple of 8). The volume content is not
; written (NeFS formats what it uses). rounds is the KDF cost: 20000 for real drives, small in tests.
fn vol_format dev:i64 pw:buf n:i64 rounds:i64 nsec:i64 -> i64 !hw
  h = static HDR
  p = static PW
  pn = static PWN
  for i 0 64
    st64 h i 0
  end
  st64 h 0 0x313056434553454e
  st64 h 1 rounds
  st64 h 2 nsec
  st64 h 3 nsec
  call vol_random h 32
  for i 0 n
    b = ld8 pw i
    st8 p i b
  end
  st64 pn 0 n
  call kdf rounds
  vv = static VFY
  for i 0 32
    b = ld8 vv i
    j = add i 48
    st8 h j b
  end
  mk = static MASTER
  call vol_random mk 0
  call vol_random mk 16
  kk = static KEK
  for i 0 32
    a = ld8 mk i
    b = ld8 kk i
    c = xor a b
    j = add i 80
    st8 h j c
  end
  vh = static VHDR
  for i 0 64
    x = ld64 h i
    st64 vh i x
  end
  l0 = call vol_lba 0
  rc = call blk_rw dev 1 l0 1 h
  call vol_wipe_secrets
  if ne rc 0
    ret 0
  end
  v = static VST
  st64 v 0 dev
  st64 v 2 nsec
  nb = shr nsec 3
  st64 v 3 nb
  st64 v 7 0
  st64 v 1 1
  ret 1
endfn
