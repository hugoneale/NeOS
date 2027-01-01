; the simulator's own tbuf, which writes down every line of words before it is drawn (TEXTLOG=1 in tools/build_sim.sh). Cell 0 of TLG is
; the picture they belong to, 1 how many there are, then five cells each
fn tbuf fnt:i64 x:i64 y:i64 s:buf col:i64 -> i64
  w = call tbuf_ fnt x y s col
  t = static TLG
  f = static ANIF
  now = ld64 f 0
  was = ld64 t 0
  if ne now was
    st64 t 0 now
    st64 t 1 0
  end
  n = ld64 t 1
  if lt n 3200
    b = mul n 5
    b = add b 2
    st64 t b x
    b = add b 1
    st64 t b y
    b = add b 1
    st64 t b w
    b = add b 1
    st64 t b fnt
    b = add b 1
    st64 t b col
    n = add n 1
    st64 t 1 n
  end
  ret w
endfn
