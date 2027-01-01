; The kernel alone, the installer: nothing here holds memory it can do without. The full image has ai/model.p instead, where a
; language model gives up its caches and then its weights.
fn bud_reclaim need:i64 -> i64
  ret 0
endfn
