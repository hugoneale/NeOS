; pkg/usbdrive/a_fat.p: reading a FAT12, FAT16, FAT32 or exFAT volume, and nothing else: it never writes.
; What is on a stick is a stranger's data. This code runs in the app's own process (ring 3), every number it takes from the drive
; is checked against what the drive can hold before it is used, every chain of clusters has a longest length, and a volume that
; does not add up is not opened. A mistake here ends this process and nothing else (P-Type checks every access).
; The drive is reached through one function that another file brings: stk_io(lba, n, dst) reads n sectors of 512 bytes (1 to 8)
; and answers 1, or 0 when it could not. pkg/usbdrive/b_io.p asks the desktop; tests/stick_host.p reads an image file.
;
; STK_V, the volume: 0 kind (0 none, 1 FAT12, 2 FAT16, 3 FAT32, 4 exFAT), 1 its first sector on the drive, 2 unused,
;   3 sectors in a cluster, 4 where the table of clusters (the FAT) starts, 5 its sectors, 6 where cluster 2 starts,
;   7 clusters, 8 the root folder's cluster (FAT32, exFAT), 9 the root folder's first sector (FAT12, FAT16), 10 its sectors,
;   11 sectors of the drive. All in sectors of 512 bytes counted from the start of the drive.
const STK_F12 1
const STK_F16 2
const STK_F32 3
const STK_EXF 4
const STK_MAXE 1024       ; entries of one folder that are listed
const STK_EW 16           ; words in an entry
const STK_NAME 80         ; bytes of a name that are kept
const STK_DIRSEC 4096     ; a folder is read up to 2 MiB: 65,536 slots
; an entry: 0 kind (1 file, 2 folder), 1 bytes, 2 first cluster, 3 bit 0: its clusters follow each other without the table
;   (exFAT), 4 bytes that were really written (exFAT; the rest reads as zeros), 5 length of the name, from byte 48 the name
const STK_K 0
const STK_SIZE 1
const STK_CLUS 2
const STK_FLAGS 3
const STK_VALID 4
const STK_NLEN 5
static STK_V 128
static STK_ST 192
static STK_B 512
static STK_PT 64
static STK_F 4096
static STK_FC 16
static STK_E 131072
static STK_EN 16
static STK_L 528
static STK_LS 32
static STK_X 640
static STK_XS 16

fn stk_v k:i64 -> i64
  v = static STK_V
  ret v.u64[k]
endfn

fn stk_vset k:i64 x:i64
  v = static STK_V
  v.u64[k] = x
endfn

fn stk_le16 b:buf o:i64 -> i64
  ret b[o] | (b[o + 1] << 8)
endfn

fn stk_le32 b:buf o:i64 -> i64
  ret b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24)
endfn

fn stk_le64 b:buf o:i64 -> i64
  ret stk_le32(b, o) | (stk_le32(b, o + 4) << 32)
endfn

; 0 to 7 when x is 1, 2, 4 ... 128, otherwise -1
fn stk_log2 x:i64 -> i64
  for i 0 8
    if x == (1 << i)
      ret i
    end
  end
  ret -1
endfn

