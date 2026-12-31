; shell/backupd.p: Backup's place in the desktop: which USB drives are backup drives, the keys this computer keeps for them, the
; one job that runs at a time, and what the Backup app (pkg/backup) may ask. Compact P-Type (lowered by `p op`).
; The engine is shell/backup.p. The app is a program of its own and never sees a sector, a key or, after it has handed it over, the
; password: it asks here (prog/desk.txt, the right bk). The desktop in the NeOS image (shell/backup_os.p) and the simulator
; (sim/sim_linux.p) each give this file its drives, its thread and a place for the keys, under the names bkp_:
;   bkp_drive i k    about USB drive i: 0 it is there and may be a backup drive, 1 its sectors, 2 how often it came, 3 why not
;   bkp_name i k     word k of the 24 bytes it calls itself: its maker (8) and its product (16)
;   bkp_go           a job waits in BKJ: bkd_run is to be called, not from inside this call
;   bkp_round        once every round of the desktop
;   bkp_keys_load    BKKS is read from where it is kept: 1, or 0 when that cannot be done yet
;   bkp_keys_save    and written there
;   bkp_cost         how hard a new drive's password is made to guess (shell/backup.p, bk_kdf)
;
; Erasing a drive takes two calls: bkd_arm, when the app has put the question with the drive's maker and size on the screen, and
; bkd_make within three minutes for the same drive, which has not been pulled out in between. Nothing else here writes to a
; drive that is not a backup drive already.
;
; BKJ: 0 how the job stands (0 none, 1 it waits for the thread, 2 it runs), 1 which (1 look what a drive is, 2 make it a backup
;      drive, 3 open it, 4 a backup, 5 look at a backup, 6 put back, 7 open with the key and back up, as when it is plugged in),
;      2 and 3 what it is given, 5 the drive the engine has open + 1, 6 how often that one had come, 7 the job that ended last,
;      8 how it ended (shell/backup.p, BKE_), 9 jobs ended, 10 back up when the drive is plugged in, 11 the drive the question was
;      shown for + 1, 12 how often it had come, 13 the tick of that, 14 the password's length, 15 the drive the engine reads and
;      writes now, 16 the keys have been read from the system's drive, 17 the stamp of the newest backup on the open drive,
;      18 the keys are to be written when no job runs
; BKDT: for each drive 8 words: 0 how often it had come when it was looked at, 1 what it is (0 not looked at yet, 1 no backup
;      drive, 2 a backup drive this computer has the key of, 3 one it has no key of, 4 it could not be read), 2 and 3 its name
;      (16 random bytes from its header), 4 the backup at plugging in has been started for this coming
; BKKS: 64 bytes that say what it is (word 0 "NEBKKEYS", word 1 back up at plugging in, off when 2), then 15 drives of 64 bytes
;      each: the name (16), the key (32), the stamp of the newest backup, then 0 the place is free, 1 the key is kept, 3 and the
;      drive is backed up by itself when it is plugged in
const BKJ_ST 0
const BKJ_KIND 1
const BKJ_A 2
const BKJ_B 3
const BKJ_DRV 5
const BKJ_GEN 6
const BKJ_LAST 7
const BKJ_RES 8
const BKJ_FIN 9
const BKJ_ARM 11
const BKJ_ARMGEN 12
const BKJ_ARMT 13
const BKJ_PWN 14
const BKJ_IO 15
const BKJ_KEYS 16
const BKJ_STAMP 17
const BKJ_DIRTY 18
const BKD_PWMIN 8
static BKJ 256
static BKPW 64
static BKDT 512
static BKKS 1024

fn bkj k:i64 -> i64
  j = static BKJ
  ret j.u64[k]
endfn
fn bkj_set k:i64 v:i64
  j = static BKJ
  j.u64[k] = v
endfn

; ---------------------------------------------------------------- the keys this computer keeps
; the place of the drive named by words 2 and 3 of row i of BKDT, or -1
fn bkd_key_of i:i64 -> i64
  t = static BKDT
  ks = static BKKS
  for s 1 16
    if ks.u64[s * 8 + 7] != 0
      if ks.u64[s * 8] == t.u64[i * 8 + 2]
        if ks.u64[s * 8 + 1] == t.u64[i * 8 + 3]
          ret s
        end
      end
    end
  end
  ret 0 - 1
