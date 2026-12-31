; prog/jepa.p: Jepa and kernel (apps/panels.p, jepa_draw) as a program of its own: what the Reflex Engine sees and proposes, and
; the kernel's numbers. It only shows: it may see the agents' ledger (right av) and change nothing.
fn app_init win:i64
endfn

fn app_key win:i64 c:i64 mods:i64
endfn

fn app_click win:i64 hit:i64 x:i64 y:i64
endfn

fn app_draw win:i64 w:i64 h:i64
  jepa_draw(win, 0, 0, w, h)
endfn
