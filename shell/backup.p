; shell/backup.p: Backup. A USB drive that holds nothing but backups of the home folder, sealed, with the older versions kept.
; Compact P-Type (lowered by `p op`). docs/BACKUP.md describes the drive byte for byte; tests/backup_ref.py reads one without this code.
;
; This file is the whole of what makes sense of a backup drive. It touches the world only through the bkh_ functions, which the
; desktop gives it (shell/backup_os.p) and, for the tests, a Linux program (tests/backup_host.p): sectors of the drive, the home
; folder, random bytes, the time, the password's key. Everything here runs in one thread of its own, one job at a time.
;
; The drive, in blocks of 4096 bytes:
;   0        the header, in clear: what the drive is, the salt and cost of the password's key, the drive's own key wrapped by it
;   1        the same again
;   8..39    the list of backups, copy A        40..71   copy B. Each new list goes over the older copy, so one of them is always whole
;   72..     sealed blocks: the files' bytes, and for each backup the list of its files with where their bytes lie
; A sealed block is 16 bytes that name a run of this program, the count of blocks that run had sealed, 4056 bytes, and a tag of 16
; (XChaCha20-Poly1305: the key is HChaCha20 of the drive's key and the 16 bytes; the tag also covers the drive's name, the block's
; number and what kind of block it is, so a block from elsewhere or moved reads as damaged, never as data).
;
; Nothing that a finished backup stands on is ever written over: a backup writes into free blocks only, then its list of files,
; then the list of backups, and only that last write makes it exist. A drive pulled out before it loses that backup and no other.
; A file that did not change is not written again: the new list points at the blocks the backup before it wrote. A backup looks
; for a file's bytes only in the backup just before it and in itself, so when the oldest backup is given up, exactly the blocks
; that the second oldest does not use become free.
const BK_PAY 4056
const BK_HEADA 8
const BK_HEADN 32
const BK_DATA0 72
const BK_SNAPMAX 1000
const BK_ENTMAX 8192
const BK_EXTMAX 32768
const BK_MANMAX 1572928
; the most blocks of a drive that are used: 512 GiB. BKMAP has a bit for each
const BK_MAPMAX 134217728
; clear bytes read from the home folder at a time: all of a small file, 1024 blocks, and a piece of a large one, 128 blocks
const BK_STAGE 4153344
const BK_CHUNK 519168
const BK_IOB 32
const BK_NONE 0xffffffff
; what went wrong (BK_ERR): 1 the drive could not be read or written, 2 this is not a backup drive, 3 the password is wrong,
; 4 the drive's lists are damaged, 5 no room, also without the older backups, 6 stopped, 7 too many files or pieces,
; 8 no backup of that number, 9 the drive is too small, 10 no drive is open
const BKE_IO 1
const BKE_NOT 2
const BKE_PASS 3
const BKE_BAD 4
const BKE_FULL 5
const BKE_STOP 6
const BKE_MANY 7
const BKE_WHICH 8
const BKE_SMALL 9
const BKE_SHUT 10
const BKE_MEM 19        ; the words for it are BKU_M19 (pkg/backup): 11 to 18 are other messages of the app
; BKS words
const BK_ERR 1
const BK_BLOCKS 3
const BK_OPEN 4
const BK_CUR 8
const BK_FREE 9
const BK_DONE 10
const BK_TOTAL 11
const BK_STOP 12
const BK_FDONE 13
const BK_FTOTAL 14
const BK_VIEW 15
const BK_PREV 16
const BK_COST 17
const BK_PRUNED 18
const BK_NEW 19
const BK_SKIPPED 20
const BK_WRITES 21
const BK_SECT 22
; what a restore did: files put back, files that were there already and the same, files that differ from what is there (not
; touched when only counting or when told to leave them), files that could not be put back
const BK_RPUT 24
const BK_RSAME 25
const BK_RDIFF 26
const BK_RFAIL 27
const BK_HOME 28
const BK_NENT 29
const BK_NEXT 30
; where in a list of extents the reading or writing stands: which extent, blocks of it done, and what bk_run gave last
const BK_CE 40
const BK_CO 41
const BK_RUN 42
const BK_XB 63
const BK_XW 64
const BK_XN 65
; two short lists of extents of its own: the copy of the list of backups (1 extent), a list of files being written (4)
const BK_T0 44
const BK_T1 48
const BK_WHY 56
const BK_SVER 57
const BK_SSIZE 58
const BK_EX 59
const BK_EXK 60
const BK_EXVER 61
const BK_EXSIZE 62
; blocks the newest backup stands on + 1 (0 not counted yet)
const BK_KEEP 66
const BK_KIND 67
static BKS 1024
; BKK: 0 the drive's key (32), 32 the key of this run, 64 the 16 bytes that name this run, 80 blocks sealed in it, 96 the drive's
;      name (16), 128 the 16 bytes of the run whose key is at 144 (the last one that was read), 176 the password's key
static BKK 256
static BKH 4096
; the list of backups: words 0 "NEBKHEAD", 1 how often it was written, 2 backups, 3 the number the next one gets, 4 bytes of the
; list, 5 when it was written, 8..11 SHA-256 of the bytes from 128 on; then 128 bytes for each backup, the oldest first: words 0 its
; number, 1 when, 2 files, 3 their bytes, 4 bytes it added to the drive, 5 bytes of its list of files, 6 extents of that list,
; 8..15 those extents (first block, blocks), at most 4
static BKC 131072
static BKC2 131072
; a list of files: words 0 "NEBKLIST", 1 entries, 2 extents, 3 the backup's number, 4 when; then 128 bytes for each entry: word 0
; kind (1 file, 2 folder, 0 not there) | length of the name << 8 | written by this backup << 16 | the entry of the folder it is in
; << 32 (0xffffffff: the home folder), 1 bytes, 2 when changed, 3 first extent | extents << 32, 4..7 SHA-256, 8..15 the name; then
; the extents, 16 bytes each: first block, blocks. A folder stands before everything in it.
; BKM0 is the backup being made, BKM1 the newest one on the drive, BKM2 the one being looked at or put back
static BKM0 1572928
static BKM1 1572928
static BKM2 1572928
static BKMAP 16777216
static BKIO 131072
static BKP 4096
static BKF 4153344
static BKV 851968
; for each entry of the list being made or put back, 8 words. Making: 0 its number in the home folder, 1 its version when read (0
; when what the backup holds is not what was there), 2 where its bytes are in BKF, 3 the entry of the same path in the newest
; backup + 1, 4 how it stands (0 not looked at, 1 its bytes are in BKF, 2 it is gone, 3 too large for BKF, 4 done), 5 its bytes.
; Putting back: 0 its number in the home folder (0 none, -1 it would be made), 1 whether it is wanted (1) or only on the way (2)
static BKX 524288
; the version each file of the home folder had when the newest backup on this drive took it (0 not known)
static BKL 65536
static BKA 64
static BKN 16
static BKSH 160
static BKDG 64
static BKNM 64

fn bk_s k:i64 -> i64
  s = static BKS
  ret s.u64[k]
endfn
fn bk_set k:i64 v:i64
  s = static BKS
  s.u64[k] = v
endfn
fn bk_min a:i64 b:i64 -> i64
  if a < b
    ret a
  end
  ret b
endfn

; ---------------------------------------------------------------- sealing
; the key of the run named by 16 bytes at word w of BKK, to byte o of BKK
fn bk_subkey w:i64 o:i64
  k = static BKK
  bkc_hchacha(k, 0, w * 8, o)
endfn

; what this run seals is under a key of its own
fn bk_session
  k = static BKK
  id = slice k 64 16
  bkh_rand(id)
  bk_subkey(8, 32)
  k.u64[10] = 0
endfn

; what a block is sealed with besides its key: its count, and what is vouched for: the drive's name, the block's number and
; kind (BK_KIND)
fn bk_desc ctr:i64 blk:i64
  k = static BKK
  a = static BKA
  nn = static BKN
  nn.u32[0] = 0
  nn.u32[1] = ctr & 0xffffffff
  nn.u32[2] = ctr >> 32
  a.u64[0] = k.u64[12]
  a.u64[1] = k.u64[13]
  a.u64[2] = blk
  a.u64[3] = bk_s(BK_KIND)
endfn

; n clear bytes of src, from byte so on, become block blk, in place j of BKIO
fn bk_seal src:buf so:i64 n:i64 blk:i64 j:i64
  io = static BKIO
  p = static BKP
  k = static BKK
  w = j * 512
  ctr = k.u64[10]
  k.u64[10] = ctr + 1
  io.u64[w] = k.u64[8]
  io.u64[w + 1] = k.u64[9]
  io.u64[w + 2] = ctr
  bk_desc(ctr, blk)
  if n != BK_PAY
    for i 0 507
      p.u64[i] = 0
    end
    for i 0 n
      p[i] = src[so + i]
    end
    bkc_at(0, j * 4096 + 24, BK_PAY)
    bkc_seal(32, 32, p, io)
  else
    bkc_at(so, j * 4096 + 24, BK_PAY)
    bkc_seal(32, 32, src, io)
  end
