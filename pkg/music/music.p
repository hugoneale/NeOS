; pkg/music: Music. The sound files of one folder as a list; one of them plays, then the next. The decoders are media/snd.p and
; what it names, the sound goes out through media/play.p. Every name here starts with mus_ or MUS_.
; The window's cells:
const MUS_ST 0       ; 0 nothing plays, 1 playing, 2 paused
const MUS_CUR 1      ; which of the list plays, -1 none of it
const MUS_SEL 2      ; the row the keys are on
const MUS_TOP 3      ; the first row shown
const MUS_DIR 4      ; the folder
const MUS_N 5        ; songs in it
const MUS_VOL 6      ; 0 to 100
const MUS_REP 7      ; 0 once through, 1 the list again and again, 2 this song again and again
const MUS_SHUF 8     ; 1: in any order
const MUS_BASE 9     ; the frame the stream was started or emptied at
const MUS_HAVE 10    ; frames decoded and not written yet, and where they start
const MUS_OFF 11
const MUS_EOF 12     ; the file has no more
const MUS_ERR 13     ; 1: the last file could not be played
const MUS_RATE 14
const MUS_TOTAL 15   ; frames in all, 0 when the file does not say
const MUS_POS 16     ; the frame that is heard now
const MUS_KIND 17
const MUS_INO 18     ; the file that plays, + 1
const MUS_LIVE 19    ; 1: the sound service has the stream; 0: nothing is heard
const MUS_SX 20      ; where the two sliders are, for clicks
const MUS_SW 21
const MUS_VX 22
const MUS_VW 23
const MUS_RND 24
const MUS_AGE 25     ; ticks since the folder was last read
const MUS_CH 26
const MUS_VIS 27     ; rows that fit
const MUS_PLAYED 28  ; songs started since the window opened
const MUS_T10 29     ; the place in tenths of a second
const MUS_TOLD 34    ; what the tile was told last: the file * 8 + the state + 1, and the second
const MUS_TOLDP 35
; the songs of the folder, by number; and the folder as the file system lists it
static MUS_LIST 8192
static MUS_ALL 16384
static MUS_B 256

; 1 when the file's name says it is sound this reads
fn mus_is ino:i64 -> i64
  if vfs_kind(ino) == VKIND_DIR
    ret 0
  end
  b = static MUS_B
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
  ; mp3 mp2 mp1 mpa wav wave flac ogg oga m4a m4b
  if e == 0x6d3461
    ret 1
  end
  if e == 0x6d3462
    ret 1
  end
  if e == 0x6d7033
    ret 1
  end
  if e == 0x6d7032
    ret 1
  end
  if e == 0x6d7031
    ret 1
  end
  if e == 0x6d7061
    ret 1
  end
  if e == 0x776176
    ret 1
  end
  if e == 0x77617665
    ret 1
  end
  if e == 0x666c6163
    ret 1
  end
  if e == 0x6f6767
    ret 1
  end
  if e == 0x6f6761
    ret 1
  end
  ret 0
endfn

; read the folder again: its songs in the order Files shows them
fn mus_scan win:i64
  all = static MUS_ALL
  l = static MUS_LIST
  n = vfs_list(as_get(win, MUS_DIR), all)
  k = 0
  cur = 0 - 1
  for i 0 n
    ino = all.u64[i]
    if k < 1024
      if mus_is(ino) != 0
        l.u64[k] = ino
        if ino + 1 == as_get(win, MUS_INO)
          cur = k
        end
        k += 1
      end
    end
  end
  as_set(win, MUS_N, k)
  as_set(win, MUS_CUR, cur)
  as_set(win, MUS_SEL, clamp(as_get(win, MUS_SEL), 0, imax(k - 1, 0)))
endfn

fn mus_path k:i64 -> i64
  b = static ATB
  n = atext(k)
  s = slice b 0 n
  ret afs_resolve(1, s)
endfn

