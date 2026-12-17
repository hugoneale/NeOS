; The apps' RAM file tree tells the persistence layer (shell/persist.p, only in the NeOS image) what changed:
; every make, write, truncate, rename and remove takes a new version number and raises the dirty flag.
; PSQ words: 0 version counter, 1 dirty, 2 ready (NeFS mounted), 3 tick of the last change, 4 state hash, 6 settings length, 7 version seen, 8 ms of the last change, 9 ms of the last state check
static PSQ 128
fn pst_bump -> i64
  q = static PSQ
  s = ld64 q 0
  s = add s 1
  st64 q 0 s
  st64 q 1 1
  t = call gget G_TICK
  st64 q 3 t
  ret s
endfn
