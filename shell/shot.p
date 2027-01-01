; shell/shot.p: screenshots. Print Screen, or Super+Shift+S, keeps the screen as it was last drawn as a PNG file in
; /home/neo/Pictures/Screenshots ("Screenshot.png", "Screenshot 2.png" ...). The picture is taken inside the round of the desktop the
; key arrives in, straight from the frame, a row at a time (apps/pngz.p): nothing draws meanwhile, so no second copy of the frame is
; needed. The bell says for twenty seconds that it was saved, or that it could not be; its line opens the picture.
; Only the desktop is kept, never the sign-in or the lock screen. With a graphics card composing the screen there is no frame in
; memory to read: the bell then says it could not be saved.
; 0: 0, 1 saved, 2 could not; 1 the tick it happened at; 2 the file
static SHS 64
static SHN 64
const SHOT_TICKS 600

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

fn shot_take
  if gget(G_STAGE) != ST_DESK
    ret
  end
  st = static SHS
  st.u64[0] = 2
  st.u64[1] = gget(G_TICK)
  st.u64[2] = 0
  if gq_on() != 0
    ret
  end
  dir = shot_dir()
  if dir == 0
    ret
  end
  f = shot_new(dir)
  if f == 0
    ret
  end
  fb = static FB
  W = gget(G_W)
  H = gget(G_H)
  if pnz_file(f, fb, 0, W | (W << 32) | (H << 48)) == 0
    r = vfs_remove(f)
    ret
  end
  st.u64[0] = 1
  st.u64[2] = f
endfn

; for the bell: 0 nothing to say, 1 saved, 2 could not be saved
fn shot_note -> i64
  st = static SHS
  if st.u64[0] == 0
    ret 0
  end
  if gget(G_TICK) - st.u64[1] > SHOT_TICKS
    st.u64[0] = 0
    ret 0
  end
  ret st.u64[0]
endfn

fn shot_text -> i64
  st = static SHS
  if st.u64[0] == 1
    ret AT_NT_SHOT
  end
  ret AT_NT_NOSHOT
endfn

; the bell's line was pressed: the Image Viewer shows the screenshot
fn shot_show
  st = static SHS
  gset(G_MENU, 0)
  if st.u64[0] == 1
    if st.u64[2] != 0
      app_open_file(A_IMG, st.u64[2])
    end
  end
  st.u64[0] = 0
endfn
