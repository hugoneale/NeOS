; shell/shot.p: screenshots. Print Screen, or Super+Shift+S, keeps the screen as it was last drawn as a PNG file in
; /home/neo/Pictures/Screenshots ("Screenshot.png", "Screenshot 2.png" ...). The picture is taken inside the round of the desktop the
; key arrives in, straight from the frame, a row at a time (apps/pngz.p): nothing draws meanwhile, so no second copy of the frame is
; needed. A message says that it was saved, or that it could not be (msg_shot in shell/notes.p), and opens the picture.
; Only the desktop is kept, never the sign-in or the lock screen. With a graphics card composing the screen there is no frame in
; memory to read: the bell then says it could not be saved.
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

; 1 when it was kept, 2 when it could not be; the length of its name in the upper half
fn shot_keep -> i64
  if gq_on() != 0
    ret 2
  end
  dir = shot_dir()
  if dir == 0
    ret 2
  end
  f = shot_new(dir)
  if f == 0
    ret 2
  end
  fb = static FB
  W = gget(G_W)
  H = gget(G_H)
  if pnz_file(f, fb, 0, W | (W << 32) | (H << 48)) == 0
    r = vfs_remove(f)
    ret 2
  end
  b = static SHN
  ret 1 | (vfs_name(f, b) << 32)
endfn
fn shot_take
  if gget(G_STAGE) != ST_DESK
    ret
  end
  r = shot_keep()
  if r & 3 == 1
    np_thumb()
  end
  b = static SHN
  n = r >> 32
  s = slice b 0 n
  msg_shot(r & 3, s)
endfn
