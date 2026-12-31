target user
; test program for the sound service (svc/sound.p): a program that records. Started with one word: the channels. It listens for
; two seconds and counts how often each side climbs through nothing, which says what tone it hears. Returns 1000000 + the tone
; on the left * 1000 + the tone on the right (in Hz, on one channel the same twice), or a small number that says what went wrong.
static B 1024
static S 64

fn rq l:i64 op:i64 a1:i64 -> i64 !os
  b = static B
  st64 b 0 op
  st64 b 1 a1
  st64 b 2 0
  st64 b 3 0
  st64 b 4 0
  m = slice b 0 40
  r = syscall 18 l m 1
  if lt r 0
    ret -99
  end
  a = slice b 64 64
  r = syscall 19 l a 1
  if lt r 32
    ret -99
  end
  r = ld64 b 8
  ret r
endfn

; one sample of side k: the loudest so far, and one more climb through nothing when the one before was below it
fn hear k:i64 v:i64
  s = static S
  v = shl v 48
  v = sar v 48
  o = shl k 2
  i = add o 1
  last = ld64 s i
  st64 s i v
  if lt last 0
    if ge v 0
      n = ld64 s o
      n = add n 1
      st64 s o n
    end
  end
  if lt v 0
    v = sub 0 v
  end
  i = add o 2
  pk = ld64 s i
  if gt v pk
    st64 s i v
  end
endfn

fn main -> i64 !hw !os
  b = static B
  s = static S
  q = slice b 512 16
  g = syscall 16 q
  ch = ld64 b 64
  ; "/run/sound"
  st64 b 0 0x756f732f6e75722f
  st64 b 1 0x646e
  p = slice b 0 10
  l = syscall 17 p
  if lt l 0
    ret l
  end
  r = call rq l 10 ch
  if eq r -19
    ret 19
  end
  if eq r -13
    ret 18
  end
  if ne r 0
    ret 20
  end
  rate = ld64 b 9
  if ult rate 8000
    ret 21
  end
  for i 0 8
    st64 s i 0
  end
  total = shl rate 1
  have = 0
  lost = 0
  for turn 0 4000
    if uge have total
      break
    end
    n = call rq l 11 434
    if lt n 0
      ret 22
    end
    lost = ld64 b 10
    if eq n 0
      x = syscall 3 1
    end
    got = 0
    while ult got n
      m = slice b 128 256
      r = syscall 19 l m 1
      if lt r 8
        ret 23
      end
      x = ld64 b 16
      if ne x 9
        ret 24
      end
      k = sub r 8
      k = shr k ch
      i = 68
      for f 0 k
        v = ld16 b i
        i = add i 1
        call hear 0 v
        if eq ch 2
          v = ld16 b i
          i = add i 1
        end
        call hear 1 v
      end
      got = add got k
    end
    have = add have n
  end
  if ult have total
    ret 25
  end
  if ne lost 0
    ret 26
  end
  r = call rq l 12 0
  if ne r 0
    ret 27
  end
  r = call rq l 11 434
  if ne r -9
    ret 28
  end
  ; loud enough to be the tone, and not clipped
  pk = ld64 s 2
  if ult pk 3000
    ret 30
  end
  pk = ld64 s 6
  if ult pk 3000
    ret 31
  end
  fl = ld64 s 0
  fl = mul fl rate
  fl = udiv fl have
  fr = ld64 s 4
  fr = mul fr rate
  fr = udiv fr have
  r = mul fl 1000
  r = add r fr
  r = add r 1000000
  ret r
endfn