endfn

; the key the engine has open is kept under the drive's name (row i of BKDT); the place, or -1 when all fifteen are taken
fn bkd_key_keep i:i64 -> i64
  t = static BKDT
  ks = static BKKS
  k = static BKK
  s = bkd_key_of(i)
  if s < 0
    for q 1 16
      if s < 0
        if ks.u64[q * 8 + 7] == 0
          s = q
        end
      end
    end
  end
  if s < 0
    ret s
  end
  ks.u64[s * 8] = t.u64[i * 8 + 2]
  ks.u64[s * 8 + 1] = t.u64[i * 8 + 3]
  for q 0 4
    ks.u64[s * 8 + 2 + q] = k.u64[q]
  end
  if ks.u64[s * 8 + 7] == 0
    ks.u64[s * 8 + 7] = 1
  end
  ks.u64[0] = 0x5359454b4b42454e
  ret s
endfn

; the day and the time the user sees on the bar, with the seconds the caller has: one decimal number, 20261231091105
fn bkd_now sec:i64 -> i64
  d = 20260101
  g = gget(G_DAY)
  if g > 0
    d = cal_to_ymd(g - 1)
  end
  hm = 941
  g = gget(G_HM)
  if g > 0
    hm = g - 1
  end
  ret d * 1000000 + hm * 100 + sec % 60
endfn

; ---------------------------------------------------------------- the job
; a job is given to the thread: 1, or 0 when one is under way
fn bkd_start kind:i64 a:i64 b:i64 -> i64
  j = static BKJ
  if j.u64[BKJ_ST] != 0
    ret 0
  end
  j.u64[BKJ_KIND] = kind
  j.u64[BKJ_A] = a
  j.u64[BKJ_B] = b
  bk_set(BK_STOP, 0)
  if kind != 1
    bk_set(BK_DONE, 0)
    bk_set(BK_TOTAL, 0)
    bk_set(BK_FDONE, 0)
    bk_set(BK_FTOTAL, 0)
  end
  j.u64[BKJ_ST] = 1
  bkp_go()
  ret 1
endfn

; the password is forgotten
fn bkd_pw_wipe
  p = static BKPW
  for q 0 8
    p.u64[q] = 0
  end
  bkj_set(BKJ_PWN, 0)
endfn

; from now on the drive of row i is backed up by itself when it is plugged in: this computer set it up, or the user has made a
; backup of this computer onto it. A drive that was only opened here, to get files back, is not
fn bkd_own i:i64
  ks = static BKKS
  s = bkd_key_of(i)
  if s > 0
    ks.u64[s * 8 + 7] = 3
  end
endfn

; the stamp of the newest backup on the open drive, into BKJ and into the keys
fn bkd_stamp i:i64
  ks = static BKKS
  n = bk_count()
  v = 0
  if n > 0
    v = bk_rec(n - 1, 1)
  end
  bkj_set(BKJ_STAMP, v)
  s = bkd_key_of(i)
  if s > 0
    ks.u64[s * 8 + 6] = v
  end
endfn

; the first block of drive i says what the drive is: its row of BKDT. Nothing of the engine's is touched but its buffer
fn bkd_look i:i64
  t = static BKDT
  io = static BKIO
  w = slice io 0 4096
  was = bkj(BKJ_IO)
  bkj_set(BKJ_IO, i)
  kind = 1
  r = bkh_rw(0, 0, 8, w)
  if r != 0
    kind = 4
  else
    hit = 0
    if io.u64[0] == 0x50554b42534f454e
      if io.u64[1] == 1
        hit = 1
      end
    end
    if hit == 0
      ; its copy
      r = bkh_rw(0, 8, 8, w)
      if r == 0
        if io.u64[0] == 0x50554b42534f454e
          if io.u64[1] == 1
            hit = 1
          end
        end
      end
    end
    if hit != 0
      t.u64[i * 8 + 2] = io.u64[6]
      t.u64[i * 8 + 3] = io.u64[7]
      kind = 3
      if bkd_key_of(i) > 0
        kind = 2
      end
    end
  end
  t.u64[i * 8 + 1] = kind
  bkj_set(BKJ_IO, was)
