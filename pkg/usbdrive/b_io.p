; pkg/usbdrive/b_io.p: the sectors a_fat.p asks for, from the desktop (shell/stick.p). What was read last is kept, and a reader that
; goes straight on is given more at once.
;   USD_IO: 0 the drive (0 to 7), 1 the first sector that is kept + 1, 2 how many are kept
static USD_IO 64
static USD_W 28672

fn usd_io_drive d:i64
  t = static USD_IO
  t.u64[0] = d
  t.u64[1] = 0
  t.u64[2] = 0
endfn

; wait until the desktop is done with a read or a piece of a file: how it ended, or -1 after some five seconds
fn usd_wait -> i64
  for i 0 500
    r = stick_state()
    if r != 0 - 1
      ret r
    end
    stick_nap()
  end
  ret -1
endfn

; have cnt sectors from lba on kept: 1 when they are
fn usd_fetch lba:i64 cnt:i64 -> i64
  t = static USD_IO
  w = static USD_W
  t.u64[1] = 0
  ; twice, because another stick that is plugged in just now may have taken the turn
  for go 0 2
    if usd_wait() < 0
      ret 0
    end
    r = stick_ask(t.u64[0], lba, cnt)
    if r == 2
      ret 0
    end
    if r == 0
      if usd_wait() != 0
        ret 0
      end
      got = 0
      want = cnt * 512
      while got < want
        m = imin(want - got, 3584)
        s = slice w got m
        if stick_take(got, s) != m
          break
        end
        got += m
      end
      if got == want
        t.u64[1] = lba + 1
        t.u64[2] = cnt
        ret 1
      end
    end
  end
  ret 0
endfn

fn usd_io lba:i64 n:i64 dst:buf -> i64
  t = static USD_IO
  w = static USD_W
  total = usd_v(11)
  if lba u>= total
    ret 0
  end
  if n u> total - lba
    ret 0
  end
  first = t.u64[1] - 1
  have = t.u64[2]
  ok = 0
  if first >= 0
    if lba >= first
      if lba + n <= first + have
        ok = 1
      end
    end
  end
  if ok == 0
    cnt = 7
    if n > 7
      cnt = 14
    end
    if first >= 0
      if lba >= first
        if lba <= first + have
          cnt = 56
        end
      end
    end
    if cnt u> total - lba
      cnt = total - lba
    end
    if usd_fetch(lba, cnt) == 0
      ret 0
    end
    first = lba
  end
  off = (lba - first) * 512
  nb = n * 512
  for k 0 nb
    dst[k] = w[off + k]
  end
  ret 1
endfn
