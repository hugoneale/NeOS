; pkg/usbdrive/a_fat.p: reading a FAT12, FAT16, FAT32 or exFAT volume, and nothing else: it never writes.
; What is on a stick is a stranger's data. This code runs in the app's own process (ring 3), every number it takes from the drive
; is checked against what the drive can hold before it is used, every chain of clusters has a longest length, and a volume that
; does not add up is not opened. A mistake here ends this process and nothing else (P-Type checks every access).
; The drive is reached through one function that another file brings: usd_io(lba, n, dst) reads n sectors of 512 bytes (1 to 8)
; and answers 1, or 0 when it could not. pkg/usbdrive/b_io.p asks the desktop; tests/stick_host.p reads an image file.
;
; USD_V, the volume: 0 kind (0 none, 1 FAT12, 2 FAT16, 3 FAT32, 4 exFAT), 1 its first sector on the drive, 2 unused,
;   3 sectors in a cluster, 4 where the table of clusters (the FAT) starts, 5 its sectors, 6 where cluster 2 starts,
;   7 clusters, 8 the root folder's cluster (FAT32, exFAT), 9 the root folder's first sector (FAT12, FAT16), 10 its sectors,
;   11 sectors of the drive. All in sectors of 512 bytes counted from the start of the drive.
const USD_F12 1
const USD_F16 2
const USD_F32 3
const USD_EXF 4
const USD_MAXE 4096       ; entries of one folder that are listed
const USD_EW 16           ; words in an entry
const USD_NAME 80         ; bytes of a name that are kept
const USD_DIRSEC 4096     ; a folder is read up to 2 MiB: 65,536 slots
; an entry: 0 kind (1 file, 2 folder), 1 bytes, 2 first cluster, 3 bit 0: its clusters follow each other without the table
;   (exFAT), 4 bytes that were really written (exFAT; the rest reads as zeros), 5 length of the name, from byte 48 the name
const USD_K 0
const USD_SIZE 1
const USD_CLUS 2
const USD_FLAGS 3
const USD_VALID 4
const USD_NLEN 5
static USD_V 128
static USD_ST 192
static USD_B 512
static USD_PT 64
static USD_F 4096
static USD_FC 16
static USD_E 524288
static USD_EN 16
static USD_L 528
static USD_LS 32
static USD_X 640
static USD_XS 16
static USD_AT 8

fn usd_v k:i64 -> i64
  v = static USD_V
  ret v.u64[k]
endfn

fn usd_vset k:i64 x:i64
  v = static USD_V
  v.u64[k] = x
endfn

fn usd_le16 b:buf o:i64 -> i64
  ret b[o] | (b[o + 1] << 8)
endfn

fn usd_le32 b:buf o:i64 -> i64
  ret b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24)
endfn

fn usd_le64 b:buf o:i64 -> i64
  ret usd_le32(b, o) | (usd_le32(b, o + 4) << 32)
endfn

; 0 to 7 when x is 1, 2, 4 ... 128, otherwise -1
fn usd_log2 x:i64 -> i64
  for i 0 8
    if x == (1 << i)
      ret i
    end
  end
  ret -1
endfn

; ---------------------------------------------------------------- opening a volume
; a FAT boot sector is in USD_B and was read from sector base. The kind, or 0
fn usd_try_fat base:i64 -> i64
  b = static USD_B
  total = usd_v(11)
  j = b[0]
  if j != 0xeb
    if j != 0xe9
      ret 0
    end
  end
  if b[21] < 0xf0
    ret 0
  end
  ssh = usd_log2(usd_le16(b, 11) >> 9)
  if ssh < 0
    ret 0
  end
  if ssh > 3
    ret 0
  end
  if usd_le16(b, 11) != (512 << ssh)
    ret 0
  end
  spc = b[13]
  if usd_log2(spc) < 0
    ret 0
  end
  rsvd = usd_le16(b, 14)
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
  rootent = usd_le16(b, 17)
  tot = usd_le16(b, 19)
  if tot == 0
    tot = usd_le32(b, 32)
  end
  fatsz = usd_le16(b, 22)
  if fatsz == 0
    fatsz = usd_le32(b, 36)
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
  kind = USD_F32
  need = (nclus + 2) * 4
  if rootsec != 0
    kind = USD_F16
    need = (nclus + 2) * 2
    if nclus < 4085
      kind = USD_F12
      need = ((nclus + 2) * 3 + 1) / 2
    end
    if nclus >= 65525
      ret 0
    end
  end
  if kind == USD_F32
    if usd_le16(b, 22) != 0
      ret 0
    end
  end
  if fatsz * bps u< need
    ret 0
  end
  root = 0
  if kind == USD_F32
    root = usd_le32(b, 44)
    if root < 2
      ret 0
    end
    if root u>= nclus + 2
      ret 0
    end
  end
  usd_vset(1, base)
  usd_vset(3, spc << ssh)
  usd_vset(4, base + (rsvd << ssh))
  usd_vset(5, fatsz << ssh)
  usd_vset(6, base + (first << ssh))
  usd_vset(7, nclus)
  usd_vset(8, root)
  usd_vset(9, base + ((rsvd + nf * fatsz) << ssh))
  usd_vset(10, rootsec << ssh)
  usd_vset(0, kind)
  ret kind
