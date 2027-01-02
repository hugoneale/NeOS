; scene.p: the desktop as a space, and what it costs to show it. See docs/DEPTH.md.
;
; Three things live here.
;   * What is seen. The lamp behind the desktop is the dearest thing on the screen. Every frame this file asks whether any of it is in
;     plain sight, how quick the machine is and whether a hand is moving a window, and from that says how often the lamp is worked out
;     anew. Between two such pictures the last one is laid back, which costs a twentieth.
;   * How high things float. A window has a height above the desktop that moves on a spring; its shadows come from that height
;     (raise_at in draw2.p), so a window that is picked up visibly leaves the ones under it.
;   * When nothing needs drawing. The host asks rs_want every round, and a desktop on which nothing changes lets the processor rest.
; Compact P-Type (lowered by `p op`). Uses wm.p, motion.p, lava.p (lv_part) and the asset pack.

; cells of SCENE:
;   0 the lamp's place is known         8 clock of the kept picture         16 frames since the lamp went up a level
;   1 level 0..3                        9 pictures made at that clock       128.. where the lamp is, a bit a cell
;   2 time of a frame, 1/16 ms          10 size the kept picture is for + 1  512.. where settled windows lie over it
;   3 clock at the last frame           11 the lamp was in plain sight
;   4 slow frames in a row              12 pictures of the lamp made
;   5 quick frames in a row             13 pictures laid back instead
;   6 quick frames wanted to go up      14 the lamp is in plain sight       17 how many cells the lamp has
;   7 the level was chosen by hand + 1  15 ms between two pictures now      18 real ms at the last frame
;                                                                           19 clock units in a real ms, 1/16
;                                                                           20 clock at the last frame, 21 keep the picture
static SCENE 8192
; the wallpaper as it was last worked out
static SCENEW 8294400
; the painting in cells 32 pixels wide and 4 high: 60 across, a word a row
const SN_CW 32
const SN_CH 4
const SN_ROWS 270
const SN_MASK 128
const SN_OVER 512
; a frame slower than this is slow, one quicker than that is quick; in between nothing changes. The simulator's 33 ms lie between
const SN_SLOW 34
const SN_QUICK 22

fn sc_get k:i64 -> i64
  s = static SCENE
  if k == 1
    ret sc_level()
  end
  ret s.u64[k]
endfn

; ---------------------------------------------------------------- how quick the machine is
; ms between two pictures of the lamp at each level: all there is, every other frame of a slow machine, a few a second, nearly still
fn sc_rate lvl:i64 -> i64
  if lvl >= 3
    ret 30
  end
  if lvl == 2
    ret 66
  end
  if lvl == 1
    ret 133
  end
  ret 400
endfn

fn sc_init
  s = static SCENE
  if s.u64[6] == 0
    s.u64[6] = 240
    s.u64[1] = 3
    s.u64[16] = 600
  end
endfn

; a frame took d ms. Slow frames for most of a second take a level away; a long quick stretch gives one back. When a level that was
; given back is lost again soon, the next try waits twice as long, so a machine that cannot hold it stops trying
fn sc_feed d:i64
  s = static SCENE
  sc_init()
  if d <= 0
    ret
  end
  if d > 1000
    ; the screen showed something else for a while: that says nothing about speed
    ret
  end
  e = s.u64[2]
  if e == 0
    e = d * 16
  end
  if d * 16 > e
    e = e + (d * 16 - e) / 8
  else
    e = e - (e - d * 16) / 8
  end
  s.u64[2] = e
  s.u64[16] = s.u64[16] + 1
  if s.u64[7] != 0
    s.u64[1] = s.u64[7] - 1
    ret
  end
  if e > SN_SLOW * 16
    s.u64[4] = s.u64[4] + 1
    s.u64[5] = 0
  else
    s.u64[4] = 0
    if e < SN_QUICK * 16
      s.u64[5] = s.u64[5] + 1
    else
      s.u64[5] = 0
    end
  end
  if s.u64[4] >= 24
    s.u64[4] = 0
    if s.u64[1] > 0
      s.u64[1] = s.u64[1] - 1
      ; what it costs is now different: measure afresh
      s.u64[2] = 0
      if s.u64[16] < 600
        s.u64[6] = imin(s.u64[6] * 2, 15360)
      end
    end
  end
  if s.u64[5] >= s.u64[6]
    s.u64[5] = 0
    if s.u64[1] < 3
      s.u64[1] = s.u64[1] + 1
      s.u64[2] = 0
      s.u64[16] = 0
    end
  end
  if s.u64[16] == 2400
    s.u64[6] = imax(s.u64[6] / 2, 240)
  end
