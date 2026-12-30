; The reader of FAT and exFAT volumes (pkg/usbdrive/a_fat.p) as a Linux program, for tests/test_stick.py. Standard input: a
; drive image, whole. Standard output, one line for each thing found, folders in the order they are met:
;   V kind            the volume that was opened (0 none, 1 FAT12, 2 FAT16, 3 FAT32, 4 exFAT)
;   D path            a folder                    F path size sum     a file, its bytes added up (FNV-1a, 16 hex digits)
;   E path            a folder or file that could not be read to its end      M path      a folder with more than is listed
; It must end by itself whatever the image holds: the test feeds it damaged ones.
static IMG 100663296
static IMGN 8
static OUT 65536
static OUTN 8
static HQ 4194304
static HQN 16
static HP 1024
static HD 4096
static HNM 128
static HWORK 8
const HQMAX 4096

fn flush !os
  o = static OUT
  n = static OUTN
  k = n.u64[0]
  if k != 0
    s = slice o 0 k
    r = syscall 1 1 s
  end
  n.u64[0] = 0
endfn

fn putc c:i64 !os
  o = static OUT
  n = static OUTN
  k = n.u64[0]
  o[k] = c
  k += 1
  n.u64[0] = k
  if k u>= 60000
    flush()
  end
endfn

fn putn v:i64 !os
  b = static HNM
  k = 0
  loop
    b[k] = 48 + urem(v, 10)
    v = udiv(v, 10)
    k += 1
    if v == 0
      break
    end
  end
  while k > 0
    k -= 1
    putc(b[k])
  end
endfn

fn puth v:i64 !os
  for i 0 16
    d = (v >> ((15 - i) * 4)) & 15
    if d < 10
      putc(48 + d)
    else
      putc(87 + d)
    end
  end
endfn

; the drive: sectors of the image
fn stk_io lba:i64 n:i64 dst:buf -> i64
  m = static IMG
  t = static IMGN
  total = t.u64[0] >> 9
  if lba u>= total
    ret 0
  end
  if lba + n u> total
    ret 0
  end
  nb = n * 512
  for i 0 nb
    dst[i] = m[lba * 512 + i]
  end
  ret 1
endfn

; the line's letter, then HP's first n bytes
fn line c:i64 n:i64 !os
  p = static HP
  putc(c)
  putc(32)
  for i 0 n
    putc(p[i])
  end
endfn

; path of queue record q into HP, then '/' and the name of entry i; the length, or 0 when it is too long
fn path_of q:i64 i:i64 -> i64
  hq = static HQ
  p = static HP
  nm = static HNM
  n = hq.u64[q * 128 + 3]
  for k 0 n
    p[k] = hq[q * 1024 + 64 + k]
  end
  p[n] = 47
  n += 1
  m = stk_ename(i, nm)
  if n + m > 900
    ret 0
  end
  for k 0 m
    p[n + k] = nm[k]
  end
  ret n + m
endfn

fn main -> i64 !os
  m = static IMG
  t = static IMGN
  hq = static HQ
  qn = static HQN
  d = static HD
  p = static HP
  got = 0
  loop
    room = 100663296 - got
    if room == 0
      break
    end
    s = slice m got room
    r = syscall 0 0 s
    if r <= 0
      break
    end
    got += r
  end
  t.u64[0] = got
  kind = stk_mount(got >> 9)
  putc(86)
  putc(32)
  putn(kind)
  putc(10)
  if kind == 0
    flush()
    ret 0
  end
  ; record 0 is the root: an empty path
  hq.u64[0] = 0
  hq.u64[3] = 0
  hq.u64[4] = 1
  qn.u64[0] = 1
  q = 0
  while q < qn.u64[0]
    wk = static HWORK
    if wk.u64[0] > 20000
      break
    end
    n = 0
    if hq.u64[q * 128 + 4] != 0
      n = stk_list_root()
    else
      n = stk_list_dir(hq.u64[q * 128], hq.u64[q * 128 + 1], hq.u64[q * 128 + 2])
    end
    if n < 0
      pl = hq.u64[q * 128 + 3]
      for k 0 pl
        p[k] = hq[q * 1024 + 64 + k]
      end
      line(69, pl)
      putc(10)
      n = stk_count()
    end
    if stk_more() != 0
      pl = hq.u64[q * 128 + 3]
      for k 0 pl
        p[k] = hq[q * 1024 + 64 + k]
      end
      line(77, pl)
      putc(10)
    end
    for i 0 n
      pl = path_of(q, i)
      ; a damaged volume can name the same folders for ever: 20,000 things are looked at and no more
      wk = static HWORK
      wk.u64[0] = wk.u64[0] + 1
      if wk.u64[0] > 20000
        pl = 0
      end
      if pl != 0
        if stk_e(i, STK_K) == 2
          line(68, pl)
          putc(10)
          w = qn.u64[0]
          if w < HQMAX
            hq.u64[w * 128] = stk_e(i, STK_CLUS)
            hq.u64[w * 128 + 1] = stk_e(i, STK_FLAGS)
            hq.u64[w * 128 + 2] = stk_e(i, STK_SIZE)
            hq.u64[w * 128 + 3] = pl
            hq.u64[w * 128 + 4] = 0
            for k 0 pl
              hq[w * 1024 + 64 + k] = p[k]
            end
            qn.u64[0] = w + 1
          end
        else
          stk_f_entry(1, i)
          h = 0xcbf29ce484222325
          bad = 0
          loop
            r = stk_f_read(1, d)
            if r == 0
              break
            end
            if r < 0
              bad = 1
              break
            end
            for k 0 r
              h = (h ^ d[k]) * 0x100000001b3
            end
          end
          if bad != 0
            line(69, pl)
          else
            line(70, pl)
            putc(32)
            putn(stk_e(i, STK_SIZE))
            putc(32)
            puth(h)
          end
          putc(10)
        end
      end
    end
    q += 1
  end
  flush()
  ret 0
endfn