endfn

; an exFAT boot sector is in USD_B
fn usd_try_exfat base:i64 -> i64
  b = static USD_B
  total = usd_v(11)
  vlen = usd_le64(b, 72)
  fatoff = usd_le32(b, 80)
  fatlen = usd_le32(b, 84)
  heap = usd_le32(b, 88)
  nclus = usd_le32(b, 92)
  root = usd_le32(b, 96)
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
  usd_vset(1, base)
  usd_vset(3, 1 << (csh + ssh))
  usd_vset(4, base + (fatoff << ssh))
  usd_vset(5, fatlen << ssh)
  usd_vset(6, base + (heap << ssh))
  usd_vset(7, nclus)
  usd_vset(8, root)
  usd_vset(9, 0)
  usd_vset(10, 0)
  usd_vset(0, USD_EXF)
  ret USD_EXF
endfn

; is there a volume NeOS reads at sector base? Its kind, or 0
fn usd_try base:i64 -> i64
  b = static USD_B
  if base u>= usd_v(11)
    ret 0
  end
  if usd_io(base, 1, b) == 0
    ret 0
  end
  if b[510] != 0x55
    ret 0
  end
  if b[511] != 0xaa
    ret 0
  end
  if usd_le64(b, 3) == 0x2020205441465845
    ret usd_try_exfat(base)
  end
  ret usd_try_fat(base)
endfn

; the partitions of a GUID table, 128 at most: the first that holds a volume NeOS reads
fn usd_try_gpt -> i64
  b = static USD_B
  total = usd_v(11)
  if usd_io(1, 1, b) == 0
    ret 0
  end
  if usd_le64(b, 0) != 0x5452415020494645
    ret 0
  end
  at = usd_le64(b, 72)
  cnt = usd_le32(b, 80)
  esz = usd_le32(b, 84)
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
    if usd_io(sec, 1, b) == 0
      ret 0
    end
    used = usd_le64(b, off) | usd_le64(b, off + 8)
    first = usd_le64(b, off + 32)
    if used != 0
      if first != 0
        k = usd_try(first)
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
fn usd_mount total:i64 -> i64
  v = static USD_V
  for i 0 16
    v.u64[i] = 0
  end
  f = static USD_FC
  f.u64[0] = 0
  en = static USD_EN
  en.u64[0] = 0
  en.u64[1] = 0
  usd_vset(11, total)
  k = usd_try(0)
  if k != 0
    ret k
  end
  b = static USD_B
  pt = static USD_PT
  if usd_io(0, 1, b) == 0
    ret 0
  end
  if usd_le16(b, 510) != 0xaa55
    ret 0
  end
  for i 0 64
    pt[i] = b[446 + i]
  end
  gpt = 0
  for p 0 4
    ty = pt[p * 16 + 4]
    lba = usd_le32(pt, p * 16 + 8)
    if ty == 0xee
      gpt = 1
    else
      if ty != 0
        if lba != 0
          k = usd_try(lba)
          if k != 0
            ret k
          end
        end
      end
    end
  end
  if gpt != 0
    ret usd_try_gpt()
  end
  ret 0
endfn

; ---------------------------------------------------------------- the table of clusters
; byte off of the table, or -1. Eight sectors of it are kept
fn usd_fat_byte off:i64 -> i64
  f = static USD_F
  c = static USD_FC
  sec = off >> 9
  n = usd_v(5)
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
    if usd_io(usd_v(4) + w, cnt, f) == 0
      ret -1
    end
    c.u64[0] = w + 1
  end
  ret f[off - (w << 9)]
endfn