endfn

; once a frame on a real machine: the clock everything moves by, and real milliseconds (boot/hw.p measures them). The first says how
; long the frame took in the desktop's own time, which runs faster or slower than real time on some machines and twelve times as
; fast with Reduce motion; from both comes how many of its units a real millisecond has, in sixteenths
fn sc_frame ms:i64 real:i64
  s = static SCENE
  lc = s.u64[3]
  lr = s.u64[18]
  s.u64[3] = ms
  s.u64[18] = real
  if lr == 0
    sc_feed(0)
    ret
  end
  dr = real - lr
  dc = ms - lc
  if dr <= 0
    ret
  end
  if dr > 1000
    ret
  end
  if dc > 0
    k = clamp(dc * 16 / dr, 4, 512)
    v = s.u64[19]
    if v == 0
      v = k
    end
    if k > v
      v = v + (k - v) / 8
    else
      v = v - (v - k) / 8
    end
    s.u64[19] = v
  end
  ; a desktop that rests between pictures is not slow: what a picture took counts, not how long ago the last one was
  if rs(RS_ON) != 0
    dr = rs(RS_COST)
  end
  sc_feed(dr)
endfn

; level 0..3 by hand, or 0 - 1 to let the machine choose again
fn sc_pin lvl:i64
  s = static SCENE
  sc_init()
  if lvl < 0
    s.u64[7] = 0
    ret
  end
  s.u64[7] = imin(lvl, 3) + 1
  s.u64[1] = imin(lvl, 3)
endfn

fn sc_level -> i64
  s = static SCENE
  if s.u64[6] == 0
    ret 3
  end
  ret s.u64[1]
endfn

; ---------------------------------------------------------------- what is seen
; where the glass is, from the rows of assets/knot.bin (part 2: u16 empty pixels, u16 pixels of glass, to the end of each row), with
; the 32 pixels it may float to every side
fn sc_mask
  s = static SCENE
  if s.u64[0] != 0
    ret
  end
  s.u64[0] = 1
  a = static ASSETS
  q = (lv_part(2) + 16) / 2
  for y 0 1080
    r0 = imax(y - 32, 0) / SN_CH
    r1 = imin(y + 32, 1079) / SN_CH
    x = 0
    while x < 1920
      n = a.u16[q]
      m = a.u16[q + 1]
      q = q + 2
      if m != 0
        c0 = imax(x + n - 32, 0) / SN_CW
        c1 = imin(x + n + m + 31, 1919) / SN_CW
        bits = ((2 << c1) - 1) ^ ((1 << c0) - 1)
        r2 = r1 + 1
        for r r0 r2
          s.u64[SN_MASK + r] = s.u64[SN_MASK + r] | bits
        end
      end
      x = x + n + m
      if n + m == 0
        x = 1920
      end
    end
  end
  n = 0
  for r 0 SN_ROWS
    n = n + sc_bits(s.u64[SN_MASK + r])
  end
  s.u64[17] = n
endfn

; how many bits of v are set
fn sc_bits v:i64 -> i64
  n = 0
  while v != 0
    v = v & (v - 1)
    n = n + 1
  end
  ret n
endfn

; an edge at v of a painting n long, moved d inwards unless it lies at or beyond the painting's own edge
fn sc_in v:i64 n:i64 d:i64 -> i64
  if v <= 0
    ret 0
  end
  if v >= n
    ret n
  end
  ret clamp(v + d, 0, n)
endfn