endfn

; block blk, in place j of BKIO, opened to byte do of dst (4056 bytes): 1, or 0 when it is not what was sealed there
fn bk_unseal j:i64 blk:i64 dst:buf do:i64 -> i64
  io = static BKIO
  k = static BKK
  w = j * 512
  same = 0
  if io.u64[w] == k.u64[16]
    if io.u64[w + 1] == k.u64[17]
      same = k.u64[26]
    end
  end
  if same == 0
    k.u64[16] = io.u64[w]
    k.u64[17] = io.u64[w + 1]
    bk_subkey(16, 144)
    k.u64[26] = 1
  end
  bk_desc(io.u64[w + 2], blk)
  bkc_at(j * 4096 + 24, do, BK_PAY)
  ret bkc_open(144, 32, io, dst)
endfn

; SHA-256 in pieces
fn bk_sha_begin
  c = static BKSH
  bkc_sha_init(c)
endfn
fn bk_sha_add src:buf so:i64 n:i64
  c = static BKSH
  bkc_sha_add(c, src, so, n)
endfn
; the sum to byte o of BKDG
fn bk_sha_end o:i64
  c = static BKSH
  g = static BKDG
  bkc_sha_end(c, g, o)
endfn

; ---------------------------------------------------------------- blocks
; n blocks from blk on between BKIO and the drive: 0, or below 0
fn bk_io wr:i64 blk:i64 n:i64 -> i64
  io = static BKIO
  if n < 1
    ret 0 - 22
  end
  if n > BK_IOB
    ret 0 - 22
  end
  if blk < 0
    ret 0 - 22
  end
  if blk + n > bk_s(BK_BLOCKS)
    ret 0 - 22
  end
  nby = n * 4096
  w = slice io 0 nby
  if wr != 0
    bk_set(BK_WRITES, bk_s(BK_WRITES) + 1)
  end
  ret bkh_rw(wr, blk * 8, n * 8, w)
endfn

; the list of extents that is read or written next: xn extents from word xw of the buffer which (0 BKS, 1 BKC, 2 BKM0, 3 BKM2),
; from its start
fn bk_list which:i64 xw:i64 xn:i64
  bk_set(BK_XB, which)
  bk_set(BK_XW, xw)
  bk_set(BK_XN, xn)
  bk_set(BK_CE, 0)
  bk_set(BK_CO, 0)
endfn
fn bk_xword i:i64 -> i64
  s = static BKS
  w = s.u64[BK_XW] + i
  sel = s.u64[BK_XB]
  if sel == 0
    ret s.u64[w]
  end
  if sel == 1
    c = static BKC
    ret c.u64[w]
  end
  if sel == 2
    m = static BKM0
    ret m.u64[w]
  end
  m2 = static BKM2
  ret m2.u64[w]
endfn

; the next run of blocks of that list, at most max of them: its first block, and in BK_RUN how many (0 when the list is at its end)
fn bk_run max:i64 -> i64
  s = static BKS
  loop
    e = s.u64[BK_CE]
    if e >= s.u64[BK_XN]
      break
    end
    cnt = bk_xword(e * 2 + 1)
    o = s.u64[BK_CO]
    if o < cnt
      n = bk_min(cnt - o, max)
      s.u64[BK_RUN] = n
      s.u64[BK_CO] = o + n
      ret bk_xword(e * 2) + o
    end
    s.u64[BK_CE] = e + 1
    s.u64[BK_CO] = 0
  end
  s.u64[BK_RUN] = 0
  ret 0
endfn

; bytes clear bytes of src, from byte off, sealed into the blocks the list stands at. Every call but the last for a list brings
; whole blocks. 0, or below 0
fn bk_put src:buf off:i64 blen:i64 kind:i64 -> i64
  bk_set(BK_KIND, kind)
  done = 0
  while done < blen
    need = (blen - done + BK_PAY - 1) / BK_PAY
    b = bk_run(bk_min(need, BK_IOB))
    n = bk_s(BK_RUN)
    if n == 0
      ret 0 - 28
    end
    for j 0 n
      m = bk_min(BK_PAY, blen - done)
      bk_seal(src, off + done, m, b + j, j)
      done += m
    end
    r = bk_io(1, b, n)
    if r != 0
      ret r
    end
  end
  ret 0
endfn

; the other way: 0, below 0 when the drive could not be read, -74 when a block is not what was sealed there
fn bk_get dst:buf off:i64 blen:i64 kind:i64 -> i64
  p = static BKP
  bk_set(BK_KIND, kind)
  done = 0
  while done < blen
    need = (blen - done + BK_PAY - 1) / BK_PAY
    b = bk_run(bk_min(need, BK_IOB))
    n = bk_s(BK_RUN)
    if n == 0
      ret 0 - 74
    end
    r = bk_io(0, b, n)
    if r != 0
      ret r
    end
    for j 0 n
      m = bk_min(BK_PAY, blen - done)
      ok = 0
      if m == BK_PAY
        ok = bk_unseal(j, b + j, dst, off + done)
      else
        ok = bk_unseal(j, b + j, p, 0)
        if ok != 0
          for q 0 m
            dst[off + done + q] = p[q]
          end
        end
      end
      if ok == 0
        ret 0 - 74
      end
      done += m
    end
  end
  ret 0
endfn

; ---------------------------------------------------------------- which blocks are free
fn bk_bit b:i64 -> i64
  mp = static BKMAP
  ret (mp.u64[b >> 6] >> (b & 63)) & 1
endfn

; n blocks from b on are in use (v 1) or free (0)
fn bk_mark b:i64 n:i64 v:i64
  mp = static BKMAP
  s = static BKS
  fr = s.u64[BK_FREE]
  for i 0 n
    c = b + i
    w = c >> 6
    bit = 1 << (c & 63)
    old = mp.u64[w]
    if v != 0
      if (old & bit) == 0
        mp.u64[w] = old | bit
        fr -= 1
      end
    else
      if (old & bit) != 0
        mp.u64[w] = old ^ bit
        fr += 1
      end
    end
  end
  s.u64[BK_FREE] = fr
endfn

; are n blocks from b on inside the part of the drive that holds sealed blocks?
fn bk_inside b:i64 n:i64 -> i64
  t = bk_s(BK_BLOCKS)
  if b < BK_DATA0
    ret 0
  end
  if n < 1
    ret 0
  end
  if b >= t
    ret 0
  end
  if n > t - b
    ret 0
  end
  ret 1
endfn

; n free blocks in at most maxx extents, written from word xw of x on: how many extents; or nothing is taken: -1 there is no room,
; -2 there is, in more pieces than that
fn bk_alloc n:i64 x:buf xw:i64 maxx:i64 -> i64
  mp = static BKMAP
  s = static BKS
  if n == 0
    ret 0
  end
  if s.u64[BK_FREE] < n
    ret 0 - 1
  end
  total = s.u64[BK_BLOCKS]
  b = s.u64[BK_CUR]
  if b < BK_DATA0
    b = BK_DATA0
  end
  if b >= total
    b = BK_DATA0
  end
  need = n
  cnt = 0
  seen = 0
  bad = 0 - 1
  span = total - BK_DATA0
  last = 0 - 1
  while seen < span
    step = 1
    w = b >> 6
    if (b & 63) == 0
      if b + 64 <= total
        if mp.u64[w] == 0 - 1
          step = 64
        end
      end
    end
    if step == 1
      bit = 1 << (b & 63)
      if (mp.u64[w] & bit) == 0
        if last == b - 1
          x.u64[xw + cnt * 2 - 1] = x.u64[xw + cnt * 2 - 1] + 1
        else
          if cnt == maxx
            bad = 0 - 2
            break
          end
          x.u64[xw + cnt * 2] = b
          x.u64[xw + cnt * 2 + 1] = 1
          cnt += 1
        end
        last = b
        mp.u64[w] = mp.u64[w] | bit
        need -= 1
        if need == 0
          break
        end
      end
    end
    b += step
    seen += step
    if b >= total
      b = BK_DATA0
      last = 0 - 1
    end
  end
  s.u64[BK_FREE] = s.u64[BK_FREE] - (n - need)
  if need != 0
    for i 0 cnt
      bk_mark(x.u64[xw + i * 2], x.u64[xw + i * 2 + 1], 0)
    end
    ret bad
  end
  s.u64[BK_CUR] = b + 1
  ret cnt
