target user
; test program for kernel/umsg.p: answers every message with the same words, one higher, until the other side has gone. Returns how many
static B 512
fn main -> i64 !os
  b = static B
  ev = slice b 0 32
  r = syscall 10 ev 1
  k = ld64 b 0
  w = ld64 b 2
  p = ld64 b 3
  l = ld64 b 1
  if ne k 6
    ret -1
  end
  if ne w 1
    ret -2
  end
  if eq p 0
    ret -3
  end
  ; long enough for the other side to fill the mailbox
  r = syscall 3 15
  m = slice b 256 256
  n = 0
  loop
    r = syscall 19 l m 1
    if lt r 0
      break
    end
    x = ld64 m 0
    x = add x 1
    st64 m 0 x
    a = slice m 0 r
    r = syscall 18 l a 1
    if lt r 0
      ret -4
    end
    n = add n 1
  end
  if ne r -32
    ret -5
  end
  ; the notice that it has gone comes as an event as well, after the one about the mail
  r = syscall 10 ev 1
  w = ld64 b 2
  if eq w 2
    r = syscall 10 ev 1
    w = ld64 b 2
  end
  if ne w 4
    ret -6
  end
  r = syscall 20 l
  if ne r 0
    ret -7
  end
  r = syscall 20 l
  if ne r -9
    ret -8
  end
  ret n
endfn
