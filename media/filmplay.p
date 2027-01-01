; media/filmplay.p: a film that plays in a window: its sound, its pictures, its clock. Video (pkg/video) and the shell of films and music
; (pkg/modemedia) show it each in their own way. The decoder is media/film.p; sound and bytes go through media/play.p. Compact P-Type.
;   flm_play(win, file)        open and play; 0: it cannot be (FLM_ERR is 1 then)       flm_turn(win)    once a turn of the program
;   flm_draw(win, x, y, w, h)  the picture, in every drawing of the window              flm_toggle(win)  on or off
;   flm_seek(win, ms)          go there            flm_vol(win, v)   how loud           flm_close(win)   the end of it, also when the window goes
; The window's cells 0 to 49 that are named here belong to it; the others of these fifty are free.
const FLM_ST 0       ; 0 the list, 1 playing, 2 paused, 3 the film has ended
const FLM_INO 1      ; the film, + 1
const FLM_VOL 6
const FLM_SND 7      ; 1: the sound is the clock; 0: silent, or the sound has ended, and the ticks are
const FLM_RATE 8
const FLM_HAVE 9     ; frames of sound decoded and not written yet, and where they start
const FLM_OFF 10
const FLM_AEOF 11
const FLM_VEOF 12
const FLM_READY 13   ; 1: a picture is worked out and waits for its time
const FLM_DUE 14     ; when it is due, in ms
const FLM_POS 15     ; where the film is, in ms
const FLM_MS 16      ; how long it is, 0 unknown
const FLM_PW 17      ; the picture as it is handed to the desktop, and the percent it is painted at
const FLM_PH 18
const FLM_Z 19
const FLM_CT0 20     ; the clock of a silent film: the tick it runs from and the ms before that
const FLM_CACC 21
const FLM_ERR 22
const FLM_SHOWN 27   ; pictures shown since the film was opened
const FLM_PIC 28     ; 1: a picture of this film is with the desktop
const FLM_LIVE 29    ; 1: the sound service has the sound
const FLM_FORCE 30   ; 1: show the next picture at once, whatever the clock says
const FLM_W 31       ; the film's own size
const FLM_H 32
const FLM_ABASE 33   ; when the first sound since the start or the last jump sounds, in ms
const FLM_HASSND 35  ; the film has sound
const FLM_DROP 36    ; pictures left out because they came too late
const FLM_T10 38     ; the place and the length in tenths of a second
const FLM_MS10 39
const FLM_PULLS 40    ; how often the file was read from, when the film was open and now
const FLM_PULLS2 41
const FLM_SLOT 42     ; the film's place in the desktop's sheet of pictures (pix_new), 0 none
const FLM_SLW 43      ; and its size
const FLM_SLH 44
const FLM_DET 45      ; how often the picture's size is halved before it goes to the desktop: 0, or 1 or 2 on a machine too slow
const FLM_BAD 46      ; turns in a row in which pictures were left out, and turns in a row without
const FLM_GOOD 47
const FLM_OLD 48      ; the place the film had before its size changed: given back once a drawing has gone out since (FLM_OLDD), so that none names it any more
const FLM_OLDD 49     ; drawings since then

; where the film is, in ms
fn flm_clock win:i64 -> i64
  if as_get(win, FLM_SND) != 0
    ret as_get(win, FLM_ABASE) + md_out_heard() * 1000 / as_get(win, FLM_RATE)
  end
  t = as_get(win, FLM_CACC)
  if as_get(win, FLM_ST) == 1
    t += (gget(G_TICK) - as_get(win, FLM_CT0)) * 1000 / 30
  end
  ret t
endfn

; the clock of a silent film starts at ms
fn flm_clock_set win:i64 ms:i64
  as_set(win, FLM_CACC, ms)
  as_set(win, FLM_CT0, gget(G_TICK))
endfn

