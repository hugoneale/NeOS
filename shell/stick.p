; shell/stick.p: the sectors of a USB stick for the one app that reads its files (pkg/usbdrive, the right rd). NeOS image only.
; Compact P-Type (lowered by `p op`).
; What is on a stick is a stranger's data: nothing here looks at what a sector says, with one exception, five bytes that tell a
; start-up disc from an ordinary stick. The app, a process of its own, works out where a file lies; it asks for sectors to look at
; (ud_stick_ask, ud_stick_take) or has a run of them added to the end of one of the user's files (ud_stick_copy), so a film does
; not go through the app four kilobytes at a time. Nothing here can write to a stick.
; A drive is handed out only when it is a USB drive, is plugged in, is not the one NeOS runs from and is not a start-up disc.
;
; Reading waits for the drive, up to half a minute when a stick is pulled out in the middle: a thread does it, never the desktop.
;   STKS: 0 how it stands (0 nothing to do, 1 the thread is to read, 2 it has read, 3 sectors wait for the app), 1 the drive (its number in
;         kernel/usbcli.p), 2 the first sector, 3 how many, 4 what for (0 the app looks at them, 1 a file, 2 what kind of drive it
;         is), 5 what the thread's read gave, 6 the program that asked, 7 the file, 8 bytes still to come, 9 how the last one ended
;         (0 well, 1 the drive could not be read, 2 no room for the file, 3 the file is gone), 10 the thread runs, 11 rounds
;   STKD: for each drive 4 words: 0 it was there in the last round, 1 how often it came (a stick that was away may have been changed),
;         2 its kind (0 not known yet, 1 an ordinary one, 2 a start-up disc)
const STK_SECT 256
static STKS 128
static STKD 256
static STKB 131072

; the number of the USB drive NeOS runs from, or -1
fn stick_sys -> i64
  s = static DSK
  if s.u64[1] != 2
    ret -1
  end
  g = static GDEV
  d = g.u64[0]
  t = static BLKT
  if d u>= t.u64[0]
    ret -1
  end
  r = blk_row(d)
  if t.u64[r] != 7
    ret -1
  end
  ret t.u64[r + 2]
endfn

; is drive i plugged in now, and not the one NeOS runs from?
fn stick_here i:i64 -> i64
  if ucd_get(i, 0) == 0
    ret 0
  end
  if ucd_get(i, 1) == 0
    ret 0
  end
  if (ucd_get(i, 7) & 4) != 0
    ret 0
  end
  if stick_sys() == i
    ret 0
  end
  ret 1
endfn

fn stick_thread arg:i64 !hw
  s = static STKS
  b = static STKB
  loop
    if s.u64[0] == 1
      i = s.u64[1]
      ; a stick that is pulled out is not waited for longer than its driver does
      ucd_set(i, 7, ucd_get(i, 7) | 2)
      s.u64[5] = uc_rw(i, 0, s.u64[2], s.u64[3], b)
      s.u64[0] = 2
    end
    sched_sleep(1)
  end
endfn

fn stick_busy -> i64
  s = static STKS
  if s.u64[0] == 1
    ret 1
  end
  if s.u64[0] == 2
    ret 1
  end
  ret 0
endfn

fn stick_start i:i64 lba:i64 n:i64 what:i64 !hw
  s = static STKS
  if s.u64[10] == 0
    e = fnaddr stick_thread
    t = call thread_create e 0 1
    s.u64[10] = 1
  end
  s.u64[1] = i
  s.u64[2] = lba
  s.u64[3] = n
  s.u64[4] = what
  s.u64[0] = 1
endfn

; the next sectors of a run that goes to a file
fn stick_more !hw
  s = static STKS
  left = s.u64[8]
  if s.u64[2] < 0
    ; zeros: nothing to read
    b = static STKB
    for k 0 16384
      b.u64[k] = 0
    end
    s.u64[4] = 1
    s.u64[5] = 0
    s.u64[0] = 2
    ret
  end
  n = (left + 511) >> 9
  if n > STK_SECT
    n = STK_SECT
  end
  stick_start(s.u64[1], s.u64[2], n, 1)
endfn

fn stick_end r:i64
  s = static STKS
  s.u64[9] = r
  s.u64[0] = 0
endfn

; what was read goes to the end of the file
fn stick_save !hw
  s = static STKS
  b = static STKB
  f = s.u64[7]
  if s.u64[5] != 0
    stick_end(1)
    ret
  end
  if vfs_kind(f) != VKIND_FILE
    stick_end(3)
    ret
  end
  n = s.u64[8]
  if n > STK_SECT * 512
    n = STK_SECT * 512
  end
  put = 0
  while put < n
    m = imin(n - put, 4096)
    w = slice b put m
    if dkf_wr(f, afs_size(f), w, m) != m
      stick_end(2)
      ret
    end
    put += m
  end
  left = s.u64[8] - n
  s.u64[8] = left
  if s.u64[2] >= 0
    s.u64[2] = s.u64[2] + STK_SECT
  end
  if left == 0
    stick_end(0)
    ret
  end
  stick_more()