endfn

; ---------------------------------------------------------------- the list of backups
fn bk_count -> i64
  c = static BKC
  ret c.u64[2]
endfn
; word k of backup i
fn bk_rec i:i64 k:i64 -> i64
  c = static BKC
  ret c.u64[16 + i * 16 + k]
endfn

; SHA-256 of the records of the list c, to byte o of BKDG
fn bk_head_sum c:buf o:i64
  bk_sha_begin()
  bk_sha_add(c, 128, c.u64[4] - 128)
  bk_sha_end(o)
endfn

; copy a (0 or 1) of the list into c: 1 it is whole, 0 it is not, below 0 the drive could not be read
fn bk_head_read a:i64 c:buf -> i64
  s = static BKS
  g = static BKDG
  s.u64[BK_T0] = BK_HEADA + a * BK_HEADN
  s.u64[BK_T0 + 1] = BK_HEADN
  bk_list(0, BK_T0, 1)
  r = bk_get(c, 0, BK_PAY, 1)
  if r == 0 - 74
    ret 0
  end
  if r != 0
    ret r
  end
  if c.u64[0] != 0x444145484b42454e
    ret 0
  end
  n = c.u64[2]
  if n u> BK_SNAPMAX
    ret 0
  end
  used = c.u64[4]
  if used != 128 + n * 128
    ret 0
  end
  if used > BK_PAY
    r = bk_get(c, BK_PAY, used - BK_PAY, 1)
    if r == 0 - 74
      ret 0
    end
    if r != 0
      ret r
    end
  end
  bk_head_sum(c, 0)
  for i 0 4
    if g.u64[i] != c.u64[8 + i]
      ret 0
    end
  end
  ret 1
endfn

; the newer whole copy into BKC: 0, or what went wrong
fn bk_head_load -> i64
  c = static BKC
  c2 = static BKC2
  best = 0 - 1
  bad = 0
  for a 0 2
    r = bk_head_read(a, c2)
    if r < 0
      bad = 1
    end
    if r == 1
      if c2.u64[1] > best
        best = c2.u64[1]
        n = c2.u64[4] / 8
        for i 0 n
          c.u64[i] = c2.u64[i]
        end
      end
    end
  end
  if best < 0
    if bad != 0
      ret BKE_IO
    end
    ret BKE_BAD
  end
  ret 0
endfn

; BKC goes over the older copy and is read back: 0, or what went wrong. This is the write that makes a backup exist
fn bk_head_write -> i64
  c = static BKC
  c2 = static BKC2
  s = static BKS
  g = static BKDG
  seq = c.u64[1] + 1
  c.u64[0] = 0x444145484b42454e
  c.u64[1] = seq
  used = 128 + c.u64[2] * 128
  c.u64[4] = used
  c.u64[5] = bkh_now()
  bk_head_sum(c, 0)
  for i 0 4
    c.u64[8 + i] = g.u64[i]
  end
  a = seq & 1
  s.u64[BK_T0] = BK_HEADA + a * BK_HEADN
  s.u64[BK_T0 + 1] = BK_HEADN
  bk_list(0, BK_T0, 1)
  if bk_put(c, 0, used, 1) != 0
    ret BKE_IO
  end
  if bkh_flush() != 0
    ret BKE_IO
  end
  if bk_head_read(a, c2) != 1
    ret BKE_IO
  end
  if c2.u64[1] != seq
    ret BKE_IO
  end
  ret 0
endfn

; ---------------------------------------------------------------- a list of files
fn bk_ew m:buf e:i64 k:i64 -> i64
  ret m.u64[8 + e * 16 + k]
endfn
fn bk_ekind m:buf e:i64 -> i64
  ret m.u64[8 + e * 16] & 255
endfn
fn bk_eparent m:buf e:i64 -> i64
  ret m.u64[8 + e * 16] >> 32
endfn
; the word at which the extents of list m start
fn bk_xbase m:buf -> i64
  ret 8 + m.u64[1] * 16
endfn

; is m, of bytes bytes, a list of files that can be walked without a step outside it or outside the drive?
fn bk_man_ok m:buf blen:i64 -> i64
  if m.u64[0] != 0x5453494c4b42454e
    ret 0
  end
  n = m.u64[1]
  xn = m.u64[2]
  if n u> BK_ENTMAX
    ret 0
  end
  if xn u> BK_EXTMAX
    ret 0
  end
  if blen != (8 + n * 16 + xn * 2) * 8
    ret 0
  end
  xb = 8 + n * 16
  for j 0 xn
    if bk_inside(m.u64[xb + j * 2], m.u64[xb + j * 2 + 1]) == 0
      ret 0
    end
  end
  for e 0 n
    w = m.u64[8 + e * 16]
    k = w & 255
    if k > 2
      ret 0
    end
    if ((w >> 8) & 255) > 31
      ret 0
    end
    p = w >> 32
    if p != BK_NONE
      if p >= e
        ret 0
      end
      if (m.u64[8 + p * 16] & 255) != 2
        ret 0
      end
    end
    x = m.u64[8 + e * 16 + 3]
    x0 = x & 0xffffffff
    xc = x >> 32
    if x0 + xc > xn
      ret 0
    end
    if k == 1
      ; its extents hold its bytes, no fewer
      have = 0
      for j 0 xc
        have += m.u64[xb + (x0 + j) * 2 + 1]
      end
      size = m.u64[8 + e * 16 + 1]
      if size < 0
        ret 0
      end
      if have != (size + BK_PAY - 1) / BK_PAY
        ret 0
      end
    end
  end
  ret 1
endfn

; the list of files of backup i into m: 0, or what went wrong
fn bk_man_read i:i64 m:buf -> i64
  c = static BKC
  if i u>= c.u64[2]
    ret BKE_WHICH
  end
  b = 16 + i * 16
  blen = c.u64[b + 5]
  xn = c.u64[b + 6]
  if blen < 64
    ret BKE_BAD
  end
  if blen > BK_MANMAX
    ret BKE_BAD
  end
  if xn u> 4
    ret BKE_BAD
  end
  for j 0 xn
    if bk_inside(c.u64[b + 8 + j * 2], c.u64[b + 9 + j * 2]) == 0
      ret BKE_BAD
    end
  end
  bk_list(1, b + 8, xn)
  r = bk_get(m, 0, blen, 2)
  if r == 0 - 74
    ret BKE_BAD
  end
  if r != 0
    ret BKE_IO
  end
  if bk_man_ok(m, blen) == 0
    ret BKE_BAD
  end
  ret 0
endfn

; the blocks the files of list m lie in are in use (v 1) or free (0)
fn bk_man_mark m:buf v:i64
  xb = bk_xbase(m)
  xn = m.u64[2]
  for j 0 xn
    bk_mark(m.u64[xb + j * 2], m.u64[xb + j * 2 + 1], v)
  end
endfn

; the blocks the list of files of backup i lies in
fn bk_rec_mark i:i64 v:i64
  c = static BKC
  b = 16 + i * 16
  xn = c.u64[b + 6]
  for j 0 xn
    bk_mark(c.u64[b + 8 + j * 2], c.u64[b + 9 + j * 2], v)
  end
endfn

; which blocks are in use, from the lists of all backups: 0, or what went wrong. Uses BKM2
fn bk_map_build -> i64
  ; the map has its memory from here until NeOS ends; before that nothing looks at it
  if bkp_map() == 0
    ret BKE_MEM
  end
  mp = static BKMAP
  m = static BKM2
  s = static BKS
  total = s.u64[BK_BLOCKS]
  w = (total + 63) / 64
  for i 0 w
    mp.u64[i] = 0
  end
  s.u64[BK_FREE] = total
  bk_mark(0, BK_DATA0, 1)
  s.u64[BK_VIEW] = 0
  n = bk_count()
  for i 0 n
    r = bk_man_read(i, m)
    if r != 0
      ret r
    end
    bk_rec_mark(i, 1)
    bk_man_mark(m, 1)
  end
  ret 0
endfn

; ---------------------------------------------------------------- opening a drive
; copy b (0 or 1) of the header into BKH: 0, or what went wrong
fn bk_hdr_read b:i64 -> i64
  h = static BKH
  io = static BKIO
  sect = bkh_size()
  bk_set(BK_SECT, sect)
  ; until the header says how much of the drive is used, enough to read it
  lim = bk_min(sect / 8, BK_MAPMAX)
  bk_set(BK_BLOCKS, lim)
  if bk_io(0, b, 1) != 0
    ret BKE_IO
  end
  if io.u64[0] != 0x50554b42534f454e
    ret BKE_NOT
  end
  if io.u64[1] != 1
    ret BKE_NOT
  end
  t = io.u64[2]
  if t > lim
    ret BKE_BAD
  end
  if t < BK_DATA0 + 64
    ret BKE_BAD
  end
  for i 0 512
    h.u64[i] = io.u64[i]
  end
  bk_set(BK_BLOCKS, t)
  ret 0
