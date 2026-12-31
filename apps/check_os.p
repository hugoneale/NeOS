; apps/check_os.p: what the NeOS image holds in place of apps/check.p. A file a stranger wrote is read only in a process of its own
; (prog/check.p), never in the desktop, which shares the kernel's memory. Without a drive there are no programs, so this window says so.
fn ck_init win:i64
endfn

fn ck_load win:i64 ino:i64
endfn

fn ck_click win:i64 hit:i64
endfn

fn ck_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  bx = x + 24
  yy = y + TITLEH + 18
  tile(75, bx, yy, 44, PU_TEAL)
  a = dk(F_ROWT, bx + 58, yy, AT_CK_TITLE, th_ink())
  a = dk(F_SMALL, bx + 58, yy + 26, AT_CK_NEEDDRIVE, th_muted())
endfn
