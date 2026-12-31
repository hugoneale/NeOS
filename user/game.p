target user
; test program for kernel/game.p: a picture of 6 x 4 pixels bound to it by the test, its rows handed over, and everything that has to be
; refused. Started with one letter: g when it has the right, n when not. 0 when everything was as it should be
static B 4096
static A 8
fn main -> i64 !hw !os
  a = static A
  r = syscall 16 a
  c = ld8 a 0
  b = static B
  s = slice b 0 160
  ; rows of 10 pixels in here, of which the first 6 are the picture's: row * 16 + column, with rubbish above the colour
  for i 0 40
    y = udiv i 10
    x = urem i 10
    v = shl y 4
    v = or v x
    v = or v 0xab000000
    st32 b i v
  end
  t = slice b 0 144
  if eq c 110
    r = syscall 54 t 0x100040000 40
    if ne r -13
      ret 1
    end
    r = syscall 55 s
    if ne r -13
      ret 2
    end
    ret 0
  end
  r = syscall 54 t 0x100040000 40
  if ne r 0
    ret 3
  end
  ; one row more than the picture has; rows closer than they are wide; a length that does not fit them; from an odd address
  r = syscall 54 t 0x40001 40
  if ne r -22
    ret 4
  end
  r = syscall 54 t 0x40000 20
  if ne r -22
    ret 5
  end
  t = slice b 0 148
  r = syscall 54 t 0x40000 40
  if ne r -22
    ret 6
  end
  t = slice b 1 144
  r = syscall 54 t 0x40000 40
  if ne r -22
    ret 7
  end
  ; the kernel's memory, and an address where nothing is
  k = phys 0x100000 24
  r = syscall 54 k 0x10000 40
  if ne r -14
    ret 8
  end
  k = phys 0x8000700000 24
  r = syscall 54 k 0x10000 40
  if ne r -14
    ret 9
  end
  ; the test put it in front: the pointer it was told of is there. Then somebody else is in front: nothing
  r = syscall 55 s
  if ne r 3
    ret 10
  end
  v = ld64 b 16
  if ne v 77
    ret 11
  end
  v = ld64 b 14
  if ne v 0x4000
    ret 12
  end
  t = slice b 0 152
  r = syscall 55 t
  if ne r -22
    ret 13
  end
  ; its own code page is not a place the kernel may write to for it
  k = phys 0x8000000000 160
  r = syscall 55 k
  if ne r -14
    ret 14
  end
  r = syscall 3 20
  r = syscall 55 s
  if ne r 0
    ret 15
  end
  v = ld64 b 14
  if ne v 0
    ret 16
  end
  ret 0
endfn