fn mus_init win:i64
  for k 0 40
    as_set(win, k, 0)
  end
  as_set(win, MUS_CUR, 0 - 1)
  as_set(win, MUS_VOL, 80)
  as_set(win, MUS_RND, gget(G_TICK) + 12345)
  d = mus_path(AT_MUS_PATH)
  if d == 0
    d = mus_path(AT_MUS_HOME)
  end
  if d == 0
    d = 1
  end
  as_set(win, MUS_DIR, d)
  mus_scan(win)
endfn

fn mus_stop win:i64
  if md_mine(win) != 0
    md_out_close()
  end
  as_set(win, MUS_ST, 0)
  as_set(win, MUS_INO, 0)
  as_set(win, MUS_CUR, 0 - 1)
  as_set(win, MUS_POS, 0)
endfn

; start song i of the list; 1 when it plays
fn mus_play win:i64 i:i64 -> i64
  l = static MUS_LIST
  if i < 0
    ret 0
  end
  if i >= as_get(win, MUS_N)
    ret 0
  end
  ino = l.u64[i]
  md_out_close()
  md_src(win, ino, 0)
  as_set(win, MUS_SEL, i)
  k = snd_open(md_size())
  if k == 0
    mus_stop(win)
    as_set(win, MUS_ERR, 1)
    ret 0
  end
  md_out_vol(as_get(win, MUS_VOL))
  live = md_out_open(sn_get(SN_RATE), sn_get(SN_CHN))
  as_set(win, MUS_ST, 1)
  as_set(win, MUS_CUR, i)
  as_set(win, MUS_INO, ino + 1)
  as_set(win, MUS_RATE, imax(sn_get(SN_RATE), 1))
  as_set(win, MUS_CH, sn_get(SN_CHN))
  as_set(win, MUS_TOTAL, sn_get(SN_TOTAL))
  as_set(win, MUS_KIND, k)
  as_set(win, MUS_LIVE, live)
  as_set(win, MUS_BASE, 0)
  as_set(win, MUS_HAVE, 0)
  as_set(win, MUS_OFF, 0)
  as_set(win, MUS_EOF, 0)
  as_set(win, MUS_ERR, 0)
  as_set(win, MUS_POS, 0)
  as_set(win, MUS_PLAYED, as_get(win, MUS_PLAYED) + 1)
  ret 1
endfn

; go on from this frame
fn mus_seek win:i64 f:i64
  if as_get(win, MUS_ST) == 0
    ret
  end
  if md_mine(win) == 0
    ret
  end
  tot = as_get(win, MUS_TOTAL)
  if tot == 0
    ret
  end
  f = clamp(f, 0, imax(tot - 1, 0))
  at = snd_seek(f)
  md_out_flush()
  as_set(win, MUS_BASE, at)
  as_set(win, MUS_POS, at)
  as_set(win, MUS_HAVE, 0)
  as_set(win, MUS_OFF, 0)
  as_set(win, MUS_EOF, 0)
endfn

; the song after this one (dir 1) or before it (-1). auto: the song has ended by itself
fn mus_step win:i64 dir:i64 auto:i64
  n = as_get(win, MUS_N)
  if n == 0
    mus_stop(win)
    ret
  end
  cur = as_get(win, MUS_CUR)
  nxt = cur + dir
  again = 0
  if auto != 0
    if as_get(win, MUS_REP) == 2
      again = 1
    end
  end
  if again != 0
    nxt = cur
  else
    if as_get(win, MUS_SHUF) != 0
      if n > 1
        r = (as_get(win, MUS_RND) * 1103515245 + 12345) & 0x7fffffff
        as_set(win, MUS_RND, r)
        nxt = (r >> 8) % n
        if nxt == cur
          nxt = (nxt + 1) % n
        end
      end
    end
  end
  if nxt >= n
    if auto != 0
      if as_get(win, MUS_REP) == 0
        mus_stop(win)
        ret
      end
    end
    nxt = 0
  end
  if nxt < 0
    nxt = n - 1
  end
  ok = mus_play(win, nxt)
