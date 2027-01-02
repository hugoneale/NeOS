; the simulator's own tbuf, which writes down every line of words before it is drawn (TEXTLOG=1 in tools/build_sim.sh), and its own
; sheet_depth, which writes down every sheet of glass in the same order with 0 for the font and its height for the colour: words written
; down before a sheet that lies over them are covered. Cell 0 of TLG is the picture they belong to, 1 how many there are, then five cells each
fn tlog_put x:i64 y:i64 w:i64 fnt:i64 col:i64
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
endfn

fn tbuf fnt:i64 x:i64 y:i64 s:buf col:i64 -> i64
  w = call tbuf_ fnt x y s col
  call tlog_put x y w fnt col
  ret w
endfn

fn sheet_depth x:i64 y:i64 w:i64 h:i64 a:i64
  call sheet_depth_ x y w h a
  call tlog_put x y w 0 h
endfn
