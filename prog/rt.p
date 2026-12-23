; prog/rt.p: the start and the loop of a windowed program, in core P-Type: ask for the window, then wait, handle, draw.
fn dtw f:i64 s:buf -> i64 !os
  r = syscall 11 f s
  ret r
endfn

; an app string by key (the program's own copy, tools/build_progs.sh)
fn dk f:i64 x:i64 y:i64 k:i64 col:i64 -> i64 !os
  b = static ATB
  n = call atext k
  s = slice b 0 n
  r = call dt f x y s col
  ret r
endfn

fn dkw f:i64 k:i64 -> i64 !os
  b = static ATB
  n = call atext k
  s = slice b 0 n
  r = call dtw f s
  ret r
endfn

fn main -> i64 !os
  call app_init 1
  b = static ATB
  n = call atext AT_TITLE
  t = slice b 0 n
  sz = call app_size
  r = syscall 8 sz t
  if lt r 0
    ret 1
  end
  ev = static PEV
  w = shr sz 16
  h = and sz 65535
  loop
    r = syscall 10 ev 1
    while eq r 1
      k = ld64 ev 0
      a = ld64 ev 1
      c = ld64 ev 2
      d = ld64 ev 3
      if eq k 1
        w = a
        h = c
      end
      if eq k 2
        call app_key a c
      end
      if eq k 3
        call app_click a c d
      end
      if eq k 4
        ret 0
      end
      r = syscall 10 ev 0
    end
    if lt r 0
      ret 2
    end
    call pl_new
    call app_draw w h
    l = static PL
    m = call px 0
    m = shl m 3
    u = slice l 0 m
    r = syscall 9 u
  end
  ret 0
endfn