; 1 while any of the lamp is in plain sight, 0 when all of it lies behind the frosted glass of windows that have come to rest. A window
; that is moving, fading or held by the pointer hides nothing: whatever it uncovers has to be right at once
fn sc_look -> i64
  s = static SCENE
  sc_mask()
  for r 0 SN_ROWS
    s.u64[SN_OVER + r] = 0
  end
  if gget(G_STAGE) == ST_DESK
    ox = (1920 - gget(G_W)) / 2
    oy = (1080 - gget(G_H)) / 2
    drag = gget(G_DRAG)
    for i 1 WMAXW
      ok = 0
      if wget(i, W_USED) != 0
        if i != drag
          if mo_px(mo.win_a + i) == 255
            if mo_px(mo.win_oy + i) == 0
              ok = 1
            end
          end
        end
      end
      x = mo_px(mo.win_x + i)
      y = mo_px(mo.win_y + i)
      w = mo_px(mo.win_w + i)
      h = mo_px(mo.win_h + i)
      if x != wget(i, W_X)
        ok = 0
      end
      if y != wget(i, W_Y)
        ok = 0
      end
      if w != wget(i, W_W)
        ok = 0
      end
      if h != wget(i, W_H)
        ok = 0
      end
      if ok != 0
        ; the cells that lie wholly under it; an edge inside the screen has round corners, which hide nothing
        c0 = (sc_in(x + ox, 1920, 8) + SN_CW - 1) / SN_CW
        c1 = sc_in(x + w + ox, 1920, 0 - 8) / SN_CW
        r0 = (sc_in(y + oy, 1080, 8) + SN_CH - 1) / SN_CH
        r1 = sc_in(y + h + oy, 1080, 0 - 8) / SN_CH
        if c1 > c0
          bits = ((1 << c1) - 1) ^ ((1 << c0) - 1)
          for r r0 r1
            s.u64[SN_OVER + r] = s.u64[SN_OVER + r] | bits
          end
        end
      end
    end
  end
  ; a sliver does not count: under a sixty-fourth of the lamp left over at the edge of a window is as good as hidden
  n = 0
  for r 0 SN_ROWS
    m = s.u64[SN_MASK + r]
    n = n + sc_bits(m ^ (m & s.u64[SN_OVER + r]))
  end
  if n * 64 > s.u64[17]
    ret 1
  end
  ret 0
endfn

; is it time to work the lamp out anew? ms is the lamp's clock: 0, or one that stands still, means the picture is to be finished and
; then left alone. Otherwise a new one is due when the last is older than the machine, the windows and the hand allow
fn sc_due ms:i64 -> i64
  s = static SCENE
  seen = sc_look()
  was = s.u64[11]
  s.u64[11] = seen
  s.u64[14] = seen
  p = sc_rate(sc_level())
  if seen == 0
    ; through frosted glass a few pictures a second are as good as all of them
    p = imax(p, 250)
  end
  if gget(G_DRAG) != 0
    ; a window under the hand comes first
    p = imax(p, 96)
  end
  p = imax(p, rs_lamp())
  s.u64[15] = p
  ; from real milliseconds to the clock's own
  if s.u64[19] != 0
    p = p * s.u64[19] / 16
  end
  ; frames that come no quicker than pictures are due need no kept picture: every one is new (sc_keeps)
  s.u64[21] = 0
  if ms - s.u64[20] < p
    s.u64[21] = 1
  end
  s.u64[20] = ms
  if rs(RS_ON) != 0
    ; the next picture may come before the next lamp: keep this one
    s.u64[21] = 1
  end
  rs_set(RS_LAMP, 1)
  due = 0
  if s.u64[10] != ((gget(G_W) << 16) | gget(G_H)) + 1
    due = 1
  end
  if seen > was
    due = 1
  end
  last = s.u64[8]
  if ms == last
    ; the clock stands still: the first picture after a moving one is the finished one (lv_paint)
    if s.u64[9] < 2
      due = 1
    end
  else
    if ms < last
      due = 1
    end
    if ms - last >= p
      due = 1
    end
  end
  if ms == last
    rs_set(RS_LAMP, 0)
  end
  if due == 0
    s.u64[13] = s.u64[13] + 1
    ret 0
  end
  if ms == last
    s.u64[9] = s.u64[9] + 1
  else
    s.u64[9] = 1
  end
  s.u64[8] = ms
  s.u64[12] = s.u64[12] + 1
  rs_set(RS_NEW, 1)
  ret 1
endfn

; keep the wallpaper that was just worked out, if the next frame may want it, and lay it back
fn sc_keep fb:buf
  rp_spoil()
  rps_set(8, 0)
  s = static SCENE
  d = static SCENEW
  if s.u64[21] == 0
    s.u64[10] = 0
    ret
  end
  n = (gget(G_W) * gget(G_H) + 1) / 2
  for i 0 n
    d.u64[i] = fb.u64[i]
  end
  sc_mark()
endfn
; a picture for this size of screen is kept (a card keeps its own)
fn sc_mark
  s = static SCENE
  s.u64[10] = ((gget(G_W) << 16) | gget(G_H)) + 1