; open the film; 1 when it plays
fn flm_play win:i64 ino:i64 -> i64
  md_out_close()
  md_src(win, ino, 1)
  md_set(MD_PULLS, 0)
  as_set(win, FLM_PIC, 0)
  as_set(win, FLM_ERR, 0)
  film_fast(0)
  if film_open(md_size()) == 0
    md_src(win, ino, 0)
    as_set(win, FLM_ST, 0)
    as_set(win, FLM_INO, 0)
    as_set(win, FLM_ERR, 1)
    ret 0
  end
  as_set(win, FLM_INO, ino + 1)
  as_set(win, FLM_PULLS, md_get(MD_PULLS))
  as_set(win, FLM_W, mv_get(MV_W))
  as_set(win, FLM_H, mv_get(MV_H))
  as_set(win, FLM_MS, mv_get(MV_MS))
  snd = 0
  if mv_get(MV_SND) != 0
    snd = 1
  end
  as_set(win, FLM_HASSND, snd)
  as_set(win, FLM_SND, snd)
  as_set(win, FLM_LIVE, 0)
  as_set(win, FLM_RATE, 1)
  if snd != 0
    as_set(win, FLM_RATE, imax(sn_get(SN_RATE), 1))
    md_out_vol(as_get(win, FLM_VOL))
    as_set(win, FLM_LIVE, md_out_open(sn_get(SN_RATE), sn_get(SN_CHN)))
    as_set(win, FLM_ABASE, mv_get(MV_AT0))
  end
  flm_clock_set(win, 0)
  as_set(win, FLM_HAVE, 0)
  as_set(win, FLM_OFF, 0)
  as_set(win, FLM_AEOF, 0)
  as_set(win, FLM_VEOF, 0)
  as_set(win, FLM_READY, 0)
  as_set(win, FLM_POS, 0)
  as_set(win, FLM_SHOWN, 0)
  as_set(win, FLM_DROP, 0)
  as_set(win, FLM_DET, 0)
  as_set(win, FLM_BAD, 0)
  as_set(win, FLM_GOOD, 0)
  ; until the window has been drawn and says how much room there is: as large as the desktop's store
  as_set(win, FLM_PW, 0)
  flm_fit(win, 640, 480)
  as_set(win, FLM_FORCE, 1)
  as_set(win, FLM_ST, 1)
  ret 1
endfn

; go on from about ms
fn flm_seek win:i64 ms:i64
  st = as_get(win, FLM_ST)
  if st == 0
    ret
  end
  if md_mine(win) == 0
    ret
  end
  tot = as_get(win, FLM_MS)
  if tot != 0
    ms = imin(ms, tot)
  end
  ms = imax(ms, 0)
  t = film_seek(ms)
  as_set(win, FLM_VEOF, 0)
  as_set(win, FLM_READY, 0)
  if t < 0
    as_set(win, FLM_VEOF, 1)
    t = ms
  else
    as_set(win, FLM_READY, 1)
    as_set(win, FLM_DUE, t)
    as_set(win, FLM_FORCE, 1)
  end
  as_set(win, FLM_HAVE, 0)
  as_set(win, FLM_OFF, 0)
  as_set(win, FLM_AEOF, 0)
  if as_get(win, FLM_HASSND) != 0
    md_out_flush()
    as_set(win, FLM_SND, 1)
    as_set(win, FLM_ABASE, mv_get(MV_AT0))
  end
  if st == 3
    ; from the end: play again from there
    st = 1
    as_set(win, FLM_ST, 1)
    md_out_pause(0)
  end
  flm_clock_set(win, t)
  as_set(win, FLM_POS, t)
endfn

; decode as much sound as the stream takes now
fn flm_feed win:i64
  pcm = static SNPCM
  room = md_out_room()
  have = as_get(win, FLM_HAVE)
  off = as_get(win, FLM_OFF)
  for turn 0 64
    if room <= 0
      break
    end
    if have == 0
      if as_get(win, FLM_AEOF) != 0
        break
      end
      have = film_snd_next()
      off = 0
      if have <= 0
        have = 0
        as_set(win, FLM_AEOF, 1)
        break
      end
    end
    k = imin(have, room)
    md_out_write(pcm, off, k)
    off += k
    have -= k
    room -= k
  end
  as_set(win, FLM_HAVE, have)
  as_set(win, FLM_OFF, off)
