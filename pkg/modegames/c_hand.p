; pkg/modegames, c_hand.p: presses, keys, controllers (shell/modegame.p turns them into keys) and time.
const MDG_KX 232      ; X of a controller
const MDG_KY 233
const MDG_KL 234
const MDG_KR 235

; where the keys begin on this page
fn mdg_first win:i64
  p = as_get(win, MDG_PAGE)
  f = 20 + as_get(win, MDG_ORD)
  if p == 2
    f = 20
  end
  if p == 3
    f = 70 + as_get(win, MDG_LIGHT)
  end
  if p == 4
    f = 60
  end
  as_set(win, MDG_FOC, f)
endfn

fn mdg_to win:i64 p:i64
  as_set(win, MDG_PAGE, p)
  as_set(win, MDG_TYPE, 0)
  as_set(win, MDG_FOC, 0)
  if p != 1
    as_set(win, MDG_QN, 0)
  end
  mdg_load(win)
endfn

fn mdg_page win:i64 g:i64
  if as_get(win, MDG_PAGE) != 4
    as_set(win, MDG_FROM, as_get(win, MDG_PAGE))
  end
  as_set(win, MDG_GAME, g)
  mdg_to(win, 4)
endfn

fn mdg_play win:i64 g:i64
  ; the search has found its game: the next letters begin a new one
  as_set(win, MDG_TYPE, 0)
  as_set(win, MDG_QN, 0)
  mds_play(mdg_app(g))
  ; what is open has changed: look again soon
  as_set(win, MDG_AGE, 100)
endfn

; one page on or back along the bar
fn mdg_turn win:i64 d:i64
  p = as_get(win, MDG_PAGE)
  if p == 4
    p = as_get(win, MDG_FROM)
  end
  mdg_to(win, (p + d + 4) % 4)
endfn

fn mdg_back win:i64
  p = as_get(win, MDG_PAGE)
  if as_get(win, MDG_TYPE) != 0
    as_set(win, MDG_TYPE, 0)
    as_set(win, MDG_QN, 0)
    as_set(win, MDG_FOC, 0)
    ret
  end
  if p == 4
    g = as_get(win, MDG_GAME)
    mdg_to(win, as_get(win, MDG_FROM))
    as_set(win, MDG_FOC, 20 + g)
    ret
  end
  if p != 0
    mdg_to(win, 0)
  end
endfn

; control id does what it is for. how 1: from the keys, where Enter on a game plays it at once; a press opens its page
fn mdg_do win:i64 id:i64 how:i64
  if id >= 10
    if id < 14
      mdg_to(win, id - 10)
      ret
    end
  end
  if id == 14
    if as_get(win, MDG_PAGE) != 1
      mdg_to(win, 1)
    end
    as_set(win, MDG_TYPE, 1)
    as_set(win, MDG_FOC, 14)
    ret
  end
  if id >= 20
    if id < 20 + MDG_ALL
      if how == 1
        mdg_play(win, id - 20)
      else
        mdg_page(win, id - 20)
      end
      ret
    end
  end
  if id >= 40
    if id < 40 + MDG_ALL
      mdg_play(win, id - 40)
      ret
    end
  end
  if id >= 50
    if id < 55
      as_set(win, MDG_FILT, id - 50)
      as_set(win, MDG_FOC, id)
      ret
    end
  end
  if id == 60
    mdg_play(win, as_get(win, MDG_GAME))
  end
  if id == 61
    w = launch(mdg_app(as_get(win, MDG_GAME)))
    mds_leave()
  end
  if id >= 70
    if id < 72
      as_set(win, MDG_LIGHT, id - 70)
      as_set(win, MDG_FOC, id)
      mdg_keep(win)
    end
  end
  if id >= 72
    if id < 75
      as_set(win, MDG_SIZE, id - 72)
      as_set(win, MDG_FOC, id)
      mdg_keep(win)
    end
  end
  if id == 75
    w = launch(A_SET)
    mds_leave()
  end
endfn

fn mdg_click win:i64 id:i64 x:i64 y:i64
  if id != 14
    as_set(win, MDG_TYPE, 0)
  end
  if id == 0
    ret
  end
  mdg_do(win, id, 0)
endfn

