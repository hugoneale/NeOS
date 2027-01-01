; pkg/video: Video. One film plays in the window; with none, the films of a folder as a list. The decoder is media/mpg.p, the
; sound and the picture go out through media/play.p. Every name here starts with vid_ or VID_.
; The window's cells:
const VID_ST 0       ; 0 the list, 1 playing, 2 paused, 3 the film has ended
const VID_INO 1      ; the film, + 1
const VID_DIR 2
const VID_N 3        ; films in the folder
const VID_SEL 4
const VID_TOP 5
const VID_VOL 6
const VID_SND 7      ; 1: the sound is the clock; 0: silent, or the sound has ended, and the ticks are
const VID_RATE 8
const VID_HAVE 9     ; frames of sound decoded and not written yet, and where they start
const VID_OFF 10
const VID_AEOF 11
const VID_VEOF 12
const VID_READY 13   ; 1: a picture is worked out and waits for its time
const VID_DUE 14     ; when it is due, in ms
const VID_POS 15     ; where the film is, in ms
const VID_MS 16      ; how long it is, 0 unknown
const VID_PW 17      ; the picture as it is handed to the desktop, and the percent it is painted at
const VID_PH 18
const VID_Z 19
const VID_CT0 20     ; the clock of a silent film: the tick it runs from and the ms before that
const VID_CACC 21
const VID_ERR 22
const VID_SX 23
const VID_SW 24
const VID_VX 25
const VID_VW 26
const VID_SHOWN 27   ; pictures shown since the film was opened
const VID_PIC 28     ; 1: a picture of this film is with the desktop
const VID_LIVE 29    ; 1: the sound service has the sound
const VID_FORCE 30   ; 1: show the next picture at once, whatever the clock says
const VID_W 31       ; the film's own size
const VID_H 32
const VID_ABASE 33   ; when the first sound since the start or the last jump sounds, in ms
const VID_AGE 34
const VID_HASSND 35  ; the film has sound
const VID_DROP 36    ; pictures left out because they came too late
const VID_VIS 37
const VID_T10 38     ; the place and the length in tenths of a second
const VID_MS10 39
const VID_PULLS 40    ; how often the file was read from, when the film was open and now
const VID_PULLS2 41
const VID_SLOT 42     ; the film's place in the desktop's sheet of pictures (pix_new), 0 none
const VID_SLW 43      ; and its size
const VID_SLH 44
const VID_DET 45      ; how often the picture's size is halved before it goes to the desktop: 0, or 1 or 2 on a machine too slow
const VID_BAD 46      ; turns in a row in which pictures were left out, and turns in a row without
const VID_GOOD 47
const VID_OLD 48      ; the place the film had before its size changed: given back once a drawing has gone out since (VID_OLDD), so that none names it any more
const VID_OLDD 49     ; drawings since then
static VID_LIST 2048
static VID_ALL 16384
static VID_B 256

; 1 when the file's name says it is a film this reads: mpg mpeg m1v mpv
fn vid_is ino:i64 -> i64
  if vfs_kind(ino) == VKIND_DIR
    ret 0
  end
  b = static VID_B
  n = vfs_name(ino, b)
  e = 0
  dot = 0
  for i 0 n
    c = b[i]
    if c == 46
      e = 0
      dot = 1
    else
      if c >= 65
        if c <= 90
          c += 32
        end
      end
      e = ((e << 8) | c) & 0xffffffffff
    end
  end
  if dot == 0
    ret 0
  end
  if e == 0x6d7067
    ret 1
  end
  if e == 0x6d706567
    ret 1
  end
  if e == 0x6d3176
    ret 1
  end
  if e == 0x6d7076
    ret 1
  end
  ; mp4, m4v, mov
  if e == 0x6d7034
    ret 1
  end
  if e == 0x6d3476
    ret 1
  end
  if e == 0x6d6f76
    ret 1
  end
  ret 0
endfn

