target user
; test program for kernel/usrv.p: a window, its events, text widths, arguments, and a file it was given. 0 when everything was as it should be
static B 512
fn main -> i64 !hw !os
  b = static B
  ; "TITLE", 320 x 100
  st64 b 0 0x454c544954
  t = slice b 0 5
  r = syscall 8 0x1400064 t
  if ne r 0
    ret 1
  end
  ev = slice b 64 32
  r = syscall 10 ev 1
  k = ld64 b 8
  w = ld64 b 9
  if ne k 1
    ret 2
  end
  if ne w 320
    ret 3
  end
  ; its own code page is not a place the kernel may write to for it
  cp = phys 0x8000000000 32
  r = syscall 10 cp 1
  if ne r -14
    ret 14
  end
  got = 0
  for i 0 3
    r = syscall 10 ev 1
    k = ld64 b 8
    c = ld64 b 9
    if ne k 2
      ret 4
    end
    s = shl i 3
    c = shl c s
    got = or got c
  end
  r = syscall 10 ev 0
  if ne r 0
    ret 5
  end
  ; six words, the keys in the last one
  for i 0 6
    j = add i 16
    st64 b j 0
  end
  st64 b 21 got
  l = slice b 128 48
  r = syscall 9 l 48
  if ne r 0
    ret 6
  end
  r = syscall 11 1 t
  if ne r 50
    ret 7
  end
  ; no text at all is no address of its own
  r = syscall 11 1 0 7
  if ne r -14
    ret 8
  end
  r = syscall 16 ev
  if ne r 3
    ret 9
  end
  k = ld64 b 8
  k = and k 0xffffff
  if ne k 0x6f676f
    ret 10
  end
  ; "/data/a"
  st64 b 0 0x612f617461642f
  p = slice b 0 7
  h = syscall 12 p 3
  if ne h 0
    ret 11
  end
  d = slice b 256 8
  r = syscall 13 h d 5
  if ne r 8
    ret 12
  end
  r = syscall 14 h d 0
  if ne r 8
    ret 13
  end
  ret 0
endfn