endfn

; the size the picture is handed over at, for a place of aw x ah dots. The film's own size when that fits the place: the desktop
; makes it larger as it paints (FLM_Z percent), and the fewer dots go over, the less a program asks of the desktop for each
; picture. A film larger than the place, or than 640 x 480, is made smaller here
fn flm_fit win:i64 aw:i64 ah:i64
  dw = imax(mv_get(MV_DW), 1)
  dh = imax(mv_get(MV_DH), 1)
  fw = aw
  fh = aw * dh / dw
  if fh > ah
    fh = ah
    fw = ah * dw / dh
  end
  fw = imax(fw, 16)
  fh = imax(fh, 16)
  pw = fw
  ph = fh
  if dw < fw
    pw = dw
    ph = dh
  end
  if pw > 640
    ph = ph * 640 / pw
    pw = 640
  end
  if ph > 480
    pw = pw * 480 / ph
    ph = 480
  end
  det = as_get(win, FLM_DET)
  pw = pw >> det
  ph = ph >> det
  ; the desktop paints a picture at up to eight times its size
  if pw * 8 < fw
    ph = imax(ph, 1) * ((fw + 7) / 8) / imax(pw, 1)
    pw = (fw + 7) / 8
  end
  if ph * 8 < fh
    pw = imax(pw, 1) * ((fh + 7) / 8) / imax(ph, 1)
    ph = (fh + 7) / 8
  end
  pw = clamp(pw, 16, 640)
  ph = clamp(ph, 12, 480)
  z = clamp(fw * 100 / pw, 1, 800)
  if as_get(win, FLM_FORCE) == 0
    if pw != as_get(win, FLM_PW)
      as_set(win, FLM_FORCE, 2)
    end
    if ph != as_get(win, FLM_PH)
      as_set(win, FLM_FORCE, 2)
    end
  end
  as_set(win, FLM_PW, pw)
  as_set(win, FLM_PH, ph)
  as_set(win, FLM_Z, z)
endfn

; give the film's places in the desktop's sheet back
fn flm_unslot win:i64
  sl = as_get(win, FLM_SLOT)
  if sl != 0
    pix_free(sl)
  end
  sl = as_get(win, FLM_OLD)
  if sl != 0
    pix_free(sl)
  end
  as_set(win, FLM_SLOT, 0)
  as_set(win, FLM_OLD, 0)
  as_set(win, FLM_PIC, 0)
endfn

; the picture the decoder holds goes to the desktop. When its size has changed it goes into a new place, and the window shows
; the old one until the new one is whole
fn flm_show win:i64
  pw = as_get(win, FLM_PW)
  if pw == 0
    ret
  end
  ph = as_get(win, FLM_PH)
  sl = as_get(win, FLM_SLOT)
  fresh = 1
  if sl != 0
    if as_get(win, FLM_SLW) == pw
      if as_get(win, FLM_SLH) == ph
        fresh = 0
      end
    end
  end
  if fresh != 0
    sl = pix_new(win, pw, ph)
    if sl == 0
      flm_unslot(win)
      sl = pix_new(win, pw, ph)
      if sl == 0
        ret
      end
    end
  end
  film_show(pw, ph, 1)
  src = static MVPIX
  im = static VIMG
  base = pix_at(sl)
  for y 0 ph
    o = y * 640
    d = base + y * PIX_W
    for x 0 pw
      im.u32[d + x] = src.u32[o + x]
    end
  end
  ; a picture is many requests to the desktop, and on a slow machine they take longer than the sound that is waiting lasts:
  ; it goes over a few rows at a time, and the sound is fed in between
  rows = imax(4032 / pw, 2)
  feed = 0
  if as_get(win, FLM_ST) == 1
    feed = as_get(win, FLM_SND)
  end
  y = 0
  while y < ph
    y1 = imin(y + rows, ph)
    pix_touch(sl, y, y1)
    y = y1
    if feed != 0
      if y < ph
        md_out_poll()
        flm_feed(win)
      end
    end
  end
  if fresh != 0
    old = as_get(win, FLM_OLD)
    if old != 0
      pix_free(old)
    end
    as_set(win, FLM_OLD, as_get(win, FLM_SLOT))
    as_set(win, FLM_OLDD, 0)
    as_set(win, FLM_SLOT, sl)
    as_set(win, FLM_SLW, pw)
    as_set(win, FLM_SLH, ph)
  end
  as_set(win, FLM_PIC, 1)
