; WS3: the NeSecure volume on a block device. Same on-disk format NeBoot writes (see boot/crypto.p): header in sector 0
; (magic NESECV01, KDF rounds, sector count, salt, verifier, wrapped master key); volume sector s (1-based) lives at LBA
; VOL_LBA + s - 1 and is XORed with ChaCha20 keyed by the master key, nonce (s, 0). The kernel unlocks it with the same
; KDF, so a drive sealed by NeBoot opens here and the other way round.
; The file system sees 4096-byte blocks: block b is volume sectors 8b+1 .. 8b+8.
static VHDR 512
static VBUF 4096
static VSEC 512
static VST 64
static VBASE 8
; VBASE word 0: first sector of the drive image on the device (0 for a whole drive; the installer sets the NeOS partition's start)
fn vol_base b:i64 !hw
  v = static VBASE
  st64 v 0 b
endfn

fn vol_lba l:i64 -> i64 !hw
  v = static VBASE
  b = ld64 v 0
  r = add b l
  ret r
endfn
; VST words: 0 device, 1 unlocked, 2 volume sectors, 3 blocks, 4 reads, 5 writes, 6 entropy counter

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
  ret 1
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

; 16 bytes of randomness into out at off: TSC and the tick counter hashed with SHA-256.
; (A hardware RNG driver is a WS3 item; until then the entropy is timing only, which the roadmap lists as a risk.)
fn vol_random out:buf off:i64 !hw
  m = static SHM
  v = static VST
  c = ld64 v 6
  for i 0 6
    e = rdtsc
    c = add c 1
    e = xor e c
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
  st64 v 1 1
  ret 1
endfn
