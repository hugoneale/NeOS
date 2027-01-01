; The NeOS installer: disk -> GPT + GRUB (BIOS and UEFI) + FAT16 boot partition + NeOS drive (assets, Bedrock, NeSecure volume).
; Modules from the boot loader, in order: 0 GRUB boot code (512 bytes), 1 GRUB core image, 2 the signature of the kernel image
; (neos.bin.sig), 3 NeOS kernel image (neos.bin), 4 asset pack, 5 Bedrock partition, 6 GRUB for UEFI, 7 the Secure Boot certificate, 8 GRUB's state file (neos.env: which slot is the system).
; GRUB carries its configuration and NeOS's public key inside it and starts neos.bin only with that signature (docs/SECURITY.md).
; Disk layout (sectors):
;   0            protective MBR with GRUB's boot code       1 .. 33   GPT
;   34 ..        p3 "BIOS boot": GRUB core image, rest zeroed
;   2048 ..      p1 EFI system partition, FAT16 "NEOS BOOT", 32 MiB: /EFI/BOOT/BOOTX64.EFI, /boot/neos.bin, /boot/neos.bin.sig,
;                the second slot /boot/neos-b.bin and its .sig, /boot/neos.env,
;                /NEOS.CER (the certificate to enrol in the firmware for Secure Boot)
;   67584 ..     p2 NeOS drive, up to the second GPT: relative sector 0 NeSecure header, 16 assets, 32784 Bedrock,
;                32912 the 4096-sector encrypted volume (what NeBoot reads, see docs/NEBOOT.md)
;   last 33      the second GPT
const CORE_AT 34
const CORE_ROOM 2014
const P1START 2048
const P1SIZE 65536
; the size of the start partition on drives set up by a NeOS before 0.15.0
const P1OLD 32768
const DRV_SECT 37008
const MIN_SECT 131072
const M_MBR 0
const M_CORE 1
const M_SIG 2
const M_KERN 3
const M_ASSETS 4
const M_BED 5
const M_EFI 6
const M_CER 7
const M_ENV 8
static IS 256
static GPTE 16384
; IS words: 0 device, 1 sectors, 2 p1 start, 3 p1 size, 4 p2 start, 5 p2 size, 6 policy (0 never wipe, 1 after N, 2 owner-armed),
; 7 wipe count N, 8 password length, 9 error flag, 10 and 15 the disk's GUID, 11 to 14 what gpt_entry takes
; Where NeOS goes is in install/gpt.p (GP_MODE): the whole disk as laid out above, or beside what is there. Beside, the two partitions
; lie in a free space the owner chose, there is no BIOS boot partition, and sector 0 is not written: such a drive starts through UEFI.
static PWB 64
static PWC 64
static INLN 128
static ZB 8192
static SB 512
static VB 8192
static MB 512
static HB 512
static PBA 4096
static PBB 4096
static BSB 512
static FATB 16384
static ROOTB 16384
static DIRB 16384
static FP 64
; FP words: 0 signature clusters, 1 kernel clusters, 2 kernel first cluster, 3 first cluster of GRUB for UEFI, 4 of the certificate

fn p16 b:buf o:i64 v:i64 !hw
  st8 b o v
  x = shr v 8
  o1 = add o 1
  st8 b o1 x
endfn

fn p32 b:buf o:i64 v:i64 !hw
  call p16 b o v
  x = shr v 16
  o2 = add o 2
  call p16 b o2 x
endfn

fn is_get i:i64 -> i64 !hw
  s = static IS
  r = ld64 s i
  ret r
endfn

fn is_set i:i64 v:i64 !hw
  s = static IS
  st64 s i v
endfn

fn ent_word -> i64 !hw
  k = static CONS
  e = ld64 k 5
  t = rdtsc
  e = rotl e 7
  e = xor e t
  r = call hw_random
  e = xor e r
  e = mul e 0x9e3779b97f4a7c15
  st64 k 5 e
  ret e
endfn

; ---------------------------------------------------------------- disk access
fn d_write lba:i64 n:i64 w:buf -> i64 !hw
  dev = call is_get 0
  rc = call blk_rw dev 1 lba n w
  if ne rc 0
    call is_set 9 1
    call is_T_ERRW
    call cdec lba
    call cnl
  end
  ret rc