endfn

; work out the pictures that are due at clk, and show the last of them
fn flm_pictures win:i64 clk:i64
  fd = imax(mv_get(MV_FPSD), 1)
  fn2 = imax(mv_get(MV_FPSN), 1)
  one = imax(1000 * fd / fn2, 1)
  left = 0
  ; up to thirty pictures a turn are worked out and left out to catch up with the clock: a machine that is slow at showing them
  ; would otherwise fall further and further behind the sound
  for turn 0 30
    if as_get(win, FLM_READY) == 0
      if as_get(win, FLM_VEOF) != 0
        break
      end
      if film_frame() == 0
        as_set(win, FLM_VEOF, 1)
        break
      end
      as_set(win, FLM_READY, 1)
      as_set(win, FLM_DUE, film_due())
    end
    due = as_get(win, FLM_DUE)
    force = as_get(win, FLM_FORCE)
    if force == 1
      ; the first picture after the start or a jump: the clock of a silent film starts with it
      if as_get(win, FLM_SND) == 0
        flm_clock_set(win, due)
        clk = due
      end
    else
      if due > clk
        break
      end
    end
    as_set(win, FLM_READY, 0)
    late = 0
    if due + one <= clk
      if turn < 29
        if force != 1
          late = 1
        end
      end
    end
    if late != 0
      as_set(win, FLM_DROP, as_get(win, FLM_DROP) + 1)
      left += 1
      ; the sound must not run dry while pictures are caught up with
      if left & 1 == 0
        if as_get(win, FLM_SND) != 0
          md_out_poll()
          flm_feed(win)
        end
      end
    else
      as_set(win, FLM_FORCE, 0)
      flm_show(win)
      as_set(win, FLM_SHOWN, as_get(win, FLM_SHOWN) + 1)
      break
    end
  end
  ; a machine that cannot keep up leaves pictures out turn after turn: then they go to the desktop at half the size, and at a
  ; quarter if that is not enough, which is what takes the time. After a long while without a picture left out, back up a step
  ; Working out an H.264 picture takes time too: while the film is behind, those nothing leans on are not worked out at all, and when
  ; that is not enough the edges of the blocks stay rough
  if left >= 3
    film_fast(1 + (as_get(win, FLM_DET) >> 1))
    as_set(win, FLM_GOOD, 0)
    bad = as_get(win, FLM_BAD) + 1
    if bad >= 2
      bad = 0
      if as_get(win, FLM_DET) < 2
        as_set(win, FLM_DET, as_get(win, FLM_DET) + 1)
        as_set(win, FLM_PW, 0)
      end
    end
    as_set(win, FLM_BAD, bad)
  end
  if left == 0
    as_set(win, FLM_BAD, 0)
    good = as_get(win, FLM_GOOD) + 1
    if good == 60
      film_fast(0)
    end
    if good >= 600
      good = 0
      if as_get(win, FLM_DET) > 0
        as_set(win, FLM_DET, as_get(win, FLM_DET) - 1)
        as_set(win, FLM_PW, 0)
      end
    end
    as_set(win, FLM_GOOD, good)
  end
endfn