; ---------------------------------------------------------------- opening a volume
; a FAT boot sector is in STK_B and was read from sector base. The kind, or 0
fn stk_try_fat base:i64 -> i64
  b = static STK_B
  total = stk_v(11)
  j = b[0]
  if j != 0xeb
    if j != 0xe9
      ret 0
    end
  end
  if b[21] < 0xf0
    ret 0
  end
  ssh = stk_log2(stk_le16(b, 11) >> 9)
  if ssh < 0
    ret 0
  end
  if ssh > 3
    ret 0
  end
  if stk_le16(b, 11) != (512 << ssh)
    ret 0
  end
  spc = b[13]
  if stk_log2(spc) < 0
    ret 0
  end
  rsvd = stk_le16(b, 14)
  nf = b[16]
  if rsvd == 0
    ret 0
  end
  if nf == 0
    ret 0
  end
  if nf > 4
    ret 0
  end
  rootent = stk_le16(b, 17)
  tot = stk_le16(b, 19)
  if tot == 0
    tot = stk_le32(b, 32)
  end
  fatsz = stk_le16(b, 22)
  if fatsz == 0
    fatsz = stk_le32(b, 36)
  end
  if fatsz == 0
    ret 0
  end
  bps = 512 << ssh
  rootsec = (rootent * 32 + bps - 1) / bps
  first = rsvd + nf * fatsz + rootsec
  if first u>= tot
    ret 0
  end
  if base + (tot << ssh) u> total
    ret 0
  end
  nclus = (tot - first) / spc
  if nclus == 0
    ret 0
  end
  ; FAT32 is the one without a root folder of fixed size; of the other two, the number of clusters says which
  kind = STK_F32
  need = (nclus + 2) * 4
  if rootsec != 0
    kind = STK_F16
    need = (nclus + 2) * 2
    if nclus < 4085
      kind = STK_F12
      need = ((nclus + 2) * 3 + 1) / 2
    end
    if nclus >= 65525
      ret 0
    end
  end
  if kind == STK_F32
    if stk_le16(b, 22) != 0
      ret 0
    end
  end
  if fatsz * bps u< need
    ret 0
  end
  root = 0
  if kind == STK_F32
    root = stk_le32(b, 44)
    if root < 2
      ret 0
    end
    if root u>= nclus + 2
      ret 0
    end
  end
  stk_vset(1, base)
  stk_vset(3, spc << ssh)
  stk_vset(4, base + (rsvd << ssh))
  stk_vset(5, fatsz << ssh)
  stk_vset(6, base + (first << ssh))
  stk_vset(7, nclus)
  stk_vset(8, root)
  stk_vset(9, base + ((rsvd + nf * fatsz) << ssh))
  stk_vset(10, rootsec << ssh)
  stk_vset(0, kind)
  ret kind
endfn

; an exFAT boot sector is in STK_B
fn stk_try_exfat base:i64 -> i64
  b = static STK_B
  total = stk_v(11)
  vlen = stk_le64(b, 72)
  fatoff = stk_le32(b, 80)
  fatlen = stk_le32(b, 84)
  heap = stk_le32(b, 88)
  nclus = stk_le32(b, 92)
  root = stk_le32(b, 96)
  bsh = b[108]
  csh = b[109]
  nf = b[110]
  if bsh < 9
    ret 0
  end
  if bsh > 12
    ret 0
  end
  if bsh + csh > 25
    ret 0
  end
  ssh = bsh - 9
  ; the volume lies on the drive (vlen is checked alone first: shifted it could wrap)
  if vlen u> total
    ret 0
  end
  if base + (vlen << ssh) u> total
    ret 0
  end
  if nf == 0
    ret 0
  end
  if nf > 2
    ret 0
  end
  if fatoff < 24
    ret 0
  end
  if fatlen == 0
    ret 0
  end
  if fatoff + fatlen * nf u> heap
    ret 0
  end
  if heap u>= vlen
    ret 0
  end
  if nclus == 0
    ret 0
  end
  if nclus u> ((vlen - heap) >> csh)
    ret 0
  end
  if (fatlen << bsh) u< (nclus + 2) * 4
    ret 0
  end
  if root < 2
    ret 0
  end
  if root u>= nclus + 2
    ret 0
  end
  ; the second table is the one in use when the volume says so
  if nf == 2
    if (b[106] & 1) != 0
      fatoff += fatlen
    end
  end
  stk_vset(1, base)
  stk_vset(3, 1 << (csh + ssh))
  stk_vset(4, base + (fatoff << ssh))
  stk_vset(5, fatlen << ssh)
  stk_vset(6, base + (heap << ssh))
  stk_vset(7, nclus)
  stk_vset(8, root)
  stk_vset(9, 0)
  stk_vset(10, 0)
  stk_vset(0, STK_EXF)
  ret STK_EXF
endfn