endfn

fn d_zero lba:i64 n:i64 -> i64 !hw
  z = static ZB
  done = 0
  while ult done n
    c = sub n done
    if ugt c 16
      c = 16
    end
    l = add lba done
    rc = call d_write l c z
    if ne rc 0
      ret rc
    end
    done = add done c
  end
  ret 0
endfn

fn mod_secs i:i64 -> i64 !hw
  a = call mod_start i
  e = call mod_end i
  n = sub e a
  n = add n 511
  n = shr n 9
  ret n
endfn

; write module i to lba (the last sector is padded with zeros)
fn wr_mod idx:i64 lba:i64 -> i64 !hw
  st = call mod_start idx
  en = call mod_end idx
  len = sub en st
  full = shr len 9
  rem = and len 511
  done = 0
  while ult done full
    c = sub full done
    if ugt c 256
      c = 256
    end
    a = shl done 9
    a = add a st
    nb = shl c 9
    w = phys a nb
    l = add lba done
    rc = call d_write l c w
    if ne rc 0
      ret rc
    end
    done = add done c
    call pix_did c
  end
  if ne rem 0
    t = static SB
    for i 0 64
      st64 t i 0
    end
    a = shl full 9
    a = add a st
    w = phys a rem
    for i 0 rem
      x = ld8 w i
      st8 t i x
    end
    l = add lba full
    rc = call d_write l 1 t
    if ne rc 0
      ret rc
    end
  end
  ret 0
endfn

; read module i back from lba and compare
fn ver_mod idx:i64 lba:i64 -> i64 !hw
  dev = call is_get 0
  st = call mod_start idx
  en = call mod_end idx
  len = sub en st
  v = static VB
  done = 0
  while ult done len
    left = sub len done
    c = shr left 9
    if ugt c 16
      c = 16
    end
    if eq c 0
      c = 1
    end
    l = shr done 9
    l = add l lba
    rc = call blk_rw dev 0 l c v
    if ne rc 0
      ret rc
    end
    a = add st done
    nb = shl c 9
    w = phys a nb
    cmp = nb
    if ult left nb
      cmp = left
    end
    for i 0 cmp
      x = ld8 w i
      y = ld8 v i
      if ne x y
        call is_T_ERRV
        call cdec l
        call cnl
        ret -9
      end
    end
    done = add done nb
    call pix_did c
  end
  ret 0
endfn

; ---------------------------------------------------------------- FAT16 boot partition
; 32 MiB, 8 sectors per cluster, 1 reserved sector, 2 FATs of 32 sectors, 512 root entries (32 sectors), data from sector 97.
; The start partition of a NeOS from before 0.15.0 is mended as it is: 16 MiB and 4 sectors per cluster, with the same cluster numbers

; the sectors in a cluster of the partition that is worked on (is_get 3 is its size), as a shift
fn fat_sh -> i64 !hw
  n = call is_get 3
  if eq n P1OLD
    ret 2
  end
  ret 3
endfn

fn fat_boot_sector p1:i64 volid:i64 !hw
  b = static BSB
  for i 0 64
    st64 b i 0
  end
  st8 b 0 0xeb
  st8 b 1 0x3c
  st8 b 2 0x90
  call fat_names b
  call p16 b 11 512
  sh = call fat_sh
  x = shl 1 sh
  st8 b 13 x
  call p16 b 14 1
  st8 b 16 2
  call p16 b 17 512
  ; how many sectors: 65536 is one more than the short field holds, so it stands in the long one
  if eq sh 2
    call p16 b 19 P1OLD
  end
  if ne sh 2
    call p32 b 32 P1SIZE
  end
  st8 b 21 0xf8
  call p16 b 22 32
  call p16 b 24 63
  call p16 b 26 255
  call p32 b 28 p1
  st8 b 36 0x80
  st8 b 38 0x29
  call p32 b 39 volid
  call p16 b 510 0xaa55
endfn

