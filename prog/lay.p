; prog/lay.p: a program outside the kernel lays itself out with Lattice (shell/lattice.p) like the desktop does, and what it laid out can be
; edited: the desktop hands it the changes made by hand, which are laid over its tree before that is solved (le_apply, shell/latedit.p), and
; while the layout is edited it tells where its elements are (lay_head and lay_row in shell/latui.p). The names are those of shell/latui.p, so
; the source of an app is the same inside and outside the kernel. Every program has this at hand
; (tools/build_progs.sh), and loses it again when it does not use it. One that lays out words of its own brings el_lines for them.
; Compact P-Type (lowered by `p op`).
const LS_WIN 1000         ; as in shell/latui.p
static LAYV 8            ; which state of the changes it has
fn el_lines i:i64 w:i64 -> i64
  ret 1
endfn
fn le_other slot:i64
endfn
fn lay_load s:i64
  v = static LAYV
  if v.u64[0] == env(151)
    ret
  end
  v.u64[0] = env(151)
  t = static LET
  n = lec(6)
  for i 0 n
    t.u64[i * 4] = 0
  end
  lec_set(6, 0)
  if env(151) == 0
    ret
  end
  b = static PLT
  n = clamp(d_lay(b), 0, 128)
  for i 0 n
    t.u64[i * 4] = (s << 32 | (b.u64[i * 2] & 0xffffff)) + 1
    t.u64[i * 4 + 1] = b.u64[i * 2] >> 24
    t.u64[i * 4 + 2] = b.u64[i * 2 + 1]
  end
  lec_set(6, n)
endfn
fn lt_plain s:i64 x:i64 y:i64 w:i64 h:i64
  lay_load(s & 0xffffffff)
  le_apply(s & 0xffffffff)
  el_solve(x, y, w, h)
endfn
fn lt_over s:i64 win:i64
  if env(150) == 0
    ret
  end
  n = el_count()
  pl_put(52, 0, 0, 65535 << 16 | 65535, n)
  for i 0 n
    if el_get(i, EC_OFF) == 0
      w = clamp(el_get(i, EC_W), 0, 65535)
      h = clamp(el_get(i, EC_H), 0, 65535)
      c = (el_get(i, EC_UP) + 1) | (el_get(i, EC_FLAGS) & 0xffff) << 16 | el_leaf(i) << 48 | i << 49
      c = c | (el_sp(el_get(i, EC_PX), 0) & 255) << 32 | (el_sp(el_get(i, EC_PY), 0) & 255) << 40
      pl_put(53 | el_get(i, EC_KEY) << 32, el_get(i, EC_X), el_get(i, EC_Y), w << 16 | h, c)
    end
  end
endfn