; is there a volume NeOS reads at sector base? Its kind, or 0
fn stk_try base:i64 -> i64
  b = static STK_B
  if base u>= stk_v(11)
    ret 0
  end
  if stk_io(base, 1, b) == 0
    ret 0
  end
  if b[510] != 0x55
    ret 0
  end
  if b[511] != 0xaa
    ret 0
  end
  if stk_le64(b, 3) == 0x2020205441465845
    ret stk_try_exfat(base)
  end
  ret stk_try_fat(base)
endfn

; the partitions of a GUID table, 128 at most: the first that holds a volume NeOS reads
fn stk_try_gpt -> i64
  b = static STK_B
  total = stk_v(11)
  if stk_io(1, 1, b) == 0
    ret 0
  end
  if stk_le64(b, 0) != 0x5452415020494645
    ret 0
  end
  at = stk_le64(b, 72)
  cnt = stk_le32(b, 80)
  esz = stk_le32(b, 84)
  if esz < 128
    ret 0
  end
  if esz > 512
    ret 0
  end
  if 512 % esz != 0
    ret 0
  end
  if cnt > 128
    cnt = 128
  end
  if at u>= total
    ret 0
  end
  for i 0 cnt
    sec = at + (i * esz) / 512
    off = (i * esz) % 512
    if sec u>= total
      ret 0
    end
    if stk_io(sec, 1, b) == 0
      ret 0
    end
    used = stk_le64(b, off) | stk_le64(b, off + 8)
    first = stk_le64(b, off + 32)
    if used != 0
      if first != 0
        k = stk_try(first)
        if k != 0
          ret k
        end
      end
    end
  end
  ret 0
endfn

; look at a drive of total sectors: the kind of the first volume NeOS reads, or 0. The whole drive may be one volume, or it has
; a partition table (the old kind with four places, or a GUID table)
fn stk_mount total:i64 -> i64
  v = static STK_V
  for i 0 16
    v.u64[i] = 0
  end
  f = static STK_FC
  f.u64[0] = 0
  en = static STK_EN
  en.u64[0] = 0
  en.u64[1] = 0
  stk_vset(11, total)
  k = stk_try(0)
  if k != 0
    ret k
  end
  b = static STK_B
  pt = static STK_PT
  if stk_io(0, 1, b) == 0
    ret 0
  end
  if stk_le16(b, 510) != 0xaa55
    ret 0
  end
  for i 0 64
    pt[i] = b[446 + i]
  end
  gpt = 0
  for p 0 4
    ty = pt[p * 16 + 4]
    lba = stk_le32(pt, p * 16 + 8)
    if ty == 0xee
      gpt = 1
    else
      if ty != 0
        if lba != 0
          k = stk_try(lba)
          if k != 0
            ret k
          end
        end
      end
    end
  end
  if gpt != 0
    ret stk_try_gpt()
  end
  ret 0
endfn

; ---------------------------------------------------------------- the table of clusters
; byte off of the table, or -1. Eight sectors of it are kept
fn stk_fat_byte off:i64 -> i64
  f = static STK_F
  c = static STK_FC
  sec = off >> 9
  n = stk_v(5)
  if sec u>= n
    ret -1
  end
  w = sec & (0 - 8)
  if c.u64[0] != w + 1
    cnt = n - w
    if cnt > 8
      cnt = 8
    end
    c.u64[0] = 0
    if stk_io(stk_v(4) + w, cnt, f) == 0
      ret -1
    end
    c.u64[0] = w + 1
  end
  ret f[off - (w << 9)]
endfn

fn stk_fat_n off:i64 bytes:i64 -> i64
  v = 0
  for i 0 bytes
    x = stk_fat_byte(off + i)
    if x < 0
      ret -1
    end
    v = v | (x << (i * 8))
  end
  ret v
endfn