endfn

fn mus_toggle win:i64
  st = as_get(win, MUS_ST)
  if st == 0
    ok = mus_play(win, as_get(win, MUS_SEL))
    ret
  end
  if md_mine(win) == 0
    ret
  end
  if st == 1
    md_out_pause(1)
    as_set(win, MUS_ST, 2)
  else
    md_out_pause(0)
    as_set(win, MUS_ST, 1)
  end
endfn

; back: to the start of this song, or, in its first three seconds, to the song before
fn mus_back win:i64
  if as_get(win, MUS_ST) != 0
    if as_get(win, MUS_POS) > as_get(win, MUS_RATE) * 3
      if as_get(win, MUS_TOTAL) != 0
        mus_seek(win, 0)
        ret
      end
    end
  end
  mus_step(win, 0 - 1, 0)
endfn

; decode as much as the stream takes now
fn mus_feed win:i64
  pcm = static SNPCM
  room = md_out_room()
  have = as_get(win, MUS_HAVE)
  off = as_get(win, MUS_OFF)
  for turn 0 64
    if room <= 0
      break
    end
    if have == 0
      if as_get(win, MUS_EOF) != 0
        break
      end
      have = snd_next()
      off = 0
      if have <= 0
        have = 0
        as_set(win, MUS_EOF, 1)
        break
      end
    end
    k = imin(have, room)
    md_out_write(pcm, off, k)
    off += k
    have -= k
    room -= k
  end
  as_set(win, MUS_HAVE, have)
  as_set(win, MUS_OFF, off)
endfn

; what the Music tile shows (shell/tiles.p) hears of it once a second and at once after a change: the title, and after a line feed who
; it is by
static MUS_TS 144
fn mus_tell win:i64
  st = as_get(win, MUS_ST)
  rate = imax(as_get(win, MUS_RATE), 1)
  pos = as_get(win, MUS_POS) / rate
  key = as_get(win, MUS_INO) * 8 + st + 1
  if key == as_get(win, MUS_TOLD)
    if pos == as_get(win, MUS_TOLDP)
      ret
    end
  end
  as_set(win, MUS_TOLD, key)
  as_set(win, MUS_TOLDP, pos)
  o = static MUS_TS
  b = static MUS_B
  n = 0
  if st != 0
    m = mus_tag(0)
    if m == 0
      m = mus_name(as_get(win, MUS_INO) - 1)
    end
    n = imin(m, 60)
    for i 0 n
      o[i] = b[i]
    end
    m = imin(mus_tag(1), 38)
    if m > 0
      o[n] = 10
      for i 0 m
        o[n + 1 + i] = b[i]
      end
      n += m + 1
    end
  end
  s = slice o 0 n
  tile_say(win, st, pos, as_get(win, MUS_TOTAL) / rate, s)
endfn

fn mus_tick win:i64
  mus_tick1(win)
  mus_tell(win)
endfn
fn mus_tick1 win:i64
  age = as_get(win, MUS_AGE) + 1
  if age >= 60
    age = 0
    mus_scan(win)
  end
  as_set(win, MUS_AGE, age)
  if as_get(win, MUS_ST) == 0
    ret
  end
  ; in the simulator all windows share the decoders: another one has taken them
  if md_mine(win) == 0
    as_set(win, MUS_ST, 0)
    as_set(win, MUS_INO, 0)
    as_set(win, MUS_CUR, 0 - 1)
    ret
  end
  md_out_poll()
  as_set(win, MUS_POS, as_get(win, MUS_BASE) + md_out_heard())
  as_set(win, MUS_T10, as_get(win, MUS_POS) * 10 / imax(as_get(win, MUS_RATE), 1))
  if as_get(win, MUS_ST) != 1
    ret
  end
  if as_get(win, MUS_EOF) != 0
    if md_out_idle() != 0
      mus_step(win, 1, 1)
      ret
    end
  end
  mus_feed(win)
endfn

