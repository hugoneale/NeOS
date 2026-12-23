; Console of the installer: 80 x 25 characters (VGA text, or the firmware's picture) mirrored to the serial port; input from PS/2 / USB keyboard and the serial port.
static ITXT 512
static CONS 64
; CONS words: 0 x, 1 y, 2 attribute, 3 shift, 4 extended prefix, 5 entropy pool, 6 number scratch
static NUMB 32

; On UEFI there is no text mode: the same 80 x 25 characters are then kept in CELLS and drawn into the firmware's picture, with the
; letters install/gen.py makes (12 x 24 points of 4 bits), as large as whole steps allow.
; FBC words: 0 on, 1 address, 2 bytes from line to line, 3 size of a step, 4 left edge, 5 top edge, 6 1 when red and blue are swapped,
; 7 points left off at each side of a letter: 1 on a screen of only 800 x 600
static CELLS 4000
static FBC 64

fn fbc k:i64 -> i64 !hw
  s = static FBC
  r = ld64 s k
  ret r
endfn

fn con_init !hw
  va = call fw_map
  if eq va 0
    ret
  end
  on = call pix_init va
  if ne on 0
    ret
  end
  f = static FWB
  s = static FBC
  st64 s 1 va
  v = ld64 f 1
  st64 s 2 v
  w = ld64 f 2
  h = ld64 f 3
  k = udiv w 960
  j = udiv h 600
  if ult j k
    k = j
  end
  wide = 960
  if eq k 0
    if ult w 800
      ret
    end
    if ult h 600
      ; too small: the screen stays as it is, the serial port still has everything
      ret
    end
    k = 1
    wide = 800
    st64 s 7 1
  end
  st64 s 3 k
  v = mul k wide
  v = sub w v
  v = shr v 1
  st64 s 4 v
  v = mul k 600
  v = sub h v
  v = shr v 1
  st64 s 5 v
  r = ld64 f 4
  if ne r 16
    st64 s 6 1
  end
  call font_init
  bg = call cell_col 7 0
  pt = ld64 f 1
  for y 0 h
    o = mul y pt
    o = add o va
    n = shl w 2
    p = phys o n
    for x 0 w
      st32 p x bg
    end
  end
  st64 s 0 1
endfn

; the colour of attribute at mixed c of 15 towards its letters
fn cell_col at:i64 c:i64 -> i64 !hw
  bg = 0x1a0b10
  fg = 0xe9dede
  if ne at 7
    bg = 0xc8102e
    fg = 0xffffff
  end
  r = 0
  d = sub 15 c
  for i 0 3
    sh = shl i 3
    a = shr bg sh
    a = and a 255
    b = shr fg sh
    b = and b 255
    a = mul a d
    b = mul b c
    a = add a b
    a = udiv a 15
    sw = call fbc 6
    if ne sw 0
      sh = sub 16 sh
    end
    a = shl a sh
    r = or r a
  end
  ret r
endfn

; draw character i of the 2000
fn cell_draw i:i64 !hw
  on = call fbc 0
  if eq on 0
    ret
  end
  v = static CELLS
  w = ld16 v i
  c = and w 255
  at = shr w 8
  c = sub c 32
  if ugt c 94
    c = 0
  end
  f = static FONT
  k = call fbc 3
  pt = call fbc 2
  y = udiv i 80
  x = urem i 80
  cut = call fbc 7
  wd = shl cut 1
  wd = sub 12 wd
  wd = mul wd k
  x = mul x wd
  x0 = call fbc 4
  x = add x x0
  y = mul y 24
  y = mul y k
  y0 = call fbc 5
  y = add y y0
  va = call fbc 1
  x = shl x 2
  va = add va x
  nb = shl wd 2
  c = mul c 144
  last = -1
  col = 0
  for r 0 24
    for m 0 k
      t = mul r k
      t = add t m
      t = add t y
      t = mul t pt
      t = add t va
      p = phys t nb
      for q 0 wd
        g = udiv q k
        g = add g cut
        o = mul r 6
        h = shr g 1
        o = add o h
        o = add o c
        b = ld8 f o
        h = and g 1
        if ne h 0
          b = shr b 4
        end
        b = and b 15
        if ne b last
          col = call cell_col at b
          last = b
        end
        st32 p q col
      end
    end
  end
endfn

; where the 2000 characters are
fn cells -> i64 !hw
  on = call fbc 0
  if eq on 0
    ret 0xb8000
  end
  v = static CELLS
  r = addr v
  ret r
endfn

fn vga_clear !hw
  s = static CONS
  at = ld64 s 2
  w = shl at 8
  w = or w 32
  a = call cells
  v = phys a 4000
  for i 0 2000
    o = ld16 v i
    st16 v i w
    if ne o w
      call cell_draw i
    end
  end
  st64 s 0 0
  st64 s 1 0
endfn

fn cattr a:i64 !hw
  s = static CONS
  st64 s 2 a
endfn

fn vga_putc c:i64 !hw
  s = static CONS
  x = ld64 s 0
  y = ld64 s 1
  a = call cells
  v = phys a 4000
  if eq c 10
    x = 0
    y = add y 1
  else
    at = ld64 s 2
    w = shl at 8
    w = or w c
    i = mul y 80
    i = add i x
    st16 v i w
    call cell_draw i
    x = add x 1
    if uge x 80
      x = 0
      y = add y 1
    end
  end
  if uge y 25
    at = ld64 s 2
    b = shl at 8
    b = or b 32
    for i 0 2000
      w = b
      if ult i 1920
        j = add i 80
        w = ld16 v j
      end
      o = ld16 v i
      st16 v i w
      if ne o w
        call cell_draw i
      end
    end
    y = 24
  end
  st64 s 0 x
  st64 s 1 y
endfn

fn cputc c:i64 !hw
  call putc c
  call vga_putc c
endfn

fn cputs b:buf n:i64 !hw
  for i 0 n
    c = ld8 b i
    call cputc c
  end
endfn

fn cnl !hw
  call cputc 10
endfn

fn cdec v:i64 !hw
  b = static NUMB
  n = 0
  x = v
  if eq x 0
    call cputc 48
    ret
  end
  while ne x 0
    d = urem x 10
    x = udiv x 10
    st8 b n d
    n = add n 1
  end
  while ne n 0
    n = sub n 1
    d = ld8 b n
    d = add d 48
    call cputc d
  end
endfn

; clear the screen, draw the title bar
fn cscreen !hw
  call cattr 7
  call vga_clear
  call cattr 0x4f
  call is_T_TITLE
  call cnl
  call cattr 7
  call cnl
endfn

fn cback !hw
  s = static CONS
  x = ld64 s 0
  if ne x 0
    x = sub x 1
    st64 s 0 x
    y = ld64 s 1
    i = mul y 80
    i = add i x
    a = call cells
    v = phys a 4000
    at = ld64 s 2
    w = shl at 8
    w = or w 32
    st16 v i w
    call cell_draw i
  end
  call putc 8
  call putc 32
  call putc 8
endfn

fn ser_rx -> i64 !hw
  s = inb 0x3fd
  ; no serial port: every bit reads as 1, and the keyboard would never get its turn
  if eq s 0xff
    ret -1
  end
  t = and s 1
  if eq t 0
    ret -1
  end
  c = inb 0x3f8
  ret c
endfn

; next key as ASCII (13 enter, 8 backspace, 27 escape), or -1
fn key_poll -> i64 !hw
  c = call ser_rx
  if ge c 0
    if eq c 10
      c = 13
    end
    if eq c 127
      c = 8
    end
    ret c
  end
  k = static CONS
  loop
    sc = call kin_scan
    if lt sc 0
      ret -1
    end
    if eq sc 0xe0
      st64 k 4 1
      cont
    end
    ex = ld64 k 4
    st64 k 4 0
    if ne ex 0
      ; of the grey keys only the arrows up and down and Enter mean something
      if eq sc 0x48
        ret 1
      end
      if eq sc 0x50
        ret 2
      end
      if eq sc 0x1c
        ret 13
      end
      cont
    end
    if ge sc 0x80
      r = sub sc 0x80
      if eq r 0x2a
        st64 k 3 0
      end
      if eq r 0x36
        st64 k 3 0
      end
      cont
    end
    if eq sc 0x2a
      st64 k 3 1
      cont
    end
    if eq sc 0x36
      st64 k 3 1
      cont
    end
    sh = ld64 k 3
    ch = call scan_char sc sh
    if ne ch 0
      ret ch
    end
  end
  ret -1
endfn

; wait for a key; every key press mixes the cycle counter into the entropy pool
fn cget -> i64 !hw
  k = static CONS
  loop
    c = call pix_poll
    if lt c 0
      c = call key_poll
    end
    if ge c 0
      t = rdtsc
      e = ld64 k 5
      e = rotl e 13
      e = xor e t
      e = mul e 0x9e3779b97f4a7c15
      st64 k 5 e
      ret c
    end
    sti
    hlt
  end
  ret 0
endfn

; read a line into b (at most maxn bytes, mask echoes '*'); returns the length, or -1 when Escape was pressed
fn cline b:buf maxn:i64 mask:i64 -> i64 !hw
  n = 0
  call pix_line b 0 mask
  loop
    c = call cget
    if ne c 13
      call ip_set IP_NOTE 0
    end
    ; an arrow or a press on a row of the picture: the number of that row is what is typed
    c = call pix_choose c
    if ge c 256
      while gt n 0
        n = sub n 1
        call cback
      end
      c = sub c 207
      if gt c 57
        ; from 10 on: two digits
        c = sub c 48
        t = udiv c 10
        t = add t 48
        st8 b 0 t
        n = 1
        call cputc t
        c = urem c 10
        c = add c 48
      end
    end
    if eq c 13
      call cnl
      ret n
    end
    if eq c 27
      call cnl
      ret -1
    end
    if eq c 8
      if gt n 0
        n = sub n 1
        call cback
        call pix_line b n mask
      end
      cont
    end
    if uge c 32
      if ult c 127
        if ult n maxn
          st8 b n c
          n = add n 1
          if ne mask 0
            call cputc 42
          else
            call cputc c
          end
          call pix_line b n mask
        end
      end
    end
  end
  ret 0
endfn