; the cluster after c: 0 when c is the last one, -1 when the table cannot be read or names a cluster that is not there
fn stk_next c:i64 -> i64
  kind = stk_v(0)
  nclus = stk_v(7)
  if c < 2
    ret -1
  end
  if c u>= nclus + 2
    ret -1
  end
  v = 0
  last = 0
  if kind == STK_F12
    v = stk_fat_n(c + c / 2, 2)
    if v < 0
      ret -1
    end
    if (c & 1) != 0
      v = v >> 4
    else
      v = v & 0xfff
    end
    last = 0xff8
  end
  if kind == STK_F16
    v = stk_fat_n(c * 2, 2)
    last = 0xfff8
  end
  if kind == STK_F32
    v = stk_fat_n(c * 4, 4)
    if v >= 0
      v = v & 0x0fffffff
    end
    last = 0x0ffffff8
  end
  if kind == STK_EXF
    v = stk_fat_n(c * 4, 4)
    last = 0xffffffff
  end
  if v < 0
    ret -1
  end
  if v u>= last
    ret 0
  end
  if v < 2
    ret -1
  end
  if v u>= nclus + 2
    ret -1
  end
  ret v
endfn

; ---------------------------------------------------------------- a run of sectors: a file's or a folder's
; STK_ST, three of them (0 the folder being listed, 1 the file being copied, 2 the file being shown), 8 words each:
;   0 how (0 by the table, 1 clusters one after the other, 2 a fixed place: the root folder of FAT12 and FAT16),
;   1 the cluster, 2 sectors into it (how 2: the sector itself), 3 sectors left, 4 clusters it may still walk,
;   5 how it stands (0 good, 1 its clusters have ended, 2 it is damaged)
fn stk_s s:i64 k:i64 -> i64
  t = static STK_ST
  ret t.u64[s * 8 + k]
endfn

fn stk_sset s:i64 k:i64 x:i64
  t = static STK_ST
  t.u64[s * 8 + k] = x
endfn

fn stk_s_open s:i64 how:i64 clus:i64 sectors:i64
  stk_sset(s, 0, how)
  stk_sset(s, 1, clus)
  stk_sset(s, 2, 0)
  stk_sset(s, 3, sectors)
  stk_sset(s, 4, stk_v(7) + 1)
  stk_sset(s, 5, 0)
  if how == 2
    stk_sset(s, 2, clus)
    ret
  end
  if sectors == 0
    ret
  end
  if clus < 2
    stk_sset(s, 5, 2)
  end
  if clus u>= stk_v(7) + 2
    stk_sset(s, 5, 2)
  end
endfn

; the root folder
fn stk_s_root s:i64
  kind = stk_v(0)
  if kind == STK_F12
    stk_s_open(s, 2, stk_v(9), stk_v(10))
    ret
  end
  if kind == STK_F16
    stk_s_open(s, 2, stk_v(9), stk_v(10))
    ret
  end
  stk_s_open(s, 0, stk_v(8), STK_DIRSEC)
endfn

; where the run stands on the drive, or -1 when it has ended or is damaged
fn stk_s_lba s:i64 -> i64
  if stk_s(s, 5) != 0
    ret -1
  end
  if stk_s(s, 0) == 2
    ret stk_s(s, 2)
  end
  ret stk_v(6) + (stk_s(s, 1) - 2) * stk_v(3) + stk_s(s, 2)
endfn

; move on by take sectors, which do not pass the end of the cluster
fn stk_s_adv s:i64 take:i64
  how = stk_s(s, 0)
  o = stk_s(s, 2) + take
  stk_sset(s, 2, o)
  if how == 2
    ret
  end
  if o u< stk_v(3)
    ret
  end
  stk_sset(s, 2, 0)
  left = stk_s(s, 4) - 1
  stk_sset(s, 4, left)
  if left == 0
    ; more clusters than the volume has: the chain runs in a circle
    stk_sset(s, 5, 2)
    ret
  end
  c = stk_s(s, 1)
  if how == 1
    c += 1
    if c u>= stk_v(7) + 2
      stk_sset(s, 5, 1)
      ret
    end
    stk_sset(s, 1, c)
    ret
  end
  n = stk_next(c)
  if n == 0
    stk_sset(s, 5, 1)
    ret
  end
  if n < 0
    stk_sset(s, 5, 2)
    ret
  end
  stk_sset(s, 1, n)
endfn