fn mus_leave win:i64
  if md_mine(win) != 0
    md_out_close()
  end
endfn

; the desktop hands over a file: its folder becomes the list, and it plays
fn mus_open win:i64 ino:i64
  if vfs_kind(ino) == VKIND_DIR
    as_set(win, MUS_DIR, ino)
    mus_scan(win)
    ret
  end
  as_set(win, MUS_DIR, vfs_parent(ino))
  as_set(win, MUS_INO, 0)
  mus_scan(win)
  l = static MUS_LIST
  n = as_get(win, MUS_N)
  for i 0 n
    if l.u64[i] == ino
      ok = mus_play(win, i)
      ret
    end
  end
  ; not a name Music knows: try it all the same, as the only song
  l.u64[0] = ino
  as_set(win, MUS_N, 1)
  ok = mus_play(win, 0)
endfn

; ---------------------------------------------------------------- drawing
; seconds as 3:07 into MUS_B from off; where it ends
fn mus_time off:i64 s:i64 -> i64
  b = static MUS_B
  n = uw_itoa(b, off, s / 60)
  b[n] = 58
  b[n + 1] = 48 + s % 60 / 10
  b[n + 2] = 48 + s % 10
  ret n + 3
endfn

; name k of the song that plays (0 title, 1 artist, 2 album) into MUS_B; its length
fn mus_tag k:i64 -> i64
  t = static SNTAG
  b = static MUS_B
  n = 0
  for i 0 127
    c = t[k * 128 + i]
    if c == 0
      break
    end
    b[i] = c
    n = i + 1
  end
  ret n
endfn

; a file's name without what follows the last dot, into MUS_B; its length
fn mus_name ino:i64 -> i64
  b = static MUS_B
  n = vfs_name(ino, b)
  m = n
  for i 1 n
    if b[i] == 46
      m = i
    end
  end
  ret m
endfn

; a button with a drawing: g an icon of the desktop, or 100 back, 101 on, 102 in any order
fn mus_ibtn id:i64 x:i64 y:i64 g:i64 hot:i64
  btn_box(x, y, 46, 36, hot)
  col = th_ink()
  if hot != 0
    col = 0xffffff
  end
  if g < 100
    ic(g, x + 14, y + 9, 18, col)
  else
    ic_at(x + 14, y + 9, 18, col)
    if g == 100
      ic_l(6, 6, 6, 18)
      ic_l(18, 6, 9, 12)
      ic_l(9, 12, 18, 18)
      ic_l(18, 18, 18, 6)
    end
    if g == 101
      ic_l(18, 6, 18, 18)
      ic_l(6, 6, 15, 12)
      ic_l(15, 12, 6, 18)
      ic_l(6, 18, 6, 6)
    end
    if g == 102
      ic_l(4, 8, 9, 8)
      ic_l(9, 8, 15, 16)
      ic_l(15, 16, 20, 16)
      ic_l(4, 16, 9, 16)
      ic_l(9, 16, 15, 8)
      ic_l(15, 8, 20, 8)
      ic_l(18, 6, 20, 8)
      ic_l(18, 18, 20, 16)
    end
  end
  hit(id, x, y, 46, 36)
endfn

; how loud one side is now, as a thin bar
fn mus_level x:i64 y:i64 w:i64 k:i64
  rrect(x, y, w, 5, pk(2, th_muted(), 60))
  v = md_out_level(k)
  ; quiet sound still shows: the bar grows with the root of the level
  r = 0
  loop
    if (r + 1) * (r + 1) > v
      break
    end
    r += 1
  end
  fw = w * r / 181
  if fw > 2
    rrect(x, y, imin(fw, w), 5, pk(2, th_far(), 256))
  end
endfn

