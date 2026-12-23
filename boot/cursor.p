; cursor.p: the mouse pointer straight on the screen, over whatever NeBoot or the shell presented last (shell/cursor.p picks its shape)
; CUR words: 0 left, 1 top of the picture on the screen, 2 it is there, 3 which picture
static CUR 64
; one line of the pointer, already mixed with what is under it
static CURL 336

; send n pixels of CURL to the screen at x, y
fn cur_line x:i64 y:i64 n:i64 !hw
  if le n 0
    ret
  end
  t = static CURL
  fw = call fw_on
  if ne fw 0
    k = sub n 1
    v = ld32 t k
    st32 t n v
    b = sub 0 x
    x1 = add x n
    call fw_row t b y x x1
    ret
  end
  lfb = mmio LFB
  k = call scr_w
  k = mul k y
  k = add k x
  for i 0 n
    v = ld32 t i
    j = add k i
    st32 lfb j v
  end
endfn

; the frame as it is without the pointer, from x0 to x1 of line y
fn cur_under x0:i64 x1:i64 y:i64 !hw
  sw = call scr_w
  x0 = call clamp x0 0 sw
  x1 = call clamp x1 0 sw
  fb = static FB
  t = static CURL
  row = mul y sw
  row = add row x0
  n = sub x1 x0
  for i 0 n
    k = add row i
    v = ld32 fb k
    st32 t i v
  end
  call cur_line x0 y n
endfn

; fresh: 1 when something was presented since the last call, so the pointer may have been painted over
fn cursor_draw fresh:i64 !hw
  m = static MST
  on = ld64 m M_ON
  if eq on 0
    ret
  end
  c = static CUR
  x = ld64 m M_X
  y = ld64 m M_Y
  ht = call cur_hot
  hx = shr ht 16
  hy = and ht 65535
  x = sub x hx
  y = sub y hy
  p = call cur_pic
  ox = ld64 c 0
  oy = ld64 c 1
  was = ld64 c 2
  op = ld64 c 3
  same = 0
  if eq x ox
    if eq y oy
      same = was
    end
  end
  if eq same 1
    if eq p op
      if eq fresh 0
        ret
      end
    end
  end
  S = I_CUR_W
  sw = call scr_w
  sh = call scr_h
  xe = add x S
  ; what the old one covered and the new one does not: never the same pixel twice, so nothing flickers
  if ne was 0
    if eq same 0
      for r 0 S
        yy = add oy r
        if ult yy sh
          a = ox
          b = add ox S
          d = sub yy y
          if ult d S
            e = b
            if lt x e
              e = x
            end
            if gt e a
              call cur_under a e yy
            end
            if gt xe a
              a = xe
            end
          end
          if gt b a
            call cur_under a b yy
          end
        end
      end
    end
  end
  st64 c 0 x
  st64 c 1 y
  st64 c 2 1
  st64 c 3 p
  fb = static FB
  a = static ASSETS
  t = static CURL
  p = shr p 2
  x0 = call clamp x 0 sw
  x1 = call clamp xe 0 sw
  n = sub x1 x0
  cut = sub x0 x
  for r 0 S
    yy = add y r
    if ult yy sh
      row = mul yy sw
      row = add row x0
      q = mul r S
      q = add q p
      q = add q cut
      for i 0 n
        k = add row i
        v = ld32 fb k
        k = add q i
        s = ld32 a k
        v = call blend_pm v s 256
        st32 t i v
      end
      call cur_line x0 yy n
    end
  end
endfn