; read up to nsec sectors (1 to 8) of the run into dst: how many were read (fewer when the next ones lie elsewhere on the
; drive), 0 at its end, -1 when it is damaged or the drive could not be read
fn stk_s_read s:i64 nsec:i64 dst:buf -> i64
  left = stk_s(s, 3)
  if nsec > left
    nsec = left
  end
  if nsec > 8
    nsec = 8
  end
  at = 0 - 1
  k = 0
  while k < nsec
    cur = stk_s_lba(s)
    if cur < 0
      break
    end
    if at < 0
      at = cur
    end
    if cur != at + k
      break
    end
    avail = nsec - k
    if stk_s(s, 0) != 2
      room = stk_v(3) - stk_s(s, 2)
      if room < avail
        avail = room
      end
    end
    stk_s_adv(s, avail)
    k += avail
  end
  if k == 0
    if nsec == 0
      ret 0
    end
    if stk_s(s, 5) == 1
      ret 0
    end
    ret -1
  end
  if at + k u> stk_v(11)
    stk_sset(s, 5, 2)
    ret -1
  end
  if stk_io(at, k, dst) == 0
    stk_sset(s, 5, 2)
    ret -1
  end
  stk_sset(s, 3, left - k)
  ret k
endfn

; ---------------------------------------------------------------- the list of a folder
fn stk_count -> i64
  en = static STK_EN
  ret en.u64[0]
endfn

; 1 when the folder holds more than is listed
fn stk_more -> i64
  en = static STK_EN
  ret en.u64[1]
endfn

fn stk_e i:i64 k:i64 -> i64
  e = static STK_E
  ret e.u64[i * STK_EW + k]
endfn

; the name of entry i into dst (at least STK_NAME bytes); its length
fn stk_ename i:i64 dst:buf -> i64
  e = static STK_E
  n = e.u64[i * STK_EW + STK_NLEN]
  if n > STK_NAME
    n = STK_NAME
  end
  for k 0 n
    dst[k] = e[i * 128 + 48 + k]
  end
  ret n
endfn

; one more byte of the name of entry i; 0 when it is full
fn stk_nput i:i64 c:i64 -> i64
  e = static STK_E
  n = e.u64[i * STK_EW + STK_NLEN]
  if n >= STK_NAME
    ret 0
  end
  e[i * 128 + 48 + n] = c
  e.u64[i * STK_EW + STK_NLEN] = n + 1
  ret 1
endfn

; one character of a name, as UTF-8, whole or not at all
fn stk_nchar i:i64 u:i64
  e = static STK_E
  n = e.u64[i * STK_EW + STK_NLEN]
  if u < 0x80
    if n + 1 <= STK_NAME
      x = stk_nput(i, u)
    end
    ret
  end
  if u < 0x800
    if n + 2 <= STK_NAME
      x = stk_nput(i, 0xc0 | (u >> 6))
      x = stk_nput(i, 0x80 | (u & 63))
    end
    ret
  end
  if u < 0x10000
    if n + 3 <= STK_NAME
      x = stk_nput(i, 0xe0 | (u >> 12))
      x = stk_nput(i, 0x80 | ((u >> 6) & 63))
      x = stk_nput(i, 0x80 | (u & 63))
    end
    ret
  end
  if n + 4 <= STK_NAME
    x = stk_nput(i, 0xf0 | (u >> 18))
    x = stk_nput(i, 0x80 | ((u >> 12) & 63))
    x = stk_nput(i, 0x80 | ((u >> 6) & 63))
    x = stk_nput(i, 0x80 | (u & 63))
  end
endfn

; cnt units of UTF-16 from STK_L become the name of entry i; a 0 ends it, half a pair becomes a question mark
fn stk_nutf16 i:i64 cnt:i64
  l = static STK_L
  k = 0
  while k < cnt
    u = l.u16[k]
    k += 1
    if u == 0
      break
    end
    if u >= 0xd800
      if u < 0xdc00
        lo = 0
        if k < cnt
          lo = l.u16[k]
        end
        if lo >= 0xdc00
          if lo < 0xe000
            u = 0x10000 + ((u - 0xd800) << 10) + (lo - 0xdc00)
            k += 1
          end
        end
        if u < 0x10000
          u = 63
        end
      else
        if u < 0xe000
          u = 63
        end
      end
    end
    if u < 32
      u = 63
    end
    stk_nchar(i, u)
  end
