; shell/backup_os.p: what Backup (shell/backup.p, shell/backupd.p) is given in the NeOS image. Compact P-Type (lowered by `p op`;
; tools/mark_hw.py then marks what reaches the hardware, here and in the engine).
;   the drive    a USB drive through the USB service (kernel/usbcli.p), never the one NeOS runs from, never a start-up disc
;                (shell/stick.p tells them apart), never one that cannot be written. This file and shell/backup.p hold the only
;                code in the desktop that writes to a USB drive, and it writes only to the drive bkd_bind named: one that is a
;                backup drive already, or one the user has just agreed to erase.
;   the thread   one, beside the desktop: a backup seals and writes for minutes, and the desktop goes on meanwhile
;   the files    the user's files are the desktop's (apps/vfs.p, shell/bigfile.p). The thread touches them only while the
;                desktop stands still for it (bkh_enter to bkh_leave), a few megabytes at a time
;   the keys     /etc/backup on the system drive, which is sealed (NeSecure): BKKS of shell/backupd.p as it is
; BOS: 0 the thread + 1, 1 the desktop and the thread (0 nothing, 1 the thread asks the desktop to stand still, 2 it does),
;      2 how deep in bkh_enter the thread is
static BOS 64
static BOP 16
static BOT 16
static BOR 64

fn bos_thread arg:i64 !hw
  loop
    if bkj(BKJ_ST) == 1
      bkd_run()
      ; for the tests, on the debug console: "!b", which job ended, how
      f = irq_save()
      outb 0xe9 33
      outb 0xe9 98
      c = 48 + bkj(BKJ_LAST)
      outb 0xe9 c
      c = 48 + bkj(BKJ_RES)
      outb 0xe9 c
      irq_restore(f)
    else
      sched_sleep(5)
    end
  end
endfn

; the map's memory (kernel/LATE): 1 when it is there
fn bkp_map -> i64 !hw
  r = call late_try LATE_BKMAP LATE_BKMAP_BYTES
  ret r
endfn

; a job waits: the thread sees it within a few hundredths of a second
fn bkp_go !hw
  s = static BOS
  if s.u64[0] == 0
    e = fnaddr bos_thread
    h = call thread_create e 0 2
    s.u64[0] = h + 1
  end
endfn

; every round of the desktop: when the thread wants the user's files, the desktop stands still until it has had them
fn bkp_round !hw
  s = static BOS
  if s.u64[1] == 1
    s.u64[1] = 2
    while s.u64[1] == 2
      sched_sleep(1)
    end
  end
endfn
fn bkh_enter !hw
  s = static BOS
  d = s.u64[2]
  s.u64[2] = d + 1
  if d != 0
    ret
  end
  s.u64[1] = 1
  while s.u64[1] != 2
    sched_sleep(1)
  end
endfn
fn bkh_leave
  s = static BOS
  d = s.u64[2] - 1
  s.u64[2] = d
  if d == 0
    s.u64[1] = 0
  end
endfn

; ---------------------------------------------------------------- the drive
fn bkp_drive i:i64 k:i64 -> i64
  if i u>= UC_MAX
    ret 0
  end
  if k == 3
    ; why a drive that is plugged in is not offered
    if ucd_get(i, 0) == 0
      ret 0
    end
    if ucd_get(i, 1) == 0
      ret 0
    end
    if stick_sys() == i
      ret 1
    end
    if ud_stick_get(i, 0) == 2
      ret 2
    end
    if ud_stick_get(i, 0) == 1
      if ucd_get(i, 5) != 0
        ret 3
      end
    end
    ret 0
  end
  if stick_here(i) == 0
    ret 0
  end
  if ud_stick_get(i, 0) != 1
    ret 0
  end
  if ucd_get(i, 5) != 0
    ret 0
  end
  if k == 0
    ret 1
  end
  if k == 1
    ret ucd_get(i, 2)
  end
  ret ud_stick_get(i, 2)
endfn
fn bkp_name i:i64 k:i64 -> i64
  if i u>= UC_MAX
    ret 0
  end
  ret ucd_name(i, k)
endfn
; Argon2id, as hard as the system drive's own password (boot/crypto.p)
fn bkp_cost -> i64
  ret KDF_ROUNDS
endfn

fn bkh_size -> i64
  ret bkp_drive(bkj(BKJ_IO), 1)
