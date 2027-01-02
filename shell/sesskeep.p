; shell/sesskeep.p (compact P-Type): what comes back after something was closed (shell/session.p), on the drive. The whole system only.
; In /session, beside /home: no app, no agent and no backup of the home folder can open it, and it is on the sealed volume like everything else.
;   /session/p000 to p639   the pieces, one tab each. A file is written once and never changed
;   /session/index          the records of the windows and of the closed tabs, and which pieces they speak of, with a sum of it all
;   /session/index.n        the same while it is being written: it takes the other's name when it is whole
;   /session/back           there while the windows come back after a start. Found at a start, they did not all do so the last time: then
;                           nothing opens by itself, and each app has its tabs when the person opens it
; The order makes it safe: the new pieces, the new index, and only then the files of pieces nobody speaks of any more go.
const SEK_MARK 0x31534553534e
static SEKP 32
static SEKQ 32
static SEKH 128
; 0 1: the folder is there; 1 not before this time (ms_now), after a drive that was full; 2 the sum while an index is written or read; 3 when the
; mark for coming back may go, 0 there is none; 4 1: windows are to come back once the person is in
static SEKW 64

fn sek k:i64 -> i64
  t = static SEKW
  ret t.u64[k]
endfn
fn sek_set k:i64 v:i64
  t = static SEKW
  t.u64[k] = v
endfn
; "/session/" and "p" with three digits, or what: 1 index, 2 index.n, 3 back; how many letters
fn sek_path o:buf what:i64 i:i64 -> i64
  o.u64[0] = 0x6e6f69737365732f
  o.u64[1] = 0x2f
  if what == 0
    o[9] = 112
    o[10] = 48 + i / 100
    o[11] = 48 + i / 10 % 10
    o[12] = 48 + i % 10
    ret 13
  end
  if what == 3
    o[9] = 98
    o[10] = 97
    o[11] = 99
    o[12] = 107
    ret 13
  end
  o[9] = 105
  o[10] = 110
  o[11] = 100
  o[12] = 101
  o[13] = 120
  if what == 1
    ret 14
  end
  o[14] = 46
  o[15] = 110
  ret 16
endfn
; debug console, for the tests: 'z', what, and a number up to 9
fn sek_say what:i64 n:i64 !hw
  outb 0xe9 122
  outb 0xe9 what
  n = imin(n, 9) + 48
  outb 0xe9 n
endfn
fn sek_dir !hw
  if sek(0) != 0
    ret
  end
  p = static SEKP
  n = sek_path(p, 1, 0)
  rc = vfs_mkdir(p, 8)
  sek_set(0, 1)
endfn

; n words of b from a on, to or from the file. 1 when all of them went
fn sek_put fd:i64 b:buf a:i64 n:i64 -> i64 !hw
  h = sek(2)
  for k 0 n
    h = (h ^ b.u64[a + k]) * 0x100000001b3
    h = h ^ h >> 31
  end
  sek_set(2, h)
  o = a * 8
  e = n * 8
  i = 0
  while i < e
    m = imin(e - i, 4096)
    at = o + i
    s = slice b at m
    if vfs_write(fd, s, m) != m
      ret 0
    end
    i += m
  end
  ret 1
endfn
fn sek_get fd:i64 b:buf a:i64 n:i64 -> i64 !hw
  o = a * 8
  e = n * 8
  i = 0
  while i < e
    m = imin(e - i, 4096)
    at = o + i
    s = slice b at m
    if vfs_read(fd, s, m) != m
      ret 0
    end
    i += m
  end
  h = sek(2)
  for k 0 n
    h = (h ^ b.u64[a + k]) * 0x100000001b3
    h = h ^ h >> 31
  end
  sek_set(2, h)
  ret 1
endfn
; the index. Its first words: the mark, how many windows, how many closed tabs, the count of closings, the number of the last that closed in
; one go. Then each window: its 160 first words and 40 for each tab; each closed tab: TC_W words; for each piece spoken of: its number, its
; bytes, what they add up to; a 0 - 1 and the sum of everything before it
fn sek_index fd:i64 -> i64 !hw
  h = static SEKH
  e = static SER
  c = static TSC
  nw = 0
  nc = 0
  for r 0 SER_N
    if ser(r, 0) != 0
      nw += 1
    end
  end
  for i 0 TC_N
    if c.u64[i * TC_W] != 0
      nc += 1
    end
  end
  sek_set(2, 1)
  h.u64[0] = SEK_MARK
  h.u64[1] = nw
  h.u64[2] = nc
  h.u64[3] = sev(0)
  h.u64[4] = sev(11)
  if sek_put(fd, h, 0, 8) == 0
    ret 0
  end
  for r 0 SER_N
    if ser(r, 0) != 0
      if sek_put(fd, e, r * SER_W, 160 + ser(r, 12) * 40) == 0
        ret 0
      end
    end
  end
  for i 0 TC_N
    if c.u64[i * TC_W] != 0
      if sek_put(fd, c, i * TC_W, TC_W) == 0
        ret 0
      end
    end
  end
  for i 0 SEB_N
    if seb(i, 0) != 0
      h.u64[0] = i
      h.u64[1] = seb(i, 0)
      h.u64[2] = seb(i, 2)
      if sek_put(fd, h, 0, 3) == 0
        ret 0
      end
    end
  end
  h.u64[0] = 0 - 1
  h.u64[1] = 0
  h.u64[2] = sek(2)
  ret sek_put(fd, h, 0, 3)