endfn

; a new entry at the end of the list, empty; its number, or -1 when the list is full
fn stk_enew -> i64
  en = static STK_EN
  e = static STK_E
  n = en.u64[0]
  if n >= STK_MAXE
    en.u64[1] = 1
    ret -1
  end
  for k 0 STK_EW
    e.u64[n * STK_EW + k] = 0
  end
  en.u64[0] = n + 1
  ret n
endfn

; take the newest entry back
fn stk_edrop
  en = static STK_EN
  n = en.u64[0]
  if n > 0
    en.u64[0] = n - 1
  end
endfn

fn stk_eset i:i64 k:i64 x:i64
  e = static STK_E
  e.u64[i * STK_EW + k] = x
endfn

; the long name is forgotten
fn stk_lfn_reset
  s = static STK_LS
  s.u64[0] = 0
  s.u64[1] = 0
  s.u64[2] = 0
  s.u64[3] = 0
endfn

; one slot of a long name is at off in STK_B. They come last part first, each with the number of its part
fn stk_lfn_take off:i64
  b = static STK_B
  l = static STK_L
  s = static STK_LS
  seq = b[off]
  part = seq & 0x3f
  sum = b[off + 13]
  if (seq & 0x40) != 0
    stk_lfn_reset()
    if part == 0
      ret
    end
    if part > 20
      ret
    end
    s.u64[0] = part
    s.u64[1] = sum
    s.u64[2] = part
    s.u64[3] = 1
    for k 0 264
      l.u16[k] = 0
    end
  end
  if s.u64[3] == 0
    ret
  end
  if part != s.u64[0]
    stk_lfn_reset()
    ret
  end
  if sum != s.u64[1]
    stk_lfn_reset()
    ret
  end
  at = (part - 1) * 13
  for k 0 5
    l.u16[at + k] = stk_le16(b, off + 1 + k * 2)
  end
  for k 0 6
    l.u16[at + 5 + k] = stk_le16(b, off + 14 + k * 2)
  end
  for k 0 2
    l.u16[at + 11 + k] = stk_le16(b, off + 28 + k * 2)
  end
  s.u64[0] = part - 1
endfn

; does the long name that was gathered belong to the short name at off in STK_B?
fn stk_lfn_fits off:i64 -> i64
  b = static STK_B
  s = static STK_LS
  if s.u64[3] == 0
    ret 0
  end
  if s.u64[0] != 0
    ret 0
  end
  sum = 0
  for k 0 11
    sum = (((sum & 1) << 7) + (sum >> 1) + b[off + k]) & 0xff
  end
  if sum != s.u64[1]
    ret 0
  end
  ret 1
endfn

; the 8.3 name at off in STK_B becomes the name of entry i
fn stk_short i:i64 off:i64
  b = static STK_B
  low = b[off + 12]
  n = 8
  while n > 0
    if b[off + n - 1] != 32
      break
    end
    n -= 1
  end
  for k 0 n
    c = b[off + k]
    if k == 0
      if c == 5
        c = 0xe5
      end
    end
    if (low & 8) != 0
      if c >= 65
        if c <= 90
          c += 32
        end
      end
    end
    if c < 32
      c = 63
    end
    if c >= 127
      c = 95
    end
    x = stk_nput(i, c)
  end
  n = 3
  while n > 0
    if b[off + 8 + n - 1] != 32
      break
    end
    n -= 1
  end
  if n > 0
    x = stk_nput(i, 46)
  end
  for k 0 n
    c = b[off + 8 + k]
    if (low & 16) != 0
      if c >= 65
        if c <= 90
          c += 32
        end
      end
    end
    if c < 32
      c = 63
    end
    if c >= 127
      c = 95
    end
    x = stk_nput(i, c)
  end
endfn