endfn

; The key of a password, to BKK 176, from the salt at byte 32 of the header and the cost in its word 3. A cost with a high half is
; Argon2id (passes above, KiB below), which the system has (boot/argon2.p) and Backup asks it for. A cost without is that many
; rounds of SHA-256, as NeSecure made keys before it had Argon2id: the simulator and quick tests make their drives so
static BKKM 64
fn bk_kdf pw:buf n:i64 cost:i64
  if (cost >> 32) != 0
    bkh_kdf(pw, n, cost)
    ret
  end
  h = static BKH
  k = static BKK
  m = static BKKM
  c = static BKSH
  rounds = bk_min(cost, 1000000)
  bkc_sha_init(c)
  bkc_sha_add(c, h, 32, 16)
  bkc_sha_add(c, pw, 0, n)
  m[0] = 1
  bkc_sha_add(c, m, 0, 1)
  bkc_sha_end(c, m, 0)
  for r 0 rounds
    bkc_sha_init(c)
    bkc_sha_add(c, m, 0, 32)
    bkc_sha_add(c, h, 32, 16)
    bkc_sha_end(c, m, 0)
  end
  m[32] = 0x4b
  m[33] = 0x45
  m[34] = 0x4b
  bkc_sha_init(c)
  bkc_sha_add(c, m, 0, 35)
  bkc_sha_end(c, k, 176)
  for i 0 8
    m.u64[i] = 0
  end
endfn

; what the drive's key is sealed with besides the password's key: the 12 bytes at byte 64 of the header, and the 64 bytes before
; them are vouched for
fn bk_wrapdesc
  h = static BKH
  a = static BKA
  nn = static BKN
  for i 0 8
    a.u64[i] = h.u64[i]
  end
  nn.u64[0] = h.u64[8]
  nn.u32[2] = h.u32[18]
endfn

; the drive's key out of the header with the password's key (BKK 176): 0, or BKE_PASS
fn bk_unwrap -> i64
  h = static BKH
  k = static BKK
  bk_wrapdesc()
  bkc_at(80, 0, 32)
  r = bkc_open(176, 64, h, k)
  for i 22 26
    k.u64[i] = 0
  end
  if r == 0
    for i 0 4
      k.u64[i] = 0
    end
    ret BKE_PASS
  end
  ret 0
endfn

; with the header in BKH and the drive's key in BKK: the lists, and which blocks are free. 0, or what went wrong
fn bk_mount -> i64
  h = static BKH
  k = static BKK
  m = static BKM1
  l = static BKL
  k.u64[12] = h.u64[6]
  k.u64[13] = h.u64[7]
  k.u64[26] = 0
  bk_set(BK_OPEN, 0)
  bk_set(BK_PREV, 0)
  bk_set(BK_VIEW, 0)
  for i 0 8192
    l.u64[i] = 0
  end
  r = bk_head_load()
  if r != 0
    ret r
  end
  r = bk_map_build()
  if r != 0
    ret r
  end
  n = bk_count()
  if n > 0
    r = bk_man_read(n - 1, m)
    if r != 0
      ret r
    end
    bk_set(BK_PREV, 1)
  end
  bk_set(BK_CUR, BK_DATA0)
  bk_set(BK_OPEN, 1)
  ret 0
endfn

; Open the drive: with its password (n bytes of pw) when n is not 0, otherwise with its key, which this computer kept and which
; is in BKK already. The header is there twice, and the second is tried when the first does not lead in. 0, or what went wrong;
; a drive that is not the one the key belongs to reads as damaged
fn bk_open pw:buf n:i64 -> i64
  h = static BKH
  k = static BKK
  kk = static BKNM
  c2 = static BKC2
  bk_set(BK_OPEN, 0)
  for i 0 4
    kk.u64[i] = k.u64[i]
  end
  worst = BKE_NOT
  tried = 0
  for b 0 2
    r = bk_hdr_read(b)
    if r == 0
      ; the same header a second time would give the same answer, after the same long sum
      same = b * tried
      tried = 1
      for i 0 16
        if h.u64[i] != c2.u64[i]
          same = 0
        end
        c2.u64[i] = h.u64[i]
      end
      if same != 0
        r = worst
      end
    end
    if r == 0
      if n != 0
        bk_kdf(pw, n, h.u64[3])
        r = bk_unwrap()
      else
        for i 0 4
          k.u64[i] = kk.u64[i]
        end
      end
      if r == 0
        r = bk_mount()
      end
      if r == 0
        for i 0 4
          kk.u64[i] = 0
        end
        ret 0
      end
    end
    ; of two reasons the one that says more: a wrong password before a damaged list, that before an unreadable drive
    if r == BKE_PASS
      worst = r
    end
    if r == BKE_BAD
      if worst != BKE_PASS
        worst = r
      end
    end
    if r == BKE_IO
      if worst == BKE_NOT
        worst = r
      end
    end
  end
  for i 0 4
    kk.u64[i] = 0
    k.u64[i] = 0
  end
  ret worst
endfn

; word k (0 or 1) of the name of the drive that is open: the 16 random bytes it was given when it was made
fn bk_name k:i64 -> i64
  kk = static BKK
  ret kk.u64[12 + k]
endfn

; forget the drive and its key
fn bk_shut
  k = static BKK
  for i 0 32
    k.u64[i] = 0
  end
  bk_set(BK_OPEN, 0)
  bk_set(BK_PREV, 0)
  bk_set(BK_VIEW, 0)
endfn

; ---------------------------------------------------------------- a new backup drive
; Everything on the drive is given up. The caller has asked, with the drive's maker and size in the question: nothing here asks.
; The first 16 MiB and the last MiB are written over with zeros, so that no other system finds a file system there; what lay in
; between is no longer reachable by name but stays on the drive until backups write over it. 0, or what went wrong
fn bk_format pw:buf n:i64 -> i64
  h = static BKH
  k = static BKK
  io = static BKIO
  c = static BKC
  bk_shut()
  sect = bkh_size()
  bk_set(BK_SECT, sect)
  total = bk_min(sect / 8, BK_MAPMAX)
  if total < BK_DATA0 + 256
    ret BKE_SMALL
  end
  bk_set(BK_BLOCKS, sect / 8)
  for i 0 16384
    io.u64[i] = 0
  end
  wipe = bk_min(sect / 8, 4096)
  b = 0
  while b < wipe
    m = bk_min(wipe - b, BK_IOB)
    if bk_io(1, b, m) != 0
      ret BKE_IO
    end
    b += m
  end
  b = sect / 8 - 256
  while b < sect / 8
    m = bk_min(sect / 8 - b, BK_IOB)
    if bk_io(1, b, m) != 0
      ret BKE_IO
    end
    b += m
  end
  bk_set(BK_BLOCKS, total)
  for i 0 512
    h.u64[i] = 0
  end
  h.u64[0] = 0x50554b42534f454e
  h.u64[1] = 1
  h.u64[2] = total
  h.u64[3] = bk_s(BK_COST)
  r32 = slice h 32 32
  bkh_rand(r32)
  r12 = slice h 64 12
  bkh_rand(r12)
  kd = slice k 0 32
  bkh_rand(kd)
  bk_kdf(pw, n, h.u64[3])
  bk_wrapdesc()
  bkc_at(0, 80, 32)
  bkc_seal(176, 64, k, h)
  for i 22 26
    k.u64[i] = 0
  end
  ; to other systems: a disk with one partition of a kind they do not know, so that none of them offers to set it up
  h[450] = 0x7f
  h[454] = 64
  lim = sect - 64
  if lim > 0xffffffff
    lim = 0xffffffff
  end
  h[458] = lim & 255
  h[459] = (lim >> 8) & 255
  h[460] = (lim >> 16) & 255
  h[461] = (lim >> 24) & 255
  h[510] = 0x55
  h[511] = 0xaa
  for b2 0 2
    for i 0 512
      io.u64[i] = h.u64[i]
    end
    ; the copy first: a drive whose first block is whole has both
    if bk_io(1, 1 - b2, 1) != 0
      ret BKE_IO
    end
  end
  k.u64[12] = h.u64[6]
  k.u64[13] = h.u64[7]
  bk_session()
  for i 0 16
    c.u64[i] = 0
  end
  c.u64[3] = 1
  for t 0 2
    r = bk_head_write()
    if r != 0
      ret r
    end
  end
  ret bk_mount()
