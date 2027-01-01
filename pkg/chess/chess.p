; pkg/chess: Chess. You against the computer (three strengths), or two people at one board. The rules are complete: castling,
; taking en passant, promotion to any piece, check, checkmate, stalemate, the fifty-move rule and bare kings. Not here yet: a
; draw by repeating a position three times, and clocks.
; A square is 0 (a8) to 63 (h1), eight to a row from the top as White sees the board. A piece is 1 pawn, 2 knight, 3 bishop,
; 4 rook, 5 queen, 6 king, plus 8 when it is black. The board is in cells CHS_B on; the part that thinks works on a copy
; (CHS_E: 64 squares, then whose move, castling rights, en passant square + 1, moves since a capture or pawn move, both kings).
; A move is from | to << 6 | promotion << 12 (1 knight to 4 queen) | kind << 15 (1 en passant, 2 castling, 3 a pawn's two steps).
const CHS_SEL 5      ; the square picked, + 1
const CHS_MODE 6     ; the computer plays 0 Black, 1 White, 2 nobody
const CHS_LEVEL 7
const CHS_THINK 9    ; ticks until the computer moves, 0 when it is not its turn
const CHS_CUR 10     ; the square the keys are on, + 1
const CHS_PROMO 11   ; a pawn waits to be promoted: (from | to << 8) + 65536
const CHS_BEGUN 14
const CHS_T0 15
const CHS_HINT 17    ; a suggested move: (from | to << 8) + 65536
const CHS_DEST 20    ; where the picked piece may go, one bit a square
; from here on a move can be taken back
const CHS_SIDE 24    ; 0 White to move, 1 Black
const CHS_CAS 25     ; castling still allowed: 1 White short, 2 White long, 4 Black short, 8 Black long
const CHS_EP 26
const CHS_HALF 27
const CHS_LAST 28    ; the last move: (from | to << 8) + 65536
const CHS_PLY 29     ; moves made, counting both sides
const CHS_CHECK 30
const CHS_ST 31      ; 0 playing, 1 checkmate, 2 stalemate, 3 fifty moves, 4 bare kings
const CHS_B 32
const CHS_UN 72
static CHS_E 128
static CHS_K 256
static CHS_M 16384
static CHS_H 57600
static CHS_G 64

; ---------------------------------------------------------------- the rules, on the copy b
; is square sq attacked by a piece of side by
fn chs_att b:buf sq:i64 by:i64 -> i64
  f = sq & 7
  r = sq >> 3
  for d 0 8
    dx = ((0x00221102 >> (d * 4)) & 15) - 1
    dy = ((0x02020211 >> (d * 4)) & 15) - 1
    x = f + dx
    y = r + dy
    dist = 1
    loop
      if x < 0
        break
      end
      if y < 0
        break
      end
      if x > 7
        break
      end
      if y > 7
        break
      end
      p = b[y * 8 + x]
      if p != 0
        if p >> 3 == by
          t = p & 7
          if t == 5
            ret 1
          end
          if d < 4
            if t == 4
              ret 1
            end
          else
            if t == 3
              ret 1
            end
          end
          if dist == 1
            if t == 6
              ret 1
            end
            if t == 1
              if d >= 4
                ; a white pawn attacks the row above it, a black one the row below
                if by == 0
                  if dy == 1
                    ret 1
                  end
                else
                  if dy == 0 - 1
                    ret 1
                  end
                end
              end
            end
          end
        end
        break
      end
      x += dx
      y += dy
      dist += 1
    end
  end
  for d 0 8
    x = f + ((0x10013443 >> (d * 4)) & 15) - 2
    y = r + ((0x01344310 >> (d * 4)) & 15) - 2
    if x >= 0
      if y >= 0
        if x < 8
          if y < 8
            if b[y * 8 + x] == (by << 3) | 2
              ret 1
            end
          end
        end
      end
    end
  end
  ret 0
endfn

; one step of a knight (a bit 12) or king from a & 63 in direction (a >> 8) & 7; a bit 13: only when it takes
fn chs_step b:buf ml:buf32 n:i64 a:i64 -> i64
  sq = a & 63
  d = (a >> 8) & 7
  dx = ((0x00221102 >> (d * 4)) & 15) - 1
  dy = ((0x02020211 >> (d * 4)) & 15) - 1
  if (a >> 12) & 1 != 0
    dx = ((0x10013443 >> (d * 4)) & 15) - 2
    dy = ((0x01344310 >> (d * 4)) & 15) - 2
  end
  x = (sq & 7) + dx
  y = (sq >> 3) + dy
  if x < 0
    ret n
  end
  if y < 0
    ret n
  end
  if x > 7
    ret n
  end
  if y > 7
    ret n
  end
  to = y * 8 + x
  q = b[to]
  if q != 0
    if q >> 3 == b[64]
      ret n
    end
  else
    if (a >> 13) & 1 != 0
      ret n
    end
  end
  ml[n] = sq | (to << 6)
  ret n + 1
endfn

; the same along a line, for bishop, rook and queen
fn chs_slide b:buf ml:buf32 n:i64 a:i64 -> i64
  sq = a & 63
  d = (a >> 8) & 7
  dx = ((0x00221102 >> (d * 4)) & 15) - 1
  dy = ((0x02020211 >> (d * 4)) & 15) - 1
  x = (sq & 7) + dx
  y = (sq >> 3) + dy
  loop
    if x < 0
      break
    end
    if y < 0
      break
    end
    if x > 7
      break
    end
    if y > 7
      break
    end
    to = y * 8 + x
    q = b[to]
    if q != 0
      if q >> 3 != b[64]
        ml[n] = sq | (to << 6)
        n += 1
      end
      break
    end
    if (a >> 13) & 1 == 0
      ml[n] = sq | (to << 6)
      n += 1
    end
    x += dx
    y += dy
  end
  ret n
endfn

; a pawn's move m, four times over when it reaches the last row
fn chs_padd ml:buf32 n:i64 m:i64 last:i64 -> i64
  if last == 0
    ml[n] = m
    ret n + 1
  end
  for k 0 4
    ml[n + k] = m | ((4 - k) << 12)
  end
  ret n + 4
endfn

fn chs_pawn b:buf ml:buf32 n:i64 a:i64 -> i64
  sq = a & 63
  caps = (a >> 8) & 1
  side = b[64]
  r = sq >> 3
  f = sq & 7
  fwd = sq - 8
  last = 0
  home = 0
  if side == 0
    if r == 1
      last = 1
    end
    if r == 6
      home = 1
    end
  else
    fwd = sq + 8
    if r == 6
      last = 1
    end
    if r == 1
      home = 1
    end
  end
  if caps == 0
    if b[fwd] == 0
      n = chs_padd(ml, n, sq | (fwd << 6), last)
      if home != 0
        f2 = fwd * 2 - sq
        if b[f2] == 0
          ml[n] = sq | (f2 << 6) | (3 << 15)
          n += 1
        end
      end
    end
  end
  for k 0 2
    x = f + k * 2 - 1
    if x >= 0
      if x < 8
        to = fwd + k * 2 - 1
        q = b[to]
        if q != 0
          if q >> 3 != side
            n = chs_padd(ml, n, sq | (to << 6), last)
          end
        else
          if b[66] == to + 1
            ml[n] = sq | (to << 6) | (1 << 15)
            n += 1
          end
        end
      end
    end
  end
  ret n
endfn

fn chs_castle b:buf ml:buf32 n:i64 -> i64
  side = b[64]
  ks = 60
  c = b[65]
  if side != 0
    ks = 4
    c = c >> 2
  end
  if c & 3 == 0
    ret n
  end
  if b[ks] != (side << 3) | 6
    ret n
  end
  if chs_att(b, ks, side ^ 1) != 0
    ret n
  end
  rook = (side << 3) | 4
  if c & 1 != 0
    if b[ks + 1] + b[ks + 2] == 0
      if b[ks + 3] == rook
        if chs_att(b, ks + 1, side ^ 1) == 0
          ml[n] = ks | ((ks + 2) << 6) | (2 << 15)
          n += 1
        end
      end
    end
  end
  if c & 2 != 0
    if b[ks - 1] + b[ks - 2] + b[ks - 3] == 0
      if b[ks - 4] == rook
        if chs_att(b, ks - 1, side ^ 1) == 0
          ml[n] = ks | ((ks - 2) << 6) | (2 << 15)
          n += 1
        end
      end
    end
  end
  ret n
endfn

; every move the pieces can make, not yet asking whether the king is left in check; caps 1: only moves that take
fn chs_gen b:buf ml:buf32 caps:i64 -> i64
  n = 0
  side = b[64]
  for sq 0 64
    p = b[sq]
    if p != 0
      if p >> 3 == side
        t = p & 7
        if t == 1
          n = chs_pawn(b, ml, n, sq | (caps << 8))
        end
        if t == 2
          for d 0 8
            n = chs_step(b, ml, n, sq | (d << 8) | (1 << 12) | (caps << 13))
          end
        end
        if t == 6
          for d 0 8
            n = chs_step(b, ml, n, sq | (d << 8) | (caps << 13))
          end
        end
        if t >= 3
          if t <= 5
            for d 0 8
              ok = 1
              if t == 4
                if d >= 4
                  ok = 0
                end
              end
              if t == 3
                if d < 4
                  ok = 0
                end
              end
              if ok != 0
                n = chs_slide(b, ml, n, sq | (d << 8) | (caps << 13))
              end
            end
          end
        end
      end
    end
  end
  if caps == 0
    n = chs_castle(b, ml, n)
  end
  ret n
endfn

; make move m on b; what is needed to take it back is kept in CHS_K at ply
fn chs_make b:buf m:i64 ply:i64
  k = static CHS_K
  o = ply * 8
  from = m & 63
  to = (m >> 6) & 63
  pr = (m >> 12) & 7
  fl = (m >> 15) & 3
  side = b[64]
  p = b[from]
  cap = b[to]
  k[o] = cap
  k[o + 1] = b[65]
  k[o + 2] = b[66]
  k[o + 3] = b[67]
  k[o + 4] = p
  b[to] = p
  b[from] = 0
  if fl == 1
    if side == 0
      b[to + 8] = 0
    else
      b[to - 8] = 0
    end
  end
  if fl == 2
    if to > from
      b[from + 1] = b[from + 3]
      b[from + 3] = 0
    else
      b[from - 1] = b[from - 4]
      b[from - 4] = 0
    end
  end
  if pr != 0
    b[to] = (p & 8) | (pr + 1)
  end
  b[66] = 0
  if fl == 3
    b[66] = (from + to) / 2 + 1
  end
  c = b[65]
  if p & 7 == 6
    b[68 + side] = to
    if side == 0
      c = c & 12
    else
      c = c & 3
    end
  end
  if from == 63
    c = c & 14
  end
  if to == 63
    c = c & 14
  end
  if from == 56
    c = c & 13
  end
  if to == 56
    c = c & 13
  end
  if from == 7
    c = c & 11
  end
  if to == 7
    c = c & 11
  end
  if from == 0
    c = c & 7
  end
  if to == 0
    c = c & 7
  end
  b[65] = c
  h = imin(b[67] + 1, 200)
  if p & 7 == 1
    h = 0
  end
  if cap != 0
    h = 0
  end
  b[67] = h
  b[64] = side ^ 1
endfn

fn chs_unmake b:buf m:i64 ply:i64
  k = static CHS_K
  o = ply * 8
  from = m & 63
  to = (m >> 6) & 63
  fl = (m >> 15) & 3
  side = b[64] ^ 1
  b[64] = side
  p = k[o + 4]
  b[from] = p
  b[to] = k[o]
  if fl == 1
    if side == 0
      b[to + 8] = 9
    else
      b[to - 8] = 1
    end
  end
  if fl == 2
    if to > from
      b[from + 3] = b[from + 1]
      b[from + 1] = 0
    else
      b[from - 4] = b[from - 1]
      b[from - 1] = 0
    end
  end
  b[65] = k[o + 1]
  b[66] = k[o + 2]
  b[67] = k[o + 3]
  if p & 7 == 6
    b[68 + side] = from
  end
endfn

; the moves the rules allow, in the list of ply; how many
fn chs_legal b:buf ply:i64 -> i64
  mm = static CHS_M
  o = ply * 1024
  ml = slice mm o 1024
  n = chs_gen(b, ml, 0)
  side = b[64]
  k = 0
  for i 0 n
    m = ml.u32[i]
    chs_make(b, m, ply)
    if chs_att(b, b[68 + side], side ^ 1) == 0
      ml.u32[k] = m
      k += 1
    end
    chs_unmake(b, m, ply)
  end
  ret k
endfn

; ---------------------------------------------------------------- the computer's play
fn chs_worth t:i64 -> i64
  if t == 1
    ret 100
  end
  if t == 2
    ret 320
  end
  if t == 3
    ret 330
  end
  if t == 4
    ret 500
  end
  if t == 5
    ret 900
  end
  ret 0
endfn

; how good the position is for the side to move: the pieces, and where they stand
fn chs_eval b:buf -> i64
  s = 0
  for sq 0 64
    p = b[sq]
    if p != 0
      t = p & 7
      x = sq & 7
      y = sq >> 3
      cf = imin(x, 7 - x)
      cr = imin(y, 7 - y)
      v = chs_worth(t)
      if t == 1
        adv = 6 - y
        if p >> 3 != 0
          adv = y - 1
        end
        v += adv * 5 + cf * 4
        if adv >= 4
          v += adv * 8
        end
      end
      if t == 2
        v += (cf + cr) * 9
      end
      if t == 3
        v += (cf + cr) * 5
      end
      if t == 5
        v += cf + cr
      end
      if t == 6
        v = 0 - cr * 10
        if cf <= 1
          v += 12
        end
      end
      if p >> 3 == 0
        s += v
      else
        s -= v
      end
    end
  end
  if b[64] != 0
    s = 0 - s
  end
  ret s
endfn

; the moves that take the most with the least come first: the search then has less to look at
fn chs_order b:buf ml:buf32 n:i64
  for i 0 n
    m = ml[i]
    key = 0
    cap = b[(m >> 6) & 63] & 7
    if cap != 0
      key = 100 + cap * 8 - (b[m & 63] & 7)
    end
    if (m >> 12) & 7 != 0
      key += 60
    end
    ml[i] = m | (key << 20)
  end
  for i 1 n
    v = ml[i]
    j = i
    while j > 0
      if ml[j - 1] >= v
        break
      end
      ml[j] = ml[j - 1]
      j -= 1
    end
    ml[j] = v
  end
  for i 0 n
    ml[i] = ml[i] & 0xfffff
  end
endfn

; after the last move thought through: go on while pieces can be taken, so that no piece is counted that is about to fall
fn chs_quiet b:buf al:i64 be:i64 ply:i64 -> i64
  s = chs_eval(b)
  if ply >= 15
    ret s
  end
  if s >= be
    ret s
  end
  if s > al
    al = s
  end
  mm = static CHS_M
  o = ply * 1024
  ml = slice mm o 1024
  n = chs_gen(b, ml, 1)
  chs_order(b, ml, n)
  side = b[64]
  for i 0 n
    m = ml.u32[i]
    chs_make(b, m, ply)
    if chs_att(b, b[68 + side], side ^ 1) == 0
      s = 0 - chs_quiet(b, 0 - be, 0 - al, ply + 1)
      chs_unmake(b, m, ply)
      if s > al
        al = s
      end
      if al >= be
        break
      end
    else
      chs_unmake(b, m, ply)
    end
  end
  ret al
endfn

fn chs_search b:buf d:i64 al:i64 be:i64 ply:i64 -> i64
  if d <= 0
    ret chs_quiet(b, al, be, ply)
  end
  mm = static CHS_M
  o = ply * 1024
  ml = slice mm o 1024
  n = chs_gen(b, ml, 0)
  chs_order(b, ml, n)
  side = b[64]
  any = 0
  for i 0 n
    m = ml.u32[i]
    chs_make(b, m, ply)
    if chs_att(b, b[68 + side], side ^ 1) == 0
      any = 1
      s = 0 - chs_search(b, d - 1, 0 - be, 0 - al, ply + 1)
      chs_unmake(b, m, ply)
      if s > al
        al = s
      end
      if al >= be
        break
      end
    else
      chs_unmake(b, m, ply)
    end
  end
  if any == 0
    if chs_att(b, b[68 + side], side ^ 1) != 0
      ret ply - 30000
    end
    ret 0
  end
  ret al
endfn

; the best move for the side to move on b, looking d moves ahead; noise makes a weak player choose less well. 0: no move
fn chs_think b:buf d:i64 noise:i64 -> i64
  mm = static CHS_M
  ml = slice mm 0 1024
  n = chs_legal(b, 0)
  chs_order(b, ml, n)
  best = 0
  bs = 0 - 100000
  for i 0 n
    m = ml.u32[i]
    chs_make(b, m, 0)
    lim = bs
    if noise != 0
      lim = 0 - 32000
    end
    if lim < 0 - 32000
      lim = 0 - 32000
    end
    s = 0 - chs_search(b, d - 1, 0 - 32000, 0 - lim, 1)
    chs_unmake(b, m, 0)
    if noise != 0
      s += gm_rand(noise)
    end
    if s > bs
      bs = s
      best = m
    end
  end
  ret best
endfn

; ---------------------------------------------------------------- the game in the window
fn chs_load win:i64
  b = static CHS_E
  for i 0 64
    p = as_get(win, CHS_B + i)
    b[i] = p
    if p == 6
      b[68] = i
    end
    if p == 14
      b[69] = i
    end
  end
  b[64] = as_get(win, CHS_SIDE)
  b[65] = as_get(win, CHS_CAS)
  b[66] = as_get(win, CHS_EP)
  b[67] = as_get(win, CHS_HALF)
endfn

fn chs_store win:i64
  b = static CHS_E
  for i 0 64
    as_set(win, CHS_B + i, b[i])
  end
  as_set(win, CHS_SIDE, b[64])
  as_set(win, CHS_CAS, b[65])
  as_set(win, CHS_EP, b[66])
  as_set(win, CHS_HALF, b[67])
endfn

; is this side played by a person
fn chs_person win:i64 side:i64 -> i64
  m = as_get(win, CHS_MODE)
  if m == 2
    ret 1
  end
  if m == side
    ret 1
  end
  ret 0
endfn

; if it is the computer's turn, let it move in a moment (the window is drawn first)
fn chs_wake win:i64
  as_set(win, CHS_THINK, 0)
  if as_get(win, CHS_ST) != 0
    ret
  end
  if chs_person(win, as_get(win, CHS_SIDE)) == 0
    as_set(win, CHS_THINK, 4)
  end
endfn

fn chs_new win:i64
  mode = as_get(win, CHS_MODE)
  lv = as_get(win, CHS_LEVEL)
  for i 0 126
    as_set(win, i, 0)
  end
  as_set(win, CHS_MODE, mode)
  as_set(win, CHS_LEVEL, lv)
  ; the back rows: rook knight bishop queen king bishop knight rook
  for i 0 8
    t = (0x42365324 >> (i * 4)) & 15
    as_set(win, CHS_B + i, t + 8)
    as_set(win, CHS_B + 8 + i, 9)
    as_set(win, CHS_B + 48 + i, 1)
    as_set(win, CHS_B + 56 + i, t)
  end
  as_set(win, CHS_CAS, 15)
  gm_undo_reset(win)
  chs_wake(win)
endfn

fn chs_init win:i64
  as_set(win, CHS_LEVEL, 1)
  chs_new(win)
endfn

; can neither side give mate any more: only kings, or one knight or bishop beside them
fn chs_bare b:buf -> i64
  minor = 0
  for i 0 64
    t = b[i] & 7
    if t == 1
      ret 0
    end
    if t >= 4
      if t <= 5
        ret 0
      end
    end
    if t == 2
      minor += 1
    end
    if t == 3
      minor += 1
    end
  end
  if minor <= 1
    ret 1
  end
  ret 0
endfn

; write move m, about to be made on b, into the list of moves: Ng1-f3, e4xd5, O-O, e7-e8=Q
fn chs_note win:i64 b:buf m:i64 -> i64
  h = static CHS_H
  o = win * 3600 + imin(as_get(win, CHS_PLY), 299) * 12
  from = m & 63
  to = (m >> 6) & 63
  n = 0
  if (m >> 15) & 3 == 2
    h[o] = 79
    h[o + 1] = 45
    h[o + 2] = 79
    n = 3
    if to < from
      h[o + 3] = 45
      h[o + 4] = 79
      n = 5
    end
    ret n
  end
  t = b[from] & 7
  if t > 1
    h[o] = (0x4b5152424e >> ((t - 2) * 8)) & 255
    n = 1
  end
  h[o + n] = 97 + (from & 7)
  h[o + n + 1] = 56 - (from >> 3)
  sep = 45
  if b[to] != 0
    sep = 120
  end
  if (m >> 15) & 3 == 1
    sep = 120
  end
  h[o + n + 2] = sep
  h[o + n + 3] = 97 + (to & 7)
  h[o + n + 4] = 56 - (to >> 3)
  n += 5
  pr = (m >> 12) & 7
  if pr != 0
    h[o + n] = 61
    h[o + n + 1] = (0x5152424e >> ((pr - 1) * 8)) & 255
    n += 2
  end
  ret n
endfn

; the game is over: count it, when it was against the computer
fn chs_over win:i64 st:i64
  as_set(win, CHS_ST, st)
  if as_get(win, CHS_MODE) == 2
    ret
  end
  if as_get(win, CHS_BEGUN) == 0
    ret
  end
  if st == 1
    ; the side to move is mated
    if chs_person(win, as_get(win, CHS_SIDE)) == 0
      gm_win(GM_CHESS, imax((gget(G_TICK) - as_get(win, CHS_T0)) / 30, 1), 0)
    else
      gm_lose(GM_CHESS)
    end
  else
    gm_draw(GM_CHESS)
  end
endfn

; make move m in the window
fn chs_do win:i64 m:i64
  b = static CHS_E
  h = static CHS_H
  gm_undo_push(win, CHS_SIDE, CHS_UN)
  chs_load(win)
  ply = as_get(win, CHS_PLY)
  o = win * 3600 + imin(ply, 299) * 12
  n = chs_note(win, b, m)
  chs_make(b, m, 0)
  side = b[64]
  left = chs_legal(b, 0)
  chk = chs_att(b, b[68 + side], side ^ 1)
  if chk != 0
    h[o + n] = 43
    if left == 0
      h[o + n] = 35
    end
    n += 1
  end
  h[o + 11] = n
  chs_store(win)
  as_set(win, CHS_LAST, ((m & 63) | (((m >> 6) & 63) << 8)) + 65536)
  as_set(win, CHS_PLY, ply + 1)
  as_set(win, CHS_CHECK, chk)
  as_set(win, CHS_SEL, 0)
  as_set(win, CHS_DEST, 0)
  as_set(win, CHS_HINT, 0)
  as_set(win, CHS_PROMO, 0)
  if left == 0
    if chk != 0
      chs_over(win, 1)
    else
      chs_over(win, 2)
    end
  else
    if b[67] >= 100
      chs_over(win, 3)
    else
      if chs_bare(b) != 0
        chs_over(win, 4)
      end
    end
  end
  chs_wake(win)
endfn

; a person's move from..to (pr: what a pawn becomes, 0 not said yet); 1 when it was made or waits for that choice
fn chs_move win:i64 from:i64 to:i64 pr:i64 -> i64
  b = static CHS_E
  mm = static CHS_M
  chs_load(win)
  n = chs_legal(b, 0)
  for i 0 n
    m = mm.u32[i]
    if m & 63 == from
      if (m >> 6) & 63 == to
        mp = (m >> 12) & 7
        if mp != 0
          if pr == 0
            as_set(win, CHS_PROMO, (from | (to << 8)) + 65536)
            ret 1
          end
        end
        if mp == pr
          if as_get(win, CHS_BEGUN) == 0
            if as_get(win, CHS_MODE) != 2
              as_set(win, CHS_BEGUN, 1)
              as_set(win, CHS_T0, gget(G_TICK))
              gm_begin(GM_CHESS)
            end
          end
          chs_do(win, m)
          ret 1
        end
      end
    end
  end
  ret 0
endfn

; pick the piece on sq: remember where it may go
fn chs_select win:i64 sq:i64
  b = static CHS_E
  mm = static CHS_M
  chs_load(win)
  n = chs_legal(b, 0)
  dest = 0
  for i 0 n
    m = mm.u32[i]
    if m & 63 == sq
      dest = dest | (1 << ((m >> 6) & 63))
    end
  end
  as_set(win, CHS_SEL, sq + 1)
  as_set(win, CHS_DEST, dest)
endfn

; a press on square sq
fn chs_press win:i64 sq:i64
  if as_get(win, CHS_ST) != 0
    ret
  end
  if as_get(win, CHS_PROMO) != 0
    as_set(win, CHS_PROMO, 0)
  end
  side = as_get(win, CHS_SIDE)
  if chs_person(win, side) == 0
    ret
  end
  as_set(win, CHS_HINT, 0)
  sel = as_get(win, CHS_SEL) - 1
  if sel >= 0
    if (as_get(win, CHS_DEST) >> sq) & 1 != 0
      chs_move(win, sel, sq, 0)
      ret
    end
  end
  as_set(win, CHS_SEL, 0)
  as_set(win, CHS_DEST, 0)
  p = as_get(win, CHS_B + sq)
  if p != 0
    if p >> 3 == side
      if sel != sq
        chs_select(win, sq)
      end
    end
  end
endfn

; how far the computer looks ahead
fn chs_depth win:i64 -> i64
  lv = as_get(win, CHS_LEVEL)
  if lv == 0
    ret 1
  end
  if lv == 1
    ret 2
  end
  ret 4
endfn

fn chs_tick win:i64
  gm_beat(win, CHS_T0)
  t = as_get(win, CHS_THINK)
  if t == 0
    ret
  end
  as_set(win, CHS_THINK, t - 1)
  if t > 1
    ret
  end
  if as_get(win, CHS_ST) != 0
    ret
  end
  b = static CHS_E
  chs_load(win)
  gm_tseed()
  noise = 0
  if as_get(win, CHS_LEVEL) == 0
    noise = 120
  end
  if as_get(win, CHS_PLY) < 2
    ; not the same first move every game
    noise = imax(noise, 30)
  end
  m = chs_think(b, chs_depth(win), noise)
  if m != 0
    chs_do(win, m)
  end
endfn

fn chs_undo win:i64
  as_set(win, CHS_PROMO, 0)
  if gm_undo_pop(win, CHS_SIDE, CHS_UN) == 0
    ret
  end
  ; back to a person's turn: against the computer that is two moves
  if chs_person(win, as_get(win, CHS_SIDE)) == 0
    gm_undo_pop(win, CHS_SIDE, CHS_UN)
  end
  as_set(win, CHS_SEL, 0)
  as_set(win, CHS_DEST, 0)
  as_set(win, CHS_HINT, 0)
  chs_wake(win)
endfn

fn chs_hint win:i64
  if as_get(win, CHS_ST) != 0
    ret
  end
  if chs_person(win, as_get(win, CHS_SIDE)) == 0
    ret
  end
  b = static CHS_E
  chs_load(win)
  m = chs_think(b, 2, 0)
  if m != 0
    as_set(win, CHS_HINT, ((m & 63) | (((m >> 6) & 63) << 8)) + 65536)
    as_set(win, CHS_SEL, 0)
    as_set(win, CHS_DEST, 0)
  end
endfn

fn chs_mode win:i64 m:i64
  as_set(win, CHS_MODE, m)
  as_set(win, CHS_SEL, 0)
  as_set(win, CHS_DEST, 0)
  chs_wake(win)
endfn

; ---------------------------------------------------------------- the picture
; one part of a piece, on a grid of 64 to a square; CHS_G holds the corner, the size of a square, the colour and how much
; larger the part is drawn (the dark edge of a white piece)
fn chs_r px:i64 py:i64 pw:i64 ph:i64 pr:i64
  g = static CHS_G
  s = g.u64[2]
  e = g.u64[4]
  rrect(g.u64[0] + px * s / 64 - e, g.u64[1] + py * s / 64 - e, pw * s / 64 + 2 * e, ph * s / 64 + 2 * e, pk(pr * s / 64 + e, g.u64[3], 256))
endfn

fn chs_shape t:i64
  if t == 1
    chs_r(24, 14, 16, 16, 8)
    chs_r(26, 28, 12, 14, 2)
    chs_r(21, 38, 22, 8, 3)
  end
  if t == 2
    chs_r(33, 7, 7, 10, 2)
    chs_r(20, 11, 24, 17, 7)
    chs_r(11, 19, 18, 11, 4)
    chs_r(26, 23, 18, 22, 4)
  end
  if t == 3
    chs_r(29, 5, 6, 7, 3)
    chs_r(23, 10, 18, 27, 9)
    chs_r(19, 36, 26, 6, 3)
  end
  if t == 4
    chs_r(16, 10, 8, 10, 1)
    chs_r(28, 10, 8, 10, 1)
    chs_r(40, 10, 8, 10, 1)
    chs_r(16, 16, 32, 8, 1)
    chs_r(22, 22, 20, 23, 1)
  end
  if t == 5
    chs_r(12, 9, 8, 8, 4)
    chs_r(28, 5, 8, 8, 4)
    chs_r(44, 9, 8, 8, 4)
    chs_r(15, 16, 34, 10, 3)
    chs_r(21, 24, 22, 21, 3)
  end
  if t == 6
    chs_r(30, 3, 4, 14, 1)
    chs_r(25, 7, 14, 4, 1)
    chs_r(18, 16, 28, 12, 5)
    chs_r(22, 26, 20, 19, 2)
  end
  chs_r(15, 45, 34, 10, 4)
endfn

; piece p in a square of size s with its corner at x y
fn chs_piece p:i64 x:i64 y:i64 s:i64
  g = static CHS_G
  g.u64[0] = x
  g.u64[1] = y
  g.u64[2] = s
  if p >> 3 == 0
    g.u64[3] = 0x2b2024
    g.u64[4] = imax(s / 32, 1)
    chs_shape(p & 7)
    g.u64[3] = 0xfffdf8
    g.u64[4] = 0
    chs_shape(p & 7)
  else
    g.u64[3] = 0x2b2024
    g.u64[4] = 0
    chs_shape(p & 7)
  end
endfn

; the square of the board that is drawn at column c, row r: Black sits below when the computer plays White
fn chs_sq win:i64 c:i64 r:i64 -> i64
  sq = r * 8 + c
  if as_get(win, CHS_MODE) == 1
    sq = 63 - sq
  end
  ret sq
endfn

fn chs_square win:i64 sq:i64 x:i64 y:i64
  g = static CHS_G
  s = g.u64[5]
  if ((sq & 7) + (sq >> 3)) & 1 != 0
    rrect(x, y, s, s, pk(0, 0xb08a64, 256))
  end
  last = as_get(win, CHS_LAST)
  if last != 0
    if last & 255 == sq
      rrect(x, y, s, s, pk(0, th_acc(), 70))
    end
    if (last >> 8) & 255 == sq
      rrect(x, y, s, s, pk(0, th_acc(), 70))
    end
  end
  hn = as_get(win, CHS_HINT)
  if hn != 0
    if hn & 255 == sq
      rrect(x, y, s, s, pk(0, pu_bar(PU_AMBER), 190))
    end
    if (hn >> 8) & 255 == sq
      rrect(x, y, s, s, pk(0, pu_bar(PU_AMBER), 190))
    end
  end
  if as_get(win, CHS_SEL) == sq + 1
    rrect(x, y, s, s, pk(0, th_acc(), 130))
  end
  p = as_get(win, CHS_B + sq)
  if as_get(win, CHS_CHECK) != 0
    if p == (as_get(win, CHS_SIDE) << 3) | 6
      rrect(x + 2, y + 2, s - 4, s - 4, pk(s / 2, pu_bar(PU_ROSE), 256))
    end
  end
  if p != 0
    chs_piece(p, x, y, s)
  end
  if (as_get(win, CHS_DEST) >> sq) & 1 != 0
    d = s / 4
    if p != 0
      rrect(x + 2, y + 2, s - 4, 4, pk(2, th_acc(), 256))
      rrect(x + 2, y + s - 6, s - 4, 4, pk(2, th_acc(), 256))
    else
      rrect(x + (s - d) / 2, y + (s - d) / 2, d, d, pk(d / 2, 0x2b2024, 90))
    end
  end
  if as_get(win, CHS_CUR) == sq + 1
    rrect(x, y, s, 3, pk(0, th_ink(), 256))
    rrect(x, y + s - 3, s, 3, pk(0, th_ink(), 256))
    rrect(x, y, 3, s, pk(0, th_ink(), 256))
    rrect(x + s - 3, y, 3, s, pk(0, th_ink(), 256))
  end
  hit(100 + sq, x, y, s, s)
endfn

fn chs_board win:i64 bx:i64 by:i64 s:i64
  t = static GM_T
  g = static CHS_G
  g.u64[5] = s
  rrect(bx - 3, by - 3, s * 8 + 6, s * 8 + 6, pk(6, 0x6b4f37, 256))
  rrect(bx, by, s * 8, s * 8, pk(0, 0xf2e6d2, 256))
  flip = 0
  if as_get(win, CHS_MODE) == 1
    flip = 1
  end
  for r 0 8
    for c 0 8
      chs_square(win, chs_sq(win, c, r), bx + c * s, by + r * s)
    end
    ; the names of the rows at the left and of the columns below
    t[0] = 56 - r
    t[1] = 97 + r
    if flip != 0
      t[0] = 49 + r
      t[1] = 104 - r
    end
    u = slice t 0 1
    dt(F_TINY, bx - 18, by + r * s + s / 2 - 8, u, th_muted())
    u = slice t 1 1
    dsc(F_TINY, bx + r * s, by + s * 8 + 6, u, fit(s, th_muted()))
  end
endfn

; what a side has lost, as small pieces: side 0 shows the white pieces Black has taken
fn chs_taken win:i64 side:i64 x:i64 y:i64
  for t 1 6
    have = 0
    for i 0 64
      if as_get(win, CHS_B + i) == (side << 3) | t
        have += 1
      end
    end
    full = 2
    if t == 1
      full = 8
    end
    if t == 5
      full = 1
    end
    k = full - have
    while k > 0
      chs_piece((side << 3) | t, x, y, 24)
      x += 15
      k -= 1
    end
    if full > have
      x += 6
    end
  end
endfn

; the last moves, two to a line with their number
fn chs_list win:i64 x:i64 y:i64 rows:i64
  h = static CHS_H
  t = static GM_T
  ply = imin(as_get(win, CHS_PLY), 300)
  first = 0
  if (ply + 1) / 2 > rows
    first = (ply + 1) / 2 - rows
  end
  for r 0 rows
    mv = first + r
    if mv * 2 < ply
      n = uw_itoa(t, 0, mv + 1)
      t[n] = 46
      n += 1
      u = slice t 0 n
      dt(F_SMALL, x, y + r * 22, u, th_muted())
      for k 0 2
        i = mv * 2 + k
        if i < ply
          o = win * 3600 + i * 12
          m = h[o + 11]
          u = slice h o m
          dt(F_SMALL, x + 36 + k * 78, y + r * 22, u, th_ink())
        end
      end
    end
  end
endfn

fn chs_state win:i64 x:i64 y:i64
  st = as_get(win, CHS_ST)
  side = as_get(win, CHS_SIDE)
  k = AT_CHS_WHITE + side
  if st == 1
    k = AT_CHS_MATEB - side
  end
  if st == 2
    k = AT_CHS_STALE
  end
  if st == 3
    k = AT_CHS_DRAW50
  end
  if st == 4
    k = AT_CHS_DRAWM
  end
  f = F_ROWT
  if st >= 2
    f = F_SMALL
  end
  dk(f, x, y, k, th_ink())
  if st == 0
    if as_get(win, CHS_THINK) != 0
      dk(F_SMALL, x, y + 28, AT_CHS_THINK, th_muted())
    else
      if as_get(win, CHS_CHECK) != 0
        dk(F_SMALL, x, y + 28, AT_CHS_CHECK, pu_ink(PU_ROSE))
      end
    end
  end
endfn

fn chs_panel win:i64 x:i64 y:i64 pw:i64 h:i64
  t = static GM_T
  chs_state(win, x, y)
  yy = y + 60
  dk(F_TINY, x, yy, AT_CHS_OPP, th_muted())
  segs(10, x, yy + 20, (3 << 32) | (pw / 3), (AT_CHS_O0 << 8) | as_get(win, CHS_MODE))
  yy += 68
  dk(F_TINY, x, yy, AT_CHS_LVL, th_muted())
  segs(14, x, yy + 20, (3 << 32) | (pw / 3), (AT_CHS_L0 << 8) | as_get(win, CHS_LEVEL))
  yy += 72
  if as_get(win, CHS_PROMO) != 0
    dk(F_SMALL, x, yy, AT_CHS_PROMO, th_ink())
    for k 0 4
      t[0] = (0x4e425251 >> (k * 8)) & 255
      u = slice t 0 1
      key_btn(40 + k, x + k * 50, yy + 24, (44 << 16) | 40, u)
    end
    ret
  end
  dk(F_TINY, x, yy, AT_CHS_TAKEN, th_muted())
  chs_taken(win, 1, x - 4, yy + 16)
  chs_taken(win, 0, x - 4, yy + 42)
  yy += 80
  dk(F_TINY, x, yy, AT_CHS_MOVES, th_muted())
  rows = clamp((y + h - yy - 30) / 22, 1, 12)
  chs_list(win, x, yy + 20, rows)
endfn

fn chs_draw win:i64 x:i64 y:i64 w:i64 h:i64
  if as_get(win, CHS_CAS) + as_get(win, CHS_PLY) == 0
    if as_get(win, CHS_B + 60) == 0
      chs_init(win)
    end
  end
  ty = y + TITLEH + 12
  btn(1, x + 16, ty, 110, AT_CHS_NEW)
  btn(2, x + 134, ty, 76, AT_CHS_UNDO)
  btn(3, x + 218, ty, 76, AT_CHS_HINT)
  top = ty + 52
  pw = 234
  s = clamp(imin((y + h - top - 34) / 8, (w - pw - 84) / 8), 36, 96)
  ; on a wide window the board and what is beside it stand in the middle
  bx = x + 36 + imax(w - s * 8 - pw - 112, 0) / 2
  chs_board(win, bx, top, s)
  chs_panel(win, bx + s * 8 + 28, top, pw, s * 8)
endfn

fn chs_click win:i64 hit:i64 x:i64 y:i64
  as_set(win, CHS_CUR, 0)
  if hit == 1
    chs_new(win)
  end
  if hit == 2
    chs_undo(win)
  end
  if hit == 3
    chs_hint(win)
  end
  if hit >= 10
    if hit <= 12
      chs_mode(win, hit - 10)
    end
  end
  if hit >= 14
    if hit <= 16
      as_set(win, CHS_LEVEL, hit - 14)
    end
  end
  if hit >= 40
    if hit <= 43
      pm = as_get(win, CHS_PROMO)
      if pm != 0
        chs_move(win, pm & 255, (pm >> 8) & 255, 4 - (hit - 40))
      end
    end
  end
  if hit >= 100
    if hit < 164
      chs_press(win, hit - 100)
    end
  end
endfn

fn chs_key win:i64 c:i64 mods:i64
  if c >= 200
    if c <= 203
      cur = as_get(win, CHS_CUR) - 1
      ; in the picture: a column and a row
      if as_get(win, CHS_MODE) == 1
        cur = 63 - cur
      end
      if as_get(win, CHS_CUR) == 0
        cur = 52
        c = 0
      end
      if c == 202
        if cur >= 8
          cur -= 8
        end
      end
      if c == 203
        if cur < 56
          cur += 8
        end
      end
      if c == 200
        if cur & 7 > 0
          cur -= 1
        end
      end
      if c == 201
        if cur & 7 < 7
          cur += 1
        end
      end
      if as_get(win, CHS_MODE) == 1
        cur = 63 - cur
      end
      as_set(win, CHS_CUR, cur + 1)
      ret
    end
  end
  if c == 13
    c = 32
  end
  if c == 32
    cur = as_get(win, CHS_CUR)
    if cur != 0
      chs_press(win, cur - 1)
    end
    ret
  end
  if c >= 65
    if c <= 90
      c += 32
    end
  end
  pm = as_get(win, CHS_PROMO)
  if pm != 0
    pr = 0
    if c == 113
      pr = 4
    end
    if c == 114
      pr = 3
    end
    if c == 98
      pr = 2
    end
    if c == 110
      pr = 1
    end
    if pr != 0
      chs_move(win, pm & 255, (pm >> 8) & 255, pr)
    end
    ret
  end
  if c == 27
    as_set(win, CHS_SEL, 0)
    as_set(win, CHS_DEST, 0)
    as_set(win, CHS_HINT, 0)
  end
  if c == 110
    chs_new(win)
  end
  if c == 117
    chs_undo(win)
  end
  if c == 122
    chs_undo(win)
  end
  if c == 104
    chs_hint(win)
  end
endfn
