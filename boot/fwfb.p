; boot/fwfb.p: the picture the firmware left on (UEFI), for a PC whose graphics chip NeOS has no driver for.
; The size cannot be changed any more, so the frame NeOS draws is stretched to it: by whole steps when it fits (1920 x 1080 on a 4K
; screen is 2 x 2), else by the nearest pixel, with black bars where the shapes differ. The rows may be further apart than they are
; wide and the colours may be in another order, which is why none of this can go through LFB.
; FWS words: 0 on, 1 where it is mapped, 2 pixels from line to line, 3 width, 4 height, 5 red, 6 green, 7 blue at bit,
;            8 size of the frame, 9 its height, 10 size on the screen, 11 height there, 12 left edge, 13 top edge, 14 1 when colours are swapped
static FWS 128

fn fw_on -> i64
  s = static FWS
  r = ld64 s 0
  ret r
endfn

fn fws k:i64 -> i64
  s = static FWS
  r = ld64 s k
  ret r
endfn

fn fws_set k:i64 v:i64
  s = static FWS
  st64 s k v
endfn

; the firmware's picture as NeOS sees it: va where it is mapped, the rest from f (FWB in kernel/mbi.p)
fn fw_start va:i64 f:buf
  call fws_set 1 va
  v = ld64 f 1
  v = shr v 2
  call fws_set 2 v
  v = ld64 f 2
  call fws_set 3 v
  v = ld64 f 3
  call fws_set 4 v
  r = ld64 f 4
  call fws_set 5 r
  v = ld64 f 5
  call fws_set 6 v
  b = ld64 f 6
  call fws_set 7 b
  sw = 0
  if ne r 16
    sw = 1
  end
  call fws_set 14 sw
  call fws_set 0 1
endfn

; frames are w x h from now on: work out where they go, and clear the bars
fn fw_mode w:i64 h:i64 !hw
  W = call fws 3
  H = call fws 4
  k = udiv W w
  j = udiv H h
  if ult j k
    k = j
  end
  dw = mul w k
  dh = mul h k
  if eq k 0
    ; smaller than the frame: as large as fits in both directions
    dw = W
    dh = mul h W
    dh = udiv dh w
    if ugt dh H
      dh = H
      dw = mul w H
      dw = udiv dw h
    end
  end
  call fws_set 8 w
  call fws_set 9 h
  call fws_set 10 dw
  call fws_set 11 dh
  x = sub W dw
  x = shr x 1
  call fws_set 12 x
  y = sub H dh
  y = shr y 1
  call fws_set 13 y
  va = call fws 1
  p = call fws 2
  for r 0 H
    a = mul r p
    a = shl a 2
    a = add a va
    n = mul W 4
    l = phys a n
    for i 0 W
      st32 l i 0
    end
  end
endfn

; the pixels x0 to x1 of line y of the frame, which start at src[base], to the screen
; but for the pointer's place (boot/cursor.p, cur_gap)
fn fw_row src:buf base:i64 y:i64 x0:i64 x1:i64 !hw
  g = call cur_gap y
  a = shr g 32
  b = and g 0xffffffff
  ; the part left of the pointer, and the part right of it; without a pointer in this line the second is all of it
  e = call imin x1 a
  if lt x0 e
    call fw_put src base y x0 e
  end
  s = call imax x0 b
  if lt s x1
    call fw_put src base y s x1
  end
endfn

; the same with nothing left out
fn fw_put src:buf base:i64 y:i64 x0:i64 x1:i64 !hw
  s = static FWS
  va = ld64 s 1
  p = ld64 s 2
  w = ld64 s 8
  h = ld64 s 9
  dw = ld64 s 10
  dh = ld64 s 11
  ox = ld64 s 12
  oy = ld64 s 13
  sw = ld64 s 14
  ; screen lines that show line y: r with r * h / dh = y
  r0 = mul y dh
  r0 = add r0 h
  r0 = sub r0 1
  r0 = udiv r0 h
  r1 = add y 1
  r1 = mul r1 dh
  r1 = add r1 h
  r1 = sub r1 1
  r1 = udiv r1 h
  c0 = mul x0 dw
  c0 = add c0 w
  c0 = sub c0 1
  c0 = udiv c0 w
  c1 = mul x1 dw
  c1 = add c1 w
  c1 = sub c1 1
  c1 = udiv c1 w
  if ugt c1 dw
    c1 = dw
  end
  ; 16.16 steps, a hair more than exact so that whole steps never fall short
  st = shl w 16
  st = add st dw
  st = sub st 1
  st = udiv st dw
  for r r0 r1
    a = add r oy
    a = mul a p
    a = add a ox
    a = shl a 2
    a = add a va
    n = mul dw 4
    l = phys a n
    same = sw
    if ne dw w
      same = 1
    end
    if eq same 0
      for i c0 c1
        k = add base i
        c = ld32 src k
        st32 l i c
      end
    else
      for i c0 c1
        x = mul i st
        x = shr x 16
        if uge x w
          x = sub w 1
        end
        k = add base x
        c = ld32 src k
        if ne sw 0
          c = call fw_col c
        end
        st32 l i c
      end
    end
  end
endfn

fn fw_col c:i64 -> i64
  r = shr c 16
  r = and r 255
  k = call fws 5
  r = shl r k
  g = shr c 8
  g = and g 255
  k = call fws 6
  g = shl g k
  b = and c 255
  k = call fws 7
  b = shl b k
  r = or r g
  r = or r b
  ret r
endfn

; a rectangle of the frame fb
fn fw_rect fb:buf x:i64 y:i64 w:i64 h:i64 !hw
  sw = call fws 8
  sh = call fws 9
  x1 = add x w
  if ugt x1 sw
    x1 = sw
  end
  y1 = add y h
  if ugt y1 sh
    y1 = sh
  end
  for r y y1
    b = mul r sw
    call fw_row fb b r x x1
  end
endfn

; only the lines that differ from the shadow, from the first to the last pixel that does
fn fw_diff fb:buf sd:buf -> i64 !hw
  ch = 0
  w = call fws 8
  h = call fws 9
  hw = shr w 1
  for r 0 h
    b = mul r hw
    lo = -1
    hi = 0
    ; a row nobody painted is as it was
    m = call rp_row r
    if ne m 0
      m = hw
    end
    for i 0 m
      k = add b i
      v = ld64 fb k
      o = ld64 sd k
      if ne v o
        st64 sd k v
        if lt lo 0
          lo = i
        end
        hi = add i 1
      end
    end
    if ge lo 0
      b = mul b 2
      lo = mul lo 2
      hi = mul hi 2
      call fw_row fb b r lo hi
      ch = 1
    end
  end
  call rp_shown
  ret ch
endfn