endfn
fn sek_piece i:i64 -> i64 !hw
  p = static SEKP
  n = sek_path(p, 0, i)
  fd = vfs_open(p, n, 14)
  if fd < 0
    ret 0
  end
  b = static SEP
  a = seb(i, 1)
  e = seb(i, 0)
  ok = 1
  k = 0
  while k < e
    m = imin(e - k, 65536)
    at = a + k
    s = slice b at m
    if vfs_write(fd, s, m) != m
      ok = 0
      break
    end
    k += m
  end
  rc = vfs_close(fd)
  if ok == 0
    rc = vfs_unlink(p, n)
  end
  ret ok
endfn
; the person wants nothing kept: nothing of it stays on the drive
fn sek_wipe !hw
  p = static SEKP
  n = sek_path(p, 1, 0)
  rc = vfs_unlink(p, n)
  for i 0 SEB_N
    if seb(i, 3) != 0
      n = sek_path(p, 0, i)
      rc = vfs_unlink(p, n)
      seb_set(i, 3, 0)
    end
  end
  rc = vfs_sync()
  sek_say(119, 0)
endfn
; everything that is new goes onto the drive. 1 when it is there
fn sek_all -> i64 !hw
  se_sweep()
  if se_mode() == SEP_OFF
    sek_wipe()
    ret 1
  end
  sek_dir()
  for i 0 SEB_N
    if seb(i, 0) != 0
      if seb(i, 3) == 0
        if sek_piece(i) == 0
          ret 0
        end
        seb_set(i, 3, 1)
      end
    end
  end
  p = static SEKP
  q = static SEKQ
  n = sek_path(p, 2, 0)
  fd = vfs_open(p, n, 14)
  if fd < 0
    ret 0
  end
  ok = sek_index(fd)
  rc = vfs_close(fd)
  if ok == 0
    rc = vfs_unlink(p, n)
    ret 0
  end
  m = sek_path(q, 1, 0)
  if vfs_rename(p, n, q, m) != 0
    ret 0
  end
  ; nobody speaks of these any more
  for i 0 SEB_N
    if seb(i, 0) == 0
      if seb(i, 3) != 0
        n = sek_path(p, 0, i)
        rc = vfs_unlink(p, n)
        seb_set(i, 3, 0)
      end
    end
  end
  rc = vfs_sync()
  ret 1
endfn
; every shell tick
fn sek_tick !hw
  p = static SEKP
  if sek(4) != 0
    ; the person is in: now they come back (sek_boot held them)
    if gget(G_STAGE) == ST_DESK
      n = sek_path(p, 3, 0)
      fd = vfs_open(p, n, 14)
      if fd >= 0
        rc = vfs_close(fd)
        rc = vfs_sync()
      end
      sek_set(3, 1)
      sek_set(4, 0)
      sev_set(6, 0)
    end
  end
  if sek(3) != 0
    if sev(5) != 0
      sek_set(3, ms_now() + 8000)
    end
    if ms_now() > sek(3)
      ; they are back, and the system still runs
      sek_back()
    end
  end
  if sev(4) == 0
    ret
  end
  if ms_now() < sek(1)
    ret
  end
  ; while windows still come back the drive keeps what it has
  if sev(5) != 0
    if gget(G_STAGE) == ST_DESK
      ret
    end
  end
  sek_save()
endfn
fn sek_back !hw
  p = static SEKP
  n = sek_path(p, 3, 0)
  rc = vfs_unlink(p, n)
  sek_set(3, 0)
endfn
fn sek_save !hw
  sev_set(4, 0)
  sek_set(1, ms_now() + 1000)
  sev_set(13, 1)
  if sek_all() == 0
    sev_set(13, 0)
    ; the drive is full or does not answer: again in a while. What it has stays as it was
    sev_set(4, 1)
    sek_set(1, ms_now() + 20000)
    sek_say(102, 0)
    ret
  end
  n = 0
  for r 0 SER_N
    if ser(r, 0) != 0
      n += 1
    end
  end
  sek_say(115, n)
endfn
; the machine goes off now
fn sek_final !hw
  if sek(3) != 0
    sek_back()
  end
  if sev(4) != 0
    sek_save()
  end
endfn