; where everything is (apps/frame.p): 1 what plays, 2 where in the song, 3 to 7 the buttons, 8 how loud, 9 the songs
fn mus_tree
  fm_begin()
  r = el_open(EK_COL, 255)
  el_pad(r, 6, 4, 4)
  i = fm_part(1, 200, 500, 88)
  el(i, EC_GROW, 1)
  i = fm_part(2, 180, 500, 26)
  el(i, EC_GROW, 1)
  i = fm_tools()
  for k 3 8
    i = fm_part(k, 46, 46, 36)
    if k == 5
      fm_gap(1)
    end
    if k >= 6
      el(i, EC_RANK, k - 2)
    end
  end
  i = fm_part(10, 0, 0, 1)
  el(i, EC_GROW, 1)
  el_flag(i, EF_LOCK)
  i = fm_part(8, 110, 194, 36)
  el(i, EC_RANK, 3)
  el_close()
  i = fm_part(9, 200, 500, 100)
  el(i, EC_GROW, 1)
  el(i, EC_GROWY, 1)
  el_close()
endfn
fn mus_part key:i64 id:i64 g:i64 hot:i64
  i = fm_at(key)
  if fm_w(i) != 0
    mus_ibtn(id, fm_x(i), fm_y(i), g, hot)
  end
endfn
fn mus_draw win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  b = static MUS_B
  l = static MUS_LIST
  mus_tree()
  fm_solve(A_MUSIC, x, y + TITLEH, w, h - TITLEH)
  fm_draw(A_MUSIC, win)
  i = fm_at(1)
  bx = fm_x(i)
  bw = fm_w(i)
  yy = fm_y(i)
  st = as_get(win, MUS_ST)
  mine = md_mine(win)
  if st == 0
    mine = 0
  end
  ; ---- what plays
  if bw != 0
    tile(64, bx, yy, 88, PU_ROSE)
    tx = bx + 108
    tw = bw - 108
    if mine != 0
      n = mus_tag(0)
      if n == 0
        n = mus_name(as_get(win, MUS_INO) - 1)
      end
      s = slice b 0 n
      dtf(F_H2, tx, yy, s, fit(tw, ink))
      n = mus_tag(1)
      if n != 0
        b[n] = 32
        b[n + 1] = 32
        n += 2
      end
      m = 0
      t = static SNTAG
      for i 0 100
        c = t[256 + i]
        if c == 0
          break
        end
        b[n + i] = c
        m = i + 1
      end
      n += m
      if n != 0
        s = slice b 0 n
        dtf(F_BODY, tx, yy + 38, s, fit(tw, mut))
      end
      ; what kind of file, how many a second, how many channels
      fx = tx
      fx += dk(F_SMALL, fx, yy + 62, AT_MUS_K1 + clamp(as_get(win, MUS_KIND), 1, 4) - 1, mut) + 12
      n = uw_itoa(b, 0, as_get(win, MUS_RATE))
      s = slice b 0 n
      fx += dt(F_SMALL, fx, yy + 62, s, mut) + 4
      fx += dk(F_SMALL, fx, yy + 62, AT_MUS_HZ, mut) + 12
      k = AT_MUS_STEREO
      if as_get(win, MUS_CH) == 1
        k = AT_MUS_MONO
      end
      dk(F_SMALL, fx, yy + 62, k, mut)
      mus_level(bx + bw - 150, yy + 66, 150, 0)
      mus_level(bx + bw - 150, yy + 76, 150, 1)
    else
      fm_word(F_H2, tx, yy, AT_MUS_NONE, fit(tw, ink))
      k = AT_MUS_PICK
      if as_get(win, MUS_ERR) != 0
        k = AT_MUS_BAD
      end
      b2 = static ATB
      n = atext(k)
      s = slice b2 0 n
      dtf(F_BODY, tx, yy + 38, s, fit(tw, mut))
    end
  end
  ; ---- where in the song
  pos = 0
  tot = 0
  rate = imax(as_get(win, MUS_RATE), 1)
  if mine != 0
    pos = as_get(win, MUS_POS)
    tot = as_get(win, MUS_TOTAL)
  end
  i = fm_at(2)
  bx = fm_x(i)
  sy = fm_y(i)
  bw = fm_w(i)
  if bw != 0
    n = mus_time(0, pos / rate)
    s = slice b 0 n
    dt(F_SMALL, bx, sy + 3, s, mut)
    if tot != 0
      n = mus_time(0, tot / rate)
      s = slice b 0 n
      dsr(F_SMALL, bx + bw, sy + 3, s, mut)
    end
    sx = bx + 52
    sw = bw - 104
    as_set(win, MUS_SX, sx)
    as_set(win, MUS_SW, sw)
    v = 0
    if tot != 0
      v = clamp(pos * 100 / tot, 0, 100)
    end
    slider(10, sx, sy, sw, v)
  end
  ; ---- the buttons
  g = 42
  if st == 1
    g = 41
  end
  mus_part(3, 1, 100, 0)
  mus_part(4, 2, g, 1)
  mus_part(5, 3, 101, 0)
  mus_part(6, 4, 51, as_get(win, MUS_REP))
  i = fm_at(6)
  if as_get(win, MUS_REP) == 2
    if fm_w(i) != 0
      dnum(F_SMALL, fm_x(i) + 33, fm_y(i) + 2, 1, 0xffffff)
    end
  end
  mus_part(7, 5, 102, as_get(win, MUS_SHUF))
  i = fm_at(8)
  if fm_w(i) != 0
    ic(11, fm_x(i), fm_y(i) + 8, 20, mut)
    vx = fm_x(i) + 36
    vw = imax(fm_w(i) - 44, 20)
    as_set(win, MUS_VX, vx)
    as_set(win, MUS_VW, vw)
    slider(11, vx, fm_y(i) + 6, vw, as_get(win, MUS_VOL))
  end
  i = fm_at(9)
  bx = fm_x(i)
  ly = fm_y(i) + 8
  bw = fm_w(i)
  if bw == 0
    ret
  end
  low = fm_y(i) + fm_h(i)
  if mine != 0
    if as_get(win, MUS_LIVE) == 0
      dk(F_SMALL, bx, ly - 30, AT_MUS_SILENT, mut)
    end
  end
  ; ---- the list
  sep(bx, ly - 8, bw)
  n = as_get(win, MUS_N)
  if n == 0
    dk(F_BODY, bx, ly + 8, AT_MUS_EMPTY, ink)
    b2 = static ATB
    m = atext(AT_MUS_EMPTY2)
    s = slice b2 0 m
    dtf(F_SMALL, bx, ly + 36, s, fit(bw, mut))
    ret
  end
  fx = bx
  fx += dk(F_SMALL, fx, ly, AT_MUS_SONGS, mut) + 5
  m = vfs_path(as_get(win, MUS_DIR), b)
  s = slice b 0 m
  dtf(F_SMALL, fx, ly, s, fit(bx + bw - fx - 60, mut))
  m = uw_itoa(b, 0, n)
  s = slice b 0 m
  dsr(F_SMALL, bx + bw - 12, ly, s, mut)
  ry = ly + 26
  vis = clamp((low - 28 - ry) / 30, 1, 40)
  as_set(win, MUS_VIS, vis)
  top = uw_scroll_to(as_get(win, MUS_TOP), as_get(win, MUS_SEL), vis, n)
  as_set(win, MUS_TOP, top)
  cur = as_get(win, MUS_CUR)
  for i 0 vis
    k = top + i
    if k < n
      row = ry + i * 30
      sel = 0
      if k == as_get(win, MUS_SEL)
        sel = 1
      end
      row_bg(bx, row, bw, 28, sel)
      col = ink
      if k == cur
        if mine != 0
          col = th_acc_text()
          g = 42
          if st == 2
            g = 41
          end
          ic(g, bx + 10, row + 6, 16, col)
        end
      end
      if col == ink
        dnum(F_SMALL, bx + 12, row + 5, k + 1, mut)
      end
      m = mus_name(l.u64[k])
      s = slice b 0 m
      dtf(F_BODY, bx + 48, row + 3, s, fit(bw - 64, col))
      hit(100 + i, bx, row, bw, 28)
    end
  end
  fm_word(F_SMALL, bx, low - 18, AT_MUS_KEYS, fit(bw, mut))