endfn

; drive i is the one the engine works on from now on
fn bkd_bind i:i64
  bk_shut()
  bkj_set(BKJ_DRV, 0)
  bkj_set(BKJ_IO, i)
  bkj_set(BKJ_GEN, bkp_drive(i, 2))
endfn

; open drive i: with the password when one was handed over, otherwise with the key that is kept. 0, or what went wrong
fn bkd_do_open i:i64 -> i64
  t = static BKDT
  ks = static BKKS
  k = static BKK
  p = static BKPW
  bkd_bind(i)
  n = bkj(BKJ_PWN)
  r = 0
  if n != 0
    pw = slice p 0 n
    r = bk_open(pw, n)
    bkd_pw_wipe()
  else
    s = bkd_key_of(i)
    if s < 0
      ret BKE_PASS
    end
    for q 0 4
      k.u64[q] = ks.u64[s * 8 + 2 + q]
    end
    pw = slice p 0 0
    r = bk_open(pw, 0)
  end
  if r != 0
    ret r
  end
  bkj_set(BKJ_DRV, i + 1)
  if n != 0
    ; a computer that opened it with the password keeps the key from then on
    s = bkd_key_keep(i)
    t.u64[i * 8 + 1] = 2
    t.u64[i * 8 + 4] = 1
  end
  bkd_stamp(i)
  if n != 0
    bkp_keys_save()
  end
  ret 0
endfn

; the job in BKJ, from its start to its end. In the NeOS image the thread calls this; the simulator calls it at once
fn bkd_run
  j = static BKJ
  t = static BKDT
  p = static BKPW
  kind = j.u64[BKJ_KIND]
  a = j.u64[BKJ_A]
  j.u64[BKJ_ST] = 2
  r = 0
  if kind == 1
    bkd_look(a)
  end
  if kind == 2
    bkd_bind(a)
    n = j.u64[BKJ_PWN]
    pw = slice p 0 n
    bk_set(BK_COST, bkp_cost())
    ; only the coming of the drive the user was asked about is erased
    r = BKE_IO
    if j.u64[BKJ_GEN] == j.u64[BKJ_B]
      if j.u64[BKJ_GEN] != 0
        r = bk_format(pw, n)
      end
    end
    bkd_pw_wipe()
    if r == 0
      t.u64[a * 8 + 2] = bk_name(0)
      t.u64[a * 8 + 3] = bk_name(1)
      t.u64[a * 8 + 1] = 2
      t.u64[a * 8 + 4] = 1
      j.u64[BKJ_DRV] = a + 1
      s = bkd_key_keep(a)
      bkd_own(a)
      bkd_stamp(a)
      bkp_keys_save()
    else
      ; whatever it is now, it is looked at afresh
      t.u64[a * 8 + 1] = 0
    end
  end
  if kind == 3
    r = bkd_do_open(a)
  end
  if kind == 7
    if j.u64[BKJ_DRV] != a + 1
      r = bkd_do_open(a)
    end
    if r == 0
      kind = 4
    end
  end
  if kind == 4
    r = bk_backup()
    if r == 0
      bkd_own(j.u64[BKJ_DRV] - 1)
      bkd_stamp(j.u64[BKJ_DRV] - 1)
      bkp_keys_save()
    end
  end
  if kind == 5
    r = bk_view(a)
  end
  if kind == 6
    r = bk_restore(a - 1, j.u64[BKJ_B])
  end
  if bk_s(BK_OPEN) == 0
    j.u64[BKJ_DRV] = 0
  end
  j.u64[BKJ_LAST] = j.u64[BKJ_KIND]
  j.u64[BKJ_RES] = r
  j.u64[BKJ_FIN] = j.u64[BKJ_FIN] + 1
  j.u64[BKJ_ST] = 0
endfn