; one slot of a FAT folder at off in STK_B: 0 the folder ends here, 1 go on
fn stk_fat_slot off:i64 -> i64
  b = static STK_B
  l = static STK_LS
  c0 = b[off]
  if c0 == 0
    ret 0
  end
  attr = b[off + 11]
  if c0 == 0xe5
    stk_lfn_reset()
    ret 1
  end
  if (attr & 0x3f) == 0x0f
    stk_lfn_take(off)
    ret 1
  end
  ; the volume's own name, hidden things, and the folder's entries for itself and the one above
  skip = attr & 0x0a
  if c0 == 0x2e
    skip = 1
  end
  if skip != 0
    stk_lfn_reset()
    ret 1
  end
  i = stk_enew()
  if i < 0
    ret 0
  end
  if stk_lfn_fits(off) != 0
    stk_nutf16(i, l.u64[2] * 13)
  end
  if stk_e(i, STK_NLEN) == 0
    stk_short(i, off)
  end
  stk_lfn_reset()
  clus = stk_le16(b, off + 26)
  if stk_v(0) == STK_F32
    clus = clus | (stk_le16(b, off + 20) << 16)
  end
  size = stk_le32(b, off + 28)
  kind = 1
  if (attr & 0x10) != 0
    kind = 2
    size = 0
  end
  stk_eset(i, STK_K, kind)
  stk_eset(i, STK_SIZE, size)
  stk_eset(i, STK_VALID, size)
  stk_eset(i, STK_CLUS, clus)
  if stk_e(i, STK_NLEN) == 0
    stk_edrop()
  end
  ret 1
endfn

; a whole set of exFAT slots is in STK_X, n of them: the entry it describes, when it adds up
fn stk_x_set n:i64
  x = static STK_X
  l = static STK_L
  sum = 0
  nb = n * 32
  for k 0 nb
    inc = 1
    if k == 2
      inc = 0
    end
    if k == 3
      inc = 0
    end
    if inc != 0
      sum = (((sum & 1) << 15) + (sum >> 1) + x[k]) & 0xffff
    end
  end
  if sum != stk_le16(x, 2)
    ret
  end
  if x[32] != 0xc0
    ret
  end
  attr = stk_le16(x, 4)
  if (attr & 2) != 0
    ret
  end
  nl = x[35]
  if nl == 0
    ret
  end
  if (nl + 14) / 15 > n - 2
    ret
  end
  for k 0 nl
    sl = 2 + k / 15
    if x[sl * 32] != 0xc1
      ret
    end
    l.u16[k] = stk_le16(x, sl * 32 + 2 + (k % 15) * 2)
  end
  i = stk_enew()
  if i < 0
    ret
  end
  stk_nutf16(i, nl)
  size = stk_le64(x, 56)
  valid = stk_le64(x, 40)
  if valid u> size
    valid = size
  end
  kind = 1
  if (attr & 0x10) != 0
    kind = 2
  end
  stk_eset(i, STK_K, kind)
  stk_eset(i, STK_SIZE, size)
  stk_eset(i, STK_VALID, valid)
  stk_eset(i, STK_CLUS, stk_le32(x, 52))
  stk_eset(i, STK_FLAGS, (x[33] >> 1) & 1)
  if stk_e(i, STK_NLEN) == 0
    stk_edrop()
  end
endfn

; one slot of an exFAT folder at off in STK_B: 0 the folder ends here, 1 go on
fn stk_x_slot off:i64 -> i64
  b = static STK_B
  x = static STK_X
  s = static STK_XS
  ty = b[off]
  if ty == 0
    ret 0
  end
  need = s.u64[0]
  have = s.u64[1]
  if need != 0
    if (ty & 0x80) == 0
      ; a slot that is not in use in the middle of a set: the set is dropped
      s.u64[0] = 0
      ret 1
    end
    for k 0 32
      x[have * 32 + k] = b[off + k]
    end
    have += 1
    need -= 1
    s.u64[0] = need
    s.u64[1] = have
    if need == 0
      stk_x_set(have)
      en = static STK_EN
      if en.u64[1] != 0
        ret 0
      end
    end
    ret 1
  end
  if ty == 0x85
    sc = b[off + 1]
    if sc >= 2
      if sc <= 18
        for k 0 32
          x[k] = b[off + k]
        end
        s.u64[0] = sc
        s.u64[1] = 1
      end
    end
  end
  ret 1
