; pkg/video: Video. One film plays in the window; with none, the films of a folder as a list. What plays it is media/filmplay.p, and the
; window's cells named FLM_ are there. Every name here starts with vid_ or VID_. The window's own cells, among those left free:
const VID_DIR 2
const VID_N 3        ; films in the folder
const VID_SEL 4
const VID_TOP 5
const VID_SX 23
const VID_SW 24
const VID_VX 25
const VID_VW 26
const VID_AGE 34
const VID_VIS 37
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
  as_set(win, FLM_VOL, 80)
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
  flm_close(win)
  vid_scan(win)
endfn

fn vid_toggle win:i64
  if as_get(win, FLM_ST) == 0
    l = static VID_LIST
    if as_get(win, VID_SEL) < as_get(win, VID_N)
      ok = flm_play(win, l.u64[as_get(win, VID_SEL)])
    end
    ret
  end
  flm_toggle(win)
endfn

fn vid_tick win:i64
  if flm_turn(win) == 0
    age = as_get(win, VID_AGE) + 1
    if age >= 60
      age = 0
      vid_scan(win)
    end
    as_set(win, VID_AGE, age)
  end
endfn

fn vid_leave win:i64
  flm_unslot(win)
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
  ok = flm_play(win, ino)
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
  if as_get(win, FLM_ERR) != 0
    b2 = static ATB
    m = atext(AT_VID_BAD)
    s = slice b2 0 m
    dtf(F_SMALL, bx + 72, yy + 38, s, fit(bw - 72, th_acc_text()))
  end
  if n == 0
    dk(F_H2, bx + 72, yy + 2, AT_VID_EMPTY, ink)
    if as_get(win, FLM_ERR) == 0
      b2 = static ATB
      m = atext(AT_VID_EMPTY2)
      s = slice b2 0 m
      dtf(F_SMALL, bx + 72, yy + 38, s, fit(bw - 72, mut))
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

; where everything is while a film plays (apps/frame.p): 1 the picture, 2 where in the film, 3 play, the list, 4 its name, 5 how loud
fn vid_tree
  fm_begin()
  r = el_open(EK_COL, 255)
  el_pad(r, 0, 0, 0)
  i = fm_part(1, 200, 600, 100)
  el(i, EC_GROW, 1)
  el(i, EC_GROWY, 1)
  i = el_open(EK_COL, 6)
  el_pad(i, 5, 2, 2)
  el(i, EC_GROW, 1)
  i = fm_part(2, 180, 500, 26)
  el(i, EC_GROW, 1)
  i = fm_tools()
  i = fm_part(3, 46, 46, 36)
  i = fm_word_tool(3, 104, 84 << 16 | AT_VID_LIST, 0)
  i = fm_part(4, 60, 200, 36)
  el(i, EC_GROW, 1)
  el(i, EC_RANK, 5)
  i = fm_part(5, 110, 174, 36)
  el(i, EC_RANK, 4)
  el_close()
  el_close()
  el_close()
endfn
fn vid_draw win:i64 x:i64 y:i64 w:i64 h:i64
  st = as_get(win, FLM_ST)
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
  vid_tree()
  fm_solve(A_VIDEO, x, y + TITLEH, w, h - TITLEH)
  i = fm_at(1)
  ax = fm_x(i) + 1
  ay = fm_y(i)
  aw = imax(fm_w(i) - 2, 20)
  ah = imax(fm_h(i), 20)
  rrect(ax, ay, aw, ah, pk(0, 0x000000, 256))
  flm_draw(win, ax, ay, aw, ah)
  hit(2, ax, ay, aw, ah)
  ; ---- where in the film
  fm_draw(A_VIDEO, win)
  i = fm_at(2)
  bx = fm_x(i)
  sy = fm_y(i)
  bw = imax(fm_w(i), 120)
  pos = as_get(win, FLM_POS)
  tot = as_get(win, FLM_MS)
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
  g = 42
  if st == 1
    g = 41
  end
  i = fm_at(3)
  if fm_w(i) != 0
    vid_ibtn(1, fm_x(i), fm_y(i), g, 1)
  end
  i = fm_at(5)
  if fm_w(i) * as_get(win, FLM_HASSND) != 0
    ic(11, fm_x(i), fm_y(i) + 8, 20, mut)
    vx = fm_x(i) + 36
    vw = imax(fm_w(i) - 44, 20)
    as_set(win, VID_VX, vx)
    as_set(win, VID_VW, vw)
    slider(11, vx, fm_y(i) + 6, vw, as_get(win, FLM_VOL))
  end
  n = vid_name(as_get(win, FLM_INO) - 1)
  s = slice b 0 n
  if as_get(win, FLM_HASSND) != 0
    if as_get(win, FLM_LIVE) == 0
      b2 = static ATB
      n = atext(AT_VID_SILENT)
      s = slice b2 0 n
    end
  end
  i = fm_at(4)
  if fm_w(i) != 0
    dtf(F_BODY, fm_x(i) + 8, fm_y(i) + 7, s, fit(imax(fm_w(i) - 16, 0), ink))
  end
endfn

fn vid_click win:i64 hit:i64 x:i64 y:i64
  st = as_get(win, FLM_ST)
  if st == 0
    if hit >= 100
      if hit < 140
        k = as_get(win, VID_TOP) + hit - 100
        if k < as_get(win, VID_N)
          l = static VID_LIST
          as_set(win, VID_SEL, k)
          ok = flm_play(win, l.u64[k])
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
    flm_seek(win, as_get(win, FLM_MS) * v / 100)
  end
  if hit == 11
    flm_vol(win, slider_val(as_get(win, VID_VX), as_get(win, VID_VW), x))
  end
endfn

fn vid_vol win:i64 d:i64
  flm_vol(win, as_get(win, FLM_VOL) + d)
endfn

; Space plays and pauses; left and right jump five seconds; Esc goes back to the list; + and - change how loud.
; In the list: up and down, Enter plays
fn vid_key win:i64 c:i64 mods:i64
  st = as_get(win, FLM_ST)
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
    flm_seek(win, as_get(win, FLM_POS) - 5000)
  end
  if c == 201
    flm_seek(win, as_get(win, FLM_POS) + 5000)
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

; what is there again when it is opened the next time (apps/keep.p): the folder and the film chosen. It does not play by itself
fn vid_kept win:i64
  if kp_ver(1) == 0
    ret
  end
  l = static VID_LIST
  d = kp_file(as_get(win, VID_DIR))
  ino = 0
  if as_get(win, VID_N) > 0
    ino = l.u64[as_get(win, VID_SEL)]
  end
  ino = kp_file(ino)
  if kp_back() == 0
    ret
  end
  if d == 0
    ret
  end
  as_set(win, VID_DIR, d)
  vid_scan(win)
  n = as_get(win, VID_N)
  for i 0 n
    if l.u64[i] == ino
      as_set(win, VID_SEL, i)
    end
  end
endfn