endfn

; ---------------------------------------------------------------- the home folder as it is now
; everything in folder dir of the copy of the tree becomes entries from n on, inside entry pidx: how many entries there are then
fn bk_kids dir:i64 pidx:i64 n0:i64 -> i64
  v = static BKV
  m = static BKM0
  x = static BKX
  n = n0
  for i 2 VMAXINO
    b = i * VSTRIDE
    kind = v.u64[b + V_KIND]
    if (kind - 1) u< 2
      if v.u64[b + V_PARENT] == dir
        if n < BK_ENTMAX
          nl = bk_min(v.u64[b + V_NLEN], 31)
          e = 8 + n * 16
          for q 0 16
            m.u64[e + q] = 0
          end
          m.u64[e] = kind | (nl << 8) | (pidx << 32)
          if kind == VKIND_FILE
            m.u64[e + 1] = v.u64[b + V_SIZE]
          end
          m.u64[e + 2] = v.u64[b + V_TIME]
          for q 0 nl
            m[(e + 8) * 8 + q] = v[(b + V_NAME) * 8 + q]
          end
          for q 0 8
            x.u64[n * 8 + q] = 0
          end
          x.u64[n * 8] = i
          x.u64[n * 8 + 1] = v.u64[b + V_VER]
          n += 1
        end
      end
    end
  end
  ret n
endfn

; the entry of the newest backup that has the path of entry e of the list being made, or -1. The folder e is in has been looked up
fn bk_match e:i64 -> i64
  m = static BKM0
  p = static BKM1
  x = static BKX
  if bk_s(BK_PREV) == 0
    ret 0 - 1
  end
  eb = 8 + e * 16
  w = m.u64[eb]
  par = w >> 32
  pp = BK_NONE
  if par != BK_NONE
    pp = x.u64[par * 8 + 3] - 1
    if pp < 0
      ret 0 - 1
    end
  end
  want = (w & 0xffff) | (pp << 32)
  n = p.u64[1]
  for j 0 n
    jb = 8 + j * 16
    if (p.u64[jb] & 0xffffffff0000ffff) == want
      if p.u64[jb + 8] == m.u64[eb + 8]
        if p.u64[jb + 9] == m.u64[eb + 9]
          if p.u64[jb + 10] == m.u64[eb + 10]
            if p.u64[jb + 11] == m.u64[eb + 11]
              ret j
            end
          end
        end
      end
    end
  end
  ret 0 - 1
endfn

; the home folder into the list being made: folders and files, their names and sizes, nothing of what is in the files yet
fn bk_tree
  v = static BKV
  m = static BKM0
  x = static BKX
  c = static BKC
  bkh_enter()
  home = bkh_tree(v)
  bkh_leave()
  bk_set(BK_HOME, home)
  m.u64[1] = 0
  n = bk_kids(home, BK_NONE, 0)
  e = 0
  while e < n
    if bk_ekind(m, e) == 2
      n = bk_kids(x.u64[e * 8], e, n)
    end
    e += 1
  end
  m.u64[0] = 0x5453494c4b42454e
  m.u64[1] = n
  m.u64[2] = 0
  m.u64[3] = c.u64[3]
  m.u64[4] = bkh_now()
  for i 5 8
    m.u64[i] = 0
  end
  files = 0
  blen = 0
  for i 0 n
    x.u64[i * 8 + 3] = bk_match(i) + 1
    if bk_ekind(m, i) == 1
      files += 1
      blen += bk_ew(m, i, 1)
    end
  end
  bk_set(BK_FTOTAL, files)
  bk_set(BK_TOTAL, blen)
endfn

; inside the window: is file i of the home folder still a file, in the folder and under the name the copy of the tree has?
fn bk_there i:i64 -> i64
  v = static BKV
  b = i * VSTRIDE
  if bkh_node(i, V_KIND) != VKIND_FILE
    ret 0
  end
  if bkh_node(i, V_PARENT) != v.u64[b + V_PARENT]
    ret 0
  end
  if bkh_node(i, V_NLEN) != v.u64[b + V_NLEN]
    ret 0
  end
  for q 0 4
    if bkh_node(i, V_NAME + q) != v.u64[b + V_NAME + q]
      ret 0
    end
  end
  ret 1
endfn

; entry e of the list being made gets the bytes that entry j of list src has on the drive: 0, or BKE_MANY
fn bk_reuse e:i64 src:buf j:i64 -> i64
  m = static BKM0
  sb = 8 + j * 16
  eb = 8 + e * 16
  m.u64[eb + 1] = src.u64[sb + 1]
  for q 4 8
    m.u64[eb + q] = src.u64[sb + q]
  end
  xx = src.u64[sb + 3]
  x0 = xx & 0xffffffff
  xc = xx >> 32
  next = m.u64[2]
  if next + xc > BK_EXTMAX
    ret BKE_MANY
  end
  sx = bk_xbase(src)
  mx = bk_xbase(m)
  for q 0 xc
    m.u64[mx + (next + q) * 2] = src.u64[sx + (x0 + q) * 2]
    m.u64[mx + (next + q) * 2 + 1] = src.u64[sx + (x0 + q) * 2 + 1]
  end
  m.u64[eb + 3] = next | (xc << 32)
  m.u64[2] = next + xc
  ret 0
endfn

; is entry j of list src a file with the size and the sum of entry e of the list being made?
fn bk_eq e:i64 src:buf j:i64 -> i64
  m = static BKM0
  sb = 8 + j * 16
  eb = 8 + e * 16
  if (src.u64[sb] & 255) != 1
    ret 0
  end
  for q 4 8
    if src.u64[sb + q] != m.u64[eb + q]
      ret 0
    end
  end
  if src.u64[sb + 1] != m.u64[eb + 1]
    ret 0
  end
  ret 1
endfn

; where the bytes of entry e, whose size and sum are known, are on the drive already: 1 and the entry has them, 0 nowhere,
; below 0 an error (its code, negative)
fn bk_have e:i64 -> i64
  m = static BKM0
  p = static BKM1
  x = static BKX
  j = 0 - 1
  if bk_s(BK_PREV) != 0
    pj = x.u64[e * 8 + 3] - 1
    if pj >= 0
      if bk_eq(e, p, pj) != 0
        j = pj
      end
    end
    if j < 0
      n = p.u64[1]
      for q 0 n
        if j < 0
          if bk_eq(e, p, q) != 0
            j = q
          end
        end
      end
    end
    if j >= 0
      ret 1 - bk_reuse(e, p, j) * 2
    end
  end
  for q 0 e
    if j < 0
      if bk_eq(e, m, q) != 0
        j = q
      end
    end
  end
  if j >= 0
    ret 1 - bk_reuse(e, m, j) * 2
  end
  ret 0
endfn

; inside the window: file e has not changed since the newest backup took it, so it gets what that one has. 1 so it is, 0 it has
; to be read, below 0 an error
fn bk_known e:i64 -> i64
  p = static BKM1
  x = static BKX
  l = static BKL
  pj = x.u64[e * 8 + 3] - 1
  if pj < 0
    ret 0
  end
  ino = x.u64[e * 8]
  lv = bkh_node(ino, V_VER)
  if lv == 0
    ret 0
  end
  if lv != l.u64[ino]
    ret 0
  end
  if bk_there(ino) == 0
    ret 0
  end
  if bk_ekind(p, pj) != 1
    ret 0
  end
  if bkh_node(ino, V_SIZE) != bk_ew(p, pj, 1)
    ret 0
  end
  r = bk_reuse(e, p, pj)
  if r != 0
    ret 0 - r
  end
  x.u64[e * 8 + 1] = lv
  ret 1
endfn

; entry e is not in this backup: it went away, or would not hold still
fn bk_vanish e:i64
  m = static BKM0
  x = static BKX
  eb = 8 + e * 16
  m.u64[eb] = m.u64[eb] & (0 - 256)
  m.u64[eb + 1] = 0
  m.u64[eb + 3] = 0
  x.u64[e * 8 + 1] = 0
  bk_set(BK_SKIPPED, bk_s(BK_SKIPPED) + 1)
endfn

