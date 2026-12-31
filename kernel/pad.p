; kernel/pad.p: game controllers on USB. Three kinds are read:
;   10  a HID joystick or game pad (PlayStation DualShock 4 and DualSense on a cable, and the many pads that follow the same order)
;   11  an Xbox 360 controller on a cable, and the many that speak its protocol (interface class 255, subclass 93, protocol 1)
;   12  an Xbox One or Xbox Series controller on a cable (class 255, subclass 71, protocol 208: Microsoft's game input protocol)
; Whatever the controller, what leaves here is one word in one layout, so that a game never asks which controller it is:
;   bits 0-15   buttons: 0 A (the lower one), 1 B (right), 2 X (left), 3 Y (upper), 4 left shoulder, 5 right shoulder,
;               6 back / view / share, 7 start / menu / options, 8 left stick pressed, 9 right stick pressed,
;               10 up, 11 down, 12 left, 13 right, 14 the middle button (Xbox, PS), 15 one more (touchpad click)
;   bits 16-23  left trigger 0..255      bits 24-31  right trigger
;   bits 32-39  left stick x, -127..127, right is positive      40-47  left stick y, down is positive
;   bits 48-55  right stick x                                   56-63  right stick y
; Up to four controllers have a place each (0 to 3); a place is kept until its controller is pulled out.
; pad_put hands a word on: to kernel/input.p inside the kernel, and as system call 38 when this runs as the USB service.
;   pad_put 16 + place, the state          pad_put 24 + place, what it is (0: it has gone)
; What it is: vendor | product << 16 | kind << 32.
const PAD_N 4
; PDT words, 4 for each place: 0 unit + 1, 1 the state handed on last, 2 what it is
static PDT 128

fn pdt_get i:i64 k:i64 -> i64
  t = static PDT
  o = shl i 2
  o = add o k
  r = ld64 t o
  ret r
endfn

fn pdt_set i:i64 k:i64 v:i64
  t = static PDT
  o = shl i 2
  o = add o k
  st64 t o v
endfn

; the place of unit u, or -1
fn pad_of u:i64 -> i64
  r = -1
  w = add u 1
  for i 0 PAD_N
    x = call pdt_get i 0
    if eq x w
      r = i
    end
  end
  ret r
endfn

; a controller came: the lowest free place is its own. -1 when four are there already
fn pad_new u:i64 info:i64 -> i64 !hw
  r = -1
  for i 0 PAD_N
    x = call pdt_get i 0
    if eq x 0
      if lt r 0
        r = i
      end
    end
  end
  if lt r 0
    ret -1
  end
  w = add u 1
  call pdt_set r 0 w
  call pdt_set r 1 0
  call pdt_set r 2 info
  k = add 24 r
  call pad_put k info
  ret r
endfn

; the controller of unit u was pulled out: every button is let go and its place is free
fn pad_gone u:i64 !hw
  i = call pad_of u
  if lt i 0
    ret
  end
  call pdt_set i 0 0
  call pdt_set i 1 0
  call pdt_set i 2 0
  k = add 24 i
  call pad_put k 0
endfn

; the state of unit u's controller: handed on when it differs from the last
fn pad_send u:i64 st:i64 !hw
  i = call pad_of u
  if lt i 0
    ret
  end
  o = call pdt_get i 1
  if eq o st
    ret
  end
  call pdt_set i 1 st
  k = add 16 i
  call pad_put k st
endfn

; -127..127 in eight bits
fn pad_ax v:i64 -> i64
  if lt v -127
    v = -127
  end
  if gt v 127
    v = 127
  end
  v = and v 255
  ret v
endfn

; four stick values (each -127..127) as bits 32 to 63 of the state
fn pad_sticks lx:i64 ly:i64 rx:i64 ry:i64 -> i64
  a = call pad_ax lx
  b = call pad_ax ly
  c = call pad_ax rx
  d = call pad_ax ry
  b = shl b 8
  c = shl c 16
  d = shl d 24
  a = or a b
  a = or a c
  a = or a d
  a = shl a 32
  ret a
endfn

; buttons, two triggers (0..255) and the sticks as one word
fn pad_word btn:i64 lt:i64 rt:i64 st:i64 -> i64
  w = and btn 0xffff
  if gt lt 255
    lt = 255
  end
  if gt rt 255
    rt = 255
  end
  lt = and lt 255
  rt = and rt 255
  lt = shl lt 16
  rt = shl rt 24
  w = or w lt
  w = or w rt
  w = or w st
  ret w
endfn

; a signed 16-bit value at pa, low byte first
fn pad_s16 pa:i64 -> i64 !hw
  a1 = add pa 1
  lo = call m8 pa
  hi = call m8 a1
  hi = shl hi 8
  v = or lo hi
  v = shl v 48
  v = sar v 48
  ret v
endfn

; ---------------------------------------------------------------- HID controllers
; which of the axes Z, Rz, Rx and Ry the descriptor of `slot` has: bits 0 to 3, kept in word 58 of the unit
fn pad_hid_setup slot:i64
  n = call xd_get slot 26
  m = 0
  for f 0 n
    u = call hf_get slot f 0
    if eq u 0x10032
      m = or m 1
    end
    if eq u 0x10035
      m = or m 2
    end
    if eq u 0x10033
      m = or m 4
    end
    if eq u 0x10034
      m = or m 8
    end
  end
  call xd_set slot 58 m
endfn

; an axis of the report as 0..255 (128 in the middle). HPA 16 says afterwards whether the report has it
fn pad_axis slot:i64 usage:i64 rid:i64 pa:i64 -> i64 !hw
  call hpa_set 16 0
  v = call hid_find slot usage 0 rid pa
  p = call hpa_get 16
  if eq p 0
    ret 128
  end
  f = call hpa_get 15
  s = call hid_scale slot f v
  s = mul s 255
  s = add s 16383
  s = div s 32767
  ret s
endfn

; the buttons of a HID controller in the order most of them use (it is the PlayStation's: left, lower, right, upper, the two
; shoulders, the two triggers, back, start, the two sticks, the middle one, one more) into the bits of the state. Bits 16 and 17
; of the answer say that the left and the right trigger are pressed, for controllers whose triggers are only buttons
fn pad_hid_btn b:i64 -> i64
  r = 0
  x = and b 1
  x = shl x 2
  r = or r x
  x = shr b 1
  x = and x 1
  r = or r x
  x = shr b 2
  x = and x 1
  x = shl x 1
  r = or r x
  x = shr b 3
  x = and x 1
  x = shl x 3
  r = or r x
  x = shr b 4
  x = and x 3
  x = shl x 4
  r = or r x
  x = shr b 6
  x = and x 3
  x = shl x 16
  r = or r x
  x = shr b 8
  x = and x 15
  x = shl x 6
  r = or r x
  x = shr b 12
  x = and x 3
  x = shl x 14
  r = or r x
  ret r
endfn

; the direction switch (0 up, then clockwise in eight steps; anything else: let go) as the bits up, down, left, right
fn pad_hat h:i64 -> i64
  r = 0
  if ugt h 7
    ret 0
  end
  if eq h 7
    r = or r 0x400
  end
  if ule h 1
    r = or r 0x400
  end
  if uge h 1
    if ule h 3
      r = or r 0x2000
    end
  end
  if uge h 3
    if ule h 5
      r = or r 0x800
    end
  end
  if uge h 5
    r = or r 0x1000
  end
  ret r
endfn

; a report of a HID controller (the bytes after its report id). A report without the x axis is another kind of report
; (a battery, a touchpad) and is left alone
fn pad_hid slot:i64 pa:i64 rid:i64 !hw
  lx = call pad_axis slot 0x10030 rid pa
  p = call hpa_get 16
  if eq p 0
    ret
  end
  ly = call pad_axis slot 0x10031 rid pa
  m = call xd_get slot 58
  rx = 128
  ry = 128
  lt = 0
  rt = 0
  ana = 0
  zz = and m 3
  rr = and m 12
  if eq zz 3
    ; Z and Rz are the right stick; Rx and Ry, where there, the triggers
    rx = call pad_axis slot 0x10032 rid pa
    ry = call pad_axis slot 0x10035 rid pa
    if eq rr 12
      lt = call pad_axis slot 0x10033 rid pa
      rt = call pad_axis slot 0x10034 rid pa
      ana = 1
    end
  else
    if eq rr 12
      rx = call pad_axis slot 0x10033 rid pa
      ry = call pad_axis slot 0x10034 rid pa
    end
  end
  call hpa_set 16 0
  b = call hid_find slot 0x90001 0 rid pa
  p = call hpa_get 16
  if eq p 0
    b = 0
  end
  btn = call pad_hid_btn b
  if eq ana 0
    x = shr btn 16
    x = and x 1
    lt = mul x 255
    x = shr btn 17
    x = and x 1
    rt = mul x 255
  end
  call hpa_set 16 0
  h = call hid_find slot 0x10039 0 rid pa
  p = call hpa_get 16
  if ne p 0
    f = call hpa_get 15
    lo = call hf_get slot f 3
    h = sub h lo
    hb = call pad_hat h
    btn = or btn hb
  end
  lx = sub lx 128
  ly = sub ly 128
  rx = sub rx 128
  ry = sub ry 128
  st = call pad_sticks lx ly rx ry
  w = call pad_word btn lt rt st
  call pad_send slot w
endfn

; ---------------------------------------------------------------- Xbox 360
; byte 2: up, down, left, right, start, back, left stick, right stick. byte 3: left shoulder, right shoulder, the middle button,
; nothing, A, B, X, Y. Then the triggers and the four stick values, up being positive
fn pad_x360 u:i64 pa:i64 len:i64 !hw
  if ult len 14
    ret
  end
  t = call m8 pa
  if ne t 0
    ret
  end
  a2 = add pa 2
  a3 = add pa 3
  b2 = call m8 a2
  b3 = call m8 a3
  btn = 0
  ; A B X Y
  x = shr b3 4
  x = and x 15
  btn = or btn x
  ; the shoulders
  x = and b3 3
  x = shl x 4
  btn = or btn x
  ; back, start
  x = shr b2 5
  x = and x 1
  x = shl x 6
  btn = or btn x
  x = shr b2 4
  x = and x 1
  x = shl x 7
  btn = or btn x
  ; the sticks pressed
  x = shr b2 6
  x = and x 3
  x = shl x 8
  btn = or btn x
  ; up, down, left, right
  x = and b2 15
  x = shl x 10
  btn = or btn x
  ; the middle button
  x = shr b3 2
  x = and x 1
  x = shl x 14
  btn = or btn x
  a4 = add pa 4
  a5 = add pa 5
  lt = call m8 a4
  rt = call m8 a5
  a = add pa 6
  lx = call pad_s16 a
  a = add pa 8
  ly = call pad_s16 a
  a = add pa 10
  rx = call pad_s16 a
  a = add pa 12
  ry = call pad_s16 a
  lx = sar lx 8
  rx = sar rx 8
  ly = sub 0 ly
  ry = sub 0 ry
  ly = sar ly 8
  ry = sar ry 8
  st = call pad_sticks lx ly rx ry
  w = call pad_word btn lt rt st
  call pad_send u w
endfn

; ---------------------------------------------------------------- Xbox One and Xbox Series
; n bytes at the unit's buffer + 1024 go out to the controller. Nobody waits for them to arrive
fn pad_out u:i64 n:i64 !hw
  do = call xd_get u 55
  if eq do 0
    ret
  end
  buf = call xd_get u 6
  ob = add buf 1024
  x = call ring_push u do ob n 0 0x420
  call xbell u do
endfn

; the controller sends nothing until it is told to switch on: 05 20 00 01 00
fn pad_xone_start u:i64 !hw
  buf = call xd_get u 6
  ob = add buf 1024
  call mw64 ob 0x0001002005
  call pad_out u 5
endfn

; message 0x20 is the state: byte 4 holds menu (bit 2), view (3), A, B, X, Y (4 to 7); byte 5 up, down, left, right, the
; shoulders and the sticks; then the triggers (0..1023) and the sticks. Message 7 is the Xbox button by itself, and it is said
; again and again until it is answered when byte 1 asks for that
fn pad_xone u:i64 pa:i64 len:i64 !hw
  t = call m8 pa
  if eq t 7
    if ult len 5
      ret
    end
    a1 = add pa 1
    fl = call m8 a1
    a2 = add pa 2
    sq = call m8 a2
    a4 = add pa 4
    g = call m8 a4
    g = and g 3
    if eq fl 0x30
      ; 01 20 seq 09 00 07 20 02 00 00 00 00 00
      buf = call xd_get u 6
      ob = add buf 1024
      w = shl sq 16
      w = or w 0x0220070009002001
      call mw64 ob w
      o8 = add ob 8
      call mw64 o8 0
      call pad_out u 13
    end
    w = call xd_get u 57
    nb = 0x4000
    nb = xor nb -1
    w = and w nb
    if ne g 0
      w = or w 0x4000
    end
    call xd_set u 57 w
    call pad_send u w
    ret
  end
  if ne t 0x20
    ret
  end
  if ult len 18
    ret
  end
  a4 = add pa 4
  a5 = add pa 5
  b4 = call m8 a4
  b5 = call m8 a5
  btn = 0
  x = shr b4 4
  x = and x 15
  btn = or btn x
  ; the shoulders
  x = shr b5 4
  x = and x 3
  x = shl x 4
  btn = or btn x
  ; view, menu
  x = shr b4 3
  x = and x 1
  x = shl x 6
  btn = or btn x
  x = shr b4 2
  x = and x 1
  x = shl x 7
  btn = or btn x
  ; the sticks pressed
  x = shr b5 6
  x = and x 3
  x = shl x 8
  btn = or btn x
  ; up, down, left, right
  x = and b5 15
  x = shl x 10
  btn = or btn x
  ; the Xbox button, as its own message said last
  o = call xd_get u 57
  o = and o 0x4000
  btn = or btn o
  a = add pa 6
  lt = call pad_s16 a
  lt = and lt 0xffff
  lt = shr lt 2
  a = add pa 8
  rt = call pad_s16 a
  rt = and rt 0xffff
  rt = shr rt 2
  a = add pa 10
  lx = call pad_s16 a
  a = add pa 12
  ly = call pad_s16 a
  a = add pa 14
  rx = call pad_s16 a
  a = add pa 16
  ry = call pad_s16 a
  lx = sar lx 8
  rx = sar rx 8
  ly = sub 0 ly
  ry = sub 0 ry
  ly = sar ly 8
  ry = sar ry 8
  st = call pad_sticks lx ly rx ry
  w = call pad_word btn lt rt st
  call xd_set u 57 w
  call pad_send u w
endfn

; ---------------------------------------------------------------- all of them
; a report of n bytes at pa from the controller of unit u
fn pad_report u:i64 pa:i64 n:i64 !hw
  kind = call xd_get u 0
  if eq kind 10
    rid = 0
    base = pa
    h = call xd_get u 22
    if ne h 0
      rid = call m8 pa
      base = add pa 1
    end
    call pad_hid u base rid
  end
  if eq kind 11
    call pad_x360 u pa n
  end
  if eq kind 12
    call pad_xone u pa n
  end
endfn

; unit u is a controller that has just been set up: it gets its place and is told to begin. 0 when four are there already
fn pad_begin u:i64 -> i64 !hw
  kind = call xd_get u 0
  buf = call xd_get u 6
  info = 0
  cc = call usb_get_desc u 1 0 0 buf 18
  ok = call cc_ok cc
  if ne ok 0
    a = add buf 8
    vid = call pad_s16 a
    vid = and vid 0xffff
    a = add buf 10
    pid = call pad_s16 a
    pid = and pid 0xffff
    pid = shl pid 16
    info = or vid pid
  end
  k = shl kind 32
  info = or info k
  call xd_set u 57 0
  if eq kind 10
    call pad_hid_setup u
  end
  i = call pad_new u info
  if lt i 0
    ret 0
  end
  if eq kind 12
    call pad_xone_start u
  end
  ret 1
endfn
