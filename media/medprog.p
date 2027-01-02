; media/medprog.p: what the shell of films and music brings of its own when it runs as a program: the desktop has these already, or has
; them differently. Compact P-Type.
fn mo_clock -> i64
  ret game_ticks() * 1000 / 30
endfn

; asked by shell/lattice.p for words that break into lines; this program gives Lattice boxes only
fn el_lines i:i64 w:i64 -> i64
  ret 1
endfn

fn cov_src ino:i64 off:i64 n:i64 -> i64
  d = static VD
  if n > len(d)
    ret -1
  end
  px_set(13, 0)
  s = slice d 0 n
  if afs_read(ino, off, s, n) != n
    ret -1
  end
  ret 0
endfn

fn cov_scr win:i64 have:i64 -> i64
  ret 0
endfn
