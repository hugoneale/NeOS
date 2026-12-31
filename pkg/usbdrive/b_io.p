; pkg/usbdrive/b_io.p: the sectors a_fat.p asks for, from the desktop (shell/stick.p). What was read last is kept, and a reader that
; goes straight on is given more at once.
;   USD_IO: 0 the drive (0 to 7), 1 the first sector that is kept + 1, 2 how many are kept, 3 a copy to a file: 0 none, 1 under way, 2 it
;   ended while sectors were asked for, 4 how, 5 pieces of the file in USD_RUN, 6 those of them that were handed on, 7 1 when the file
;   has no more
;   USD_RUN: pieces of the file being copied, 2 words each: the first sector (-1 zeros), bytes
static USD_IO 64
static USD_W 28672
static USD_RUN 1024

fn usd_io_drive d:i64
  t = static USD_IO
  t.u64[0] = d
  t.u64[1] = 0
  t.u64[2] = 0
  usd_runs_none()
endfn

; no copy to a file is under way
fn usd_runs_none
  t = static USD_IO
  for k 3 8
    t.u64[k] = 0
  end
endfn

; wait until the desktop is done with a read or a piece of a file: how it ended, or -1 after some five seconds
fn usd_wait -> i64
  for i 0 500
    r = stick_state()
    if r >= 0
      ret r
    end
    stick_nap()
  end
  ret -1
endfn

; until the pieces of a file that were asked for are written, or a minute: the drive itself gives up after half of one. How it ended is
; kept for usd_step
fn usd_settle
  t = static USD_IO
  if t.u64[3] != 1
    ret
  end
  r = 1
  for i 0 12
    r = usd_wait()
    if r >= 0
      break
    end
  end
  if r < 0
    r = 1
  end
  t.u64[4] = r
  t.u64[3] = 2
endfn

; have cnt sectors from lba on kept: 1 when they are
fn usd_fetch lba:i64 cnt:i64 -> i64
  t = static USD_IO
  w = static USD_W
  t.u64[1] = 0
  usd_settle()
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
        ; the desktop says how much it had room to give, which can be more than was asked for here
        if stick_take(got, s) < m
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
