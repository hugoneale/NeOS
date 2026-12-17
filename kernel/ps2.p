; PS/2 keyboard and mouse: interrupt handlers (IRQ 1 and 12) fill two ring buffers. Services read them with
; kbd_read and mouse_read. This is the input path the shell and the NeBoot/terminal pointer support sit on.
static KBR 256
static MSR 256
static PS2S 128
; PS2S words: 0 kbd head, 1 kbd tail, 2 mouse head, 3 mouse tail, 4 mouse packet state, 5-7 packet bytes,
;   8 irq1 count, 9 irq12 count, 10 mouse present

fn ps2_wait_in !hw
  for i 0 100000
    s = inb 0x64
    t = and s 2
    if eq t 0
      break
    end
  end
endfn

fn ps2_wait_out !hw
  for i 0 100000
    s = inb 0x64
    t = and s 1
    if ne t 0
      break
    end
  end
endfn

fn ps2_cmd c:i64 !hw
  call ps2_wait_in
  outb 0x64 c
endfn

fn ps2_mouse_cmd c:i64 !hw
  call ps2_cmd 0xd4
  call ps2_wait_in
  outb 0x60 c
  call ps2_wait_out
  x = inb 0x60
endfn

fn ps2_init !hw
  p = static PS2S
  call ps2_cmd 0xad
  call ps2_cmd 0xa7
  for i 0 16
    s = inb 0x64
    t = and s 1
    if ne t 0
      x = inb 0x60
    end
  end
  call ps2_cmd 0x20
  call ps2_wait_out
  cfg = inb 0x60
  cfg = or cfg 3
  cfg = and cfg 0xbf
  call ps2_cmd 0x60
  call ps2_wait_in
  outb 0x60 cfg
  call ps2_cmd 0xae
  call ps2_cmd 0xa8
  call ps2_mouse_cmd 0xf6
  call ps2_mouse_cmd 0xf4
  call ps2_wait_in
  outb 0x60 0xf4
  st64 p 10 1
endfn

fn kbd_irq !hw
  p = static PS2S
  b = static KBR
  x = inb 0x60
  h = ld64 p 0
  i = and h 255
  st8 b i x
  h = add h 1
  st64 p 0 h
  n = ld64 p 8
  n = add n 1
  st64 p 8 n
endfn

fn mouse_irq !hw
  p = static PS2S
  b = static MSR
  x = inb 0x60
  n = ld64 p 9
  n = add n 1
  st64 p 9 n
  st = ld64 p 4
  ; byte 0 of a packet always has bit 3 set: use it to stay in step
  if eq st 0
    t = and x 8
    if eq t 0
      ret
    end
  end
  k = add st 5
  st64 p k x
  st = add st 1
  if ult st 3
    st64 p 4 st
    ret
  end
  st64 p 4 0
  h = ld64 p 2
  for j 0 3
    k = add j 5
    v = ld64 p k
    i = add h j
    i = and i 255
    st8 b i v
  end
  h = add h 3
  st64 p 2 h
endfn

; next scancode byte, or -1
fn kbd_read -> i64 !hw
  p = static PS2S
  b = static KBR
  cli
  h = ld64 p 0
  t = ld64 p 1
  r = -1
  if ne h t
    i = and t 255
    r = ld8 b i
    t = add t 1
    st64 p 1 t
  end
  sti
  ret r
endfn

; next mouse packet as buttons | dx << 8 | dy << 16 (dx, dy raw signed bytes), or -1
fn mouse_read -> i64 !hw
  p = static PS2S
  b = static MSR
  cli
  h = ld64 p 2
  t = ld64 p 3
  r = -1
  if ne h t
    i = and t 255
    a = ld8 b i
    i = add t 1
    i = and i 255
    dx = ld8 b i
    i = add t 2
    i = and i 255
    dy = ld8 b i
    t = add t 3
    st64 p 3 t
    dx = shl dx 8
    dy = shl dy 16
    r = or a dx
    r = or r dy
  end
  sti
  ret r
endfn