; every round of the desktop: drives that came and went, and the backup of a drive that was plugged in
fn bkd_tick
  j = static BKJ
  t = static BKDT
  ks = static BKKS
  bkp_round()
  if j.u64[BKJ_KEYS] == 0
    if bkp_keys_load() != 0
      j.u64[BKJ_KEYS] = 1
      if ks.u64[0] != 0x5359454b4b42454e
        for q 0 128
          ks.u64[q] = 0
        end
      end
    end
    ret
  end
  for i 0 8
    here = bkp_drive(i, 0)
    gen = bkp_drive(i, 2)
    if here == 0
      gen = 0
    end
    if gen != t.u64[i * 8]
      ; another stick, or this one after it was away: nothing that was known of it holds
      if j.u64[BKJ_ST] == 0
        t.u64[i * 8] = gen
        t.u64[i * 8 + 1] = 0
        t.u64[i * 8 + 4] = 0
        if j.u64[BKJ_DRV] == i + 1
          bk_shut()
          j.u64[BKJ_DRV] = 0
        end
        if j.u64[BKJ_ARM] == i + 1
          j.u64[BKJ_ARM] = 0
        end
      end
    end
  end
  if j.u64[BKJ_ST] != 0
    ret
  end
  if j.u64[BKJ_DIRTY] != 0
    j.u64[BKJ_DIRTY] = 0
    bkp_keys_save()
  end
  for i 0 8
    if j.u64[BKJ_ST] == 0
      if t.u64[i * 8] != 0
        kind = t.u64[i * 8 + 1]
        if kind == 0
          bkd_start(1, i, 0)
        end
        if kind == 2
          if t.u64[i * 8 + 4] == 0
            t.u64[i * 8 + 4] = 1
            ks2 = bkd_key_of(i)
            if ks2 > 0
              if ks.u64[ks2 * 8 + 7] == 3
                if ks.u64[1] != 2
                  bkd_start(7, i, 0)
                end
              end
            end
          end
        end
      end
    end
  end
endfn

; ---------------------------------------------------------------- what the Backup app asks (prog/desk.txt)
; about drive i: k 0 what it is (0 not there, 1 being looked at, 2 no backup drive, 3 a backup drive of this computer, 4 a backup
; drive that wants its password, 5 it cannot be read), 1 its sectors, 2 how often it came, 3 it is the one that is open,
; 4 why it is not offered though it is plugged in (1 NeOS runs from it, 2 it is a start-up disc, 3 it cannot be written)
fn bkd_drive i:i64 k:i64 -> i64
  t = static BKDT
  if k == 4
    ret bkp_drive(i, 3)
  end
  if t.u64[i * 8] == 0
    ret 0
  end
  if bkp_drive(i, 0) == 0
    ret 0
  end
  if k == 0
    ret t.u64[i * 8 + 1] + 1
  end
  if k == 1
    ret bkp_drive(i, 1)
  end
  if k == 2
    ret t.u64[i * 8]
  end
  if bkj(BKJ_DRV) == i + 1
    ret 1
  end
  ret 0
endfn

; what drive i says it is, its maker and its product, into o: the letters, digits and signs of it, blanks single. The length
fn bkd_dname i:i64 o:buf -> i64
  n = 0
  sp = 1
  lim = len(o)
  for q 0 24
    c = (bkp_name(i, q / 8) >> (q % 8 * 8)) & 255
    if q == 8
      c2 = 32
      if sp == 0
        if n < lim
          o[n] = c2
          n += 1
          sp = 1
        end
      end
    end
    ok = 0
    if c > 32
      if c < 127
        ok = 1
      end
    end
    if ok != 0
      if n < lim
        o[n] = c
        n += 1
        sp = 0
      end
    else
      if sp == 0
        if n < lim
          o[n] = 32
          n += 1
          sp = 1
        end
      end
    end
  end
  if n > 0
    if o[n - 1] == 32
      n -= 1
    end
  end
  ret n
endfn