endfn

; every round of the desktop
fn stick_tick !hw
  s = static STKS
  t = static STKD
  if ucs_get(11) == 0
    ret
  end
  for i 0 UC_MAX
    now = stick_here(i)
    if now != t.u64[i * 4]
      t.u64[i * 4] = now
      if now != 0
        t.u64[i * 4 + 1] = t.u64[i * 4 + 1] + 1
        t.u64[i * 4 + 2] = 0
      end
    end
  end
  if s.u64[0] == 2
    if s.u64[4] == 1
      stick_save()
      ret
    end
    if s.u64[4] == 0
      if s.u64[5] == 0
        s.u64[9] = 0
        s.u64[0] = 3
      else
        stick_end(1)
      end
      ret
    end
    ; what kind of drive: a disc image says CD001 at the start of its seventeenth block of 2048 bytes
    b = static STKB
    k = 1
    if s.u64[5] == 0
      if (b.u64[0] >> 8) & 0xffffffffff == 0x3130304443
        k = 2
      end
    end
    t.u64[s.u64[1] * 4 + 2] = k
    s.u64[0] = 0
    ret
  end
  if s.u64[0] == 1
    ret
  end
  for i 0 UC_MAX
    if s.u64[0] != 1
      if t.u64[i * 4] != 0
        if t.u64[i * 4 + 2] == 0
          if ucd_get(i, 2) > 64
            stick_start(i, 64, 1, 2)
          else
            t.u64[i * 4 + 2] = 1
          end
        end
      end
    end
  end
endfn

; ---------------------------------------------------------------- what the app asks (prog/desk.txt)
; about drive i: k 0 is it there (0 no, 1 yes, 2 it is a start-up disc), 1 its sectors, 2 how often it came
fn ud_stick_get i:i64 k:i64 -> i64
  t = static STKD
  if t.u64[i * 4] == 0
    ret 0
  end
  kind = t.u64[i * 4 + 2]
  if k == 0
    ret kind
  end
  if kind != 1
    ret 0
  end
  if k == 1
    ret ucd_get(i, 2)
  end
  ret t.u64[i * 4 + 1]
endfn

; may n sectors of drive i be read from lba on?
fn stick_may i:i64 lba:i64 n:i64 -> i64
  if ud_stick_get(i, 0) != 1
    ret 0
  end
  if stick_here(i) == 0
    ret 0
  end
  sec = ucd_get(i, 2)
  if n < 1
    ret 0
  end
  if lba u>= sec
    ret 0
  end
  if n u> sec - lba
    ret 0
  end
  ret 1
endfn

; have n sectors read: 0 it is being done, 1 not now, another read is under way, 2 no
fn ud_stick_ask pid:i64 i:i64 lba:i64 n:i64 -> i64 !hw
  s = static STKS
  if stick_busy() != 0
    ret 1
  end
  if n > STK_SECT
    ret 2
  end
  if stick_may(i, lba, n) == 0
    ret 2
  end
  s.u64[6] = pid
  s.u64[9] = 1
  stick_start(i, lba, n, 0)
  ret 0
endfn

; how it stands: -1 at work, otherwise how the last one ended (STKS 9)
fn ud_stick_state -> i64
  s = static STKS
  if stick_busy() != 0
    ret -1
  end
  ret s.u64[9]
endfn

; bytes of what was read, from byte off on; how many
fn ud_stick_take pid:i64 off:i64 o:buf -> i64
  s = static STKS
  b = static STKB
  if s.u64[0] != 3
    ret 0
  end
  if s.u64[6] != pid
    ret 0
  end
  have = s.u64[3] * 512
  if off >= have
    ret 0
  end
  n = imin(have - off, len(o))
  for k 0 n
    o[k] = b[off + k]
  end
  ret n
endfn

; add bytes of drive i, from sector lba on, to the end of file ino (lba -1: that many zeros). 0 it is being done, 1 not now, 2 no
fn ud_stick_copy pid:i64 i:i64 lba:i64 bytes:i64 ino:i64 -> i64 !hw
  s = static STKS
  if (uv_get(pid, UV_MAY) & 4) == 0
    ret 2
  end
  if stick_busy() != 0
    ret 1
  end
  if bytes < 1
    ret 2
  end
  if bytes > 1048576
    ret 2
  end
  if vfs_kind(ino) != VKIND_FILE
    ret 2
  end
  if lba != -1
    if stick_may(i, lba, (bytes + 511) >> 9) == 0
      ret 2
    end
  end
  s.u64[1] = i
  s.u64[2] = lba
  s.u64[6] = pid
  s.u64[7] = ino
  s.u64[8] = bytes
  s.u64[9] = 0
  stick_more()
  ret 0
endfn
