; shell/clipkeep.p: the pinned texts of the clipboard history (shell/clips.p) on the drive, in /clips. Compact P-Type, in the whole system
; only. The file is beside /home, where no app and no agent can open it, and on the sealed volume like everything else.
; The file: a mark, how many there are, then for each its length in 8 bytes and the text, the oldest first
const CLIPS_MARK 0x3150494c43
static CLIPSP 64
static CLIPSH 16
; "/clips", or "/clips.n" for the copy that is being written: how many letters
fn clips_path o:buf new:i64 -> i64
  o.u64[0] = 0x6e2e7370696c632f
  if new != 0
    ret 8
  end
  ret 6
endfn
fn clips_say what:i64 n:i64 !hw
  n += 65
  outb 0xe9 99
  outb 0xe9 what
  outb 0xe9 n
endfn
fn clips_load !hw
  p = static CLIPSP
  n = clips_path(p, 0)
  fd = vfs_open(p, n, O_READ)
  if fd < 0
    ret
  end
  h = static CLIPSH
  t = static CLIP
  if vfs_read(fd, h, 16) == 16
    if h.u64[0] == CLIPS_MARK
      m = h.u64[1]
      if m u<= CL_MAX
        w = slice h 0 8
        for i 0 m
          if vfs_read(fd, w, 8) != 8
            break
          end
          k = h.u64[0]
          if k - 1 u>= CL_CAP
            break
          end
          s = slice t 0 k
          if vfs_read(fd, s, k) != k
            break
          end
          cl_add(s, k)
          if cl_pinned(0) == 0
            cl_pin(0)
          end
        end
      end
    end
  end
  ; the clipboard was only lent
  for i 0 CL_CAP
    t[i] = 0
  end
  vfs_close(fd)
  cls_set(6, 0)
  ; debug console: 'cl' and how many there are
  clips_say(108, cls(0))
endfn
; whether all of it was written
fn clips_write fd:i64 -> i64 !hw
  h = static CLIPSH
  t = static CLPT
  m = 0
  n = cls(0)
  for i 0 n
    m += cl_pinned(i)
  end
  h.u64[0] = CLIPS_MARK
  h.u64[1] = m
  if vfs_write(fd, h, 16) != 16
    ret 0
  end
  w = slice h 0 8
  i = n - 1
  while i >= 0
    if cl_pinned(i) != 0
      k = cl_len(i)
      h.u64[0] = k
      if vfs_write(fd, w, 8) != 8
        ret 0
      end
      at = cl_at(i) * CL_CAP
      s = slice t at k
      if vfs_write(fd, s, k) != k
        ret 0
      end
    end
    i -= 1
  end
  ret 1
endfn
; every shell tick: a text was pinned, or one that was pinned is gone
fn clips_save !hw
  if cls(6) == 0
    ret
  end
  ; a drive that was full a moment ago is asked again after a while
  if gget(G_TICK) < cls(7)
    ret
  end
  p = static CLIPSP
  n = clips_path(p, 1)
  fd = vfs_open(p, n, 14)
  ok = 0
  if fd >= 0
    ok = clips_write(fd)
    vfs_close(fd)
  end
  if ok != 0
    q = slice p 16 8
    m = clips_path(q, 0)
    if vfs_rename(p, n, q, m) != 0
      ok = 0
    end
  end
  if ok == 0
    vfs_unlink(p, n)
    cls_set(7, gget(G_TICK) + 300)
    ret
  end
  cls_set(6, 0)
  vfs_sync()
  ; 'cs': they are on the drive
  clips_say(115, cls(0))
endfn
