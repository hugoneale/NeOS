; media/playprog.p: media/play.p in a program of its own: the sound goes to the sound service and comes from it (svc/sound.p, over
; a link to /run/sound, which a program with the right `sn` may open). These take the place of the functions of the same names
; in media/play.p. Compact P-Type with the system calls written out (17 link, 18 send, 19 receive, 20 unlink).
; the link + 1
static MDL 16
; a request (5 words), its answer from byte 64 (4 words), and a message of frames from byte 128
static MDQ 1024

fn md_link -> i64
  s = static MDL
  if s.u64[0] != 0
    ret s.u64[0] - 1
  end
  b = static MDQ
  ; "/run/sound"
  b.u64[0] = 0x756f732f6e75722f
  b.u64[1] = 0x646e
  p = slice b 0 10
  l = syscall 17 p
  if l < 0
    ret -1
  end
  s.u64[0] = l + 1
  ret l
endfn

fn md_unlink
  s = static MDL
  if s.u64[0] != 0
    l = s.u64[0] - 1
    r = syscall 20 l
  end
  s.u64[0] = 0
endfn

; one request; the first word of the answer (the rest are words 9 to 11 of MDQ), or -99 when there is no service
fn md_rq op:i64 a1:i64 a2:i64 -> i64
  l = md_link()
  if l < 0
    ret -99
  end
  b = static MDQ
  b.u64[0] = op
  b.u64[1] = a1
  b.u64[2] = a2
  b.u64[3] = 0
  b.u64[4] = 0
  m = slice b 0 40
  r = syscall 18 l m 1
  if r < 0
    md_unlink()
    ret -99
  end
  a = slice b 64 64
  r = syscall 19 l a 1
  if r < 32
    md_unlink()
    ret -99
  end
  ret b.u64[8]
endfn

fn md_dev_open rate:i64 ch:i64 -> i64
  ret md_rq(6, rate, ch)
endfn

fn md_dev_state -> i64
  r = md_rq(7, 0, 0)
  if r < 0
    ret -1
  end
  b = static MDQ
  md_set(MD_DTAKEN, r)
  md_set(MD_DHEARD, b.u64[9])
  md_set(MD_DROOM, b.u64[10])
  ret 0
endfn

fn md_dev_set what:i64 v:i64 -> i64
  ret md_rq(8, what, v)
endfn

fn md_dev_send m:buf -> i64
  l = md_link()
  if l < 0
    ret -1
  end
  r = syscall 18 l m 1
  ret r
endfn

fn md_rec_open ch:i64 -> i64
  ch = clamp(ch, 1, 2)
  r = md_rq(10, ch, 0)
  if r == -99
    ret -19
  end
  if r != 0
    ret r
  end
  md_set(MD_RCH, ch)
  b = static MDQ
  ret b.u64[9]
endfn

fn md_rec_take dst:buf most:i64 -> i64
  ch = md_get(MD_RCH)
  n = md_rq(11, imin(most, 434 * (3 - ch)), 0)
  if n <= 0
    ret 0
  end
  l = md_link()
  b = static MDQ
  got = 0
  loop
    if got >= n
      break
    end
    m = slice b 128 256
    r = syscall 19 l m 1
    if r < 8
      md_unlink()
      break
    end
    if b.u64[16] != 9
      md_unlink()
      break
    end
    k = (r - 8) / 2
    if (got * ch + k) * 2 > len(dst)
      md_unlink()
      break
    end
    for i 0 k
      dst.u16[got * ch + i] = b.u16[68 + i]
    end
    got += k / ch
  end
  ret got
endfn

fn md_rec_close
  r = md_rq(12, 0, 0)
endfn

; the picture goes to the desktop row by row (the right px), and the desktop paints it where the drawing list says
fn md_pic_send w:i64 h:i64
  src = static MVPIX
  w = clamp(w, 1, 640)
  h = clamp(h, 1, 480)
  n = w * 4
  for y 0 h
    o = y * 2560
    s = slice src o n
    r = d_pic_put(o, s)
  end
endfn

fn md_pic_draw ox:i64 oy:i64 z:i64 w:i64 h:i64
  pl_put(17 | (z << 32), ox, oy, ((w * z / 100) << 16) | (h * z / 100), (w << 16) | h)
endfn

fn md_pic_lost -> i64
  if env(145) == 0
    ret 1
  end
  ret 0
endfn
