; Console of the installer: VGA text (80x25) mirrored to the serial port; input from PS/2 / USB keyboard and the serial port.
static ITXT 512
static CONS 64
; CONS words: 0 x, 1 y, 2 attribute, 3 shift, 4 extended prefix, 5 entropy pool, 6 number scratch
static NUMB 32

fn vga_clear !hw
  s = static CONS
  at = ld64 s 2
  w = shl at 8
  w = or w 32
  v = phys 0xb8000 4000
  for i 0 2000
    st16 v i w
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
  v = phys 0xb8000 4000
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
    x = add x 1
    if uge x 80
      x = 0
      y = add y 1
    end
  end
  if uge y 25
    for i 0 1920
      j = add i 80
      w = ld16 v j
      st16 v i w
    end
    at = ld64 s 2
    w = shl at 8
    w = or w 32
    for i 1920 2000
      st16 v i w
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
    v = phys 0xb8000 4000
    at = ld64 s 2
    w = shl at 8
    w = or w 32
    st16 v i w
  end
  call putc 8
  call putc 32
  call putc 8
endfn

fn ser_rx -> i64 !hw
  s = inb 0x3fd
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
    c = call key_poll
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
  loop
    c = call cget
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
        end
      end
    end
  end
  ret 0
endfn