endfn
; the next picture is due whatever the clock says
fn sc_fresh
  s = static SCENE
  s.u64[10] = 0
endfn
; the kept wallpaper, in the clip
fn sc_lay fb:buf
  d = static SCENEW
  W = gget(G_W)
  x0 = clx(0)
  n = clx(W) - x0
  y0 = cly(0)
  y1 = cly(gget(G_H))
  for y y0 y1
    o = y * W + x0
    if ((o | n) & 1) == 0
      o = o >> 1
      m = n >> 1
      for i 0 m
        fb.u64[o + i] = d.u64[o + i]
      end
    else
      for i 0 n
        fb.u32[o + i] = d.u32[o + i]
      end
    end
  end
endfn
fn sc_back fb:buf
  d = static SCENEW
  n = (gget(G_W) * gget(G_H) + 1) / 2
  for i 0 n
    fb.u64[i] = d.u64[i]
  end
endfn

; ---------------------------------------------------------------- when the desktop rests
; The host (boot/main.p) goes round all the time; rs_want says whether this round draws a picture, rs_drew hears what came of it. The
; longer nobody has touched anything, the fewer pictures, and the smaller the share of the time they may take on a slow machine:
;     a key, a button or the wheel in the last RS_PRESS ms, the pointer moving with a button held, or the
;     pointer coming onto another control in the last RS_LIT ms every RS_PACE ms, or as fast as the machine can
;     the pointer moving over things that do not answer         every 50 ms, half of the time at most. The pointer itself is laid over
;                                                               the picture (boot/cursor.p) and keeps its own, quicker pace
;     the first 20 seconds after that                           every 100 ms, a third at most
;     up to 2 minutes                                           every 200 ms, a quarter at most
;     after that                                                every 500 ms, a tenth at most, and the lamp stands still
; Where no lamp is due and the last two pictures were the same, only a look every RS_LOOK ms (or the pace, when that is longer).
; A program that drew (rs_news) is shown at once whatever the hour, so a film keeps its speed, and a game that fills the screen has
; every picture. With a graphics card a picture costs the processor little: it keeps the quick pace.
; The simulator never asks, so it draws as it always did.
static RST 256
const RS_ON 0
; real ms: of the last key or movement, of the last lamp, of the last picture without a new lamp
const RS_TH 1
const RS_TS 2
const RS_TL 3
; the last picture without a new lamp differed from the one before; a program drew
const RS_MOVES 4
const RS_NEWS 5
; the lamp is new in this picture; it is there and moves
const RS_NEW 6
const RS_LAMP 7
; when the next quick picture may be, when the last one began, how long it took, the time of this round
const RS_NEXT 8
const RS_T0 9
const RS_COST 10
const RS_NOW 11
; pictures drawn and rounds without one, since the start
const RS_N 12
const RS_SKIP 13
; real ms of the last key, button or wheel; a button is held; the pointer moved and no picture has been drawn since
const RS_TB 14
const RS_HELD 15
const RS_ASK 16
; the control under the pointer in the last picture, and when it became another: what it does then is short, and runs quickly
const RS_OVER 17
const RS_TV 18

const RS_PACE 16
const RS_HAND 3000
const RS_PRESS 1500
const RS_LIT 300
const RS_SLOW 20000
const RS_STOP 120000
const RS_LOOK 500

fn rs k:i64 -> i64
  s = static RST
  ret s.u64[k]
endfn
fn rs_set k:i64 v:i64
  s = static RST
  s.u64[k] = v
endfn

; every event of the hand (shell_event, shell/input.p): 1 the pointer moved, 2 a button went down, 3 up, the rest are presses too
fn rs_touch kind:i64
  if kind == 1
    ret
  end
  rs_set(RS_TB, rs(RS_NOW))
  if kind == 2
    rs_set(RS_HELD, 1)
  end
  if kind == 3
    rs_set(RS_HELD, 0)
  end
endfn

; the control under the pointer as this picture shows it (ux_draw, shell/ux.p), 0 for none
fn rs_over k:i64
  if k != rs(RS_OVER)
    rs_set(RS_OVER, k)
    rs_set(RS_TV, rs(RS_NOW))
  end
endfn