fn usd_fat_n off:i64 bytes:i64 -> i64
  v = 0
  for i 0 bytes
    x = usd_fat_byte(off + i)
    if x < 0
      ret -1
    end
    v = v | (x << (i * 8))
  end
  ret v
endfn

; the cluster after c: 0 when c is the last one, -1 when the table cannot be read or names a cluster that is not there
fn usd_next c:i64 -> i64
  kind = usd_v(0)
  nclus = usd_v(7)
  if c < 2
    ret -1
  end
  if c u>= nclus + 2
    ret -1
  end
  v = 0
  last = 0
  if kind == USD_F12
    v = usd_fat_n(c + c / 2, 2)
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
  if kind == USD_F16
    v = usd_fat_n(c * 2, 2)
    last = 0xfff8
  end
  if kind == USD_F32
    v = usd_fat_n(c * 4, 4)
    if v >= 0
      v = v & 0x0fffffff
    end
    last = 0x0ffffff8
  end
  if kind == USD_EXF
    v = usd_fat_n(c * 4, 4)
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
; USD_ST, three of them (0 the folder being listed, 1 the file being copied, 2 the file being shown), 8 words each:
;   0 how (0 by the table, 1 clusters one after the other, 2 a fixed place: the root folder of FAT12 and FAT16),
;   1 the cluster, 2 sectors into it (how 2: the sector itself), 3 sectors left, 4 clusters it may still walk,
;   5 how it stands (0 good, 1 its clusters have ended, 2 it is damaged)
fn usd_s s:i64 k:i64 -> i64
  t = static USD_ST
  ret t.u64[s * 8 + k]
endfn

fn usd_sset s:i64 k:i64 x:i64
  t = static USD_ST
  t.u64[s * 8 + k] = x
endfn

fn usd_s_open s:i64 how:i64 clus:i64 sectors:i64
  usd_sset(s, 0, how)
  usd_sset(s, 1, clus)
  usd_sset(s, 2, 0)
  usd_sset(s, 3, sectors)
  usd_sset(s, 4, usd_v(7) + 1)
  usd_sset(s, 5, 0)
  if how == 2
    usd_sset(s, 2, clus)
    ret
  end
  if sectors == 0
    ret
  end
  if clus < 2
    usd_sset(s, 5, 2)
  end
  if clus u>= usd_v(7) + 2
    usd_sset(s, 5, 2)
  end
endfn

; the root folder
fn usd_s_root s:i64
  kind = usd_v(0)
  if kind == USD_F12
    usd_s_open(s, 2, usd_v(9), usd_v(10))
    ret
  end
  if kind == USD_F16
    usd_s_open(s, 2, usd_v(9), usd_v(10))
    ret
  end
  usd_s_open(s, 0, usd_v(8), USD_DIRSEC)
endfn

; where the run stands on the drive, or -1 when it has ended or is damaged
fn usd_s_lba s:i64 -> i64
  if usd_s(s, 5) != 0
    ret -1
  end
  if usd_s(s, 0) == 2
    ret usd_s(s, 2)
  end
  ret usd_v(6) + (usd_s(s, 1) - 2) * usd_v(3) + usd_s(s, 2)
endfn

; move on by take sectors, which do not pass the end of the cluster
fn usd_s_adv s:i64 take:i64
  how = usd_s(s, 0)
  o = usd_s(s, 2) + take
  usd_sset(s, 2, o)
  if how == 2
    ret
  end
  if o u< usd_v(3)
    ret
  end
  usd_sset(s, 2, 0)
  left = usd_s(s, 4) - 1
  usd_sset(s, 4, left)
  if left == 0
    ; more clusters than the volume has: the chain runs in a circle
    usd_sset(s, 5, 2)
    ret
  end
  c = usd_s(s, 1)
  if how == 1
    c += 1
    if c u>= usd_v(7) + 2
      usd_sset(s, 5, 1)
      ret
    end
    usd_sset(s, 1, c)
    ret
  end
  n = usd_next(c)
  if n == 0
    usd_sset(s, 5, 1)
    ret
  end
  if n < 0
    usd_sset(s, 5, 2)
    ret
  end
  usd_sset(s, 1, n)
endfn

