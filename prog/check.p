; prog/check.p: Program Check (apps/check.p, apps/pe.p) as a program of its own. The file a stranger wrote is read here, outside the
; kernel and outside the desktop, in a process that may read and move the user's files and nothing else.
; the one file being looked at (CKF: its number + 1)
static VD 16777216
static CKF 8

fn ck_src ino:i64 -> i64
  f = static CKF
  if f.u64[0] != ino + 1
    f.u64[0] = ino + 1
    d = static VD
    n = imin(afs_size(ino), len(d))
    s = slice d 0 n
    got = afs_read(ino, 0, s, n)
  end
  ret 0
endfn

fn app_init win:i64
  ck_init(win)
endfn

fn app_key win:i64 c:i64 mods:i64
endfn

fn app_click win:i64 hit:i64 x:i64 y:i64
  ck_click(win, hit)
endfn

fn app_open win:i64 ino:i64
  f = static CKF
  f.u64[0] = 0
  ck_load(win, ino)
endfn

fn app_draw win:i64 w:i64 h:i64
  ck_draw(win, 0, 0, w, h)
endfn