endfn
; Sectors of the drive the job is about. It is written to only while it is the same coming of the drive that bkd_bind saw: a
; drive that was pulled out and another one plugged in is not that drive, whatever socket it is in
fn bkh_rw wr:i64 lba:i64 n:i64 b:buf -> i64 !hw
  i = bkj(BKJ_IO)
  if bkp_drive(i, 0) == 0
    ret 0 - 19
  end
  if wr != 0
    if bkp_drive(i, 2) != bkj(BKJ_GEN)
      ret 0 - 19
    end
  end
  if lba < 0
    ret 0 - 22
  end
  if lba + n > ucd_get(i, 2)
    ret 0 - 22
  end
  ; a drive that is pulled out is not waited for
  ucd_set(i, 7, ucd_get(i, 7) | 2)
  ret uc_rw(i, wr, lba, n, b)
endfn
fn bkh_flush -> i64 !hw
  i = bkj(BKJ_IO)
  if bkp_drive(i, 0) == 0
    ret 0 - 19
  end
  uc_flush()
  if bkp_drive(i, 0) == 0
    ret 0 - 19
  end
  ret 0
endfn
fn bkh_rand b:buf !hw
  r = static BOR
  n = len(b)
  if n > 64
    n = 64
  end
  ra = addr r
  f = irq_save()
  rng_bytes(ra, n)
  irq_restore(f)
  for q 0 n
    b[q] = r[q]
  end
  for q 0 8
    r.u64[q] = 0
  end
endfn
fn bkh_now -> i64 !hw
  ret bkd_now(rtc_sec())
endfn
; The key of a password by Argon2id, with NeSecure's own code and its memory (boot/crypto.p), which the desktop uses too: so
; while the desktop stands still
fn bkh_kdf pw:buf n:i64 cost:i64 !hw
  p = static PW
  pn = static PWN
  g = static HDR
  kk = static KEK
  h = static BKH
  k = static BKK
  if n > 63
    n = 63
  end
  bkh_enter()
  for q 0 16
    g[32 + q] = h[32 + q]
  end
  for q 0 n
    p[q] = pw[q]
  end
  pn.u64[0] = n
  kdf(cost)
  for q 0 4
    k.u64[22 + q] = kk.u64[q]
  end
  vol_wipe_secrets()
  bkh_leave()
endfn

; ---------------------------------------------------------------- the keys this computer keeps
fn bos_paths
  p = static BOP
  t = static BOT
  ; /etc/backup and /etc/backup.new
  p.u64[0] = 0x6361622f6374652f
  p.u64[1] = 0x70756b
  t.u64[0] = 0x6361622f6374652f
  t.u64[1] = 0x77656e2e70756b
endfn
fn bkp_keys_load -> i64 !hw
  ks = static BKKS
  p = static BOP
  bos_paths()
  fd = vfs_open(p, 11, 1)
  if fd >= 0
    n = vfs_read(fd, ks, 1024)
    c = vfs_close(fd)
    if n != 1024
      for q 0 128
        ks.u64[q] = 0
      end
    end
  end
  ret 1
endfn
fn bkp_keys_save !hw
  ks = static BKKS
  p = static BOP
  t = static BOT
  bos_paths()
  etc_dir()
  fd = vfs_open(t, 15, 14)
  if fd < 0
    ret
  end
  w = vfs_write(fd, ks, 1024)
  c = vfs_close(fd)
  if w == 1024
    c = vfs_rename(t, 15, p, 11)
  else
    c = vfs_unlink(t, 15)
  end
endfn

; ---------------------------------------------------------------- the user's files
fn bkh_home -> i64
  h = static BOR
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
fn bkh_read i:i64 off:i64 dst:buf n:i64 -> i64 !hw
  ret dkf_rd(i, off, dst, n)
endfn
fn bkh_find dir:i64 name:buf -> i64
  ret vfs_find(dir, name)
endfn
fn bkh_make dir:i64 name:buf kind:i64 -> i64
  ret vfs_make(dir, name, kind)
endfn
fn bkh_write i:i64 off:i64 src:buf n:i64 -> i64 !hw
  ret dkf_wr(0, i, off, src, n)
endfn
fn bkh_remove i:i64 !hw
  r = dkf_rm(0, i)
endfn
fn bkh_rename i:i64 name:buf -> i64 !hw
  ret dkf_ren(0, i, name)
endfn