; the next sectors of the run that lie next to each other on the drive, at most most: how many, and where the first one is in
; USD_AT; 0 at the end of the run, -1 when it is damaged. Nothing is read here but the table
fn usd_s_run s:i64 most:i64 -> i64
  left = usd_s(s, 3)
  if most u> left
    most = left
  end
  at = 0 - 1
  k = 0
  while k < most
    cur = usd_s_lba(s)
    if cur < 0
      break
    end
    if at < 0
      at = cur
    end
    if cur != at + k
      break
    end
    avail = most - k
    if usd_s(s, 0) != 2
      room = usd_v(3) - usd_s(s, 2)
      if room < avail
        avail = room
      end
    end
    usd_s_adv(s, avail)
    k += avail
  end
  if k == 0
    if most == 0
      ret 0
    end
    if usd_s(s, 5) == 1
      ret 0
    end
    ret -1
  end
  if at + k u> usd_v(11)
    usd_sset(s, 5, 2)
    ret -1
  end
  t = static USD_AT
  t.u64[0] = at
  usd_sset(s, 3, left - k)
  ret k
endfn

; read up to nsec sectors (1 to 8) of the run into dst: how many were read (fewer when the next ones lie elsewhere on the
; drive), 0 at its end, -1 when it is damaged or the drive could not be read
fn usd_s_read s:i64 nsec:i64 dst:buf -> i64
  if nsec > 8
    nsec = 8
  end
  k = usd_s_run(s, nsec)
  if k <= 0
    ret k
  end
  t = static USD_AT
  if usd_io(t.u64[0], k, dst) == 0
    usd_sset(s, 5, 2)
    ret -1
  end
  ret k
endfn

; ---------------------------------------------------------------- the list of a folder
fn usd_count -> i64
  en = static USD_EN
  ret en.u64[0]
endfn

; 1 when the folder holds more than is listed
fn usd_more -> i64
  en = static USD_EN
  ret en.u64[1]
endfn

fn usd_e i:i64 k:i64 -> i64
  e = static USD_E
  ret e.u64[i * USD_EW + k]
endfn

; the name of entry i into dst (at least USD_NAME bytes); its length
fn usd_ename i:i64 dst:buf -> i64
  e = static USD_E
  n = e.u64[i * USD_EW + USD_NLEN]
  if n > USD_NAME
    n = USD_NAME
  end
  for k 0 n
    dst[k] = e[i * 128 + 48 + k]
  end
  ret n
endfn

; one more byte of the name of entry i; 0 when it is full
fn usd_nput i:i64 c:i64 -> i64
  e = static USD_E
  n = e.u64[i * USD_EW + USD_NLEN]
  if n >= USD_NAME
    ret 0
  end
  e[i * 128 + 48 + n] = c
  e.u64[i * USD_EW + USD_NLEN] = n + 1
  ret 1
endfn

; one character of a name, as UTF-8, whole or not at all
fn usd_nchar i:i64 u:i64
  e = static USD_E
  n = e.u64[i * USD_EW + USD_NLEN]
  if u < 0x80
    if n + 1 <= USD_NAME
      x = usd_nput(i, u)
    end
    ret
  end
  if u < 0x800
    if n + 2 <= USD_NAME
      x = usd_nput(i, 0xc0 | (u >> 6))
      x = usd_nput(i, 0x80 | (u & 63))
    end
    ret
  end
  if u < 0x10000
    if n + 3 <= USD_NAME
      x = usd_nput(i, 0xe0 | (u >> 12))
      x = usd_nput(i, 0x80 | ((u >> 6) & 63))
      x = usd_nput(i, 0x80 | (u & 63))
    end
    ret
  end
  if n + 4 <= USD_NAME
    x = usd_nput(i, 0xf0 | (u >> 18))
    x = usd_nput(i, 0x80 | ((u >> 12) & 63))
    x = usd_nput(i, 0x80 | ((u >> 6) & 63))
    x = usd_nput(i, 0x80 | (u & 63))
  end
endfn

; cnt units of UTF-16 from USD_L become the name of entry i; a 0 ends it, half a pair becomes a question mark
fn usd_nutf16 i:i64 cnt:i64
  l = static USD_L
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
    usd_nchar(i, u)
  end
endfn

; a new entry at the end of the list, empty; its number, or -1 when the list is full
fn usd_enew -> i64
  en = static USD_EN
  e = static USD_E
  n = en.u64[0]
  if n >= USD_MAXE
    en.u64[1] = 1
    ret -1
  end
  for k 0 USD_EW
    e.u64[n * USD_EW + k] = 0
  end
  en.u64[0] = n + 1
  ret n
endfn

; take the newest entry back
fn usd_edrop
  en = static USD_EN
  n = en.u64[0]
  if n > 0
    en.u64[0] = n - 1
  end
endfn

