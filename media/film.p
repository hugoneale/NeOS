; media/film.p: a film of any kind this system reads, for the film player: MPEG-1 (media/mpg.p) or H.264 in an MP4 file (media/mp4.p,
; media/h264.p). The program that uses it brings mpg_pull and snd_pull (media/mpg.p, media/snd.p); while mv_get(MV_DIRECT) is 1 snd_pull
; must bring the file's own bytes, since the sound's blocks lie in an MP4 file as they are.
;   k = film_open size       0 no film, else FK_MPG or FK_MP4; then mv_get of MV_W, MV_H, MV_DW, MV_DH, MV_FPSN, MV_FPSD, MV_MS, MV_SND as
;                            media/mpg.p says
;   r = film_frame           1: the next picture is ready, due at film_due() ms; 0: the end
;   n = film_snd_next        the next n frames of its sound wait in SNPCM; 0 at the end. MV_AT0 says when the first of them sounds
;   film_show ow oh smooth   the picture that is ready into MVPIX, ow x oh dots, as mpg_show
;   t = film_seek ms         as mpg_seek
;   film_fast how            1: pictures nothing leans on may be left out, 2: and their edges stay rough (a machine that is too slow); 0: all
const FK_KIND 0
const FK_MPG 1
const FK_MP4 2
const FK_DUE 1
static FKS 64

fn fk_get i:i64 -> i64
  s = static FKS
  ret s.u64[i]
endfn

fn fk_set i:i64 v:i64
  s = static FKS
  s.u64[i] = v
endfn

fn film_open size:i64 -> i64
  fk_set(FK_KIND, 0)
  mv_set(MV_SIZE, size)
  mv_set(MV_WLEN, 0)
  mv_set(MV_WLEN + 1, 0)
  k = (mv_u8(0, 4) << 24) | (mv_u8(0, 5) << 16) | (mv_u8(0, 6) << 8) | mv_u8(0, 7)
  m = 0
  if k == 0x66747970
    m = 1
  end
  if k == 0x6d6f6f76
    m = 1
  end
  if k == 0x6d646174
    m = 1
  end
  if k == 0x77696465
    m = 1
  end
  if k == 0x66726565
    m = 1
  end
  mv_set(MV_DIRECT, 0)
  if m == 0
    if mpg_open(size) != 0
      fk_set(FK_KIND, FK_MPG)
      ret FK_MPG
    end
    ret 0
  end
  for i 0 128
    mv_set(i, 0)
  end
  mv_set(MV_SIZE, size)
  mv_set(MV_DIRECT, 1)
  fk_set(FK_KIND, FK_MP4)
  ; what snd_open does (media/snd.p), for this one kind of sound: a film's program need not carry the others
  snd_begin(size)
  snd = 0
  if mp4_open(size) != 0
    if m4a_open() != 0
      snd = SK_M4A
    end
  end
  sn_set(SN_KIND, snd)
  if m4_get(0, M4K_HAVE) == 0
    fk_set(FK_KIND, 0)
    ret 0
  end
  if h2_open() == 0
    fk_set(FK_KIND, 0)
    ret 0
  end
  sp = h2_g(HK_SEL)
  w = h2_g(HK_LW) - h2_sg(sp, SP_CL) - h2_sg(sp, SP_CR)
  h = h2_g(HK_MH) * 16 - h2_sg(sp, SP_CT) - h2_sg(sp, SP_CB)
  mv_set(MV_W, w)
  mv_set(MV_H, h)
  mv_set(MV_LW, h2_g(HK_LW))
  mv_set(MV_LH, h2_g(HK_MH) * 16)
  dw = w
  dh = h
  a = h2_sg(sp, SP_SARW)
  b = h2_sg(sp, SP_SARH)
  if a * b != 0
    if a > b
      dw = clamp(w * a / b, 1, 8192)
    else
      dh = clamp(h * b / a, 1, 8192)
    end
  end
  mv_set(MV_DW, dw)
  mv_set(MV_DH, dh)
  ts = m4_get(0, M4K_TS)
  n = m4_get(0, M4K_N)
  tot = imax(m4_get(0, M4K_TOTAL), 1)
  mv_set(MV_MS, tot * 1000 / ts)
  ; pictures a second, times 1000
  mv_set(MV_FPSN, clamp(n * ts * 1000 / tot, 1, 1000000))
  mv_set(MV_FPSD, 1000)
  mv_set(MV_SND, snd)
  mv_set(MV_AT0, 0)
  ret FK_MP4
endfn

fn film_frame -> i64
  if fk_get(FK_KIND) == FK_MPG
    r = mpg_frame()
    if r != 0
      fk_set(FK_DUE, mv_get(MV_T0) + (mv_get(MV_NUM) - 1) * 1000 * mv_get(MV_FPSD) / imax(mv_get(MV_FPSN), 1))
    end
    ret r
  end
  r = h2_frame()
  fk_set(FK_DUE, imax(h2_g(HK_DUE), 0))
  ret r
endfn

fn film_due -> i64
  ret fk_get(FK_DUE)
endfn

fn film_snd_next -> i64
  if fk_get(FK_KIND) == FK_MPG
    ret mpg_snd_next()
  end
  if mv_get(MV_SND) == 0
    ret 0
  end
  ret m4a_next()
endfn

fn film_seek ms:i64 -> i64
  if fk_get(FK_KIND) == FK_MPG
    t = mpg_seek(ms)
    fk_set(FK_DUE, t)
    ret t
  end
  t = h2_seek(ms)
  if t < 0
    ret t
  end
  t = imax(t, 0)
  fk_set(FK_DUE, t)
  if mv_get(MV_SND) != 0
    r = imax(sn_get(SN_RATE), 1)
    a = m4a_seek(imin(t * r / 1000, sn_get(SN_TOTAL)))
    mv_set(MV_AT0, a * 1000 / r)
  end
  ret t
endfn

fn film_fast how:i64
  h2_set(HK_FAST, how)
endfn

fn film_show ow:i64 oh:i64 smooth:i64
  if fk_get(FK_KIND) == FK_MPG
    mpg_show(ow, oh, smooth)
    ret
  end
  if h2_g(HK_SHOWN) == 0
    ; no picture at all, after a jump that found none: black, not what was left from before
    pix = static MVPIX
    for i 0 307200
      pix.u32[i] = 0
    end
    ret
  end
  f = static H2F
  sp = h2_g(HK_SEL)
  a = (h2_g(HK_SHOWN) - 1) * h2_g(HK_FSZ)
  t = h2_sg(sp, SP_CT)
  l = h2_sg(sp, SP_CL)
  lw = h2_g(HK_LW)
  mv_set(MV_FBY, a + t * lw + l)
  mv_set(MV_FBC, a + h2_g(HK_YSZ) + (t >> 1) * (lw >> 1) + (l >> 1))
  mv_set(MV_HAVE, 1)
  mv_show(f, ow, oh, smooth)
endfn