; ---------------------------------------------------------------- room
; the oldest backup is given up: 0, or what went wrong. Never the only one. Uses BKM2
fn bk_prune -> i64
  c = static BKC
  m2 = static BKM2
  m = static BKM0
  n = c.u64[2]
  if n < 2
    ret BKE_FULL
  end
  r = bk_man_read(0, m2)
  bk_set(BK_VIEW, 0)
  if r == BKE_IO
    ret r
  end
  whole = 0
  if r == 0
    whole = 1
    bk_man_mark(m2, 0)
  end
  bk_rec_mark(0, 0)
  w = (n - 1) * 16
  for i 0 w
    c.u64[16 + i] = c.u64[32 + i]
  end
  c.u64[2] = n - 1
  r = bk_head_write()
  if r != 0
    bk_set(BK_OPEN, 0)
    ret r
  end
  bk_set(BK_PRUNED, bk_s(BK_PRUNED) + 1)
  if whole != 0
    ; what the second oldest also uses stays
    r = bk_man_read(0, m2)
    if r == 0
      bk_rec_mark(0, 1)
      bk_man_mark(m2, 1)
      ret 0
    end
  end
  r = bk_map_build()
  if r != 0
    bk_set(BK_OPEN, 0)
    ret r
  end
  bk_man_mark(m, 1)
  ret 0
endfn

; Would nb blocks be free with every backup but the newest given up? When not, giving up older ones helps nobody. The blocks the
; newest one stands on are counted once, each block once however many files share it
fn bk_canfit nb:i64 -> i64
  p = static BKM1
  c = static BKC
  s = static BKS
  n = c.u64[2]
  if n < 2
    ret 0
  end
  if s.u64[BK_KEEP] == 0
    fr = s.u64[BK_FREE]
    bk_man_mark(p, 0)
    bk_rec_mark(n - 1, 0)
    keep = s.u64[BK_FREE] - fr
    bk_man_mark(p, 1)
    bk_rec_mark(n - 1, 1)
    s.u64[BK_KEEP] = keep + 1
  end
  room = s.u64[BK_BLOCKS] - BK_DATA0 - (s.u64[BK_KEEP] - 1) - s.u64[BK_NEW] / 4096
  if room < nb
    ret 0
  end
  ret 1
endfn

; nb free blocks for a file of the list being made, as extents behind the ones it has: how many extents, or -1 and BK_WHY says why
fn bk_room nb:i64 -> i64
  m = static BKM0
  loop
    next = m.u64[2]
    r = bk_alloc(nb, m, bk_xbase(m) + next * 2, BK_EXTMAX - next)
    if r >= 0
      ret r
    end
    if r == 0 - 2
      bk_set(BK_WHY, BKE_MANY)
      ret 0 - 1
    end
    e = BKE_FULL
    if bk_canfit(nb) != 0
      e = bk_prune()
    end
    if e != 0
      bk_set(BK_WHY, e)
      ret 0 - 1
    end
  end
  ret 0 - 1
endfn

; ---------------------------------------------------------------- the files' bytes
; file e, whose bytes are all in BKF: 0, or what went wrong
fn bk_small e:i64 -> i64
  m = static BKM0
  x = static BKX
  f = static BKF
  g = static BKDG
  b = e * 8
  eb = 8 + e * 16
  off = x.u64[b + 2]
  size = x.u64[b + 5]
  m.u64[eb + 1] = size
  bk_sha_begin()
  bk_sha_add(f, off, size)
  bk_sha_end(0)
  for q 0 4
    m.u64[eb + 4 + q] = g.u64[q]
  end
  if size == 0
    ret 0
  end
  h = bk_have(e)
  if h < 0
    ret 0 - h
  end
  if h > 0
    ret 0
  end
  nb = (size + BK_PAY - 1) / BK_PAY
  next = m.u64[2]
  r = bk_room(nb)
  if r < 0
    ret bk_s(BK_WHY)
  end
  m.u64[eb + 3] = next | (r << 32)
  m.u64[eb] = m.u64[eb] | 0x10000
  m.u64[2] = next + r
  bk_set(BK_NEW, bk_s(BK_NEW) + nb * 4096)
  bk_list(2, bk_xbase(m) + next * 2, r)
  if bk_put(f, off, size, 3) != 0
    ret BKE_IO
  end
  ret 0
endfn

; as many files from entry e0 on as BKF holds, read in one go while the desktop stands still, so each is whole. The entry it
; stopped at: one that is too large for BKF (it stands at 3), one that waits for the next round, or the end
fn bk_grab e0:i64 -> i64
  m = static BKM0
  x = static BKX
  f = static BKF
  n = m.u64[1]
  off = 0
  e = e0
  bkh_enter()
  while e < n
    b = e * 8
    if bk_ekind(m, e) == 1
      ino = x.u64[b]
      k = bk_known(e)
      if k < 0
        bk_set(BK_WHY, 0 - k)
        x.u64[b + 4] = 5
        break
      end
      if k == 1
        x.u64[b + 4] = 4
      else
        if bk_there(ino) == 0
          x.u64[b + 4] = 2
        else
          size = bkh_node(ino, V_SIZE)
          if size > BK_STAGE
            x.u64[b + 4] = 3
            break
          end
          if off + size > BK_STAGE
            break
          end
          got = 0
          if size > 0
            w = slice f off size
            got = bkh_read(ino, 0, w, size)
          end
          if got != size
            x.u64[b + 4] = 2
          else
            x.u64[b + 4] = 1
            x.u64[b + 2] = off
            x.u64[b + 5] = size
            x.u64[b + 1] = bkh_node(ino, V_VER)
            off += size
          end
        end
      end
    end
    e += 1
  end
  bkh_leave()
  ret e
endfn

; a piece of large file e, from byte off on, into BKF while the desktop stands still: how many bytes, -1 the file is being changed,
; -2 it is gone. With first, its version and size are noted, and every later piece has to be of that version
fn bk_piece e:i64 off:i64 first:i64 -> i64
  x = static BKX
  f = static BKF
  s = static BKS
  ino = x.u64[e * 8]
  r = 0
  bkh_enter()
  if bk_there(ino) == 0
    r = 0 - 2
  else
    lv = bkh_node(ino, V_VER)
    if first != 0
      s.u64[BK_SVER] = lv
      s.u64[BK_SSIZE] = bkh_node(ino, V_SIZE)
    end
    if lv != s.u64[BK_SVER]
      r = 0 - 1
    else
      n = bk_min(BK_CHUNK, s.u64[BK_SSIZE] - off)
      if n > 0
        w = slice f 0 n
        r = bkh_read(ino, off, w, n)
        if r != n
          r = 0 - 1
        end
      end
    end
  end
  bkh_leave()
  ret r
endfn

; large file e read through once more and sealed into the xn extents from extent x0 on, which hold it: 0, -1 it changed, -2 it is
; gone, above 0 what went wrong
fn bk_pour e:i64 x0:i64 xn:i64 -> i64
  m = static BKM0
  f = static BKF
  g = static BKDG
  size = bk_s(BK_SSIZE)
  eb = 8 + e * 16
  bk_list(2, bk_xbase(m) + x0 * 2, xn)
  bk_sha_begin()
  off = 0
  while off < size
    if bk_s(BK_STOP) != 0
      ret BKE_STOP
    end
    n = bk_piece(e, off, 0)
    if n < 0
      ret n
    end
    if bk_put(f, 0, n, 3) != 0
      ret BKE_IO
    end
    bk_sha_add(f, 0, n)
    off += n
    bk_set(BK_DONE, bk_s(BK_DONE) + n / 2)
  end
  bk_sha_end(32)
  for q 0 4
    if g.u64[4 + q] != m.u64[eb + 4 + q]
      ret 0 - 1
    end
  end
  ret 0
endfn

; one try at large file e: 0 it is in the backup, -1 it changed meanwhile, -2 it is gone, above 0 what went wrong
fn bk_stream_try e:i64 -> i64
  m = static BKM0
  x = static BKX
  f = static BKF
  g = static BKDG
  eb = 8 + e * 16
  bkh_enter()
  k = bk_known(e)
  bkh_leave()
  if k < 0
    ret 0 - k
  end
  if k == 1
    bk_set(BK_DONE, bk_s(BK_DONE) + bk_ew(m, e, 1))
    ret 0
  end
  bk_sha_begin()
  off = 0
  size = 1
  first = 1
  while off < size
    if bk_s(BK_STOP) != 0
      ret BKE_STOP
    end
    n = bk_piece(e, off, first)
    if n < 0
      ret n
    end
    first = 0
    size = bk_s(BK_SSIZE)
    bk_sha_add(f, 0, n)
    off += n
    bk_set(BK_DONE, bk_s(BK_DONE) + n / 2)
  end
  bk_sha_end(0)
  m.u64[eb + 1] = size
  for q 0 4
    m.u64[eb + 4 + q] = g.u64[q]
  end
  x.u64[e * 8 + 1] = bk_s(BK_SVER)
  if size == 0
    ret 0
  end
  h = bk_have(e)
  if h < 0
    ret 0 - h
  end
  if h > 0
    bk_set(BK_DONE, bk_s(BK_DONE) + size / 2)
    ret 0
  end
  nb = (size + BK_PAY - 1) / BK_PAY
  next = m.u64[2]
  xn = bk_room(nb)
  if xn < 0
    ret bk_s(BK_WHY)
  end
  r = bk_pour(e, next, xn)
  if r != 0
    xb = bk_xbase(m) + next * 2
    for q 0 xn
      bk_mark(m.u64[xb + q * 2], m.u64[xb + q * 2 + 1], 0)
    end
    ret r
  end
  m.u64[eb + 3] = next | (xn << 32)
  m.u64[eb] = m.u64[eb] | 0x10000
  m.u64[2] = next + xn
  bk_set(BK_NEW, bk_s(BK_NEW) + nb * 4096)
  ret 0
