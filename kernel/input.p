; Where keys and pointer events from USB devices go: the keyboard and mouse rings the PS/2 driver fills too (kernel/ps2.p), and
; the pointer ring (ptr_read). The HID code (kernel/hid.p) calls ptr_push, kbd_put and mouse_put. Inside the kernel those are the
; functions here. When USB runs as a service outside the kernel (svc/usb.p) they are system call 38, which lands in input_from:
; the same rings, plus a note of what is held down, so that a key or a button does not stay down for ever when the service ends
; with it pressed.
static PTR 2048
static PTS 64
; PTS words: 0 head, 1 tail, 2 events pushed
; what a service holds down: one bit for each key (scan code set 2, 256 plain and 256 after 0xe0), then the state of the byte
; stream (word 8: 1 after 0xe0, 2 after 0xf0), the buttons (word 9) and the last pointer event (word 10)
static KHELD 96

fn ptr_push w:i64 !hw
  f = call irq_save
  p = static PTS
  b = static PTR
  h = ld64 p 0
  t = ld64 p 1
  d = sub h t
  if ult d 256
    i = and h 255
    st64 b i w
    h = add h 1
    st64 p 0 h
  end
  n = ld64 p 2
  n = add n 1
  st64 p 2 n
  call irq_restore f
endfn

fn ptr_read -> i64 !hw
  f = call irq_save
  p = static PTS
  b = static PTR
  h = ld64 p 0
  t = ld64 p 1
  r = -1
  if ne h t
    i = and t 255
    r = ld64 b i
    t = add t 1
    st64 p 1 t
  end
  call irq_restore f
  ret r
endfn

; 1 when a key, a mouse packet or a pointer event waits to be read
fn in_waiting -> i64
  p = static PS2S
  a = aload p 0
  b = aload p 1
  if ne a b
    ret 1
  end
  a = aload p 2
  b = aload p 3
  if ne a b
    ret 1
  end
  p = static PTS
  a = aload p 0
  b = aload p 1
  if ne a b
    ret 1
  end
  ret 0
endfn

fn kbd_put b:i64 !hw
  f = call irq_save
  p = static PS2S
  k = static KBR
  h = ld64 p 0
  i = and h 255
  st8 k i b
  h = add h 1
  st64 p 0 h
  call irq_restore f
endfn

; a PS/2 style packet into the mouse ring: the button byte, then how far right and how far up
fn mouse_put b0:i64 cx:i64 cy:i64 !hw
  f = call irq_save
  p = static PS2S
  m = static MSR
  h = ld64 p 2
  i = and h 255
  st8 m i b0
  i = add h 1
  i = and i 255
  st8 m i cx
  i = add h 2
  i = and i 255
  st8 m i cy
  h = add h 3
  st64 p 2 h
  call irq_restore f
endfn

; ---------------------------------------------------------------- game controllers
; PADK words, 4 for each of the four places a controller can have: 0 what it is (0: nobody there; vendor | product << 16 |
; kind << 32, kernel/pad.p), 1 its state (the layout is at the top of kernel/pad.p), 2 how often the state has changed,
; 3 the tick of the last change. Word 16 counts the comings and goings of controllers
static PADK 160

; kinds 16 to 19: the state of the controller at place kind - 16. Kinds 24 to 27: one came (v says what it is) or went (0)
fn pad_put kind:i64 v:i64 !hw
  p = static PADK
  i = and kind 3
  o = shl i 2
  if ult kind 24
    x = ld64 p o
    if eq x 0
      ret
    end
    o1 = add o 1
    st64 p o1 v
    o2 = add o 2
    n = ld64 p o2
    n = add n 1
    st64 p o2 n
    o3 = add o 3
    t = call ticks_now
    st64 p o3 t
    ret
  end
  st64 p o v
  o1 = add o 1
  st64 p o1 0
  o2 = add o 2
  n = ld64 p o2
  n = add n 1
  st64 p o2 n
  n = ld64 p 16
  n = add n 1
  st64 p 16 n
endfn

; what is known of the controller at place i: k 0 what it is (0: nobody there), 1 its state, 2 how often it has changed,
; 3 when it last did. i = -1: how often controllers have come and gone
fn pad_get i:i64 k:i64 -> i64
  p = static PADK
  if lt i 0
    r = ld64 p 16
    ret r
  end
  if uge i 4
    ret 0
  end
  if uge k 4
    ret 0
  end
  o = shl i 2
  o = add o k
  r = ld64 p o
  ret r
endfn

; an event from the USB service: kind 0 a byte for the keyboard ring, 1 a pointer event, 2 a mouse packet (three bytes in one
; word), 16 to 27 a game controller (pad_put). Called with the kernel's lock held (a system call)
fn input_from kind:i64 v:i64 -> i64 !hw
  kh = static KHELD
  if uge kind 16
    if ult kind 28
      x = and kind 4
      if eq x 0
        call pad_put kind v
        ret 0
      end
    end
    ret -22
  end
  if eq kind 0
    v = and v 255
    call kbd_put v
    st = ld64 kh 8
    if eq v 0xe0
      st = or st 1
      st64 kh 8 st
      ret 0
    end
    if eq v 0xf0
      st = or st 2
      st64 kh 8 st
      ret 0
    end
    st64 kh 8 0
    i = and st 1
    i = shl i 8
    i = or i v
    w = shr i 6
    bit = and i 63
    bit = shl 1 bit
    x = ld64 kh w
    up = and st 2
    if ne up 0
      nb = xor bit -1
      x = and x nb
    else
      x = or x bit
    end
    st64 kh w x
    ret 0
  end
  if eq kind 1
    call ptr_push v
    b = shr v 4
    b = and b 255
    st64 kh 9 b
    st64 kh 10 v
    ret 0
  end
  if eq kind 2
    b0 = and v 255
    cx = shr v 8
    cx = and cx 255
    cy = shr v 16
    cy = and cy 255
    call mouse_put b0 cx cy
    ret 0
  end
  ret -22
endfn

; the service that sent keys and pointer events has ended: every key it held is let go, and so are the buttons. The devices are
; found again by the next one, and a key still held then is simply pressed again by whoever holds it. Its game controllers
; are gone with it, every button let go
fn input_release !hw
  kh = static KHELD
  for i 0 4
    x = call pad_get i 0
    if ne x 0
      k = add 24 i
      call pad_put k 0
    end
  end
  for w 0 8
    x = ld64 kh w
    if ne x 0
      for b 0 64
        m = shl 1 b
        y = and x m
        if ne y 0
          i = shl w 6
          i = or i b
          e = shr i 8
          if ne e 0
            call kbd_put 0xe0
          end
          call kbd_put 0xf0
          c = and i 255
          call kbd_put c
        end
      end
      st64 kh w 0
    end
  end
  st64 kh 8 0
  b = ld64 kh 9
  if ne b 0
    ; the last event again, without buttons, without movement when it was a relative one, and without the wheel
    v = ld64 kh 10
    kind = and v 15
    nb = 0xff0
    nb = xor nb -1
    v = and v nb
    v = and v 0xffffffffffff
    if eq kind 0
      v = 0
      call mouse_put 8 0 0
    end
    call ptr_push v
    st64 kh 9 0
  end
endfn
