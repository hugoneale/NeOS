; prog/later.p: memory a program takes only when it needs it (the `later` line of an app's app.txt, tools/laterprog.py). The statics named
; there have no pages when the program starts; whoever is about to use one asks for the part that is needed first.
; 1 when all of s has memory now, 0 when there is none left (what was there before stays)
fn late_room s:buf -> i64
  z = len(s) - 16
  e = slice s z 16
  n = 1
  while n > 0
    n = syscall 4096 s e
  end
  if n < 0
    ret 0
  end
  ret 1
endfn
