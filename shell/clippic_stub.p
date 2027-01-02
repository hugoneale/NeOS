; shell/clippic_stub.p: stands where shell/clippic.p will (the pictures of the Paste History), with its names: one picture, the last one,
; as it lies in SCG_C. Goes when that file is here
static CPS 64
fn clip_pic_new w:i64 h:i64 app:i64 -> i64
  s = static CPS
  s.u64[1] = w | (w << 32) | (h << 48)
  s.u64[2] = 0
  ret 1
endfn
fn clip_pic_row src:buf at:i64 up:i64
  s = static CPS
  s.u64[2] = s.u64[2] + 1
endfn
fn clip_pic_end -> i64
  s = static CPS
  s.u64[0] = s.u64[0] + 1
  s.u64[3] = 1
  ret s.u64[0]
endfn
fn clip_pic_live n:i64 -> i64
  s = static CPS
  if n == s.u64[0]
    ret s.u64[3]
  end
  ret 0
endfn
fn clip_pic_save n:i64 file:i64 -> i64
  if clip_pic_live(n) == 0
    ret 0
  end
  s = static CPS
  a = static SNA
  ret pnz_file(file, a, SCG_C, s.u64[1])
endfn
fn clip_pic_drop n:i64
  s = static CPS
  if n == s.u64[0]
    s.u64[3] = 0
  end
endfn