; how things stand: 0 a job is under way, 1 which, 2 which ended last, 3 how it ended, 4 jobs ended, 5 the open drive + 1,
; 6 bytes done, 7 bytes to do, 8 files done, 9 files to do, 10 backups on the open drive, 11 its free bytes, 12 its bytes,
; 13 backups the last backup gave up, 14 bytes it added, 15 files it left out, 16 to 19 what the last putting back did (put back,
; the same already, differing, failed), 20 the backup being looked at + 1, 21 back up at plugging in, 22 the stamp of the newest
; backup, 23 the shortest password
fn bkd_get k:i64 -> i64
  j = static BKJ
  ks = static BKKS
  open = 0
  if j.u64[BKJ_DRV] != 0
    open = 1
  end
  if k == 0
    if j.u64[BKJ_ST] != 0
      ret 1
    end
    ret 0
  end
  if k == 1
    ret j.u64[BKJ_KIND]
  end
  if k == 2
    ret j.u64[BKJ_LAST]
  end
  if k == 3
    ret j.u64[BKJ_RES]
  end
  if k == 4
    ret j.u64[BKJ_FIN]
  end
  if k == 5
    ret j.u64[BKJ_DRV]
  end
  if k == 6
    ret bk_s(BK_DONE)
  end
  if k == 7
    ret bk_s(BK_TOTAL)
  end
  if k == 8
    ret bk_s(BK_FDONE)
  end
  if k == 9
    ret bk_s(BK_FTOTAL)
  end
  if k == 21
    if ks.u64[1] == 2
      ret 0
    end
    ret 1
  end
  if k == 23
    ret BKD_PWMIN
  end
  if k >= 13
    if k <= 15
      ret bk_s(BK_PRUNED + k - 13)
    end
  end
  if k >= 16
    if k <= 19
      ret bk_s(BK_RPUT + k - 16)
    end
  end
  if open == 0
    ret 0
  end
  if j.u64[BKJ_ST] != 0
    ; the lists are the thread's while it works
    if k != 12
      ret 0
    end
  end
  if k == 10
    ret bk_count()
  end
  if k == 11
    ret bk_s(BK_FREE) * BK_PAY
  end
  if k == 12
    ret (bk_s(BK_BLOCKS) - BK_DATA0) * BK_PAY
  end
  if k == 20
    ret bk_s(BK_VIEW)
  end
  if k == 22
    ret j.u64[BKJ_STAMP]
  end
  ret 0
endfn

; the password for the next bkd_make or bkd_open: 1, or 0 when it is too long
fn bkd_pass s:buf -> i64
  p = static BKPW
  n = len(s)
  bkd_pw_wipe()
  if n > 63
    ret 0
  end
  for q 0 n
    p[q] = s[q]
  end
  bkj_set(BKJ_PWN, n)
  ret 1
endfn

; the app shows the question whether drive i is to be erased, with its maker and size: how often the drive has come, to be handed
; to bkd_make; 0 when it is not a drive that can be made a backup drive
fn bkd_arm i:i64 -> i64
  j = static BKJ
  t = static BKDT
  j.u64[BKJ_ARM] = 0
  if bkp_drive(i, 0) == 0
    ret 0
  end
  if t.u64[i * 8] == 0
    ret 0
  end
  if t.u64[i * 8 + 1] == 0
    ret 0
  end
  j.u64[BKJ_ARM] = i + 1
  j.u64[BKJ_ARMGEN] = t.u64[i * 8]
  j.u64[BKJ_ARMT] = gget(G_TICK)
  ret t.u64[i * 8]
endfn

; erase drive i and make it a backup drive under the password handed over. 0 it is being done; 1 not now, a job is under way; 2 the
; question was not shown for this drive, or too long ago, or the drive was away since; 3 the password is too short; 4 the
; drive is not there
fn bkd_make i:i64 gen:i64 -> i64
  j = static BKJ
  t = static BKDT
  armed = j.u64[BKJ_ARM]
  j.u64[BKJ_ARM] = 0
  if bkp_drive(i, 0) == 0
    bkd_pw_wipe()
    ret 4
  end
  ok = 0
  if armed == i + 1
    if j.u64[BKJ_ARMGEN] == gen
      if t.u64[i * 8] == gen
        if bkp_drive(i, 2) == gen
          if gget(G_TICK) - j.u64[BKJ_ARMT] < 5400
            ok = 1
          end
        end
      end
    end
  end
  if ok == 0
    bkd_pw_wipe()
    ret 2
  end
  if j.u64[BKJ_PWN] < BKD_PWMIN
    bkd_pw_wipe()
    ret 3
  end
  if bkd_start(2, i, gen) == 0
    bkd_pw_wipe()
    ret 1
  end
  ret 0