endfn

; large file e. One that is written to while it is read is tried three times; then the backup keeps the version the newest backup
; has, or leaves the file out when it has none. 0, or what went wrong
fn bk_stream e:i64 -> i64
  m = static BKM0
  p = static BKM1
  x = static BKX
  r = 0 - 1
  mark = bk_s(BK_DONE)
  for t 0 3
    if r == 0 - 1
      bk_set(BK_DONE, mark)
      r = bk_stream_try(e)
    end
  end
  if r > 0
    ret r
  end
  if r == 0
    ret 0
  end
  pj = x.u64[e * 8 + 3] - 1
  if r == 0 - 1
    if pj >= 0
      if bk_ekind(p, pj) == 1
        x.u64[e * 8 + 1] = 0
        bk_set(BK_SKIPPED, bk_s(BK_SKIPPED) + 1)
        ret bk_reuse(e, p, pj)
      end
    end
  end
  bk_vanish(e)
  ret 0
endfn

; every file of the list being made: 0, or what went wrong
fn bk_files -> i64
  m = static BKM0
  x = static BKX
  n = m.u64[1]
  e = 0
  while e < n
    if bk_s(BK_STOP) != 0
      ret BKE_STOP
    end
    e2 = bk_grab(e)
    while e < e2
      st = x.u64[e * 8 + 4]
      if st == 1
        r = bk_small(e)
        if r != 0
          ret r
        end
        bk_set(BK_DONE, bk_s(BK_DONE) + x.u64[e * 8 + 5])
      end
      if st == 2
        bk_vanish(e)
      end
      if st == 4
        bk_set(BK_DONE, bk_s(BK_DONE) + bk_ew(m, e, 1))
      end
      if st != 0
        bk_set(BK_FDONE, bk_s(BK_FDONE) + 1)
      end
      e += 1
    end
    if e < n
      st = x.u64[e * 8 + 4]
      if st == 5
        ret bk_s(BK_WHY)
      end
      if st == 3
        r = bk_stream(e)
        if r != 0
          ret r
        end
        bk_set(BK_FDONE, bk_s(BK_FDONE) + 1)
        e += 1
      end
    end
  end
  ret 0
endfn

; the list being made goes to the drive and into the list of backups: 0, or what went wrong
fn bk_commit -> i64
  m = static BKM0
  c = static BKC
  s = static BKS
  p = static BKM1
  x = static BKX
  l = static BKL
  n = m.u64[1]
  words = 8 + n * 16 + m.u64[2] * 2
  blen = words * 8
  nb = (blen + BK_PAY - 1) / BK_PAY
  while c.u64[2] >= BK_SNAPMAX
    r = bk_prune()
    if r != 0
      ret r
    end
  end
  xn = 0 - 1
  while xn < 0
    xn = bk_alloc(nb, s, BK_T1, 4)
    if xn < 0
      r = BKE_FULL
      if bk_canfit(nb) != 0
        r = bk_prune()
      end
      if r != 0
        ret r
      end
    end
  end
  bk_list(0, BK_T1, xn)
  r = bk_put(m, 0, blen, 2)
  if r == 0
    r = bkh_flush()
  end
  if r != 0
    for j 0 xn
      bk_mark(s.u64[BK_T1 + j * 2], s.u64[BK_T1 + j * 2 + 1], 0)
    end
    ret BKE_IO
  end
  files = 0
  fb = 0
  for e 0 n
    if bk_ekind(m, e) == 1
      files += 1
      fb += bk_ew(m, e, 1)
    end
  end
  i = c.u64[2]
  b = 16 + i * 16
  for q 0 16
    c.u64[b + q] = 0
  end
  id = c.u64[3]
  c.u64[b] = id
  c.u64[b + 1] = m.u64[4]
  c.u64[b + 2] = files
  c.u64[b + 3] = fb
  c.u64[b + 4] = s.u64[BK_NEW] + nb * 4096
  c.u64[b + 5] = blen
  c.u64[b + 6] = xn
  for q 0 8
    c.u64[b + 8 + q] = s.u64[BK_T1 + q]
  end
  c.u64[2] = i + 1
  c.u64[3] = id + 1
  r = bk_head_write()
  if r != 0
    ; whether it got there is not known: the drive is read anew before anything else is written
    s.u64[BK_OPEN] = 0
    ret r
  end
  for q 0 words
    p.u64[q] = m.u64[q]
  end
  s.u64[BK_PREV] = 1
  for e 0 n
    if bk_ekind(m, e) == 1
      l.u64[x.u64[e * 8]] = x.u64[e * 8 + 1]
    end
  end
  ret 0
endfn

; a backup of the home folder as it is now: 0, or what went wrong. Whatever goes wrong, what the drive held before is as it was
fn bk_backup -> i64
  m = static BKM0
  if bk_s(BK_OPEN) == 0
    ret BKE_SHUT
  end
  bk_set(BK_DONE, 0)
  bk_set(BK_FDONE, 0)
  bk_set(BK_PRUNED, 0)
  bk_set(BK_NEW, 0)
  bk_set(BK_SKIPPED, 0)
  bk_set(BK_KEEP, 0)
  bk_session()
  bk_tree()
  r = bk_files()
  if r == 0
    r = bk_commit()
  end
  if r != 0
    if bk_s(BK_OPEN) != 0
      ; the blocks this run took are free again
      n = m.u64[1]
      xb = bk_xbase(m)
      for e 0 n
        w = bk_ew(m, e, 0)
        if (w & 0x10000) != 0
          xx = bk_ew(m, e, 3)
          x0 = xx & 0xffffffff
          xc = xx >> 32
          for q 0 xc
            bk_mark(m.u64[xb + (x0 + q) * 2], m.u64[xb + (x0 + q) * 2 + 1], 0)
          end
        end
      end
    end
  end
  ret r
endfn

; ---------------------------------------------------------------- looking at a backup, and putting files back
; the list of files of backup i is the one being looked at: 0, or what went wrong
fn bk_view i:i64 -> i64
  m = static BKM2
  bk_set(BK_VIEW, 0)
  if bk_s(BK_OPEN) == 0
    ret BKE_SHUT
  end
  r = bk_man_read(i, m)
  if r == 0
    bk_set(BK_VIEW, i + 1)
  end
  ret r
endfn

; the folder of the home folder that entry e of the backup being looked at goes into: its number, 0 none, -1 it would be made
fn bk_rdest e:i64 -> i64
  m = static BKM2
  x = static BKX
  par = bk_eparent(m, e)
  if par == BK_NONE
    ret bk_s(BK_HOME)
  end
  ret x.u64[par * 8]
endfn

; folder e of the backup being looked at: found in the home folder, or made (not when only counting)
fn bk_rdir e:i64 mode:i64
  m = static BKM2
  x = static BKX
  dp = bk_rdest(e)
  x.u64[e * 8] = 0
  if dp == 0
    ret
  end
  if dp < 0
    x.u64[e * 8] = dp
    ret
  end
  nl = (bk_ew(m, e, 0) >> 8) & 255
  no = (16 + e * 16) * 8
  nm = slice m no nl
  bkh_enter()
  i = bkh_find(dp, nm)
  if i != 0
    if bkh_node(i, V_KIND) != VKIND_DIR
      i = 0
    end
  else
    if mode == 0
      i = 0 - 1
    else
      i = bkh_make(dp, nm, VKIND_DIR)
      if i == 0
        bk_set(BK_RFAIL, bk_s(BK_RFAIL) + 1)
      end
    end
  end
  bkh_leave()
  x.u64[e * 8] = i
endfn

; does file ex of the home folder, of version ver, hold the bytes of entry e of the backup being looked at? Their sizes are the same
fn bk_rsame ex:i64 ver:i64 e:i64 -> i64
  m = static BKM2
  f = static BKF
  g = static BKDG
  size = bk_ew(m, e, 1)
  bk_sha_begin()
  off = 0
  while off < size
    n = bk_min(BK_CHUNK, size - off)
    w = slice f 0 n
    got = 0
    bkh_enter()
    if bkh_node(ex, V_KIND) == VKIND_FILE
      if bkh_node(ex, V_VER) == ver
        got = bkh_read(ex, off, w, n)
      end
    end
    bkh_leave()
    if got != n
      ret 0
    end
    bk_sha_add(f, 0, n)
    off += n
  end
  bk_sha_end(0)
  for q 0 4
    if g.u64[q] != bk_ew(m, e, 4 + q)
      ret 0
    end
  end
  ret 1