fn usd_eset i:i64 k:i64 x:i64
  e = static USD_E
  e.u64[i * USD_EW + k] = x
endfn

; the long name is forgotten
fn usd_lfn_reset
  s = static USD_LS
  s.u64[0] = 0
  s.u64[1] = 0
  s.u64[2] = 0
  s.u64[3] = 0
endfn

; one slot of a long name is at off in USD_B. They come last part first, each with the number of its part
fn usd_lfn_take off:i64
  b = static USD_B
  l = static USD_L
  s = static USD_LS
  seq = b[off]
  part = seq & 0x3f
  sum = b[off + 13]
  if (seq & 0x40) != 0
    usd_lfn_reset()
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
    usd_lfn_reset()
    ret
  end
  if sum != s.u64[1]
    usd_lfn_reset()
    ret
  end
  at = (part - 1) * 13
  for k 0 5
    l.u16[at + k] = usd_le16(b, off + 1 + k * 2)
  end
  for k 0 6
    l.u16[at + 5 + k] = usd_le16(b, off + 14 + k * 2)
  end
  for k 0 2
    l.u16[at + 11 + k] = usd_le16(b, off + 28 + k * 2)
  end
  s.u64[0] = part - 1
endfn

; does the long name that was gathered belong to the short name at off in USD_B?
fn usd_lfn_fits off:i64 -> i64
  b = static USD_B
  s = static USD_LS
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

; the 8.3 name at off in USD_B becomes the name of entry i
fn usd_short i:i64 off:i64
  b = static USD_B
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
    x = usd_nput(i, c)
  end
  n = 3
  while n > 0
    if b[off + 8 + n - 1] != 32
      break
    end
    n -= 1
  end
  if n > 0
    x = usd_nput(i, 46)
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
    x = usd_nput(i, c)
  end
endfn

; one slot of a FAT folder at off in USD_B: 0 the folder ends here, 1 go on
fn usd_fat_slot off:i64 -> i64
  b = static USD_B
  l = static USD_LS
  c0 = b[off]
  if c0 == 0
    ret 0
  end
  attr = b[off + 11]
  if c0 == 0xe5
    usd_lfn_reset()
    ret 1
  end
  if (attr & 0x3f) == 0x0f
    usd_lfn_take(off)
    ret 1
  end
  ; the volume's own name, hidden things, and the folder's entries for itself and the one above
  skip = attr & 0x0a
  if c0 == 0x2e
    skip = 1
  end
  if skip != 0
    usd_lfn_reset()
    ret 1
  end
  i = usd_enew()
  if i < 0
    ret 0
  end
  if usd_lfn_fits(off) != 0
    usd_nutf16(i, l.u64[2] * 13)
  end
  if usd_e(i, USD_NLEN) == 0
    usd_short(i, off)
  end
  usd_lfn_reset()
  clus = usd_le16(b, off + 26)
  if usd_v(0) == USD_F32
    clus = clus | (usd_le16(b, off + 20) << 16)
  end
  size = usd_le32(b, off + 28)
  kind = 1
  if (attr & 0x10) != 0
    kind = 2
    size = 0
  end
  usd_eset(i, USD_K, kind)
  usd_eset(i, USD_SIZE, size)
  usd_eset(i, USD_VALID, size)
  usd_eset(i, USD_CLUS, clus)
  if usd_e(i, USD_NLEN) == 0
    usd_edrop()
  end
  ret 1
endfn

; a whole set of exFAT slots is in USD_X, n of them: the entry it describes, when it adds up
fn usd_x_set n:i64
  x = static USD_X
  l = static USD_L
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
  if sum != usd_le16(x, 2)
    ret
  end
  if x[32] != 0xc0
    ret
  end
  attr = usd_le16(x, 4)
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
    l.u16[k] = usd_le16(x, sl * 32 + 2 + (k % 15) * 2)
  end
  i = usd_enew()
  if i < 0
    ret
  end
  usd_nutf16(i, nl)
  size = usd_le64(x, 56)
  valid = usd_le64(x, 40)
  if valid u> size
    valid = size
  end
  kind = 1
  if (attr & 0x10) != 0
    kind = 2
  end
  usd_eset(i, USD_K, kind)
  usd_eset(i, USD_SIZE, size)
  usd_eset(i, USD_VALID, valid)
  usd_eset(i, USD_CLUS, usd_le32(x, 52))
  usd_eset(i, USD_FLAGS, (x[33] >> 1) & 1)
  if usd_e(i, USD_NLEN) == 0
    usd_edrop()
  end