fn vid_scan win:i64
  all = static VID_ALL
  l = static VID_LIST
  n = vfs_list(as_get(win, VID_DIR), all)
  k = 0
  for i 0 n
    ino = all.u64[i]
    if k < 256
      if vid_is(ino) != 0
        l.u64[k] = ino
        k += 1
      end
    end
  end
  as_set(win, VID_N, k)
  as_set(win, VID_SEL, clamp(as_get(win, VID_SEL), 0, imax(k - 1, 0)))
endfn

fn vid_path k:i64 -> i64
  b = static ATB
  n = atext(k)
  s = slice b 0 n
  ret afs_resolve(1, s)
endfn

fn vid_init win:i64
  for k 0 48
    as_set(win, k, 0)
  end
  as_set(win, VID_VOL, 80)
  d = vid_path(AT_VID_PATH)
  if d == 0
    d = vid_path(AT_VID_HOME)
  end
  if d == 0
    d = 1
  end
  as_set(win, VID_DIR, d)
  vid_scan(win)
endfn

; back to the list
fn vid_stop win:i64
  if md_mine(win) != 0
    md_out_close()
  end
  as_set(win, VID_ST, 0)
  as_set(win, VID_INO, 0)
  vid_unslot(win)
  vid_scan(win)
endfn

; where the film is, in ms
fn vid_clock win:i64 -> i64
  if as_get(win, VID_SND) != 0
    ret as_get(win, VID_ABASE) + md_out_heard() * 1000 / as_get(win, VID_RATE)
  end
  t = as_get(win, VID_CACC)
  if as_get(win, VID_ST) == 1
    t += (gget(G_TICK) - as_get(win, VID_CT0)) * 1000 / 30
  end
  ret t
endfn

; the clock of a silent film starts at ms
fn vid_clock_set win:i64 ms:i64
  as_set(win, VID_CACC, ms)
  as_set(win, VID_CT0, gget(G_TICK))
endfn

; open the film; 1 when it plays
fn vid_play win:i64 ino:i64 -> i64
  md_out_close()
  md_src(win, ino, 1)
  md_set(MD_PULLS, 0)
  as_set(win, VID_PIC, 0)
  as_set(win, VID_ERR, 0)
  film_fast(0)
  if film_open(md_size()) == 0
    md_src(win, ino, 0)
    as_set(win, VID_ST, 0)
    as_set(win, VID_INO, 0)
    as_set(win, VID_ERR, 1)
    ret 0
  end
  as_set(win, VID_INO, ino + 1)
  as_set(win, VID_PULLS, md_get(MD_PULLS))
  as_set(win, VID_W, mv_get(MV_W))
  as_set(win, VID_H, mv_get(MV_H))
  as_set(win, VID_MS, mv_get(MV_MS))
  snd = 0
  if mv_get(MV_SND) != 0
    snd = 1
  end
  as_set(win, VID_HASSND, snd)
  as_set(win, VID_SND, snd)
  as_set(win, VID_LIVE, 0)
  as_set(win, VID_RATE, 1)
  if snd != 0
    as_set(win, VID_RATE, imax(sn_get(SN_RATE), 1))
    md_out_vol(as_get(win, VID_VOL))
    as_set(win, VID_LIVE, md_out_open(sn_get(SN_RATE), sn_get(SN_CHN)))
    as_set(win, VID_ABASE, mv_get(MV_AT0))
  end
  vid_clock_set(win, 0)
  as_set(win, VID_HAVE, 0)
  as_set(win, VID_OFF, 0)
  as_set(win, VID_AEOF, 0)
  as_set(win, VID_VEOF, 0)
  as_set(win, VID_READY, 0)
  as_set(win, VID_POS, 0)
  as_set(win, VID_SHOWN, 0)
  as_set(win, VID_DROP, 0)
  as_set(win, VID_DET, 0)
  as_set(win, VID_BAD, 0)
  as_set(win, VID_GOOD, 0)
  ; until the window has been drawn and says how much room there is: as large as the desktop's store
  as_set(win, VID_PW, 0)
  vid_fit(win, 640, 480)
  as_set(win, VID_FORCE, 1)
  as_set(win, VID_ST, 1)
  ret 1
