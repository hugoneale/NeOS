; shell/shot.p: screenshots as files. Taking them is shell/snip.p, which keeps them in the Paste History only; the Save button of its card
; puts a copy here, in /home/neo/Pictures/Screenshots ("Screenshot.png", "Screenshot 2.png" ...). A message says that it was saved, or that
; it could not be (msg_shot in shell/notes.p), and opens the picture.
static SHN 64

; Pictures/Screenshots, made when it is not there: its number, or 0
fn shot_dir -> i64
  b = static ATB
  n = atext(AT_P_PICS)
  s = slice b 0 n
  pics = afs_resolve(1, s)
  if pics == 0
    ret 0
  end
  n = atext(AT_SHOT_DIR)
  s = slice b 0 n
  d = vfs_find(pics, s)
  if d == 0
    d = vfs_make(pics, s, VKIND_DIR)
  end
  ret d
endfn

; a new, empty file for the next screenshot in dir, or 0
fn shot_new dir:i64 -> i64
  b = static SHN
  a = static ATB
  for k 1 1000
    n = atext(AT_SHOT_NAME)
    for i 0 n
      b[i] = a[i]
    end
    if k > 1
      b[n] = 32
      n = uw_utoa(b, n + 1, k)
    end
    b[n] = 46
    b[n + 1] = 112
    b[n + 2] = 110
    b[n + 3] = 103
    n += 4
    s = slice b 0 n
    if vfs_find(dir, s) == 0
      ret vfs_make(dir, s, VKIND_FILE)
    end
  end
  ret 0
endfn

; picture number no of the Paste History as a file there (0: the one that was taken last, straight from SNA): 1 | the length of its name in
; SHN << 32, or 0
fn shot_write no:i64 -> i64
  dir = shot_dir()
  if dir == 0
    ret 0
  end
  f = shot_new(dir)
  if f == 0
    ret 0
  end
  ok = 0
  if no == 0
    ; the history had no room for it: straight from where it was taken
    a = static SNA
    w = scgs(SCG_CW)
    ok = pnz_file(f, a, SCG_C, w | (w << 32) | (scgs(SCG_CH) << 48))
  else
    ok = clip_pic_save(no, f)
  end
  if ok == 0
    r = vfs_remove(f)
    ret 0
  end
  b = static SHN
  ret 1 | (vfs_name(f, b) << 32)
endfn

; the same, and the message about it: 1, or 0
fn shot_keep no:i64 -> i64
  r = shot_write(no)
  if r != 0
    np_thumb()
  end
  b = static SHN
  n = r >> 32
  s = slice b 0 n
  msg_shot(2 - (r & 1), s)
  ret r & 1
endfn