; directory entry e of buffer b: name words n0 (8 bytes) and na (3 bytes | attribute << 24)
fn de_put b:buf e:i64 n0:i64 na:i64 cs:i64 !hw
  clus = and cs 0xffff
  size = shr cs 16
  q = shl e 2
  st64 b q n0
  nb = shl e 5
  x = and na 0xff
  o = add nb 8
  st8 b o x
  x = shr na 8
  o = add nb 9
  st8 b o x
  x = shr na 16
  o = add nb 10
  st8 b o x
  x = shr na 24
  o = add nb 11
  st8 b o x
  h = shl e 4
  o = add h 7
  st16 b o 0x6000
  o = add h 8
  st16 b o 0x5d91
  o = add h 9
  st16 b o 0x5d91
  o = add h 11
  st16 b o 0x6000
  o = add h 12
  st16 b o 0x5d91
  o = add h 13
  st16 b o clus
  q = shl e 3
  o = add q 7
  st32 b o size
endfn

fn fat_chain first:i64 n:i64 !hw
  f = static FATB
  for k 0 n
    c = add first k
    v = add c 1
    last = sub n 1
    if eq k last
      v = 0xffff
    end
    st16 f c v
  end
endfn

; Where the files lie, in clusters (4 KiB each; 2 KiB on a drive from before 0.15.0). Fixed, so that NeOS can later write an update into the other slot without rearranging anything
; (docs/SECURITY.md): each system slot owns SLOT_CL clusters whatever the size of the file in it, and each small file one cluster.
;   6 neos.bin.sig   7 neos-b.bin.sig   8 neos.env   9 NEOS.CER   10 .. neos.bin (slot a)   3010 .. neos-b.bin (slot b)   6010 .. BOOTX64.EFI
; Both slots start out holding the same system, so a slot that is damaged later has the other one to fall back on from the first day.
const C_SIGA 6
const C_SIGB 7
const C_ENV 8
const C_CER 9
const C_KA 10
const C_KB 3010
const C_EFI 6010
const SLOT_CL 3000

; first sector of cluster c
fn fat_lba p1:i64 c:i64 -> i64 !hw
  sh = call fat_sh
  l = sub c 2
  l = shl l sh
  l = add l 97
  l = add l p1
  ret l
endfn