endfn

; go on from about ms
fn vid_seek win:i64 ms:i64
  st = as_get(win, VID_ST)
  if st == 0
    ret
  end
  if md_mine(win) == 0
    ret
  end
  tot = as_get(win, VID_MS)
  if tot != 0
    ms = imin(ms, tot)
  end
  ms = imax(ms, 0)
  t = film_seek(ms)
  as_set(win, VID_VEOF, 0)
  as_set(win, VID_READY, 0)
  if t < 0
    as_set(win, VID_VEOF, 1)
    t = ms
  else
    as_set(win, VID_READY, 1)
    as_set(win, VID_DUE, t)
    as_set(win, VID_FORCE, 1)
  end
  as_set(win, VID_HAVE, 0)
  as_set(win, VID_OFF, 0)
  as_set(win, VID_AEOF, 0)
  if as_get(win, VID_HASSND) != 0
    md_out_flush()
    as_set(win, VID_SND, 1)
    as_set(win, VID_ABASE, mv_get(MV_AT0))
  end
  if st == 3
    ; from the end: play again from there
    st = 1
    as_set(win, VID_ST, 1)
    md_out_pause(0)
  end
  vid_clock_set(win, t)
  as_set(win, VID_POS, t)
endfn

fn vid_toggle win:i64
  st = as_get(win, VID_ST)
  if st == 0
    l = static VID_LIST
    if as_get(win, VID_SEL) < as_get(win, VID_N)
      ok = vid_play(win, l.u64[as_get(win, VID_SEL)])
    end
    ret
  end
  if md_mine(win) == 0
    ret
  end
  if st == 3
    vid_seek(win, 0)
    ret
  end
  if st == 1
    as_set(win, VID_CACC, vid_clock(win))
    md_out_pause(1)
    as_set(win, VID_ST, 2)
  else
    as_set(win, VID_CT0, gget(G_TICK))
    md_out_pause(0)
    as_set(win, VID_ST, 1)
  end
endfn

; decode as much sound as the stream takes now
fn vid_feed win:i64
  pcm = static SNPCM
  room = md_out_room()
  have = as_get(win, VID_HAVE)
  off = as_get(win, VID_OFF)
  for turn 0 64
    if room <= 0
      break
    end
    if have == 0
      if as_get(win, VID_AEOF) != 0
        break
      end
      have = film_snd_next()
      off = 0
      if have <= 0
        have = 0
        as_set(win, VID_AEOF, 1)
        break
      end
    end
    k = imin(have, room)
    md_out_write(pcm, off, k)
    off += k
    have -= k
    room -= k
  end
  as_set(win, VID_HAVE, have)
  as_set(win, VID_OFF, off)
endfn

; the size the picture is handed over at, for a place of aw x ah dots. The film's own size when that fits the place: the desktop
; makes it larger as it paints (VID_Z percent), and the fewer dots go over, the less a program asks of the desktop for each
; picture. A film larger than the place, or than 640 x 480, is made smaller here
fn vid_fit win:i64 aw:i64 ah:i64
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
  det = as_get(win, VID_DET)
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
  if as_get(win, VID_FORCE) == 0
    if pw != as_get(win, VID_PW)
      as_set(win, VID_FORCE, 2)
    end
    if ph != as_get(win, VID_PH)
      as_set(win, VID_FORCE, 2)
    end
  end
  as_set(win, VID_PW, pw)
  as_set(win, VID_PH, ph)
  as_set(win, VID_Z, z)
endfn

; give the film's places in the desktop's sheet back
fn vid_unslot win:i64
  sl = as_get(win, VID_SLOT)
  if sl != 0
    pix_free(sl)
  end
  sl = as_get(win, VID_OLD)
  if sl != 0
    pix_free(sl)
  end
  as_set(win, VID_SLOT, 0)
  as_set(win, VID_OLD, 0)
  as_set(win, VID_PIC, 0)
