; shell/shot.p: screenshots as files. Taking them is shell/snip.p, which keeps them in the Paste History only; the Save button of its card
; puts a copy here, in /home/neo/Pictures/Screenshots ("Screenshot.png", "Screenshot 2.png" ...). The bell says for twenty seconds that
; it was saved, or that it could not be; its line opens the picture.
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

; picture number no of the Paste History as a file there (0: the one that was taken last, straight from SNA): 1, or 0. The bell says so too, and its line opens it
fn shot_keep no:i64 -> i64
  st = static SHS
  st.u64[0] = 2
  st.u64[1] = gget(G_TICK)
  st.u64[2] = 0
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
  st.u64[0] = 1
  st.u64[2] = f
  ret 1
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