; 1 when nothing needs the quick pace
fn rs_calm -> i64
  d = rs(RS_NOW) - rs(RS_TH)
  if d < RS_HAND
    if rs(RS_NOW) - rs(RS_TB) < RS_PRESS
      ret 0
    end
    if rs(RS_NOW) - rs(RS_TV) < RS_LIT
      ret 0
    end
    if rs(RS_HELD) != 0
      if d < 300
        ret 0
      end
    end
  end
  if gq_on() != 0
    ret 0
  end
  if gf_win() != 0
    ret 0
  end
  ret 1
endfn

; ms from one picture to the next at rest
fn rs_pace -> i64
  d = rs(RS_NOW) - rs(RS_TH)
  c = rs(RS_COST)
  if d > RS_STOP
    ret imax(500, c * 10)
  end
  if d > RS_SLOW
    ret imax(200, c * 4)
  end
  if d > RS_HAND
    ret imax(100, c * 3)
  end
  ret imax(50, c * 2)
endfn

; the least ms between two pictures of the lamp when the processor draws it
fn rs_lamp -> i64
  if rs(RS_ON) == 0
    ret 0
  end
  if gq_on() != 0
    ret 0
  end
  if rs(RS_NOW) - rs(RS_TH) > RS_STOP
    ret 1000000000
  end
  if rs_calm() == 0
    ret 66
  end
  ret imax(66, rs_pace())
endfn

; something new waits to be shown: a program drew
fn rs_news
  rs_set(RS_NEWS, 1)
endfn

; now: real ms. hand: 1 when a key, a button or the pointer did something in this round. 1 when a picture is to be drawn
fn rs_want now:i64 hand:i64 -> i64
  if rs(RS_ON) == 0
    rs_set(RS_ON, 1)
    rs_set(RS_TH, now)
    rs_set(RS_TB, now)
  end
  rs_set(RS_NOW, now)
  if hand != 0
    rs_set(RS_TH, now)
    rs_set(RS_ASK, 1)
  end
  w = 0
  quick = 1 - rs_calm()
  if rs(RS_NEWS) != 0
    quick = 1
  end
  if quick != 0
    if now >= rs(RS_NEXT)
      w = 1
    end
  else
    pace = rs_pace()
    if now - rs(RS_T0) >= pace
      if (rs(RS_MOVES) | rs(RS_ASK)) != 0
        w = 1
      end
      if now - rs(RS_TL) >= imax(RS_LOOK, pace)
        w = 1
      end
      if rs(RS_LAMP) != 0
        if now - rs(RS_TS) >= sc_get(15)
          w = 1
        end
      end
    end
  end
  if w == 0
    rs_set(RS_SKIP, rs(RS_SKIP) + 1)
    ret 0
  end
  rs_set(RS_NEXT, imax(rs(RS_NEXT) + RS_PACE, now))
  rs_set(RS_T0, now)
  rs_set(RS_NEWS, 0)
  rs_set(RS_ASK, 0)
  rs_set(RS_NEW, 0)
  rs_set(RS_LAMP, 0)
  ret 1
endfn

; the picture is on the screen at now; differs: 1 when it was not the one before
fn rs_drew now:i64 differs:i64
  if rs(RS_ON) == 0
    ret
  end
  rs_set(RS_COST, now - rs(RS_T0))
  rs_set(RS_N, rs(RS_N) + 1)
  if rs(RS_NEW) != 0
    rs_set(RS_TS, rs(RS_T0))
    ret
  end
  rs_set(RS_TL, now)
  rs_set(RS_MOVES, differs)
endfn

; how many ticks of 10 ms the host may sleep when it drew nothing
fn rs_nap -> i64
  if rs(RS_NOW) - rs(RS_TH) > RS_HAND
    ret 3
  end
  ret 1
endfn

; ---------------------------------------------------------------- how high things float
; the height of window id in sixteenths of a level: 2 at rest, 3 in use, 5 in the hand. It gets there on a spring
fn sc_lift id:i64 -> i64
  z = 32
  if gget(G_FOCUS) == id
    z = 48
  end
  if gget(G_DRAG) == id
    z = 80
  end
  first = 0
  if mo_px(mo.win_z + id) == 0
    first = 1
  end
  if mo_px(mo.win_a + id) < 255
    first = 1
  end
  if first != 0
    ; a new window, or one that is still arriving or leaving, is at its height already: one motion at a time
    mo_set(mo.win_z + id, z)
    ret z
  end
  mo_follow(mo.win_z + id, z, 300, 30, mo_clock())
  ret clamp(mo_px(mo.win_z + id), 16, 96)
endfn