endfn

; the picture the decoder holds goes to the desktop. When its size has changed it goes into a new place, and the window shows
; the old one until the new one is whole
fn vid_show win:i64
  pw = as_get(win, VID_PW)
  if pw == 0
    ret
  end
  ph = as_get(win, VID_PH)
  sl = as_get(win, VID_SLOT)
  fresh = 1
  if sl != 0
    if as_get(win, VID_SLW) == pw
      if as_get(win, VID_SLH) == ph
        fresh = 0
      end
    end
  end
  if fresh != 0
    sl = pix_new(win, pw, ph)
    if sl == 0
      vid_unslot(win)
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
  if as_get(win, VID_ST) == 1
    feed = as_get(win, VID_SND)
  end
  y = 0
  while y < ph
    y1 = imin(y + rows, ph)
    pix_touch(sl, y, y1)
    y = y1
    if feed != 0
      if y < ph
        md_out_poll()
        vid_feed(win)
      end
    end
  end
  if fresh != 0
    old = as_get(win, VID_OLD)
    if old != 0
      pix_free(old)
    end
    as_set(win, VID_OLD, as_get(win, VID_SLOT))
    as_set(win, VID_OLDD, 0)
    as_set(win, VID_SLOT, sl)
    as_set(win, VID_SLW, pw)
    as_set(win, VID_SLH, ph)
  end
  as_set(win, VID_PIC, 1)
endfn

; work out the pictures that are due at clk, and show the last of them
fn vid_pictures win:i64 clk:i64
  fd = imax(mv_get(MV_FPSD), 1)
  fn2 = imax(mv_get(MV_FPSN), 1)
  one = imax(1000 * fd / fn2, 1)
  left = 0
  ; up to thirty pictures a turn are worked out and left out to catch up with the clock: a machine that is slow at showing them
  ; would otherwise fall further and further behind the sound
  for turn 0 30
    if as_get(win, VID_READY) == 0
      if as_get(win, VID_VEOF) != 0
        break
      end
      if film_frame() == 0
        as_set(win, VID_VEOF, 1)
        break
      end
      as_set(win, VID_READY, 1)
      as_set(win, VID_DUE, film_due())
    end
    due = as_get(win, VID_DUE)
    force = as_get(win, VID_FORCE)
    if force == 1
      ; the first picture after the start or a jump: the clock of a silent film starts with it
      if as_get(win, VID_SND) == 0
        vid_clock_set(win, due)
        clk = due
      end
    else
      if due > clk
        break
      end
    end
    as_set(win, VID_READY, 0)
    late = 0
    if due + one <= clk
      if turn < 29
        if force != 1
          late = 1
        end
      end
    end
    if late != 0
      as_set(win, VID_DROP, as_get(win, VID_DROP) + 1)
      left += 1
      ; the sound must not run dry while pictures are caught up with
      if left & 1 == 0
        if as_get(win, VID_SND) != 0
          md_out_poll()
          vid_feed(win)
        end
      end
    else
      as_set(win, VID_FORCE, 0)
      vid_show(win)
      as_set(win, VID_SHOWN, as_get(win, VID_SHOWN) + 1)
      break
    end
  end
  ; a machine that cannot keep up leaves pictures out turn after turn: then they go to the desktop at half the size, and at a
  ; quarter if that is not enough, which is what takes the time. After a long while without a picture left out, back up a step
  ; Working out an H.264 picture takes time too: while the film is behind, those nothing leans on are not worked out at all, and when
  ; that is not enough the edges of the blocks stay rough
  if left >= 3
    film_fast(1 + (as_get(win, VID_DET) >> 1))
    as_set(win, VID_GOOD, 0)
    bad = as_get(win, VID_BAD) + 1
    if bad >= 2
      bad = 0
      if as_get(win, VID_DET) < 2
        as_set(win, VID_DET, as_get(win, VID_DET) + 1)
        as_set(win, VID_PW, 0)
      end
    end
    as_set(win, VID_BAD, bad)
  end
  if left == 0
    as_set(win, VID_BAD, 0)
    good = as_get(win, VID_GOOD) + 1
    if good == 60
      film_fast(0)
    end
    if good >= 600
      good = 0
      if as_get(win, VID_DET) > 0
        as_set(win, VID_DET, as_get(win, VID_DET) - 1)
        as_set(win, VID_PW, 0)
      end
    end
    as_set(win, VID_GOOD, good)
  end