; on or off; from the end it starts again
fn flm_toggle win:i64
  st = as_get(win, FLM_ST)
  if st == 0
    ret
  end
  if md_mine(win) == 0
    ret
  end
  if st == 3
    flm_seek(win, 0)
    ret
  end
  if st == 1
    as_set(win, FLM_CACC, flm_clock(win))
    md_out_pause(1)
    as_set(win, FLM_ST, 2)
  else
    as_set(win, FLM_CT0, gget(G_TICK))
    md_out_pause(0)
    as_set(win, FLM_ST, 1)
  end
endfn

; once a turn of the program, 30 times a second: the sound goes on, and the picture that is due is shown. 0: no film is open
fn flm_turn win:i64 -> i64
  st = as_get(win, FLM_ST)
  old = as_get(win, FLM_OLD)
  if old != 0
    ; the desktop may still be showing the drawing before the last one
    if as_get(win, FLM_OLDD) >= 3
      pix_free(old)
      as_set(win, FLM_OLD, 0)
    end
  end
  if st == 0
    ret 0
  end
  if md_mine(win) == 0
    as_set(win, FLM_ST, 0)
    as_set(win, FLM_INO, 0)
    flm_unslot(win)
    ret 0
  end
  if as_get(win, FLM_SND) != 0
    md_out_poll()
    if st == 1
      flm_feed(win)
      if as_get(win, FLM_AEOF) != 0
        if md_out_idle() != 0
          ; the sound is over before the pictures are: the ticks are the clock from here
          t = flm_clock(win)
          as_set(win, FLM_SND, 0)
          flm_clock_set(win, t)
        end
      end
    end
  end
  clk = flm_clock(win)
  if st != 3
    as_set(win, FLM_POS, clk)
  end
  as_set(win, FLM_T10, as_get(win, FLM_POS) / 100)
  as_set(win, FLM_PULLS2, md_get(MD_PULLS))
  as_set(win, FLM_MS10, as_get(win, FLM_MS) / 100)
  go = 0
  if st == 1
    go = 1
  end
  if as_get(win, FLM_FORCE) == 1
    go = 1
  end
  if go != 0
    flm_pictures(win, clk)
  end
  if as_get(win, FLM_FORCE) == 2
    ; the window has another size, or another window had the desktop's store: the same picture again
    if as_get(win, FLM_SHOWN) != 0
      as_set(win, FLM_FORCE, 0)
      flm_show(win)
    end
  end
  if st == 1
    if as_get(win, FLM_VEOF) != 0
      if as_get(win, FLM_READY) == 0
        if as_get(win, FLM_SND) == 0
          as_set(win, FLM_ST, 3)
          as_set(win, FLM_CACC, clk)
          md_out_pause(1)
        end
      end
    end
  end
  ret 1
endfn

fn flm_close win:i64
  if md_mine(win) != 0
    md_out_close()
  end
  as_set(win, FLM_ST, 0)
  as_set(win, FLM_INO, 0)
  flm_unslot(win)
endfn

; the picture in the middle of a place of aw x ah dots at ax ay, as large as it fits. Called in every drawing of the window
fn flm_draw win:i64 ax:i64 ay:i64 aw:i64 ah:i64
  flm_fit(win, aw, ah)
  as_set(win, FLM_OLDD, as_get(win, FLM_OLDD) + 1)
  if as_get(win, FLM_PIC) != 0
    ; the slot as it is, which after the window changed its size is the old one for a moment
    pw = as_get(win, FLM_SLW)
    ph = as_get(win, FLM_SLH)
    z = clamp(imin(aw * 100 / pw, ah * 100 / ph), 1, 800)
    w = pw * z / 100
    h = ph * z / 100
    pix_draw(as_get(win, FLM_SLOT), ax + (aw - w) / 2, ay + (ah - h) / 2, (w << 16) | h, 0, z | 131072)
  end
endfn

; how loud, 0 to 100
fn flm_vol win:i64 v:i64
  v = clamp(v, 0, 100)
  as_set(win, FLM_VOL, v)
  md_out_vol(v)
endfn