; lay out the file system in memory: returns 0, or 1 when the files do not fit
fn fat_build siglen:i64 kernlen:i64 efilen:i64 cerlen:i64 envlen:i64 -> i64 !hw
  f = static FATB
  r = static ROOTB
  d = static DIRB
  for i 0 2048
    st64 f i 0
    st64 r i 0
    st64 d i 0
  end
  st16 f 0 0xfff8
  st16 f 1 0xffff
  for c 2 10
    st16 f c 0xffff
  end
  sh = call fat_sh
  cb = shl 512 sh
  ec = add efilen cb
  ec = sub ec 1
  cs = add sh 9
  ec = shr ec cs
  last = add C_EFI ec
  room = shl SLOT_CL cs
  bad = 0
  if ugt last 8000
    bad = 1
  end
  if ugt kernlen room
    bad = 1
  end
  if ugt siglen 2048
    bad = 1
  end
  if ugt cerlen 2048
    bad = 1
  end
  if ugt envlen 2048
    bad = 1
  end
  if ne bad 0
    ret 1
  end
  call fat_chain C_KA SLOT_CL
  call fat_chain C_KB SLOT_CL
  call fat_chain C_EFI ec
  ; root: BOOT EFI NEOS.CER
  na = or NM_BOOT1 0x10000000
  call de_put r 0 NM_BOOT0 na 2
  na = or NM_EFI1 0x10000000
  call de_put r 1 NM_EFI0 na 4
  na = or NM_NEOSCER1 0x20000000
  cs = shl cerlen 16
  cs = or cs C_CER
  call de_put r 2 NM_NEOSCER0 na cs
  ; /BOOT: . .. GRUB NEOS.BIN neos.bin.sig NEOS-B.BIN neos-b.bin.sig NEOS.ENV (a name with two dots takes a long-name entry in front)
  na = or NM_DOT1 0x10000000
  call de_put d 0 NM_DOT0 na 2
  na = or NM_DOTDOT1 0x10000000
  call de_put d 1 NM_DOTDOT0 na 0
  na = or NM_GRUB1 0x10000000
  call de_put d 2 NM_GRUB0 na 3
  na = or NM_NEOSBIN1 0x20000000
  cs = shl kernlen 16
  cs = or cs C_KA
  call de_put d 3 NM_NEOSBIN0 na cs
  call fat_lfn_a d 128
  na = or NM_NEOSSIG1 0x20000000
  cs = shl siglen 16
  cs = or cs C_SIGA
  call de_put d 5 NM_NEOSSIG0 na cs
  na = or NM_NEOSB1 0x20000000
  cs = shl kernlen 16
  cs = or cs C_KB
  call de_put d 6 NM_NEOSB0 na cs
  call fat_lfn_b d 224
  call fat_lfn_b2 d 256
  na = or NM_NEOSBSIG1 0x20000000
  cs = shl siglen 16
  cs = or cs C_SIGB
  call de_put d 9 NM_NEOSBSIG0 na cs
  na = or NM_NEOSENV1 0x20000000
  cs = shl envlen 16
  cs = or cs C_ENV
  call de_put d 10 NM_NEOSENV0 na cs
  ; each of the four folders has a cluster of its own, of k entries
  k = shl 16 sh
  ; /BOOT/GRUB: . .. (empty: GRUB's configuration is inside GRUB)
  na = or NM_DOT1 0x10000000
  e = add k 0
  call de_put d e NM_DOT0 na 3
  na = or NM_DOTDOT1 0x10000000
  e = add k 1
  call de_put d e NM_DOTDOT0 na 2
  ; /EFI: . .. BOOT
  na = or NM_DOT1 0x10000000
  e = shl k 1
  e = add e 0
  call de_put d e NM_DOT0 na 4
  na = or NM_DOTDOT1 0x10000000
  e = shl k 1
  e = add e 1
  call de_put d e NM_DOTDOT0 na 0
  na = or NM_BOOT1 0x10000000
  e = shl k 1
  e = add e 2
  call de_put d e NM_BOOT0 na 5
  ; /EFI/BOOT: . .. BOOTX64.EFI, which is where UEFI firmware looks on a drive it does not know
  na = or NM_DOT1 0x10000000
  e = mul k 3
  e = add e 0
  call de_put d e NM_DOT0 na 5
  na = or NM_DOTDOT1 0x10000000
  e = mul k 3
  e = add e 1
  call de_put d e NM_DOTDOT0 na 4
  na = or NM_BOOTX641 0x20000000
  cs = shl efilen 16
  cs = or cs C_EFI
  e = mul k 3
  e = add e 2
  call de_put d e NM_BOOTX640 na cs
  ret 0
endfn

; the files, written (ver 0) or read back and compared (ver 1): module, cluster
fn fat_file ver:i64 p1:i64 idx:i64 c:i64 -> i64 !hw
  l = call fat_lba p1 c
  if eq ver 0
    rc = call wr_mod idx l
    ret rc
  end
  rc = call ver_mod idx l
  ret rc
endfn

fn fat_files ver:i64 p1:i64 -> i64 !hw
  rc = call fat_file ver p1 M_SIG C_SIGA
  if eq rc 0
    rc = call fat_file ver p1 M_SIG C_SIGB
  end
  if eq rc 0
    rc = call fat_file ver p1 M_ENV C_ENV
  end
  if eq rc 0
    rc = call fat_file ver p1 M_CER C_CER
  end
  if eq rc 0
    rc = call fat_file ver p1 M_KERN C_KA
  end
  if eq rc 0
    rc = call fat_file ver p1 M_KERN C_KB
  end
  if eq rc 0
    rc = call fat_file ver p1 M_EFI C_EFI
  end
  ret rc
endfn

fn fat_write p1:i64 -> i64 !hw
  bs = static BSB
  f = static FATB
  r = static ROOTB
  d = static DIRB
  l = add p1 0
  rc = call d_write l 1 bs
  if ne rc 0
    ret rc
  end
  l = add p1 1
  rc = call d_write l 32 f
  if ne rc 0
    ret rc
  end
  l = add p1 33
  rc = call d_write l 32 f
  if ne rc 0
    ret rc
  end
  l = add p1 65
  rc = call d_write l 32 r
  if ne rc 0
    ret rc
  end
  l = add p1 97
  sh = call fat_sh
  n = shl 4 sh
  rc = call d_write l n d
  if ne rc 0
    ret rc
  end
  ; the small files' clusters are zeroed first: a module ends inside its last sector, not its cluster
  l = call fat_lba p1 C_SIGA
  rc = call d_zero l n
  if ne rc 0
    ret rc
  end
  rc = call fat_files 0 p1
  ret rc
endfn

fn fat_verify p1:i64 -> i64 !hw
  rc = call fat_files 1 p1
  ret rc
endfn

; ---------------------------------------------------------------- NeSecure volume
; the content NeBoot's checks expect (tests/nesecure_ref.py volume_plain): "NEOS-VOL sector %05d  " + (sec * 31 + i) & 255
fn pat_block dst:buf bno:i64 !hw
  for k 0 8
    s = shl bno 3
    s = add s k
    s = add s 1
    base = shl k 9
    call pat_head dst base
    x = s
    for j 0 5
      pos = add base 20
      pos = sub pos j
      dd = urem x 10
      x = udiv x 10
      dd = add dd 48
      st8 dst pos dd
    end
    o = add base 21
    st8 dst o 32
    o = add base 22
    st8 dst o 32
    for i 0 489
      v = mul s 31
      v = add v i
      o = add base 23
      o = add o i
      st8 dst o v
    end
  end
endfn

fn seal -> i64 !hw
  dev = call is_get 0
  p2 = call is_get 4
  n = call is_get 8
  pol = call is_get 6
  wn = call is_get 7
  call vol_base p2
  vs = static VST
  e = call ent_word
  st64 vs 6 e
  pw = static PWB
  r = call vol_format dev pw n KDF_ROUNDS NSEC
  if eq r 0
    ret -1
  end
  h = static HB
  rc = call blk_rw dev 0 p2 1 h
  if ne rc 0
    ret rc
  end
  st64 h 16 0x3130564c4f50454e
  st64 h 17 pol
  st64 h 18 wn
  rc = call blk_rw dev 1 p2 1 h
  if ne rc 0
    ret rc
  end
  pb = static PBA
  for bno 0 512
    call pat_block pb bno
    rc = call vol_write pb bno
    if ne rc 0
      ret rc
    end
    call pix_did 1
  end
  ret 0
endfn

; unlock the new volume with the password and compare three blocks, and read the policy words back
fn vol_check -> i64 !hw
  dev = call is_get 0
  p2 = call is_get 4
  n = call is_get 8
  pol = call is_get 6
  call vol_base p2
  a = call vol_attach dev
  if eq a 0
    call is_T_E_UNL
    call cnl
    ret -1
  end
  pw = static PWB
  u = call vol_unlock pw n
  if eq u 0
    call is_T_E_UNL
    call cnl
    ret -1
  end
  h = static VHDR
  m = ld64 h 16
  q = ld64 h 17
  if ne m 0x3130564c4f50454e
    ret -2
  end
  if ne q pol
    ret -2
  end
  pb = static PBA
  pb2 = static PBB
  for t 0 3
    bno = 0
    if eq t 1
      bno = 100
    end
    if eq t 2
      bno = 511
    end
    call pat_block pb bno
    rc = call vol_read pb2 bno
    if ne rc 0
      ret rc
    end
    ok = call bufeq pb pb2 4096
    if eq ok 0
      call is_T_E_DAT
      call cnl
      ret -3
    end
  end
  ret 0
endfn

; ---------------------------------------------------------------- GPT
; the CRC-32 the GPT uses, over n bytes at a
fn crc32 a:i64 n:i64 -> i64 !hw
  b = phys a n
  c = 0xffffffff
  for i 0 n
    x = ld8 b i
    c = xor c x
    for k 0 8
      t = and c 1
      c = shr c 1
      if ne t 0
        c = xor c 0xedb88320
      end
    end
  end
  c = xor c 0xffffffff
  ret c
endfn

; one half of a random GUID (version 4): half 0 or 1
fn gpt_guid half:i64 -> i64 !hw
  e = call ent_word
  if eq half 0
    e = and e 0x0fffffffffffffff
    e = or e 0x4000000000000000
  else
    e = and e -193
    e = or e 128
  end
  ret e
endfn

; partition i: its first and last sector and its type (two words) are at IS words 11 to 14
fn gpt_entry i:i64 !hw
  call gpt_entry_n i i
endfn

; the same for line i of the table, with name nm (0 "NeOS start", 1 "NeOS", 2 "BIOS boot")
fn gpt_entry_n i:i64 nm:i64 !hw
  g = static GPTE
  o = shl i 4
  v = call is_get 13
  st64 g o v
  v = call is_get 14
  q = add o 1
  st64 g q v
  q = add o 2
  v = call gpt_guid 0
  st64 g q v
  q = add o 3
  v = call gpt_guid 1
  st64 g q v
  q = add o 4
  v = call is_get 11
  st64 g q v
  q = add o 5
  v = call is_get 12
  st64 g q v
  q = shl i 7
  q = add q 56
  call gpt_name g q nm
endfn

; the header for the table that lies at sector me, its other copy at sector alt and its entries at sector ent, in MB
fn gpt_head me:i64 alt:i64 ent:i64 !hw
  m = static MB
  g = static GPTE
  ga = addr g
  ma = addr m
  s = call is_get 1
  for i 0 64
    st64 m i 0
  end
  st64 m 0 0x5452415020494645
  st32 m 2 0x00010000
  st32 m 3 92
  st64 m 3 me
  st64 m 4 alt
  st64 m 5 34
  v = sub s 34
  st64 m 6 v
  v = call is_get 10
  st64 m 7 v
  v = call is_get 15
  st64 m 8 v
  st64 m 9 ent
  st32 m 20 128
  st32 m 21 128
  v = call crc32 ga 16384
  st32 m 22 v
  v = call crc32 ma 92
  st32 m 4 v
endfn

; write n sectors and compare them with what comes back
fn wr_ver lba:i64 n:i64 a:i64 -> i64 !hw
  nb = shl n 9
  w = phys a nb
  rc = call d_write lba n w
  if ne rc 0
    ret rc
  end
  dev = call is_get 0
  v = static VB
  va = addr v
  for i 0 n
    l = add lba i
    rc = call blk_rw dev 0 l 1 v
    if ne rc 0
      ret rc
    end
    o = shl i 9
    o = add o a
    x = phys o 512
    ok = call bufeq v x 512
    if eq ok 0
      call is_T_E_MBR
      call cnl
      ret -1
    end
  end
  ret 0
endfn

fn gpt_part i:i64 first:i64 size:i64 t0:i64 t1:i64 !hw
  call is_set 11 first
  l = add first size
  l = sub l 1
  call is_set 12 l
  call is_set 13 t0
  call is_set 14 t1
  call gpt_entry i
endfn

; the tables, the second one first and sector 0 last: an interrupted install does not start
fn gpt_write -> i64 !hw
  g = static GPTE
  ga = addr g
  m = static MB
  ma = addr m
  for i 0 2048
    st64 g i 0
  end
  a = call is_get 2
  n = call is_get 3
  call gpt_part 0 a n 0x11d2f81fc12a7328 0x3bc93ec9a0004bba
  a = call is_get 4
  n = call is_get 5
  call gpt_part 1 a n 0x697664724e654f53 0x362a9f0b1c7de1a5
  call gpt_part 2 CORE_AT CORE_ROOM 0x6e6f644921686148 0x4946456465654e74
  x = call gpt_guid 0
  call is_set 10 x
  x = call gpt_guid 1
  call is_set 15 x
  s = call is_get 1
  last = sub s 1
  e2 = sub s 33
  call gpt_head last 1 e2
  rc = call wr_ver e2 32 ga
  if eq rc 0
    rc = call wr_ver last 1 ma
  end
  if eq rc 0
    rc = call wr_ver 2 32 ga
  end
  if eq rc 0
    call gpt_head 1 last 2
    rc = call wr_ver 1 1 ma
  end
  if ne rc 0
    ret rc
  end
  ; the protective MBR: GRUB's boot code, and one entry over the whole disk that tells old tools to keep off
  st = call mod_start M_MBR
  w = phys st 512
  for i 0 64
    x = ld64 w i
    st64 m i x
  end
  for i 440 510
    st8 m i 0
  end
  s = sub s 1
  if ugt s 0xffffffff
    s = 0xffffffff
  end
  st8 m 448 2
  st8 m 450 0xee
  st8 m 451 0xff
  st8 m 452 0xff
  st8 m 453 0xff
  call p32 m 454 1
  call p32 m 458 s
  call p16 m 510 0xaa55
  rc = call wr_ver 0 1 ma
  ret rc
endfn

; ---------------------------------------------------------------- the steps
fn step n:i64 !hw
  call is_T_STEPN
  call cdec n
  call cputc 58
  call cputc 32
endfn

fn step_done rc:i64 -> i64 !hw
  if eq rc 0
    call is_T_OK
    call cnl
    ret 0
  end
  call is_T_FAILED
  call cnl
  ret 1
endfn

; ---------------------------------------------------------------- putting NeOS back on a drive that has it, files kept
; 1 when the slots of the NeOS on this disk are too small for the system this disc brings
fn too_old -> i64 !hw
  n = call is_get 3
  if ne n P1OLD
    ret 0
  end
  b = call mod_end M_KERN
  a = call mod_start M_KERN
  n = sub b a
  m = shl SLOT_CL 11
  if ugt n m
    ret 1
  end
  ret 0
endfn

; 1 when the chosen disk is one this installer made: the two partitions where it puts them, and a NeSecure header at the start of the second.
; The start partition may have the size it had before 0.15.0: how large it is goes into GP_NEP1N
fn has_neos -> i64 !hw
  m = call gp_get GP_MODE
  if eq m 2
    ret 1
  end
  dev = call is_get 0
  v = static VB
  rc = call blk_rw dev 0 1 2 v
  if ne rc 0
    ret 0
  end
  x = ld64 v 0
  if ne x 0x5452415020494645
    ret 0
  end
  ; entries of 128 bytes from sector 2: the first sector of each is at byte 32
  x = ld64 v 68
  if ne x P1START
    ret 0
  end
  p2 = ld64 v 84
  ps = sub p2 P1START
  if ne ps P1SIZE
    if ne ps P1OLD
      ret 0
    end
  end
  call gp_set GP_NEP1N ps
  rc = call blk_rw dev 0 p2 1 v
  if ne rc 0
    ret 0
  end
  x = ld64 v 0
  if ne x 0x313056434553454e
    ret 0
  end
  ret 1
endfn

; GRUB's code at the start of the disk, with the partition entries of sector 0 left as they are
fn mbr_code -> i64 !hw
  dev = call is_get 0
  m = static MB
  rc = call blk_rw dev 0 0 1 m
  if ne rc 0
    ret rc
  end
  st = call mod_start M_MBR
  w = phys st 512
  for i 0 440
    x = ld8 w i
    st8 m i x
  end
  rc = call d_write 0 1 m
  ret rc
endfn

; The system is written again: boot loader, boot partition with both slots, assets and Bedrock. The partition table, the NeSecure header
; and the sealed volume are not written to: the password, the account and every file stay.
fn do_repair -> i64 !hw
  p2 = call is_get 4
  p1 = call is_get 2
  call cnl
  ; a drive set up by a NeOS before 0.15.0 has slots of 6,144,000 bytes. A system larger than that is not put on it, and nothing is written
  old = call too_old
  if ne old 0
    call is_T_E_OLD
    call cnl
    call is_T_E_OLD2
    call cnl
    ret 1
  end
  call pix_step 2
  call is_T_S2
  bes = call gp_get GP_MODE
  rc = 0
  if eq bes 0
    rc = call wr_mod M_CORE CORE_AT
    if eq rc 0
      rc = call mbr_code
    end
  end
  r = call step_done rc
  if ne r 0
    ret 1
  end
  call pix_step 3
  call is_T_S3
  cl = call mod_end M_SIG
  c0 = call mod_start M_SIG
  cl = sub cl c0
  kl = call mod_end M_KERN
  k0 = call mod_start M_KERN
  kl = sub kl k0
  el = call mod_end M_EFI
  e0 = call mod_start M_EFI
  el = sub el e0
  xl = call mod_end M_CER
  x0 = call mod_start M_CER
  xl = sub xl x0
  vl = call mod_end M_ENV
  v0 = call mod_start M_ENV
  vl = sub vl v0
  vid = call ent_word
  vid = and vid 0xffffffff
  call fat_boot_sector p1 vid
  rc = call fat_build cl kl el xl vl
  if ne rc 0
    call is_T_E_PAY
    call cnl
  end
  r = call step_done rc
  if ne r 0
    ret 1
  end
  call pix_step 4
  call is_T_S4
  rc = call fat_write p1
  r = call step_done rc
  if ne r 0
    ret 1
  end
  call pix_step 5
  call is_T_S5
  l = add p2 16
  rc = call wr_mod M_ASSETS l
  if eq rc 0
    l = add p2 32784
    rc = call wr_mod M_BED l
  end
  r = call step_done rc
  if ne r 0
    ret 1
  end
  call pix_step 7
  call is_T_S7
  rc = call fat_verify p1
  if eq rc 0
    if eq bes 0
      rc = call ver_mod M_CORE CORE_AT
    end
  end
  if eq rc 0
    l = add p2 16
    rc = call ver_mod M_ASSETS l
  end
  if eq rc 0
    l = add p2 32784
    rc = call ver_mod M_BED l
  end
  r = call step_done rc
  if ne r 0
    ret 1
  end
  ret 0
endfn

fn do_install -> i64 !hw
  sectors = call is_get 1
  p2 = call is_get 4
  p1 = call is_get 2
  call cnl
  call pix_step 1
  call is_T_S1
  ; beside another system only NeOS's own space is cleared: the start of the disk and its end belong to the table that is kept
  bes = call gp_get GP_MODE
  rc = 0
  if eq bes 0
    rc = call d_zero 1 2047
    if eq rc 0
      z = sub sectors 64
      rc = call d_zero z 64
    end
  end
  if eq rc 0
    rc = call d_zero p2 DRV_SECT
  end
  r = call step_done rc
  if ne r 0
    ret 1
  end
  call pix_step 2
  call is_T_S2
  rc = 0
  if eq bes 0
    rc = call wr_mod M_CORE CORE_AT
  end
  r = call step_done rc
  if ne r 0
    ret 1
  end
  call pix_step 3
  call is_T_S3
  cl = call mod_end M_SIG
  c0 = call mod_start M_SIG
  cl = sub cl c0
  kl = call mod_end M_KERN
  k0 = call mod_start M_KERN
  kl = sub kl k0
  el = call mod_end M_EFI
  e0 = call mod_start M_EFI
  el = sub el e0
  vid = call ent_word
  vid = and vid 0xffffffff
  call fat_boot_sector p1 vid
  xl = call mod_end M_CER
  x0 = call mod_start M_CER
  xl = sub xl x0
  vl = call mod_end M_ENV
  v0 = call mod_start M_ENV
  vl = sub vl v0
  rc = call fat_build cl kl el xl vl
  if ne rc 0
    call is_T_E_PAY
    call cnl
  end
  r = call step_done rc
  if ne r 0
    ret 1
  end
  call pix_step 4
  call is_T_S4
  rc = call fat_write p1
  r = call step_done rc
  if ne r 0
    ret 1
  end
  call pix_step 5
  call is_T_S5
  l = add p2 16
  rc = call wr_mod M_ASSETS l
  if eq rc 0
    l = add p2 32784
    rc = call wr_mod M_BED l
  end
  r = call step_done rc
  if ne r 0
    ret 1
  end
  call pix_step 6
  call is_T_S6
  rc = call seal
  r = call step_done rc
  if ne r 0
    ret 1
  end
  call pix_step 7
  call is_T_S7
  rc = call fat_verify p1
  if eq rc 0
    if eq bes 0
      rc = call ver_mod M_CORE CORE_AT
    end
  end
  if eq rc 0
    l = add p2 16
    rc = call ver_mod M_ASSETS l
  end
  if eq rc 0
    l = add p2 32784
    rc = call ver_mod M_BED l
  end
  if eq rc 0
    rc = call vol_check
  end
  r = call step_done rc
  if ne r 0
    ret 1
  end
  call pix_step 8
  call is_T_S8
  if eq bes 0
    rc = call gpt_write
  else
    n = call is_get 5
    rc = call gp_apply sectors p1 n
  end
  r = call step_done rc
  if ne r 0
    ret 1
  end
  ret 0
endfn