endfn

fn vid_tick win:i64
  st = as_get(win, VID_ST)
  old = as_get(win, VID_OLD)
  if old != 0
    ; the desktop may still be showing the drawing before the last one
    if as_get(win, VID_OLDD) >= 3
      pix_free(old)
      as_set(win, VID_OLD, 0)
    end
  end
  if st == 0
    age = as_get(win, VID_AGE) + 1
    if age >= 60
      age = 0
      vid_scan(win)
    end
    as_set(win, VID_AGE, age)
    ret
  end
  if md_mine(win) == 0
    as_set(win, VID_ST, 0)
    as_set(win, VID_INO, 0)
    vid_unslot(win)
    ret
  end
  if as_get(win, VID_SND) != 0
    md_out_poll()
    if st == 1
      vid_feed(win)
      if as_get(win, VID_AEOF) != 0
        if md_out_idle() != 0
          ; the sound is over before the pictures are: the ticks are the clock from here
          t = vid_clock(win)
          as_set(win, VID_SND, 0)
          vid_clock_set(win, t)
        end
      end
    end
  end
  clk = vid_clock(win)
  if st != 3
    as_set(win, VID_POS, clk)
  end
  as_set(win, VID_T10, as_get(win, VID_POS) / 100)
  as_set(win, VID_PULLS2, md_get(MD_PULLS))
  as_set(win, VID_MS10, as_get(win, VID_MS) / 100)
  go = 0
  if st == 1
    go = 1
  end
  if as_get(win, VID_FORCE) == 1
    go = 1
  end
  if go != 0
    vid_pictures(win, clk)
  end
  if as_get(win, VID_FORCE) == 2
    ; the window has another size, or another window had the desktop's store: the same picture again
    if as_get(win, VID_SHOWN) != 0
      as_set(win, VID_FORCE, 0)
      vid_show(win)
    end
  end
  if st == 1
    if as_get(win, VID_VEOF) != 0
      if as_get(win, VID_READY) == 0
        if as_get(win, VID_SND) == 0
          as_set(win, VID_ST, 3)
          as_set(win, VID_CACC, clk)
          md_out_pause(1)
        end
      end
    end
  end
endfn

fn vid_leave win:i64
  vid_unslot(win)
  if md_mine(win) != 0
    md_out_close()
  end
endfn

fn vid_open win:i64 ino:i64
  if vfs_kind(ino) == VKIND_DIR
    vid_stop(win)
    as_set(win, VID_DIR, ino)
    vid_scan(win)
    ret
  end
  as_set(win, VID_DIR, vfs_parent(ino))
  vid_scan(win)
  l = static VID_LIST
  n = as_get(win, VID_N)
  for i 0 n
    if l.u64[i] == ino
      as_set(win, VID_SEL, i)
    end
  end
  ok = vid_play(win, ino)
endfn

; ---------------------------------------------------------------- drawing
; ms as 3:07 into VID_B from off; where it ends
fn vid_time off:i64 ms:i64 -> i64
  b = static VID_B
  s = ms / 1000
  n = uw_itoa(b, off, s / 60)
  b[n] = 58
  b[n + 1] = 48 + s % 60 / 10
  b[n + 2] = 48 + s % 10
  ret n + 3
endfn

fn vid_name ino:i64 -> i64
  b = static VID_B
  n = vfs_name(ino, b)
  m = n
  for i 1 n
    if b[i] == 46
      m = i
    end
  end
  ret m
