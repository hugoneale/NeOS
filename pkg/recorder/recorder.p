; pkg/recorder: Recorder. What the microphone or the line input hears goes into memory and, when the recording stops, into a WAV file
; in Music; the recordings are listed and play back. Sound in and out through media/play.p. Every name starts with rec_ or REC_.
; The window's cells:
const REC_ST 0       ; 0 waiting, 1 recording, 2 playing
const REC_RATE 1     ; of the recording being made, as it is kept
const REC_CH 2
const REC_N 3        ; frames kept so far
const REC_DIR 4      ; the folder of the recordings
const REC_CNT 5      ; recordings in it
const REC_SEL 6
const REC_TOP 7
const REC_ERR 8      ; 0 none, 1 no input, 2 another app records, 3 no room, 4 cannot be played, 5 reached its longest
const REC_MODE 9     ; 0 voice (one channel, half the card's rate), 1 music (two channels)
const REC_PEAK 10    ; how loud the last tick was, 0 to 32767
const REC_WPOS 11    ; ticks recorded: where the next bar of the wave goes
const REC_SAVED 12   ; recordings saved since the window opened
const REC_POS 13     ; playing: the frame heard now
const REC_TOTAL 14
const REC_HAVE 15
const REC_OFF 16
const REC_EOF 17
const REC_INO 18     ; the recording that plays, + 1
const REC_ASK 19     ; 1: "Delete it?" is showing
const REC_CARRY 20   ; voice: a sample that waits for its neighbour, + 65536; 0 none
const REC_PRATE 21   ; playing: its rate
const REC_AGE 22
const REC_VIS 23
const REC_DEVRATE 24
; the recording: a WAV file as it will be written, 44 bytes of header and then the sound. 16 MiB: three minutes of voice
const REC_MAX 16777216
static REC_PCM 16777216
; what the sound service hands over in one go
static REC_IN 4096
; how loud each of the last 256 ticks was
static REC_WAVE 2048
static REC_LIST 2048
static REC_ALL 16384
static REC_B 256

; 1 when the file is a WAV by its name
fn rec_is ino:i64 -> i64
  if vfs_kind(ino) == VKIND_DIR
    ret 0
  end
  b = static REC_B
  n = vfs_name(ino, b)
  if n < 5
    ret 0
  end
  if b[n - 4] != 46
    ret 0
  end
  e = ((b[n - 3] | 32) << 16) | ((b[n - 2] | 32) << 8) | (b[n - 1] | 32)
  if e == 0x776176
    ret 1
  end
  ret 0
endfn

fn rec_scan win:i64
  all = static REC_ALL
  l = static REC_LIST
  k = 0
  d = as_get(win, REC_DIR)
  if d != 0
    n = vfs_list(d, all)
    for i 0 n
      ino = all.u64[i]
      if k < 256
        if rec_is(ino) != 0
          l.u64[k] = ino
          k += 1
        end
      end
    end
  end
  as_set(win, REC_CNT, k)
  as_set(win, REC_SEL, clamp(as_get(win, REC_SEL), 0, imax(k - 1, 0)))
endfn

; the folder the recordings go to: Music in the user's own folder; made when it is not there (make 1)
fn rec_dir make:i64 -> i64
  b = static ATB
  n = atext(AT_REC_HOME)
  s = slice b 0 n
  home = afs_resolve(1, s)
  if home == 0
    ret 0
  end
  n = atext(AT_REC_MUSIC)
  s = slice b 0 n
  d = vfs_find(home, s)
  if d == 0
    if make != 0
      d = vfs_make(home, s, VKIND_DIR)
    end
  end
  ret d
endfn

fn rec_init win:i64
  for k 0 32
    as_set(win, k, 0)
  end
  as_set(win, REC_DIR, rec_dir(0))
  rec_scan(win)
endfn

fn rec_le32 off:i64 v:i64
  p = static REC_PCM
  p[off] = v & 255
  p[off + 1] = (v >> 8) & 255
  p[off + 2] = (v >> 16) & 255
  p[off + 3] = (v >> 24) & 255
endfn

; the header of the WAV file for n frames
fn rec_header rate:i64 ch:i64 n:i64
  p = static REC_PCM
  nby = n * ch * 2
  rec_le32(0, 0x46464952)
  rec_le32(4, nby + 36)
  rec_le32(8, 0x45564157)
  rec_le32(12, 0x20746d66)
  rec_le32(16, 16)
  rec_le32(20, 1 | (ch << 16))
  rec_le32(24, rate)
  rec_le32(28, rate * ch * 2)
  rec_le32(32, (ch * 2) | (16 << 16))
  rec_le32(36, 0x61746164)
  rec_le32(40, nby)
endfn

fn rec_stop_play win:i64
  if as_get(win, REC_ST) == 2
    if md_mine(win) != 0
      md_out_close()
    end
    as_set(win, REC_ST, 0)
    as_set(win, REC_INO, 0)
  end
endfn

fn rec_start win:i64
  rec_stop_play(win)
  as_set(win, REC_ERR, 0)
  as_set(win, REC_ASK, 0)
  ch = 1
  if as_get(win, REC_MODE) != 0
    ch = 2
  end
  rate = md_rec_open(ch)
  if rate < 0
    as_set(win, REC_ERR, 1)
    if rate == 0 - 16
      as_set(win, REC_ERR, 2)
    end
    ret
  end
  rate = clamp(rate, 4000, 192000)
  as_set(win, REC_DEVRATE, rate)
  if ch == 1
    rate = rate / 2
  end
  as_set(win, REC_RATE, rate)
  as_set(win, REC_CH, ch)
  as_set(win, REC_N, 0)
  as_set(win, REC_CARRY, 0)
  as_set(win, REC_PEAK, 0)
  as_set(win, REC_WPOS, 0)
  wv = static REC_WAVE
  for i 0 256
    wv.u64[i] = 0
  end
  as_set(win, REC_ST, 1)
endfn

; the name for the next recording into REC_B: "Recording 3.wav", the first number that is free; its length
fn rec_newname dir:i64 -> i64
  b = static REC_B
  a = static ATB
  n0 = atext(AT_REC_NAME)
  for i 0 n0
    b[i] = a[i]
  end
  b[n0] = 32
  for k 1 1000
    n = uw_itoa(b, n0 + 1, k)
    b[n] = 46
    b[n + 1] = 119
    b[n + 2] = 97
    b[n + 3] = 118
    n += 4
    s = slice b 0 n
    if vfs_find(dir, s) == 0
      ret n
    end
  end
  ret 0
endfn

; stop recording and write the file
fn rec_save win:i64
  if as_get(win, REC_ST) != 1
    ret
  end
  as_set(win, REC_ST, 0)
  ; what was heard before the stop and still waits in the sound service belongs to the recording: up to six seconds on a machine that
  ; gives this program few turns
  for turn 0 26
    was = as_get(win, REC_N)
    rec_take(win)
    if as_get(win, REC_N) - was < 5000
      break
    end
  end
  md_rec_close()
  n = as_get(win, REC_N)
  if n == 0
    ret
  end
  ch = as_get(win, REC_CH)
  rec_header(as_get(win, REC_RATE), ch, n)
  d = rec_dir(1)
  if d == 0
    as_set(win, REC_ERR, 3)
    ret
  end
  as_set(win, REC_DIR, d)
  b = static REC_B
  m = rec_newname(d)
  if m == 0
    as_set(win, REC_ERR, 3)
    ret
  end
  s = slice b 0 m
  ino = vfs_make(d, s, VKIND_FILE)
  if ino == 0
    as_set(win, REC_ERR, 3)
    ret
  end
  p = static REC_PCM
  total = 44 + n * ch * 2
  t = slice p 0 total
  if afs_put(ino, t, total) == 0
    ok = vfs_remove(ino)
    as_set(win, REC_ERR, 3)
    ret
  end
  as_set(win, REC_SAVED, as_get(win, REC_SAVED) + 1)
  as_set(win, REC_AGE, 1000)
endfn

; one sample of the recording, 16 bits
fn rec_put v:i64 at:i64
  p = static REC_PCM
  p.u16[22 + at] = v & 65535
endfn

; take what the card has heard since the last tick
fn rec_take win:i64
  inb = static REC_IN
  ch = as_get(win, REC_CH)
  n = as_get(win, REC_N)
  carry = as_get(win, REC_CARRY)
  peak = 0
  full = 0
  ; at most a second and more at once, for a machine that gives this program few turns
  for turn 0 60
    got = md_rec_take(inb, 868 / ch)
    if got <= 0
      break
    end
    for i 0 got
      if ch == 2
        a = inb.u16[i * 2]
        b = inb.u16[i * 2 + 1]
        a = sar(a << 48, 48)
        b = sar(b << 48, 48)
        if (n + 1) * 4 + 44 <= REC_MAX
          rec_put(a, n * 2)
          rec_put(b, n * 2 + 1)
          n += 1
        else
          full = 1
        end
        if a < 0
          a = 0 - a
        end
        if b < 0
          b = 0 - b
        end
        peak = imax(peak, imax(a, b))
      else
        a = inb.u16[i]
        a = sar(a << 48, 48)
        ; voice: every two samples become their mean
        if carry == 0
          carry = a + 65536
        else
          a = sar(a + carry - 65536, 1)
          carry = 0
          if (n + 1) * 2 + 44 <= REC_MAX
            rec_put(a, n)
            n += 1
          else
            full = 1
          end
          if a < 0
            a = 0 - a
          end
          peak = imax(peak, a)
        end
      end
    end
  end
  as_set(win, REC_N, n)
  as_set(win, REC_CARRY, carry)
  as_set(win, REC_PEAK, peak)
  wv = static REC_WAVE
  wp = as_get(win, REC_WPOS)
  wv.u64[wp & 255] = peak
  as_set(win, REC_WPOS, wp + 1)
  if full != 0
    rec_save(win)
    if as_get(win, REC_ERR) == 0
      as_set(win, REC_ERR, 5)
    end
  end
endfn

; play recording i of the list
fn rec_play win:i64 i:i64
  if as_get(win, REC_ST) == 1
    ret
  end
  if i >= as_get(win, REC_CNT)
    ret
  end
  l = static REC_LIST
  ino = l.u64[i]
  md_out_close()
  md_src(win, ino, 0)
  as_set(win, REC_ERR, 0)
  as_set(win, REC_ASK, 0)
  if snd_open_wav(md_size()) == 0
    as_set(win, REC_ST, 0)
    as_set(win, REC_INO, 0)
    as_set(win, REC_ERR, 4)
    ret
  end
  md_out_vol(100)
  live = md_out_open(sn_get(SN_RATE), sn_get(SN_CHN))
  as_set(win, REC_PRATE, imax(sn_get(SN_RATE), 1))
  as_set(win, REC_TOTAL, sn_get(SN_TOTAL))
  as_set(win, REC_POS, 0)
  as_set(win, REC_HAVE, 0)
  as_set(win, REC_OFF, 0)
  as_set(win, REC_EOF, 0)
  as_set(win, REC_INO, ino + 1)
  as_set(win, REC_SEL, i)
  as_set(win, REC_ST, 2)
endfn

fn rec_feed win:i64
  pcm = static SNPCM
  room = md_out_room()
  have = as_get(win, REC_HAVE)
  off = as_get(win, REC_OFF)
  for turn 0 64
    if room <= 0
      break
    end
    if have == 0
      if as_get(win, REC_EOF) != 0
        break
      end
      have = wav_next()
      off = 0
      if have <= 0
        have = 0
        as_set(win, REC_EOF, 1)
        break
      end
    end
    k = imin(have, room)
    md_out_write(pcm, off, k)
    off += k
    have -= k
    room -= k
  end
  as_set(win, REC_HAVE, have)
  as_set(win, REC_OFF, off)
endfn

fn rec_tick win:i64
  st = as_get(win, REC_ST)
  age = as_get(win, REC_AGE) + 1
  if age >= 45
    age = 0
    if as_get(win, REC_DIR) == 0
      as_set(win, REC_DIR, rec_dir(0))
    end
    rec_scan(win)
  end
  as_set(win, REC_AGE, age)
  if st == 1
    rec_take(win)
  end
  if st == 2
    if md_mine(win) == 0
      as_set(win, REC_ST, 0)
      as_set(win, REC_INO, 0)
      ret
    end
    md_out_poll()
    as_set(win, REC_POS, md_out_heard())
    if as_get(win, REC_EOF) != 0
      if md_out_idle() != 0
        rec_stop_play(win)
        ret
      end
    end
    rec_feed(win)
  end
endfn

; closing the window while it records keeps the recording
fn rec_leave win:i64
  rec_save(win)
  rec_stop_play(win)
endfn

fn rec_unsaved win:i64 -> i64
  if as_get(win, REC_ST) == 1
    ret 1
  end
  ret 0
endfn

; the red button, and Space
fn rec_toggle win:i64
  if as_get(win, REC_ST) == 1
    rec_save(win)
  else
    rec_start(win)
  end
endfn

fn rec_delete win:i64
  i = as_get(win, REC_SEL)
  if i >= as_get(win, REC_CNT)
    ret
  end
  l = static REC_LIST
  ino = l.u64[i]
  if as_get(win, REC_INO) == ino + 1
    rec_stop_play(win)
  end
  ok = vfs_remove(ino)
  as_set(win, REC_ASK, 0)
  as_set(win, REC_AGE, 1000)
endfn

; ---------------------------------------------------------------- drawing
; seconds as 3:07 into REC_B; its length
fn rec_time s:i64 -> i64
  b = static REC_B
  n = uw_itoa(b, 0, s / 60)
  b[n] = 58
  b[n + 1] = 48 + s % 60 / 10
  b[n + 2] = 48 + s % 10
  ret n + 3
endfn

; where everything is (apps/frame.p): 1 the red button, the time and what goes on, the quality with 2 what it stands for, 3 the wave,
; 4 the recordings, then play and delete, or 5 the question before one goes, and 6 the keys
fn rec_tree win:i64
  fm_begin()
  r = el_open(EK_COL, 255)
  el_pad(r, 6, 4, 4)
  i = fm_part(1, 200, 400, 80)
  el(i, EC_GROW, 1)
  i = fm_tools()
  i = fm_word_tool(2, 110, 79 << 16 | AT_REC_VOICE, 1 - as_get(win, REC_MODE))
  i = fm_word_tool(3, 110, 84 << 16 | AT_REC_MUSICQ, as_get(win, REC_MODE))
  i = fm_part(2, 150, 200, 36)
  el(i, EC_GROW, 1)
  el(i, EC_RANK, 6)
  el_close()
  i = fm_part(3, 200, 400, 64)
  el(i, EC_GROW, 1)
  i = fm_part(4, 200, 400, 60)
  el(i, EC_GROW, 1)
  el(i, EC_GROWY, 1)
  if as_get(win, REC_CNT) != 0
    i = fm_tools()
    if as_get(win, REC_ASK) != 0
      i = fm_part(5, 96, 104, 36)
      ; Keep stands where Delete stood: a second press on the same place deletes nothing
      i = fm_tool(7, 100, AT_REC_NO)
      hot_set(1)
      i = fm_tool(6, 100, AT_REC_YES)
    else
      k = AT_REC_PLAY
      if as_get(win, REC_ST) == 2
        k = AT_REC_STOP
      end
      i = fm_tool(4, 100, k)
      i = fm_tool(5, 100, AT_REC_DEL)
    end
    el_close()
  end
  i = fm_part(6, 180, 400, 20)
  el(i, EC_GROW, 1)
  el_close()
endfn
fn rec_draw win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  b = static REC_B
  l = static REC_LIST
  st = as_get(win, REC_ST)
  rec_tree(win)
  fm_solve(A_RECORDER, x, y + TITLEH, w, h - TITLEH)
  fm_draw(A_RECORDER, win)
  i = fm_at(1)
  bx = fm_x(i)
  bw = imax(fm_w(i), 180)
  yy = fm_y(i)
  ; ---- the red button: a dot to start, a square to stop
  red = 0xd92d3a
  rrect(bx, yy, 76, 76, pk(38, red, 60))
  if st == 1
    rrect(bx + 6, yy + 6, 64, 64, pk(32, red, 256))
    rrect(bx + 27, yy + 27, 22, 22, pk(4, 0xffffff, 256))
  else
    rrect(bx + 10, yy + 10, 56, 56, pk(28, red, 256))
  end
  hit(1, bx, yy, 76, 76)
  tx = bx + 100
  ; ---- the time and what is going on
  secs = 0
  k = AT_REC_READY
  if st == 1
    secs = as_get(win, REC_N) / imax(as_get(win, REC_RATE), 1)
    k = AT_REC_GOING
  end
  if st == 2
    secs = as_get(win, REC_POS) / imax(as_get(win, REC_PRATE), 1)
    k = AT_REC_PLAYING
  end
  n = rec_time(secs)
  s = slice b 0 n
  dt(F_H1, tx, yy - 4, s, ink)
  col = mut
  e = as_get(win, REC_ERR)
  if e != 0
    k = AT_REC_NOIN + clamp(e, 1, 5) - 1
    col = th_acc_text()
  end
  b2 = static ATB
  n = atext(k)
  s = slice b2 0 n
  dtf(F_BODY, tx, yy + 50, s, fit(bw - 100, col))
  ; ---- what voice or music stands for
  i = fm_at(2)
  if fm_w(i) != 0
    k = AT_REC_VOICE2
    if as_get(win, REC_MODE) != 0
      k = AT_REC_MUSIC2
    end
    fm_word(F_SMALL, fm_x(i) + 8, fm_y(i) + 9, k, fit(fm_w(i) - 8, mut))
  end
  ; ---- the wave: how loud each of the last ticks was
  i = fm_at(3)
  vx = fm_x(i)
  vw = imax(fm_w(i), 40)
  wy = fm_y(i)
  wh = 64
  if fm_w(i) != 0
    rrect(vx, wy, vw, wh, pk(10, th_ink(), 14))
    if st == 1
      wv = static REC_WAVE
      wp = as_get(win, REC_WPOS)
      nb = imin((vw - 16) / 4, 250)
      for i 0 nb
        j = wp - nb + i
        if j >= 0
          v = wv.u64[j & 255]
          ; the bar grows with the root of the level
          r = 0
          loop
            if (r + 1) * (r + 1) > v
              break
            end
            r += 1
          end
          bh = clamp(r * (wh - 12) / 181, 2, wh - 12)
          rrect(vx + 8 + i * 4, wy + (wh - bh) / 2, 3, bh, pk(1, red, 256))
        end
      end
    end
    if st == 2
      tot = as_get(win, REC_TOTAL)
      if tot != 0
        bar(vx + 12, wy + 28, vw - 24, clamp(as_get(win, REC_POS) * 100 / tot, 0, 100), th_far())
      end
    end
  end
  ; ---- the recordings
  i = fm_at(4)
  bx = fm_x(i)
  bw = fm_w(i)
  ly = fm_y(i) + 6
  low = fm_y(i) + fm_h(i)
  if bw == 0
    ret
  end
  n = as_get(win, REC_CNT)
  if n == 0
    n2 = atext(AT_REC_NONE)
    s = slice b2 0 n2
    dtf(F_BODY, bx, ly, s, fit(bw, mut))
  else
    fx = bx
    fx += dk(F_SMALL, fx, ly, AT_REC_LIST, mut) + 5
    m = vfs_path(as_get(win, REC_DIR), b)
    s = slice b 0 m
    dtf(F_SMALL, fx, ly, s, fit(bx + bw - fx - 60, mut))
    m = uw_itoa(b, 0, n)
    s = slice b 0 m
    dsr(F_SMALL, bx + bw - 12, ly, s, mut)
    ry = ly + 26
    vis = clamp((low - ry) / 30, 1, 40)
    as_set(win, REC_VIS, vis)
    top = uw_scroll_to(as_get(win, REC_TOP), as_get(win, REC_SEL), vis, n)
    as_set(win, REC_TOP, top)
    for i 0 vis
      k = top + i
      if k < n
        row = ry + i * 30
        sel = 0
        if k == as_get(win, REC_SEL)
          sel = 1
        end
        row_bg(bx, row, bw, 28, sel)
        ino = l.u64[k]
        col = ink
        g = 42
        if as_get(win, REC_INO) == ino + 1
          col = th_acc_text()
          g = 41
        end
        ic(g, bx + 10, row + 6, 16, col)
        m = uw_itoa(b, 0, (afs_size(ino) + 1023) / 1024)
        b[m] = 32
        a = static ATB
        m2 = atext(AT_REC_KB)
        for q 0 m2
          b[m + 1 + q] = a[q]
        end
        m += 1 + m2
        s = slice b 0 m
        dsr(F_SMALL, bx + bw - 12, row + 5, s, mut)
        m = vfs_name(ino, b)
        m = imax(m - 4, 0)
        s = slice b 0 m
        dtf(F_BODY, bx + 40, row + 3, s, fit(bw - 150, col))
        hit(100 + i, bx, row, bw, 28)
      end
    end
    ; ---- what was chosen, before it goes
    i = fm_at(5)
    if fm_w(i) != 0
      dk(F_BODY, fm_x(i), fm_y(i) + 8, AT_REC_SURE, ink)
    end
  end
  i = fm_at(6)
  if fm_w(i) != 0
    fm_word(F_SMALL, fm_x(i), fm_y(i), AT_REC_KEYS, fit(fm_w(i), mut))
  end
endfn

fn rec_click win:i64 hit:i64 x:i64 y:i64
  st = as_get(win, REC_ST)
  if hit == 1
    rec_toggle(win)
  end
  if st != 1
    if hit == 2
      as_set(win, REC_MODE, 0)
    end
    if hit == 3
      as_set(win, REC_MODE, 1)
    end
    if hit == 4
      if st == 2
        rec_stop_play(win)
      else
        rec_play(win, as_get(win, REC_SEL))
      end
    end
    if hit == 5
      as_set(win, REC_ASK, 1)
    end
    if hit == 6
      rec_delete(win)
    end
    if hit == 7
      as_set(win, REC_ASK, 0)
    end
    if hit >= 100
      if hit < 140
        k = as_get(win, REC_TOP) + hit - 100
        if k < as_get(win, REC_CNT)
          as_set(win, REC_ASK, 0)
          if as_get(win, REC_SEL) == k
            rec_play(win, k)
          else
            as_set(win, REC_SEL, k)
          end
        end
      end
    end
  end
endfn

; Space starts and stops a recording; up and down walk the list, Enter plays, Esc stops playing
fn rec_key win:i64 c:i64 mods:i64
  st = as_get(win, REC_ST)
  if c == 32
    rec_toggle(win)
  end
  if st == 1
    ret
  end
  if c == 13
    rec_play(win, as_get(win, REC_SEL))
  end
  if c == 27
    rec_stop_play(win)
    as_set(win, REC_ASK, 0)
  end
  if c == 202
    as_set(win, REC_SEL, imax(as_get(win, REC_SEL) - 1, 0))
  end
  if c == 203
    as_set(win, REC_SEL, clamp(as_get(win, REC_SEL) + 1, 0, imax(as_get(win, REC_CNT) - 1, 0)))
  end
endfn
