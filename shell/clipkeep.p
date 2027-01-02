; shell/clipkeep.p: what is pinned in the Paste History (shell/clips.p) on the drive, in /clips, and the emoji used lately
; (shell/emoji.p), in /emoji, by their Unicode numbers. Compact P-Type, in the whole system
; only. The file is beside /home, where no app and no agent can open it, and on the sealed volume like everything else.
; The file: a mark, how many there are, then for each, the oldest first, eight numbers of 8 bytes (the lengths of its text, of its second
; form and of its picture, what it is, how the text looks, the minute, the app + 1, the picture's size) and then the text, the second form,
; the picture and the small picture. NeOS 0.16 and 0.17 wrote another mark, and for each only the text's length and the text
const CLIPS_MARK1 0x3150494c43
const CLIPS_MARK 0x3250494c43
static CLIPSP 64
static CLIPSH 80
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
; the emoji used lately: EM_RECENT numbers of 4 bytes, 0 for none
fn em_load !hw
  p = static CLIPSP
  p.u64[0] = 0x696a6f6d652f
  fd = vfs_open(p, 6, O_READ)
  if fd < 0
    ret
  end
  b = static EMFB
  n = EM_RECENT * 4
  s = slice b 0 n
  if vfs_read(fd, s, n) == n
    u = static EMU
    m = 0
    for i 0 EM_RECENT
      c = b.u32[i]
      if c != 0
        for k 0 KEY_N
          if em_letter(k) == c
            u.u64[m] = k
            m += 1
            break
          end
        end
      end
    end
    ems_set(5, m)
  end
  vfs_close(fd)
endfn
static EMFB 144
fn em_save !hw
  ; not while the keyboard is open: one is chosen after the other
  if ems(6) == 0
    ret
  end
  if ov(0) == OV_EMOJI
    ret
  end
  ems_set(6, 0)
  b = static EMFB
  u = static EMU
  n = ems(5)
  for i 0 EM_RECENT
    c = 0
    if i < n
      c = em_letter(u.u64[i])
    end
    b.u32[i] = c
  end
  p = static CLIPSP
  p.u64[0] = 0x696a6f6d652f
  fd = vfs_open(p, 6, 14)
  if fd >= 0
    n = EM_RECENT * 4
    vfs_write(fd, b, n)
    vfs_close(fd)
    vfs_sync()
  end
endfn
; the next n bytes of fd into b from at on, or out of it. 1 when it was all of them
fn clips_get fd:i64 b:buf at:i64 n:i64 -> i64 !hw
  while n > 0
    m = imin(n, 32768)
    s = slice b at m
    if vfs_read(fd, s, m) != m
      ret 0
    end
    at += m
    n -= m
  end
  ret 1
endfn
fn clips_put fd:i64 b:buf at:i64 n:i64 -> i64 !hw
  while n > 0
    m = imin(n, 32768)
    s = slice b at m
    if vfs_write(fd, s, m) != m
      ret 0
    end
    at += m
    n -= m
  end
  ret 1
endfn
; one entry of the file as it is written now: 1, or 0 when it is damaged
fn clips_one fd:i64 -> i64 !hw
  h = static CLIPSH
  t = static CLIP
  r = static CLIPR
  c = static CLIPN
  if clips_get(fd, h, 16, 64) == 0
    ret 0
  end
  n = h.u64[2]
  rn = h.u64[3]
  pn = h.u64[4]
  kind = h.u64[5]
  if n - 1 u>= CL_CAP
    ret 0
  end
  if rn u> CL_CAP
    ret 0
  end
  if pn u> CP_ROOM
    ret 0
  end
  if kind u> 3
    ret 0
  end
  if clips_get(fd, t, 0, n) == 0
    ret 0
  end
  if clips_get(fd, r, 0, rn) == 0
    ret 0
  end
  if kind == CK_PIC
    wh = h.u64[9]
    if clip_pic_open(wh >> 16, wh & 65535) == 0
      ret 0
    end
    b = static CPF
    while pn > 0
      m = imin(pn, 32768)
      if clips_get(fd, b, 0, m) == 0
        cp_stop()
        ret 0
      end
      s = slice b 0 m
      clip_pic_put(s)
      pn -= m
    end
    p = static CPS
    if clips_get(fd, p, CL_MAX * CP_ALL * 4, CP_ALL * 4) == 0
      cp_stop()
      ret 0
    end
    ; its words are written by clip_pic_end, for the screen or for an app
    cpg_set(6, h.u64[8])
    if clip_pic_end() == 0
      ret 0
    end
  else
    c.u64[1] = kind % 3
    c.u64[2] = rn
    c.u64[3] = h.u64[6]
    cl_add(t, n)
  end
  cl_x8_set(0, 3, h.u64[7])
  cl_x8_set(0, 4, imin(h.u64[8], NAPPS))
  ret 1
endfn
fn clips_load !hw
  em_load()
  p = static CLIPSP
  n = clips_path(p, 0)
  fd = vfs_open(p, n, O_READ)
  if fd < 0
    ret
  end
  h = static CLIPSH
  t = static CLIP
  if clips_get(fd, h, 0, 16) != 0
    m = h.u64[1]
    old = 0
    if h.u64[0] == CLIPS_MARK1
      old = 1
    end
    if (h.u64[0] ^ CLIPS_MARK) * (1 - old) != 0
      m = 0
    end
    if m u<= CL_MAX
      for i 0 m
        ok = 0
        if old != 0
          if clips_get(fd, h, 0, 8) != 0
            k = h.u64[0]
            if k - 1 u< CL_CAP
              if clips_get(fd, t, 0, k) != 0
                cl_add(t, k)
                ok = 1
              end
            end
          end
        else
          ok = clips_one(fd)
        end
        if ok == 0
          break
        end
        cl_x8_set(0, 1, 1)
      end
    end
  end
  ; the clipboard was only lent
  for i 0 CL_CAP
    t[i] = 0
  end
  s = slice t 0 0
  clip_set(s)
  vfs_close(fd)
  cls_set(6, 0)
  ; debug console: 'cl' and how many there are
  clips_say(108, cls(0))
endfn
; whether all of it was written
fn clips_write fd:i64 -> i64 !hw
  h = static CLIPSH
  t = static CLPT
  r = static CLPR
  b = static CPB
  q = static CPS
  m = 0
  n = cls(0)
  for i 0 n
    m += cl_pinned(i)
  end
  h.u64[0] = CLIPS_MARK
  h.u64[1] = m
  if clips_put(fd, h, 0, 16) == 0
    ret 0
  end
  i = n - 1
  while i >= 0
    if cl_pinned(i) != 0
      p = cl_at(i)
      pn = 0
      if cl_x8(i, 2) == CK_PIC
        pn = cp_x(p, 1)
      end
      h.u64[2] = cl_len(i)
      h.u64[3] = cl_x8(i, 5)
      h.u64[4] = pn
      h.u64[5] = cl_x8(i, 2)
      h.u64[6] = cl_x8(i, 6)
      h.u64[7] = cl_x8(i, 3)
      h.u64[8] = cl_x8(i, 4)
      h.u64[9] = cp_size(p)
      ok = clips_put(fd, h, 16, 64) & clips_put(fd, t, p * CL_CAP, cl_len(i)) & clips_put(fd, r, p * CL_CAP, cl_x8(i, 5))
      if pn > 0
        ok = ok & clips_put(fd, b, cp_x(p, 0), pn) & clips_put(fd, q, p * CP_ALL * 4, CP_ALL * 4)
      end
      if ok == 0
        ret 0
      end
    end
    i -= 1
  end
  ret 1
endfn
; every shell tick: a text was pinned, or one that was pinned is gone
fn clips_save !hw
  em_save()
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
