; media/cover.p: the picture of a film or an album out of its file: a picture file of its own, or a piece in the middle of a song's or a
; film's file. Compact P-Type. In a program media/medprog.p has cov_src, which reads just that piece; here, inside the desktop, the files
; lie in memory as they are.
;   cov_open(file, off, n)      work out the picture of n bytes at off; 0: it waits in the decoder (cov_fill), else it cannot be shown
;   cov_fill(scr, slot, w, h)   it fills the slot of w x h: as large as needed to cover it, the middle of what is too much. 1 when it did
fn cov_src ino:i64 off:i64 n:i64 -> i64
  ret vget(ino, V_OFF) + off
endfn

fn cov_open ino:i64 off:i64 n:i64 -> i64
  if n < 64
    ret 1
  end
  if n > 8388608
    ret 2
  end
  if vfs_big(ino) != 0
    ; only the image has such files, and there this runs as a program
    if off != 0
      ret 1
    end
  end
  base = cov_src(ino, off, n)
  if base < 0
    ret 1
  end
  ret pic_decode(base, n)
endfn

; the slot the picture is worked out in, IMW x IMH: `have` when there is one already. 0 is the Image Viewer's place at the front of the
; sheet, which is free here while the Viewer is closed; a program has a sheet of its own and always takes that (media/medprog.p)
fn cov_scr win:i64 have:i64 -> i64
  if wm_find(A_IMG) == 0
    ret 0
  end
  if have != 0
    ret have
  end
  sl = pix_new(win, IMW, IMH)
  if sl == 0
    ret 0 - 1
  end
  ret sl
endfn

; scr: the slot of cov_scr
fn cov_fill scr:i64 sl:i64 w:i64 h:i64 -> i64
  if pix_take(scr) == 0
    ret 0
  end
  pw = pic_get(PC_OW)
  ph = pic_get(PC_OH)
  if pw * ph == 0
    ret 0
  end
  im = static VIMG
  src = pix_at(scr)
  dst = pix_at(sl)
  ; 1024ths of a pixel of the picture to one of the slot
  k = imin(pw * 1024 / w, ph * 1024 / h)
  ox = (pw * 1024 - w * k) / 2
  oy = (ph * 1024 - h * k) / 2
  for y 0 h
    v = oy + y * k + k / 2 - 512
    v = clamp(v, 0, (ph - 1) * 1024)
    a = v >> 10
    fy = (v & 1023) >> 2
    b = imin(a + 1, ph - 1)
    ra = src + a * PIX_W
    rb = src + b * PIX_W
    o = dst + y * PIX_W
    for x 0 w
      u = clamp(ox + x * k + k / 2 - 512, 0, (pw - 1) * 1024)
      c = u >> 10
      d = imin(c + 1, pw - 1)
      fx = (u & 1023) >> 2
      if k > 1536
        ; made much smaller: the mean of four
        t = ((im.u32[ra + c] >> 2) & 0x3f3f3f) + ((im.u32[ra + d] >> 2) & 0x3f3f3f) + ((im.u32[rb + c] >> 2) & 0x3f3f3f) + ((im.u32[rb + d] >> 2) & 0x3f3f3f)
        im.u32[o + x] = t
      else
        im.u32[o + x] = cov_mix(cov_mix(im.u32[ra + c], im.u32[ra + d], fx), cov_mix(im.u32[rb + c], im.u32[rb + d], fx), fy)
      end
    end
  end
  pix_touch(sl, 0, h)
  ret 1
endfn

fn cov_mix a:i64 b:i64 k:i64 -> i64
  j = 256 - k
  x = (((a & 0xff00ff) * j + (b & 0xff00ff) * k) >> 8) & 0xff00ff
  y = (((a & 0xff00) * j + (b & 0xff00) * k) >> 8) & 0xff00
  ret x | y
endfn

; the words of a film lie in a file beside it, and are read by media/subs.p a piece at a time
fn sb_pull off:i64 n:i64 -> i64
  d = static SBIN
  s = slice d 0 n
  ret afs_read(ml_get(ML_INO), off, s, n)
endfn