endfn

fn vid_ibtn id:i64 x:i64 y:i64 g:i64 hot:i64
  btn_box(x, y, 46, 36, hot)
  col = th_ink()
  if hot != 0
    col = 0xffffff
  end
  ic(g, x + 14, y + 9, 18, col)
  hit(id, x, y, 46, 36)
endfn

fn vid_draw_list win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  b = static VID_B
  l = static VID_LIST
  bx = x + 24
  bw = w - 48
  yy = y + TITLEH + 16
  tile(61, bx, yy, 56, PU_VIOLET)
  n = as_get(win, VID_N)
  if as_get(win, VID_ERR) != 0
    b2 = static ATB
    m = atext(AT_VID_BAD)
    s = slice b2 0 m
    dtf(F_SMALL, bx + 72, yy + 36, s, fit(bw - 72, th_acc_text()))
  end
  if n == 0
    dk(F_H2, bx + 72, yy + 2, AT_VID_EMPTY, ink)
    if as_get(win, VID_ERR) == 0
      b2 = static ATB
      m = atext(AT_VID_EMPTY2)
      s = slice b2 0 m
      dtf(F_SMALL, bx + 72, yy + 36, s, fit(bw - 72, mut))
    end
    ret
  end
  fx = bx + 72
  fx += dk(F_H2, fx, yy + 2, AT_VID_FILMS, ink) + 8
  m = vfs_path(as_get(win, VID_DIR), b)
  s = slice b 0 m
  dtf(F_H2, fx, yy + 2, s, fit(bx + bw - fx, ink))
  ry = yy + 76
  vis = clamp((y + h - 44 - ry) / 34, 1, 40)
  as_set(win, VID_VIS, vis)
  top = uw_scroll_to(as_get(win, VID_TOP), as_get(win, VID_SEL), vis, n)
  as_set(win, VID_TOP, top)
  for i 0 vis
    k = top + i
    if k < n
      row = ry + i * 34
      sel = 0
      if k == as_get(win, VID_SEL)
        sel = 1
      end
      row_bg(bx, row, bw, 32, sel)
      ic(42, bx + 12, row + 8, 16, mut)
      m = vid_name(l.u64[k])
      s = slice b 0 m
      dtf(F_BODY, bx + 44, row + 5, s, fit(bw - 60, ink))
      hit(100 + i, bx, row, bw, 32)
    end
  end
  dk(F_SMALL, bx, y + h - 30, AT_VID_KEYS, mut)
endfn

