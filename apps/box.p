; apps/box.p: Sealed Box, the window a Windows program runs in (docs/WINAPPS.md, W.4). The box is a process of its own
; (prog/box.p) with the right to keep a guest and no other. The desktop holds only this: without a drive there are no
; programs, so the window says so. The simulator, which has no processes, shows it too.
fn bx_init win:i64
endfn

fn bx_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  tile(21, x + 24, y + TITLEH + 18, 44, PU_AMBER)
  a = dk(F_ROWT, x + 82, y + TITLEH + 18, AT_BX_TITLE, th_ink())
  a = dk(F_SMALL, x + 82, y + TITLEH + 44, AT_CK_NEEDDRIVE, th_muted())
endfn