endfn

; one slot of an exFAT folder at off in USD_B: 0 the folder ends here, 1 go on
fn usd_x_slot off:i64 -> i64
  b = static USD_B
  x = static USD_X
  s = static USD_XS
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
      usd_x_set(have)
      en = static USD_EN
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
fn usd_list -> i64
  b = static USD_B
  en = static USD_EN
  xs = static USD_XS
  en.u64[0] = 0
  en.u64[1] = 0
  xs.u64[0] = 0
  xs.u64[1] = 0
  usd_lfn_reset()
  exf = 0
  if usd_v(0) == USD_EXF
    exf = 1
  end
  if usd_v(0) == 0
    ret -1
  end
  loop
    r = usd_s_read(0, 1, b)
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
          go = usd_x_slot(o)
        else
          go = usd_fat_slot(o)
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
fn usd_list_root -> i64
  usd_s_root(0)
  ret usd_list()
endfn

; how a folder with first cluster clus is read: flags and size as its entry has them
fn usd_list_dir clus:i64 flags:i64 size:i64 -> i64
  how = 0
  sectors = USD_DIRSEC
  if usd_v(0) == USD_EXF
    how = flags & 1
    sectors = (size + 511) >> 9
    if sectors > USD_DIRSEC
      sectors = USD_DIRSEC
    end
    if size u> 0x10000000
      sectors = USD_DIRSEC
    end
  end
  if clus == 0
    ; an empty folder may have no cluster at all
    en = static USD_EN
    en.u64[0] = 0
    en.u64[1] = 0
    ret 0
  end
  usd_s_open(0, how, clus, sectors)
  ret usd_list()
endfn

; ---------------------------------------------------------------- reading a file
; open run s (1 or 2) on a file: its first cluster, flags, size and the bytes really written, as its entry has them
; (words 6 and 7 of the run: bytes still to come, and how many of them were really written)
fn usd_f_open2 s:i64 clus:i64 flags:i64 size:i64 valid:i64
  how = 0
  if usd_v(0) == USD_EXF
    how = flags & 1
  end
  ; a file cannot be larger than the volume
  sectors = (size + 511) >> 9
  if size u> 0x4000000000000
    sectors = 0
    clus = 0
  end
  usd_s_open(s, how, clus, sectors)
  if sectors != 0
    if sectors u> usd_v(7) * usd_v(3)
      usd_sset(s, 5, 2)
    end
  end
  if sectors == 0
    size = 0
  end
  if valid u> size
    valid = size
  end
  usd_sset(s, 6, size)
  usd_sset(s, 7, valid)
endfn

; open run s on the file that entry i of the list names
fn usd_f_entry s:i64 i:i64
  usd_f_open2(s, usd_e(i, USD_CLUS), usd_e(i, USD_FLAGS), usd_e(i, USD_SIZE), usd_e(i, USD_VALID))
endfn

; bytes of the file that are still to come
fn usd_f_left s:i64 -> i64
  ret usd_s(s, 6)
endfn

; the next bytes of the file into dst, which holds 4096: how many (0 at its end), or -1 when the file is damaged (its clusters
; end before its size does, or run in a circle) or the drive could not be read
fn usd_f_read s:i64 dst:buf -> i64
  left = usd_s(s, 6)
  if left == 0
    ret 0
  end
  valid = usd_s(s, 7)
  n = 4096
  if valid != 0
    r = usd_s_read(s, 8, dst)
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
  usd_sset(s, 7, valid - n)
  usd_sset(s, 6, left - n)
  ret n
endfn

; the next piece of the file that lies in one place, at most 512 KiB: its bytes (0 at the end of the file, -1 when it is
; damaged), and its first sector in USD_AT, or -1 there for a piece that reads as zeros. For the copy, which does not look at it
fn usd_f_piece s:i64 -> i64
  left = usd_s(s, 6)
  valid = usd_s(s, 7)
  if left == 0
    ret 0
  end
  if valid == 0
    t = static USD_AT
    t.u64[0] = 0 - 1
    n = left
    if n u> 524288
      n = 524288
    end
    usd_sset(s, 6, left - n)
    ret n
  end
  want = 1024
  if valid u< 524288
    want = (valid + 511) >> 9
  end
  k = usd_s_run(s, want)
  if k <= 0
    ret -1
  end
  n = k << 9
  if n u> valid
    n = valid
  end
  usd_sset(s, 7, valid - n)
  usd_sset(s, 6, left - n)
  ret n
endfn