fn vid_draw win:i64 x:i64 y:i64 w:i64 h:i64
  st = as_get(win, VID_ST)
  mine = md_mine(win)
  if st == 0
    mine = 0
  end
  if mine == 0
    vid_draw_list(win, x, y, w, h)
    ret
  end
  ink = th_ink()
  mut = th_muted()
  b = static VID_B
  ; ---- the picture, on black, above the controls
  ax = x + 1
  ay = y + TITLEH
  aw = w - 2
  ah = h - TITLEH - 92
  rrect(ax, ay, aw, ah, pk(0, 0x000000, 256))
  vid_fit(win, aw, ah)
  as_set(win, VID_OLDD, as_get(win, VID_OLDD) + 1)
  if as_get(win, VID_PIC) != 0
    ; the slot as it is, which after the window changed its size is the old one for a moment
    pw = as_get(win, VID_SLW)
    ph = as_get(win, VID_SLH)
    z = clamp(imin(aw * 100 / pw, ah * 100 / ph), 1, 800)
    bw2 = pw * z / 100
    bh2 = ph * z / 100
    pix_draw(as_get(win, VID_SLOT), ax + (aw - bw2) / 2, ay + (ah - bh2) / 2, (bw2 << 16) | bh2, 0, z)
  end
  hit(2, ax, ay, aw, ah)
  ; ---- where in the film
  bx = x + 20
  bw = w - 40
  sy = y + h - 84
  pos = as_get(win, VID_POS)
  tot = as_get(win, VID_MS)
  n = vid_time(0, pos)
  s = slice b 0 n
  dt(F_SMALL, bx, sy + 3, s, mut)
  if tot != 0
    n = vid_time(0, tot)
    s = slice b 0 n
    dsr(F_SMALL, bx + bw, sy + 3, s, mut)
  end
  sx = bx + 52
  sw = bw - 104
  as_set(win, VID_SX, sx)
  as_set(win, VID_SW, sw)
  v = 0
  if tot != 0
    v = clamp(pos * 100 / tot, 0, 100)
  end
  slider(10, sx, sy, sw, v)
  ; ---- the buttons, the film's name, how loud
  by = y + h - 48
  g = 42
  if st == 1
    g = 41
  end
  vid_ibtn(1, bx, by, g, 1)
  btn(3, bx + 56, by, 104, AT_VID_LIST)
  vw = 130
  vx = bx + bw - vw - 8
  as_set(win, VID_VX, vx)
  as_set(win, VID_VW, vw)
  if as_get(win, VID_HASSND) != 0
    ic(11, vx - 36, by + 8, 20, mut)
    slider(11, vx, by + 6, vw, as_get(win, VID_VOL))
  end
  n = vid_name(as_get(win, VID_INO) - 1)
  s = slice b 0 n
  tw = vx - 60 - (bx + 176)
  if as_get(win, VID_HASSND) != 0
    if as_get(win, VID_LIVE) == 0
      b2 = static ATB
      n = atext(AT_VID_SILENT)
      s = slice b2 0 n
    end
  end
  dtf(F_BODY, bx + 176, by + 7, s, fit(tw, ink))
endfn

fn vid_click win:i64 hit:i64 x:i64 y:i64
  st = as_get(win, VID_ST)
  if st == 0
    if hit >= 100
      if hit < 140
        k = as_get(win, VID_TOP) + hit - 100
        if k < as_get(win, VID_N)
          l = static VID_LIST
          as_set(win, VID_SEL, k)
          ok = vid_play(win, l.u64[k])
        end
      end
    end
    ret
  end
  if hit == 1
    vid_toggle(win)
  end
  if hit == 2
    vid_toggle(win)
  end
  if hit == 3
    vid_stop(win)
  end
  if hit == 10
    v = slider_val(as_get(win, VID_SX), as_get(win, VID_SW), x)
    vid_seek(win, as_get(win, VID_MS) * v / 100)
  end
  if hit == 11
    v = slider_val(as_get(win, VID_VX), as_get(win, VID_VW), x)
    as_set(win, VID_VOL, v)
    md_out_vol(v)
  end
endfn

fn vid_vol win:i64 d:i64
  v = clamp(as_get(win, VID_VOL) + d, 0, 100)
  as_set(win, VID_VOL, v)
  md_out_vol(v)
endfn

; Space plays and pauses; left and right jump five seconds; Esc goes back to the list; + and - change how loud.
; In the list: up and down, Enter plays
fn vid_key win:i64 c:i64 mods:i64
  st = as_get(win, VID_ST)
  if c == 32
    vid_toggle(win)
  end
  if st == 0
    if c == 13
      vid_toggle(win)
    end
    if c == 202
      as_set(win, VID_SEL, imax(as_get(win, VID_SEL) - 1, 0))
    end
    if c == 203
      as_set(win, VID_SEL, clamp(as_get(win, VID_SEL) + 1, 0, imax(as_get(win, VID_N) - 1, 0)))
    end
    ret
  end
  if c == 27
    vid_stop(win)
  end
  if c == 200
    vid_seek(win, as_get(win, VID_POS) - 5000)
  end
  if c == 201
    vid_seek(win, as_get(win, VID_POS) + 5000)
  end
  if c == 43
    vid_vol(win, 5)
  end
  if c == 61
    vid_vol(win, 5)
  end
  if c == 45
    vid_vol(win, 0 - 5)
  end
endfn
