; sim/backup_sim.p: what Backup (shell/backup.p, shell/backupd.p) is given in the simulator. Compact P-Type (lowered by `p op`).
; The drive is the file /tmp/neos-sim.backup, held in memory: it is USB drive 1 when the file exists, read when the simulator
; starts and written back when its script ends. A job runs a few rounds after it was asked for, all at once.
;   V 111 1   the drive is pulled out             V 111 0   it is plugged in again
;   V 112 n   a job runs n rounds after it was asked for (2 unless told)
;   V 113 0   the keys this computer keeps are forgotten, as on another computer
;   V 114 n   the drive is pulled out at the nth write from now, half of that write done
; SBV: 0 bytes of the drive, 1 it is out, 2 how often it came, 3 rounds until the job runs + 1 (0 no job waits), 4 the rounds a
;      job waits, 5 the count the made-up random bytes come from, 6 backups stamped, 7 writes until it goes
static SIMBK 25165824
static SBV 64
static SBP 32
static SBH 16

fn sb_path
  p = static SBP
  p.u64[0] = 0x6f656e2f706d742f
  p.u64[1] = 0x61622e6d69732d73
  p.u64[2] = 0x70756b63
endfn

fn rd_backup !os
  p = static SBP
  v = static SBV
  m = static SIMBK
  sb_path()
  s = slice p 0 0
  fd = syscall 2 s 0
  v.u64[4] = 2
  if fd < 0
    ret
  end
  n = 0
  loop
    r0 = 25165824 - n
    if r0 == 0
      break
    end
    if r0 > 1048576
      r0 = 1048576
    end
    s2 = slice m n r0
    r = syscall 0 fd s2
    if r <= 0
      break
    end
    n += r
  end
  r = syscall 3 fd
  v.u64[0] = n
  v.u64[2] = 1
endfn

; the drive as it is now goes back to its file
fn wr_backup !os
  p = static SBP
  v = static SBV
  m = static SIMBK
  n = v.u64[0]
  if n == 0
    ret
  end
  sb_path()
  ; opened only to write: the length of the slice is what the system call takes as its flags
  s = slice p 0 1
  fd = syscall 2 s 0
  if fd < 0
    ret
  end
  at = 0
  while at < n
    m2 = n - at
    if m2 > 1048576
      m2 = 1048576
    end
    s2 = slice m at m2
    r = syscall 1 fd s2
    if r <= 0
      break
    end
    at += r
  end
  r = syscall 3 fd
endfn

fn sim_backup a:i64 v:i64
  s = static SBV
  if a == 111
    s.u64[1] = v
    if v == 0
      s.u64[2] = s.u64[2] + 1
    end
  end
  if a == 112
    s.u64[4] = v
  end
  if a == 113
    ks = static BKKS
    for q 0 128
      ks.u64[q] = 0
    end
  end
  if a == 114
    s.u64[7] = v
  end
endfn

; ---------------------------------------------------------------- the drive
fn bkp_drive i:i64 k:i64 -> i64
  v = static SBV
  if i != 1
    ret 0
  end
  if v.u64[0] == 0
    ret 0
  end
  if v.u64[1] != 0
    ret 0
  end
  if k == 0
    ret 1
  end
  if k == 1
    ret v.u64[0] >> 9
  end
  if k == 2
    ret v.u64[2]
  end
  ret 0
endfn
; "Simdrive" "Pocket 24"
fn bkp_name i:i64 k:i64 -> i64
  if i != 1
    ret 0
  end
  if k == 0
    ret 0x65766972646d6953
  end
  if k == 1
    ret 0x322074656b636f50
  end
  ret 0x2020202020202034
endfn
fn bkp_cost -> i64
  ret 200
endfn
fn bkp_keys_load -> i64
  ret 1
endfn
fn bkp_keys_save
endfn
fn bkp_go
  v = static SBV
  v.u64[3] = v.u64[4] + 1
endfn
fn bkp_round
  v = static SBV
  k = v.u64[3]
  if k == 0
    ret
  end
  k -= 1
  v.u64[3] = k
  if k == 0
    bkd_run()
  end
endfn

fn bkh_size -> i64
  ret bkp_drive(bkj(BKJ_IO), 1)
endfn
fn bkh_rw wr:i64 lba:i64 n:i64 b:buf -> i64
  v = static SBV
  m = static SIMBK
  if bkp_drive(bkj(BKJ_IO), 0) == 0
    ret 0 - 19
  end
  off = lba * 512
  nby = n * 512
  if off + nby > v.u64[0]
    ret 0 - 5
  end
  if wr == 0
    for q 0 nby
      b[q] = m[off + q]
    end
    ret 0
  end
  left = v.u64[7]
  if left != 0
    v.u64[7] = left - 1
    if left == 1
      v.u64[1] = 1
      nby = nby / 2
      for q 0 nby
        m[off + q] = b[q]
      end
      ret 0 - 19
    end
  end
  for q 0 nby
    m[off + q] = b[q]
  end
  ret 0
endfn
fn bkh_flush -> i64
  if bkp_drive(bkj(BKJ_IO), 0) == 0
    ret 0 - 19
  end
  ret 0
endfn
; the same bytes each run, so that the pictures of the simulator stay the same: nobody is kept out by a drive made here
fn bkh_rand b:buf
  v = static SBV
  n = len(b)
  s = v.u64[5]
  for q 0 n
    s = s * 6364136223846793005 + 1442695040888963407
    b[q] = (s >> 33) & 255
  end
  v.u64[5] = s
endfn
; the simulator's day and clock, and a second more each time it is asked
fn bkh_now -> i64
  v = static SBV
  d = 20261223
  g = gget(G_DAY)
  if g > 0
    d = cal_to_ymd(g - 1)
  end
  hm = 941
  g = gget(G_HM)
  if g > 0
    hm = g - 1
  end
  k = v.u64[6]
  v.u64[6] = k + 1
  ret d * 1000000 + hm * 100 + k % 60
endfn
fn bkh_kdf pw:buf n:i64 cost:i64
  k = static BKK
  for q 22 26
    k.u64[q] = 0
  end
endfn

; ---------------------------------------------------------------- the user's files
fn bkh_enter
endfn
fn bkh_leave
endfn
fn bkh_home -> i64
  h = static SBH
  h.u64[0] = 0x656e2f656d6f682f
  h.u64[1] = 0x6f
  p = slice h 0 9
  ret afs_resolve(1, p)
endfn
fn bkh_tree v:buf -> i64
  t = static VN
  n = VMAXINO * VSTRIDE
  for i 0 n
    v.u64[i] = t.u64[i]
  end
  ret bkh_home()
endfn
fn bkh_node i:i64 k:i64 -> i64
  ret vget(i, k)
endfn
fn bkh_read i:i64 off:i64 dst:buf n:i64 -> i64
  ret afs_read(i, off, dst, n)
endfn
fn bkh_find dir:i64 name:buf -> i64
  ret vfs_find(dir, name)
endfn
fn bkh_make dir:i64 name:buf kind:i64 -> i64
  ret vfs_make(dir, name, kind)
endfn
fn bkh_write i:i64 off:i64 src:buf n:i64 -> i64
  ret afs_write(i, off, src, n)
endfn
fn bkh_remove i:i64
  vfs_remove(i)
endfn
fn bkh_rename i:i64 name:buf -> i64
  ret afs_rename(i, name)
endfn
