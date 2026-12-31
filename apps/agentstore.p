; What the agents leave on the sealed drive (roadmap 5.3 and C.4), in /home/neo/Agents:
;   ledger.bin   the ledger: every call an agent made, was refused or asked about, as a chain of hashes over all runs. The last
;                256 entries; the oldest half is dropped when it is full. A file that does not check is set aside, not used
;   usage.txt    the usage log: one readable line per job, step, question and answer. `circuit forget` deletes it
; An entry is in memory first and is written here at the desktop's next tick; the files reach the drive with all other files.
const AGSTORE_CAP 256
const AGSTORE_MAGIC 0x4744454c534f454e
static AGSB 16512
static AGSU 8192
; 0 the ledger file: 0 not looked at yet, 1 kept, 2 it did not check and was set aside (a new one is kept), 3 not kept in this
; run (the agents had acted before it could be read); 1 entries of this run written; 2 entries in the file
static AGSS 64

fn agst_dir make:i64 -> i64
  b = static ATB
  n = atext(AT_AGS_DIR)
  s = slice b 0 9
  h = afs_resolve(1, s)
  if h == 0
    ret 0
  end
  m = n - 10
  s = slice b 10 m
  d = vfs_find(h, s)
  if d == 0
    if make != 0
      d = vfs_make(h, s, VKIND_DIR)
    end
  end
  ret d
endfn

fn agst_file key:i64 make:i64 -> i64
  d = agst_dir(make)
  if d == 0
    ret 0
  end
  b = static ATB
  n = atext(key)
  s = slice b 0 n
  f = vfs_find(d, s)
  if f == 0
    if make != 0
      f = vfs_make(d, s, VKIND_FILE)
    end
  end
  ret f
endfn

; read the kept ledger, check it, and let this run's entries link on to it
fn agst_load
  g = static AGSS
  g.u64[0] = 1
  g.u64[1] = 0
  g.u64[2] = 0
  f = agst_file(AT_AGS_LEDGER, 0)
  if f == 0
    ret
  end
  b = static AGSB
  sz = afs_size(f)
  bad = 0
  if sz < 64
    bad = 1
  end
  if sz > 16448
    bad = 1
  end
  cnt = 0
  if bad == 0
    afs_read(f, 0, b, sz)
    cnt = b.u64[1]
    if b.u64[0] != AGSTORE_MAGIC
      bad = 1
    end
    if cnt > AGSTORE_CAP
      bad = 1
    end
  end
  if bad == 0
    if 64 + cnt * 64 != sz
      bad = 1
    end
  end
  if bad == 0
    if cnt > 0
      m = cnt * 64
      e = slice b 64 m
      hd = slice b 32 32
      if ag_led_chain(e, cnt, hd) != 0
        bad = 1
      end
    end
  end
  if bad != 0
    t = static ATB
    n = atext(AT_AGS_ASIDE)
    s = slice t 0 n
    afs_rename(f, s)
    g.u64[0] = 2
    agc_mark(68)
    ret
  end
  g.u64[2] = cnt
  if cnt > 0
    seq = b.u64[8 + (cnt - 1) * 8 + 4] + 1
    hd = slice b 32 32
    ; for the tests, on the debug console: '<L' the kept ledger was taken up, '<N' it could not be, '<D' it was set aside
    if ag_led_resume(hd, seq) == 0
      g.u64[0] = 3
      agc_mark(78)
    else
      agc_mark(76)
    end
  end
endfn

; write this run's new entries behind the kept ones
fn agst_save
  g = static AGSS
  if g.u64[0] == 0
    agst_load()
  end
  if g.u64[0] == 3
    ret
  end
  have = ag_led_count()
  saved = g.u64[1]
  if have <= saved
    ret
  end
  f = agst_file(AT_AGS_LEDGER, 1)
  if f == 0
    ret
  end
  b = static AGSB
  cnt = g.u64[2]
  while saved < have
    if cnt >= AGSTORE_CAP
      half = AGSTORE_CAP / 2
      m = half * 8
      for i 0 m
        b.u64[8 + i] = b.u64[8 + half * 8 + i]
      end
      cnt = half
    end
    m = 64 + cnt * 64
    e = slice b m 64
    ag_led_raw(saved, e)
    cnt += 1
    saved += 1
  end
  b.u64[0] = AGSTORE_MAGIC
  b.u64[1] = cnt
  b.u64[2] = 0
  b.u64[3] = 0
  hd = slice b 32 32
  ag_led_headcpy(hd)
  if afs_put(f, b, 64 + cnt * 64) != 0
    g.u64[1] = saved
    g.u64[2] = cnt
  end
endfn

; once a tick of the desktop, signed in: the ledger's new entries and the usage log's new lines go to their files
fn agst_tick
  if gget(G_STAGE) != 2
    ret
  end
  if agx_have() == 0
    ret
  end
  agst_save()
  if au_len() > 0
    f = agst_file(AT_AGS_USAGE, 1)
    if f != 0
      u = static AGSU
      t = slice u 0 8000
      n = au_take(t)
      if n > 0
        afs_write(f, afs_size(f), u, n)
      end
    end
  end
endfn

; the usage log is deleted: its file is emptied and nothing of it is left in memory
fn agst_forget
  au_clear()
  f = agst_file(AT_AGS_USAGE, 0)
  if f != 0
    u = static AGSU
    afs_put(f, u, 0)
  end
endfn

; for the Terminal: how the ledger file stands (as AGSS word 0) and how many entries it holds
fn agst_state -> i64
  g = static AGSS
  ret g.u64[0]
endfn

fn agst_kept -> i64
  g = static AGSS
  ret g.u64[2]
endfn

; the last bytes of the usage log's file into dst (at most max); how many
fn agst_usage_tail dst:buf max:i64 -> i64
  f = agst_file(AT_AGS_USAGE, 0)
  if f == 0
    ret 0
  end
  sz = afs_size(f)
  off = 0
  if sz > max
    off = sz - max
  end
  ret afs_read(f, off, dst, sz - off)
endfn