endfn

; file t of the home folder is taken away again
fn bk_rdrop t:i64
  bkh_enter()
  bkh_remove(t)
  bkh_leave()
endfn

; the bytes of entry e of the backup being looked at into a new file in folder dp, under a passing name: its number, 0 when it
; could not be done (the file is damaged on the drive, or the home folder has no room), below 0 the drive could not be read
fn bk_rwrite e:i64 dp:i64 -> i64
  m = static BKM2
  f = static BKF
  g = static BKDG
  nb = static BKNM
  nb.u64[0] = 0x747261702d6b622e
  tn = slice nb 0 8
  bkh_enter()
  t = bkh_find(dp, tn)
  if t != 0
    bkh_remove(t)
  end
  t = bkh_make(dp, tn, VKIND_FILE)
  bkh_leave()
  if t == 0
    ret 0
  end
  size = bk_ew(m, e, 1)
  xx = bk_ew(m, e, 3)
  xw = bk_xbase(m) + (xx & 0xffffffff) * 2
  xc = xx >> 32
  bk_list(3, xw, xc)
  bk_sha_begin()
  off = 0
  while off < size
    n = bk_min(BK_CHUNK, size - off)
    r = bk_get(f, 0, n, 3)
    if r != 0
      bk_rdrop(t)
      if r == 0 - 74
        ret 0
      end
      ret 0 - 1
    end
    if bk_s(BK_STOP) != 0
      bk_rdrop(t)
      ret 0 - 2
    end
    bk_sha_add(f, 0, n)
    w = slice f 0 n
    bkh_enter()
    got = bkh_write(t, off, w, n)
    bkh_leave()
    if got != n
      bk_rdrop(t)
      ret 0
    end
    off += n
    bk_set(BK_DONE, bk_s(BK_DONE) + n)
  end
  bk_sha_end(0)
  for q 0 4
    if g.u64[q] != bk_ew(m, e, 4 + q)
      bk_rdrop(t)
      ret 0
    end
  end
  ret t
endfn

; inside the window: file t gets the name of entry e with a number in it, the first of (2) to (9) that is free in folder dp: 1, or 0
fn bk_ralt t:i64 e:i64 dp:i64 -> i64
  m = static BKM2
  nb = static BKNM
  nl = (bk_ew(m, e, 0) >> 8) & 255
  o = (16 + e * 16) * 8
  ; where the ending starts
  dot = nl
  for q 1 nl
    if m[o + q] == 46
      dot = q
    end
  end
  ext = nl - dot
  if ext > 12
    dot = nl
    ext = 0
  end
  stem = bk_min(dot, 31 - 4 - ext)
  for k 2 10
    for q 0 stem
      nb[q] = m[o + q]
    end
    nb[stem] = 32
    nb[stem + 1] = 40
    nb[stem + 2] = 48 + k
    nb[stem + 3] = 41
    for q 0 ext
      nb[stem + 4 + q] = m[o + dot + q]
    end
    al = stem + 4 + ext
    an = slice nb 0 al
    if bkh_find(dp, an) == 0
      ret bkh_rename(t, an)
    end
  end
  ret 0
endfn

; file e of the backup being looked at, as the mode says: 0, or what went wrong with the drive. What becomes of the file is counted
fn bk_rfile e:i64 mode:i64 -> i64
  m = static BKM2
  s = static BKS
  dp = bk_rdest(e)
  size = bk_ew(m, e, 1)
  if dp == 0
    s.u64[BK_RFAIL] = s.u64[BK_RFAIL] + 1
    ret 0
  end
  if dp < 0
    s.u64[BK_RPUT] = s.u64[BK_RPUT] + 1
    ret 0
  end
  nl = (bk_ew(m, e, 0) >> 8) & 255
  no = (16 + e * 16) * 8
  nm = slice m no nl
  bkh_enter()
  ex = bkh_find(dp, nm)
  exk = 0
  exv = 0
  exs = 0
  if ex != 0
    exk = bkh_node(ex, V_KIND)
    exv = bkh_node(ex, V_VER)
    exs = bkh_node(ex, V_SIZE)
  end
  bkh_leave()
  if exk == VKIND_DIR
    s.u64[BK_RFAIL] = s.u64[BK_RFAIL] + 1
    ret 0
  end
  if ex != 0
    if exs == size
      if bk_rsame(ex, exv, e) != 0
        s.u64[BK_RSAME] = s.u64[BK_RSAME] + 1
        s.u64[BK_DONE] = s.u64[BK_DONE] + size
        ret 0
      end
    end
    s.u64[BK_RDIFF] = s.u64[BK_RDIFF] + 1
    if mode < 2
      ret 0
    end
  else
    if mode == 0
      s.u64[BK_RPUT] = s.u64[BK_RPUT] + 1
      ret 0
    end
  end
  t = bk_rwrite(e, dp)
  if t == 0 - 1
    ret BKE_IO
  end
  if t == 0 - 2
    ret BKE_STOP
  end
  if t == 0
    s.u64[BK_RFAIL] = s.u64[BK_RFAIL] + 1
    ret 0
  end
  ; the name it is to have. A file that is there is replaced only when that was asked for and it was there from the start
  ok = 0
  bkh_enter()
  now = bkh_find(dp, nm)
  if now == 0
    ok = bkh_rename(t, nm)
  else
    if mode == 3
      if ex != 0
        if bkh_node(now, V_KIND) == VKIND_FILE
          bkh_remove(now)
          ok = bkh_rename(t, nm)
        end
      end
    end
    if ok == 0
      ok = bk_ralt(t, e, dp)
    end
  end
  if ok == 0
    bkh_remove(t)
  end
  bkh_leave()
  if ok == 0
    s.u64[BK_RFAIL] = s.u64[BK_RFAIL] + 1
  else
    s.u64[BK_RPUT] = s.u64[BK_RPUT] + 1
  end
  ret 0
endfn

; Put back entry sel of the backup being looked at with everything in it, or everything (sel -1), to where it was. mode 0 only
; counts what would happen; 1 puts back what is missing and leaves alone every file that is there and differs; 2 puts such a file
; beside the one that is there, with a number in its name; 3 puts it in its place. A file that is there and the same is never
; written. 0, or what went wrong; the counts are in BKS
fn bk_restore sel:i64 mode:i64 -> i64
  m = static BKM2
  x = static BKX
  if bk_s(BK_OPEN) == 0
    ret BKE_SHUT
  end
  if bk_s(BK_VIEW) == 0
    ret BKE_WHICH
  end
  n = m.u64[1]
  if sel != 0 - 1
    if sel u>= n
      ret BKE_WHICH
    end
    if bk_ekind(m, sel) == 0
      ret BKE_WHICH
    end
  end
  for k 24 28
    bk_set(k, 0)
  end
  total = 0
  files = 0
  for e 0 n
    w = 0
    par = bk_eparent(m, e)
    if sel == 0 - 1
      w = 1
    end
    if e == sel
      w = 1
    end
    if par != BK_NONE
      if x.u64[par * 8 + 1] == 1
        w = 1
      end
    end
    x.u64[e * 8] = 0
    x.u64[e * 8 + 1] = w
    if w == 1
      if bk_ekind(m, e) == 1
        total += bk_ew(m, e, 1)
        files += 1
      end
    end
  end
  if sel != 0 - 1
    a = bk_eparent(m, sel)
    while a != BK_NONE
      x.u64[a * 8 + 1] = 2
      a = bk_eparent(m, a)
    end
  end
  bk_set(BK_TOTAL, total)
  bk_set(BK_FTOTAL, files)
  bk_set(BK_DONE, 0)
  bk_set(BK_FDONE, 0)
  bkh_enter()
  home = bkh_home()
  bkh_leave()
  bk_set(BK_HOME, home)
  for e 0 n
    if bk_s(BK_STOP) != 0
      ret BKE_STOP
    end
    w = x.u64[e * 8 + 1]
    k = bk_ekind(m, e)
    if w != 0
      if k == 2
        bk_rdir(e, mode)
      end
      if k == 1
        if w == 1
          r = bk_rfile(e, mode)
          if r != 0
            ret r
          end
          bk_set(BK_FDONE, bk_s(BK_FDONE) + 1)
        end
      end
    end
  end
  ret 0
endfn
