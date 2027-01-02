; shell/notekeep.p: the messages of the Notification Centre (shell/notes.p) on the drive, in /notes beside /home, where no app and no agent can
; open it, and sealed like everything else. In the whole system only. Compact P-Type.
static NKPTH 32
static NKS 16
; "/notes", or "/notes.n" for the copy that is being written: how many letters
fn nk_path o:buf new:i64 -> i64
  o.u64[0] = 0x6e2e7365746f6e2f
  if new != 0
    ret 8
  end
  ret 6
endfn
fn nk_say what:i64 !hw
  n = 65 + msg_count()
  outb 0xe9 110
  outb 0xe9 what
  outb 0xe9 n
endfn
fn notes_load !hw
  p = static NKPTH
  n = nk_path(p, 0)
  fd = vfs_open(p, n, O_READ)
  if fd < 0
    ret
  end
  b = static NKB
  got = vfs_read(fd, b, 17280)
  vfs_close(fd)
  r = nk_unpack(got)
  msgc_set(5, 0)
  ; debug console: 'nl' and how many there are
  nk_say(108)
endfn
; every shell tick: something changed a second ago. The old file stays until the new one is whole
fn notes_save !hw
  if msgc(5) == 0
    ret
  end
  s = static NKS
  t = gget(G_TICK)
  if s.u64[0] == 0
    s.u64[0] = t + 30
    ret
  end
  if t < s.u64[0]
    if s.u64[0] - t < 400
      ret
    end
  end
  s.u64[0] = 0
  p = static NKPTH
  n = nk_path(p, 1)
  fd = vfs_open(p, n, 14)
  ok = 0
  if fd >= 0
    b = static NKB
    z = nk_pack()
    if vfs_write(fd, b, z) == z
      ok = 1
    end
    vfs_close(fd)
  end
  if ok != 0
    q = slice p 16 8
    m = nk_path(q, 0)
    if vfs_rename(p, n, q, m) != 0
      ok = 0
    end
  end
  if ok == 0
    vfs_unlink(p, n)
    s.u64[0] = t + 300
    ret
  end
  msgc_set(5, 0)
  vfs_sync()
  ; 'ns': they are on the drive
  nk_say(115)
endfn