; the arrow keys: the nearest control that lies that way. c 200 left, 201 right, 202 up, 203 down
fn mdg_move win:i64 c:i64
  f = static MDG_F
  n = f.u64[0]
  cur = as_get(win, MDG_FOC)
  a = 0 - 1
  for i 0 n
    if f.u64[1 + i * 5] == cur
      a = 1 + i * 5
    end
  end
  if a < 0
    as_set(win, MDG_FOC, 0)
    ret
  end
  best = 0
  bd = 1 << 40
  for i 0 n
    o = 1 + i * 5
    if o != a
      d = mdg_gap(a, o, c)
      if d >= 0
        if d < bd
          bd = d
          best = f.u64[o]
        end
      end
    end
  end
  if best != 0
    as_set(win, MDG_FOC, best)
  end
endfn
; how far control o lies from control a in direction c, -1 when it does not lie that way at all
fn mdg_gap a:i64 o:i64 c:i64 -> i64
  f = static MDG_F
  ax = f.u64[a + 1]
  ay = f.u64[a + 2]
  aw = f.u64[a + 3]
  ah = f.u64[a + 4]
  bx = f.u64[o + 1]
  by = f.u64[o + 2]
  bw = f.u64[o + 3]
  bh = f.u64[o + 4]
  if c >= 202
    ; up and down as left and right, turned
    t = ax
    ax = ay
    ay = t
    t = aw
    aw = ah
    ah = t
    t = bx
    bx = by
    by = t
    t = bw
    bw = bh
    bh = t
  end
  d = 0
  if c & 1 == 0
    d = ax - (bx + bw)
  else
    d = bx - (ax + aw)
  end
  if d < 0 - 8
    ret 0 - 1
  end
  ; beside the way: nothing while the two overlap
  e = imax(by - (ay + ah), ay - (by + bh))
  if e < 0
    e = 0
  end
  if c < 202
    if e > 0
      ; left and right stay in the row
      ret 0 - 1
    end
  end
  ret imax(d, 0) * 4 + e * 8 + mdg_abs(ay * 2 + ah - by * 2 - bh) / 4
endfn

fn mdg_key win:i64 c:i64 mods:i64
  ; Enter is 10 from a keyboard and 13 from the simulator's script
  if c == 10
    c = 13
  end
  if c == 27
    mdg_back(win)
    ret
  end
  typing = as_get(win, MDG_TYPE)
  if c == MDG_KL
    mdg_turn(win, 0 - 1)
    ret
  end
  if c == MDG_KR
    mdg_turn(win, 1)
    ret
  end
  if c == 9
    if (mods & 8) != 0
      mdg_turn(win, 0 - 1)
    else
      mdg_turn(win, 1)
    end
    ret
  end
  if c == MDG_KY
    mdg_do(win, 14, 1)
    ret
  end
  foc = as_get(win, MDG_FOC)
  if typing != 0
    if c == 13
      ; the first that fits is what was meant
      mdg_found(win)
      ret
    end
    if c != 202
      if c != 203
        q = static MDG_Q
        n = ln_edit(q, as_get(win, MDG_QN), 24, c)
        as_set(win, MDG_QN, n)
        ret
      end
    end
    as_set(win, MDG_TYPE, 0)
  end
  if c >= 200
    if c <= 203
      mdg_move(win, c)
      ret
    end
  end
  if c == 13
    mdg_do(win, foc, 1)
    ret
  end
  game = 0 - 1
  if foc >= 20
    if foc < 20 + MDG_ALL
      game = foc - 20
    end
  end
  if c == 32
    c = MDG_KX
  end
  if c == MDG_KX
    if game >= 0
      mdg_page(win, game)
    else
      if foc < 20
        mdg_do(win, foc, 1)
      end
    end
    ret
  end
  ; letters begin a search
  if mods & 7 == 0
    if c > 32
      if c < 127
        mdg_do(win, 14, 1)
        q = static MDG_Q
        as_set(win, MDG_QN, ln_edit(q, as_get(win, MDG_QN), 24, c))
      end
    end
  end
endfn

; Enter in the search: the first game it has found is what the keys are on
fn mdg_found win:i64
  as_set(win, MDG_TYPE, 0)
  for o 0 MDG_ALL
    g = as_get(win, MDG_ORD + o)
    if mdg_fits(win, g, as_get(win, MDG_FILT)) != 0
      if mdg_named(win, g) != 0
        as_set(win, MDG_FOC, 20 + g)
        ret
      end
    end
  end
endfn

; what is open is asked every half second, the numbers are read again every two seconds: a game just won shows
fn mdg_tick win:i64
  a = as_get(win, MDG_AGE) + 1
  as_set(win, MDG_AGE, a)
  if a % 4 == 0
    mdg_load(win)
  end
endfn