endfn

fn mus_click win:i64 hit:i64 x:i64 y:i64
  if hit == 1
    mus_back(win)
  end
  if hit == 2
    mus_toggle(win)
  end
  if hit == 3
    mus_step(win, 1, 0)
  end
  if hit == 4
    as_set(win, MUS_REP, (as_get(win, MUS_REP) + 1) % 3)
  end
  if hit == 5
    as_set(win, MUS_SHUF, 1 - as_get(win, MUS_SHUF))
  end
  if hit == 10
    v = slider_val(as_get(win, MUS_SX), as_get(win, MUS_SW), x)
    mus_seek(win, as_get(win, MUS_TOTAL) * v / 100)
  end
  if hit == 11
    v = slider_val(as_get(win, MUS_VX), as_get(win, MUS_VW), x)
    as_set(win, MUS_VOL, v)
    md_out_vol(v)
  end
  if hit >= 100
    if hit < 140
      ok = mus_play(win, as_get(win, MUS_TOP) + hit - 100)
    end
  end
endfn

fn mus_vol win:i64 d:i64
  v = clamp(as_get(win, MUS_VOL) + d, 0, 100)
  as_set(win, MUS_VOL, v)
  md_out_vol(v)
endfn

; Space plays and pauses; left and right jump five seconds; up and down walk the list and Enter plays; N and P change the song;
; + and - change how loud; R says what happens at the end of the list, S plays in any order
fn mus_key win:i64 c:i64 mods:i64
  if c == 32
    mus_toggle(win)
  end
  if c == 13
    ok = mus_play(win, as_get(win, MUS_SEL))
  end
  if c == 200
    mus_seek(win, as_get(win, MUS_POS) - as_get(win, MUS_RATE) * 5)
  end
  if c == 201
    mus_seek(win, as_get(win, MUS_POS) + as_get(win, MUS_RATE) * 5)
  end
  if c == 202
    as_set(win, MUS_SEL, imax(as_get(win, MUS_SEL) - 1, 0))
  end
  if c == 203
    as_set(win, MUS_SEL, clamp(as_get(win, MUS_SEL) + 1, 0, imax(as_get(win, MUS_N) - 1, 0)))
  end
  if c == 110
    mus_step(win, 1, 0)
  end
  if c == 112
    mus_back(win)
  end
  if c == 43
    mus_vol(win, 5)
  end
  if c == 61
    mus_vol(win, 5)
  end
  if c == 45
    mus_vol(win, 0 - 5)
  end
  if c == 114
    as_set(win, MUS_REP, (as_get(win, MUS_REP) + 1) % 3)
  end
  if c == 115
    as_set(win, MUS_SHUF, 1 - as_get(win, MUS_SHUF))
  end
endfn

; what is there again when it is opened the next time (apps/keep.p): the folder, the song and how the list is played. It does not play by itself
fn mus_kept win:i64
  if kp_ver(1) == 0
    ret
  end
  l = static MUS_LIST
  d = kp_file(as_get(win, MUS_DIR))
  ino = 0
  k = as_get(win, MUS_SEL)
  if as_get(win, MUS_CUR) >= 0
    k = as_get(win, MUS_CUR)
  end
  if k < as_get(win, MUS_N)
    ino = l.u64[k]
  end
  ino = kp_file(ino)
  kp_cell(win, MUS_VOL, 0, 100)
  kp_cell(win, MUS_REP, 0, 2)
  kp_cell(win, MUS_SHUF, 0, 1)
  if kp_back() == 0
    ret
  end
  if d == 0
    ret
  end
  as_set(win, MUS_DIR, d)
  mus_scan(win)
  n = as_get(win, MUS_N)
  for i 0 n
    if l.u64[i] == ino
      as_set(win, MUS_SEL, i)
    end
  end
endfn