endfn

; open backup drive i, with the password handed over or, with none, the key this computer keeps: 0 it is being done, 1 not now,
; 4 it is no backup drive that is there
fn bkd_open i:i64 -> i64
  t = static BKDT
  ok = 0
  if bkp_drive(i, 0) != 0
    if t.u64[i * 8] != 0
      k = t.u64[i * 8 + 1]
      if k == 2
        ok = 1
      end
      if k == 3
        ok = 1
      end
    end
  end
  if ok == 0
    bkd_pw_wipe()
    ret 4
  end
  if bkd_start(3, i, 0) == 0
    bkd_pw_wipe()
    ret 1
  end
  ret 0
endfn

; a backup onto the open drive: 0 it is being done, 1 not now, 4 no drive is open
fn bkd_backup -> i64
  if bkj(BKJ_DRV) == 0
    ret 4
  end
  ret 1 - bkd_start(4, 0, 0)
endfn

; the job that runs ends as soon as it can; a backup that was not finished leaves nothing on the drive
fn bkd_stop
  bk_set(BK_STOP, 1)
endfn

; look at backup i of the open drive: 0 it is being read, 1 not now, 4 no drive is open
fn bkd_view i:i64 -> i64
  if bkj(BKJ_DRV) == 0
    ret 4
  end
  ret 1 - bkd_start(5, i, 0)
endfn

; put back entry sel - 1 of the backup being looked at, or everything (sel 0), as mode says (shell/backup.p, bk_restore): 0 it is
; being done, 1 not now, 4 no drive is open
fn bkd_restore sel:i64 mode:i64 -> i64
  if bkj(BKJ_DRV) == 0
    ret 4
  end
  ret 1 - bkd_start(6, sel, mode)
endfn

; back up when the drive is plugged in, or not
fn bkd_auto on:i64
  ks = static BKKS
  ks.u64[0] = 0x5359454b4b42454e
  ks.u64[1] = 2 - on
  bkj_set(BKJ_DIRTY, 1)
endfn

; word k of backup i of the open drive: 0 its number, 1 when (year, month, day, hour, minute, second as one decimal number),
; 2 files, 3 their bytes, 4 bytes it added to the drive
fn bkd_snap i:i64 k:i64 -> i64
  if bkj(BKJ_DRV) == 0
    ret 0
  end
  if bkj(BKJ_ST) != 0
    ret 0
  end
  if i >= bk_count()
    ret 0
  end
  ret bk_rec(i, k)
endfn

; what is in a folder of the backup being looked at (par the folder's entry + 1, 0 for the top), from its from-th thing on, into o,
; 48 bytes each: the entry (4), kind (1), length of the name (1), 2 not used, bytes (8), the name (32). How many
fn bkd_list par:i64 from:i64 o:buf -> i64
  m = static BKM2
  if bkj(BKJ_DRV) == 0
    ret 0
  end
  if bkj(BKJ_ST) != 0
    ret 0
  end
  if bk_s(BK_VIEW) == 0
    ret 0
  end
  want = BK_NONE
  if par != 0
    want = par - 1
  end
  n = m.u64[1]
  room = len(o) / 48
  seen = 0
  cnt = 0
  for e 0 n
    w = m.u64[8 + e * 16]
    if (w & 255) != 0
      if (w >> 32) == want
        if seen >= from
          if cnt < room
            b = cnt * 48
            o.u32[b / 4] = e
            o[b + 4] = w & 255
            o[b + 5] = (w >> 8) & 255
            o[b + 6] = 0
            o[b + 7] = 0
            o.u64[b / 8 + 1] = m.u64[8 + e * 16 + 1]
            for q 0 4
              o.u64[b / 8 + 2 + q] = m.u64[8 + e * 16 + 8 + q]
            end
            cnt += 1
          end
        end
        seen += 1
      end
    end
  end
  ret cnt
endfn

; the open drive is let go: the next thing that is done with it opens it anew
fn bkd_close
  if bkj(BKJ_ST) != 0
    ret
  end
  bk_shut()
  bkj_set(BKJ_DRV, 0)
endfn