; ---------------------------------------------------------------- at the start, before anyone is in
fn sek_read fd:i64 -> i64 !hw
  h = static SEKH
  e = static SER
  c = static TSC
  sek_set(2, 1)
  if sek_get(fd, h, 0, 8) == 0
    ret 0
  end
  if h.u64[0] != SEK_MARK
    ret 0
  end
  nw = h.u64[1]
  nc = h.u64[2]
  if nw u> SER_N
    ret 0
  end
  if nc u> TC_N
    ret 0
  end
  sev_set(0, h.u64[3])
  sev_set(11, h.u64[4])
  for r 0 nw
    if sek_get(fd, e, r * SER_W, 160) == 0
      ret 0
    end
    n = ser(r, 12)
    if n u> TSN
      ret 0
    end
    if sek_get(fd, e, r * SER_W + 160, n * 40) == 0
      ret 0
    end
  end
  for i 0 nc
    if sek_get(fd, c, i * TC_W, TC_W) == 0
      ret 0
    end
  end
  loop
    was = sek(2)
    if sek_get(fd, h, 0, 3) == 0
      ret 0
    end
    i = h.u64[0]
    if i == 0 - 1
      if h.u64[2] == was
        ret 1
      end
      ret 0
    end
    if i u>= SEB_N
      ret 0
    end
    if h.u64[1] - 1 u>= SE_POOL / 8
      ret 0
    end
    seb_set(i, 0, h.u64[1])
    seb_set(i, 2, h.u64[2])
    seb_set(i, 3, 1)
  end
  ret 0
endfn
; piece i from its file to a in the store: 1 when it is the one the index speaks of
fn sek_load i:i64 a:i64 -> i64 !hw
  p = static SEKP
  n = sek_path(p, 0, i)
  fd = vfs_open(p, n, O_READ)
  if fd < 0
    ret 0
  end
  b = static SEP
  e = seb(i, 0)
  b.u64[(a + e - 1) / 8] = 0
  k = 0
  while k < e
    m = imin(e - k, 65536)
    at = a + k
    s = slice b at m
    g = vfs_read(fd, s, m)
    if g <= 0
      break
    end
    k += g
  end
  rc = vfs_close(fd)
  if k != e
    ret 0
  end
  if se_sum(b, a, e) != seb(i, 2)
    ret 0
  end
  seb_set(i, 1, a)
  ret 1
endfn
; a piece that did not come whole is nowhere spoken of
fn sek_lost i:i64
  seb_set(i, 0, 0)
  c = static TSC
  for k 0 TC_N
    if c.u64[k * TC_W + 1] == i + 1
      c.u64[k * TC_W] = 0
    end
  end
  e = static SER
  for r 0 SER_N
    if ser(r, 0) != 0
      p = 0
      while p < ser(r, 12)
        if ser(r, 160 + p * 40) == i + 1
          n = ser(r, 12) - 1
          a = r * SER_W + 160 + p * 40
          z = r * SER_W + 160 + n * 40
          while a < z
            e.u64[a] = e.u64[a + 40]
            a += 1
          end
          ser_set(r, 12, n)
          if ser(r, 13) >= p
            ser_set(r, 13, imax(ser(r, 13) - 1, 0))
          end
        else
          p += 1
        end
      end
    end
  end
endfn
fn sek_none
  for r 0 SER_N
    ser_set(r, 0, 0)
  end
  c = static TSC
  for i 0 TC_N
    c.u64[i * TC_W] = 0
  end
  for i 0 SEB_N
    seb_set(i, 0, 0)
  end
endfn
fn sek_boot !hw
  p = static SEKP
  n = sek_path(p, 1, 0)
  fd = vfs_open(p, n, O_READ)
  ok = 0
  if fd >= 0
    ok = sek_read(fd)
    rc = vfs_close(fd)
  end
  if ok == 0
    sek_none()
  end
  a = 0
  for i 0 SEB_N
    if seb(i, 0) != 0
      w = (seb(i, 0) + 7) / 8 * 8
      good = 0
      if a + w <= SE_POOL
        good = sek_load(i, a)
      end
      if good != 0
        a += w
      else
        sek_lost(i)
      end
    else
      ; a file nobody speaks of: the machine went off before it could be taken away
      n = sek_path(p, 0, i)
      if ok != 0
        if vfs_stat(p, n) == 0
          seb_set(i, 3, 1)
        end
      end
    end
  end
  se_start()
  nw = 0
  for r 0 SER_N
    if ser(r, 0) == 3
      nw += 1
    end
  end
  ; did it go wrong the last time?
  n = sek_path(p, 3, 0)
  if vfs_stat(p, n) == 0
    for r 0 SER_N
      if ser(r, 0) == 3
        sev_set(0, sev(0) + 1)
        ser_set(r, 0, 2)
        ser_set(r, 11, sev(0))
      end
    end
    rc = vfs_unlink(p, n)
    sev_set(4, 1)
    sek_say(120, nw)
    ret
  end
  if nw != 0
    sek_set(4, 1)
    sev_set(6, 1 << 60)
  end
  sev_set(13, 1)
  ; 'zl' and how many windows are to come back
  sek_say(108, nw)
endfn