endfn

; list the folder that run 0 was opened on: how many entries, or -1 when it could not be read to its end (what was read is
; listed all the same)
fn stk_list -> i64
  b = static STK_B
  en = static STK_EN
  xs = static STK_XS
  en.u64[0] = 0
  en.u64[1] = 0
  xs.u64[0] = 0
  xs.u64[1] = 0
  stk_lfn_reset()
  exf = 0
  if stk_v(0) == STK_EXF
    exf = 1
  end
  if stk_v(0) == 0
    ret -1
  end
  loop
    r = stk_s_read(0, 1, b)
    if r == 0
      break
    end
    if r < 0
      ret -1
    end
    go = 1
    for o 0 512 32
      if go != 0
        if exf != 0
          go = stk_x_slot(o)
        else
          go = stk_fat_slot(o)
        end
      end
    end
    if go == 0
      break
    end
  end
  ret en.u64[0]
endfn

; open run 0 on the root folder, or on the folder that entry i of the list names, and list it
fn stk_list_root -> i64
  stk_s_root(0)
  ret stk_list()
endfn

; how a folder with first cluster clus is read: flags and size as its entry has them
fn stk_list_dir clus:i64 flags:i64 size:i64 -> i64
  how = 0
  sectors = STK_DIRSEC
  if stk_v(0) == STK_EXF
    how = flags & 1
    sectors = (size + 511) >> 9
    if sectors > STK_DIRSEC
      sectors = STK_DIRSEC
    end
    if size u> 0x10000000
      sectors = STK_DIRSEC
    end
  end
  if clus == 0
    ; an empty folder may have no cluster at all
    en = static STK_EN
    en.u64[0] = 0
    en.u64[1] = 0
    ret 0
  end
  stk_s_open(0, how, clus, sectors)
  ret stk_list()
endfn

; ---------------------------------------------------------------- reading a file
; open run s (1 or 2) on a file: its first cluster, flags, size and the bytes really written, as its entry has them
; (words 6 and 7 of the run: bytes still to come, and how many of them were really written)
fn stk_f_open2 s:i64 clus:i64 flags:i64 size:i64 valid:i64
  how = 0
  if stk_v(0) == STK_EXF
    how = flags & 1
  end
  ; a file cannot be larger than the volume
  sectors = (size + 511) >> 9
  if size u> 0x4000000000000
    sectors = 0
    clus = 0
  end
  stk_s_open(s, how, clus, sectors)
  if sectors != 0
    if sectors u> stk_v(7) * stk_v(3)
      stk_sset(s, 5, 2)
    end
  end
  if sectors == 0
    size = 0
  end
  if valid u> size
    valid = size
  end
  stk_sset(s, 6, size)
  stk_sset(s, 7, valid)
endfn

; open run s on the file that entry i of the list names
fn stk_f_entry s:i64 i:i64
  stk_f_open2(s, stk_e(i, STK_CLUS), stk_e(i, STK_FLAGS), stk_e(i, STK_SIZE), stk_e(i, STK_VALID))
endfn

; bytes of the file that are still to come
fn stk_f_left s:i64 -> i64
  ret stk_s(s, 6)
endfn

; the next bytes of the file into dst, which holds 4096: how many (0 at its end), or -1 when the file is damaged (its clusters
; end before its size does, or run in a circle) or the drive could not be read
fn stk_f_read s:i64 dst:buf -> i64
  left = stk_s(s, 6)
  if left == 0
    ret 0
  end
  valid = stk_s(s, 7)
  n = 4096
  if valid != 0
    r = stk_s_read(s, 8, dst)
    if r <= 0
      ret -1
    end
    n = r << 9
  end
  if n u> left
    n = left
  end
  ; what was never written reads as zeros (exFAT keeps the two lengths apart)
  if valid u< n
    for k valid n
      dst[k] = 0
    end
    valid = n
  end
  stk_sset(s, 7, valid - n)
  stk_sset(s, 6, left - n)
  ret n
endfn
