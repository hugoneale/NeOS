; USB HID: report descriptor parser and report decoding for keyboards (boot protocol), mice, absolute tablets
; (the pointer GNOME Boxes and every VM viewer uses) and precision touchpads.
;   keyboards  -> PS/2 scan code set 2 bytes in the same ring the PS/2 driver fills (kbd_read)
;   mice       -> PS/2 style 3-byte packets in the mouse ring (mouse_read) and events in the pointer ring (ptr_read)
;   tablets    -> absolute events (0..32767 on both axes) in the pointer ring
;   touchpads  -> relative motion, tap-to-click and two-finger scroll in the pointer ring (and mouse ring)
;   game controllers (joystick, game pad) are read here and decoded in kernel/pad.p
; Pointer event word (ptr_read): bits 0-3 kind (0 relative, 1 absolute), 4-11 buttons, 16-31 x, 32-47 y (relative:
; signed 16 bit deltas, y positive = down; absolute: 0..32767), 48-55 wheel (signed, positive = up).
static HIDMAP 512
static HF 98304
; HF per unit (64 of them) 24 fields x 8 words: 0 usage (page << 16 | usage), 1 bit offset, 2 bit size, 3 logical min, 4 logical max,
;   5 flags (bit 2 = relative), 6 report id, 7 finger index + 1 (0 = not in a finger collection)
static HPA 512
; HPA parser state: 0 page, 1 lmin, 2 lmax, 3 size, 4 count, 5 rid, 6 usage count, 7 umin, 8 umax, 9 finger, 10 depth,
;   11 finger depth (0 = none), 12 field count, 13 slot, 14 saw rid, 16-31 bit offset per report id,
;   32-47 pending usages, 48 what the device says it is (page << 16 | usage of its first application collection)

fn sext v:i64 nb:i64 -> i64
  sh = mul nb 8
  sh = sub 64 sh
  if ule sh 0
    ret v
  end
  x = shl v sh
  x = sar x sh
  ret x
endfn

fn hpa_get i:i64 -> i64
  s = static HPA
  r = ld64 s i
  ret r
endfn

fn hpa_set i:i64 v:i64
  s = static HPA
  st64 s i v
endfn

fn hf_set slot:i64 f:i64 w:i64 v:i64
  h = static HF
  k = mul slot 192
  o = shl f 3
  k = add k o
  k = add k w
  st64 h k v
endfn

fn hf_get slot:i64 f:i64 w:i64 -> i64
  h = static HF
  k = mul slot 192
  o = shl f 3
  k = add k o
  k = add k w
  r = ld64 h k
  ret r
endfn

fn hid_page_ok pg:i64 -> i64
  r = 0
  if eq pg 1
    r = 1
  end
  if eq pg 9
    r = 1
  end
  if eq pg 0xd
    r = 1
  end
  ret r
endfn

; 1 when the descriptor being read began as a joystick, a game pad or a multi-axis controller
fn hid_is_pad -> i64
  a = call hpa_get 48
  r = 0
  if eq a 0x10004
    r = 1
  end
  if eq a 0x10005
    r = 1
  end
  if eq a 0x10008
    r = 1
  end
  ret r
endfn

; record one variable field
fn hid_field slot:i64 usage:i64 off:i64 flags:i64 -> i64
  n = call hpa_get 12
  pg = call hpa_get 0
  ok = call hid_page_ok pg
  if eq ok 0
    ret 0
  end
  if uge n 24
    ret 0
  end
  u = shl pg 16
  u = or u usage
  call hf_set slot n 0 u
  call hf_set slot n 1 off
  sz = call hpa_get 3
  call hf_set slot n 2 sz
  lo = call hpa_get 1
  hi = call hpa_get 2
  call hf_set slot n 3 lo
  call hf_set slot n 4 hi
  call hf_set slot n 5 flags
  rid = call hpa_get 5
  call hf_set slot n 6 rid
  fg = call hpa_get 9
  inf = call hpa_get 11
  fx = 0
  if ne inf 0
    fx = add fg 1
  end
  call hf_set slot n 7 fx
  n = add n 1
  call hpa_set 12 n
  ret 1
endfn

fn hid_input slot:i64 flags:i64 !hw
  cnt = call hpa_get 4
  sz = call hpa_get 3
  rid = call hpa_get 5
  oi = add 16 rid
  off = call hpa_get oi
  k = and flags 1
  v = and flags 2
  nu = call hpa_get 6
  ; a game controller's buttons, one bit each, are kept as one field of `cnt` bits (kernel/pad.p reads them in one go): a
  ; controller has more buttons than the table has room for fields
  pd = call hid_is_pad
  if ne pd 0
    pg = call hpa_get 0
    um = call hpa_get 8
    if eq pg 9
      if eq sz 1
        if ne um 0
          if eq k 0
            if ule cnt 32
              u0 = call hpa_get 7
              n0 = call hpa_get 12
              x = call hid_field slot u0 off flags
              if ne x 0
                call hf_set slot n0 2 cnt
              end
              k = 1
            end
          end
        end
      end
    end
  end
  if eq k 0
    if ne v 0
      for j 0 cnt
        u = 0
        um = call hpa_get 8
        if ne um 0
          u0 = call hpa_get 7
          u = add u0 j
        else
          if gt nu 0
            jj = j
            if ge jj nu
              jj = sub nu 1
            end
            ui = add 32 jj
            u = call hpa_get ui
          end
        end
        o2 = mul j sz
        o2 = add o2 off
        x = call hid_field slot u o2 flags
      end
    end
  end
  t = mul cnt sz
  off = add off t
  call hpa_set oi off
endfn

; parse the report descriptor at physical address pa (len bytes) into the field table of `slot`
fn hid_parse slot:i64 pa:i64 len:i64 !hw
  s = static HPA
  for i 0 64
    st64 s i 0
  end
  call hpa_set 13 slot
  call hpa_set 9 -1
  call xd_set slot 22 0
  p = 0
  while ult p len
    a = add pa p
    b = call m8 a
    if eq b 0xfe
      a1 = add a 1
      ll = call m8 a1
      p = add p ll
      p = add p 2
      b = 0
    end
    sz = and b 3
    if eq sz 3
      sz = 4
    end
    tag = and b 0xfc
    val = 0
    for j 0 sz
      aj = add a 1
      aj = add aj j
      bj = call m8 aj
      sh = mul j 8
      bj = shl bj sh
      val = or val bj
    end
    p = add p 1
    p = add p sz
    if eq tag 0x04
      call hpa_set 0 val
    end
    if eq tag 0x14
      sv = call sext val sz
      call hpa_set 1 sv
    end
    if eq tag 0x24
      lo = call hpa_get 1
      sv = val
      if lt lo 0
        sv = call sext val sz
      end
      call hpa_set 2 sv
    end
    if eq tag 0x74
      call hpa_set 3 val
    end
    if eq tag 0x94
      call hpa_set 4 val
    end
    if eq tag 0x84
      call hpa_set 5 val
      call xd_set slot 22 1
    end
    if eq tag 0x08
      nu = call hpa_get 6
      if ult nu 16
        ui = add 32 nu
        pg = call hpa_get 0
        call hpa_set ui val
        nu = add nu 1
        call hpa_set 6 nu
      end
    end
    if eq tag 0x18
      call hpa_set 7 val
    end
    if eq tag 0x28
      call hpa_set 8 val
    end
    if eq tag 0xa0
      ; a collection whose usage is Finger (digitizer page 0x22) starts a finger
      nu = call hpa_get 6
      if gt nu 0
        ui = add 31 nu
        u = call hpa_get ui
        pg = call hpa_get 0
        ; the first collection of all names the device
        d0 = call hpa_get 10
        ap = call hpa_get 48
        if eq d0 0
          if eq ap 0
            ap = shl pg 16
            ap = or ap u
            call hpa_set 48 ap
          end
        end
        if eq u 0x22
          if eq pg 0xd
            f = call hpa_get 9
            f = add f 1
            call hpa_set 9 f
            d = call hpa_get 10
            d = add d 1
            call hpa_set 11 d
          end
        end
      end
      d = call hpa_get 10
      d = add d 1
      call hpa_set 10 d
      call hpa_set 6 0
      call hpa_set 7 0
      call hpa_set 8 0
    end
    if eq tag 0xc0
      d = call hpa_get 10
      fd = call hpa_get 11
      if eq d fd
        call hpa_set 11 0
      end
      d = sub d 1
      call hpa_set 10 d
    end
    if eq tag 0x80
      call hid_input slot val
      call hpa_set 6 0
      call hpa_set 7 0
      call hpa_set 8 0
    end
    if eq tag 0x90
      call hpa_set 6 0
      call hpa_set 7 0
      call hpa_set 8 0
    end
    if eq tag 0xb0
      call hpa_set 6 0
      call hpa_set 7 0
      call hpa_set 8 0
    end
  end
  n = call hpa_get 12
  call xd_set slot 26 n
endfn

; classification from the parsed fields: 2 mouse, 3 tablet, 4 touchpad, 10 game controller, 0 unknown
fn hid_classify slot:i64 -> i64
  n = call xd_get slot 26
  pd = call hid_is_pad
  if ne pd 0
    if ne n 0
      ret 10
    end
    ret 0
  end
  hasx = 0
  hasy = 0
  rel = 0
  tip = 0
  for f 0 n
    u = call hf_get slot f 0
    fl = call hf_get slot f 5
    if eq u 0x10030
      hasx = 1
      lo = call hf_get slot f 3
      hi = call hf_get slot f 4
      thr = sub hi lo
      thr = shr thr 4
      call xd_set slot 29 thr
      r = and fl 4
      if ne r 0
        rel = 1
      end
    end
    if eq u 0x10031
      hasy = 1
    end
    if eq u 0xd0042
      tip = 1
    end
  end
  r = 0
  if ne hasx 0
    if ne hasy 0
      r = 3
      if ne rel 0
        r = 2
      end
    end
  end
  if ne tip 0
    r = 4
  end
  ret r
endfn

; ---- outputs ----
; ptr_push, kbd_put and mouse_put put an event into the kernel's rings: kernel/input.p inside the kernel, and a request to the
; kernel when this runs as the USB service (svc/usb.p)
fn ptr_pack kind:i64 btn:i64 x:i64 y:i64 wh:i64 -> i64
  w = and kind 15
  b = and btn 255
  b = shl b 4
  w = or w b
  xx = and x 0xffff
  xx = shl xx 16
  w = or w xx
  yy = and y 0xffff
  yy = shl yy 32
  w = or w yy
  ww = and wh 255
  ww = shl ww 48
  w = or w ww
  ret w
endfn

fn clamp8 v:i64 -> i64
  r = v
  if gt r 127
    r = 127
  end
  if lt r -127
    r = -127
  end
  ret r
endfn

; a relative pointer movement: PS/2 style packet (y up) into the mouse ring plus a pointer event
fn rel_move btn:i64 dx:i64 dy:i64 wh:i64 !hw
  w = call ptr_pack 0 btn dx dy wh
  call ptr_push w
  cx = call clamp8 dx
  cy = call clamp8 dy
  cy = sub 0 cy
  b0 = and btn 7
  b0 = or b0 8
  sx = shr cx 63
  sx = and sx 1
  sx = shl sx 4
  sy = shr cy 63
  sy = and sy 1
  sy = shl sy 5
  b0 = or b0 sx
  b0 = or b0 sy
  call mouse_put b0 cx cy
endfn

; ---- keyboards ----
fn hid_key_event usage:i64 make:i64 !hw
  m = static HIDMAP
  c = 0
  if ult usage 256
    c = ld16 m usage
  end
  if eq c 0
    ret
  end
  ext = and c 0x100
  code = and c 0xff
  if ne ext 0
    call kbd_put 0xe0
  end
  if eq make 0
    call kbd_put 0xf0
  end
  call kbd_put code
endfn

; boot protocol keyboard report at pa: modifiers, reserved, six keys
fn hid_kbd slot:i64 pa:i64 !hw
  old = call xd_get slot 16
  new = 0
  for i 0 8
    a = add pa i
    b = call m8 a
    sh = mul i 8
    b = shl b sh
    new = or new b
  end
  om = and old 0xff
  nm = and new 0xff
  ; modifiers: usages 0xe0..0xe7
  for i 0 8
    bit = shl 1 i
    o = and om bit
    n = and nm bit
    if ne o n
      u = add 0xe0 i
      mk = 0
      if ne n 0
        mk = 1
      end
      call hid_key_event u mk
    end
  end
  ; released keys, then pressed keys
  for i 2 8
    sh = mul i 8
    k = shr old sh
    k = and k 255
    if ne k 0
      found = 0
      for j 2 8
        sj = mul j 8
        q = shr new sj
        q = and q 255
        if eq q k
          found = 1
        end
      end
      if eq found 0
        call hid_key_event k 0
      end
    end
  end
  for i 2 8
    sh = mul i 8
    k = shr new sh
    k = and k 255
    if ugt k 3
      found = 0
      for j 2 8
        sj = mul j 8
        q = shr old sj
        q = and q 255
        if eq q k
          found = 1
        end
      end
      if eq found 0
        call hid_key_event k 1
      end
    end
  end
  call xd_set slot 16 new
endfn

; ---- generic fields ----
; value of field f for the report at pa (data starts after the report id when the device uses ids)
fn hid_bits pa:i64 off:i64 sz:i64 -> i64 !hw
  v = 0
  for j 0 sz
    bi = add off j
    by = shr bi 3
    bt = and bi 7
    a = add pa by
    x = call m8 a
    x = shr x bt
    x = and x 1
    x = shl x j
    v = or v x
  end
  ret v
endfn

; field value of the first field with this usage (and finger index fx) in report rid; returns -1 and
; sets HPA 15 = 0 when absent
fn hid_find slot:i64 usage:i64 fx:i64 rid:i64 pa:i64 -> i64 !hw
  n = call xd_get slot 26
  r = 0
  call hpa_set 15 0
  for f 0 n
    u = call hf_get slot f 0
    fi = call hf_get slot f 7
    ri = call hf_get slot f 6
    if eq u usage
      if eq fi fx
        if eq ri rid
          off = call hf_get slot f 1
          sz = call hf_get slot f 2
          lo = call hf_get slot f 3
          v = call hid_bits pa off sz
          if lt lo 0
            v = call sext_bits v sz
          end
          r = v
          call hpa_set 15 f
          call hpa_set 16 1
          break
        end
      end
    end
  end
  ret r
endfn

fn sext_bits v:i64 nb:i64 -> i64
  sh = sub 64 nb
  x = shl v sh
  x = sar x sh
  ret x
endfn

; scale a field value to 0..32767
fn hid_scale slot:i64 f:i64 v:i64 -> i64
  lo = call hf_get slot f 3
  hi = call hf_get slot f 4
  rng = sub hi lo
  if ule rng 0
    ret 0
  end
  x = sub v lo
  x = mul x 32767
  x = div x rng
  if lt x 0
    x = 0
  end
  if gt x 32767
    x = 32767
  end
  ret x
endfn

fn hid_buttons slot:i64 rid:i64 pa:i64 -> i64 !hw
  b = 0
  for k 1 4
    u = or 0x90000 k
    call hpa_set 16 0
    v = call hid_find slot u 0 rid pa
    p = call hpa_get 16
    if ne p 0
      if ne v 0
        s = sub k 1
        m = shl 1 s
        b = or b m
      end
    end
  end
  ret b
endfn

; ---- mouse and tablet ----
fn hid_pointer slot:i64 pa:i64 rid:i64 kind:i64 !hw
  btn = call hid_buttons slot rid pa
  call hpa_set 16 0
  x = call hid_find slot 0x10030 0 rid pa
  fx = call hpa_get 15
  hx = call hpa_get 16
  call hpa_set 16 0
  y = call hid_find slot 0x10031 0 rid pa
  fy = call hpa_get 15
  call hpa_set 16 0
  w = call hid_find slot 0x10038 0 rid pa
  hw_ = call hpa_get 16
  if eq hw_ 0
    w = 0
  end
  if eq kind 3
    sx = call hid_scale slot fx x
    sy = call hid_scale slot fy y
    e = call ptr_pack 1 btn sx sy w
    call ptr_push e
  else
    call rel_move btn x y w
  end
endfn

; ---- precision touchpad ----
; HPA 17 holds the number of fingers seen in this report
fn hid_touch slot:i64 pa:i64 rid:i64 !hw
  btn = call hid_buttons slot rid pa
  ; first finger that touches, and how many do
  nt = 0
  px = 0
  py = 0
  pf = 0
  pid = 0
  for fi 1 6
    call hpa_set 16 0
    tp = call hid_find slot 0xd0042 fi rid pa
    h = call hpa_get 16
    if ne h 0
      if ne tp 0
        call hpa_set 16 0
        x = call hid_find slot 0x10030 fi rid pa
        fxx = call hpa_get 15
        call hpa_set 16 0
        y = call hid_find slot 0x10031 fi rid pa
        fyy = call hpa_get 15
        call hpa_set 16 0
        cid = call hid_find slot 0xd0051 fi rid pa
        if eq nt 0
          px = x
          py = y
          pf = fxx
          pid = cid
          call hpa_set 18 fyy
        end
        nt = add nt 1
      end
    end
  end
  tick = call kst_get 0
  st = call xd_get slot 19
  if eq nt 0
    ; all fingers up: a short touch that hardly moved is a tap
    if ne st 0
      dt = sub tick 20
      t0 = call xd_get slot 20
      dt = sub tick t0
      mv = call xd_get slot 21
      mx = call xd_get slot 27
      thr = call xd_get slot 29
      if ule dt 30
        if ult mv thr
          if lt mx 2
            call rel_move 1 0 0 0
            call rel_move 0 0 0 0
          end
        end
      end
    end
    call xd_set slot 19 0
    if ne btn 0
      call rel_move btn 0 0 0
    end
    ret
  end
  if eq st 0
    call xd_set slot 19 1
    call xd_set slot 20 tick
    call xd_set slot 21 0
    call xd_set slot 27 nt
    call xd_set slot 17 px
    call xd_set slot 18 py
    ret
  end
  if gt nt 1
    call xd_set slot 27 nt
  end
  ox = call xd_get slot 17
  oy = call xd_get slot 18
  dx = sub px ox
  dy = sub py oy
  call xd_set slot 17 px
  call xd_set slot 18 py
  ax = dx
  if lt ax 0
    ax = sub 0 ax
  end
  ay = dy
  if lt ay 0
    ay = sub 0 ay
  end
  mv = call xd_get slot 21
  mv = add mv ax
  mv = add mv ay
  call xd_set slot 21 mv
  rx = call hf_get slot pf 4
  rx0 = call hf_get slot pf 3
  rx = sub rx rx0
  fyi = call hpa_get 18
  ry = call hf_get slot fyi 4
  ry0 = call hf_get slot fyi 3
  ry = sub ry ry0
  if ule rx 0
    rx = 1
  end
  if ule ry 0
    ry = 1
  end
  if gt nt 1
    ; two fingers: scroll, one wheel step per fraction of the pad height
    sy = mul dy 24
    sy = div sy ry
    if ne sy 0
      call rel_move btn 0 0 sy
    end
    ret
  end
  ; one finger: a full swipe across the pad moves the pointer about 1800 pixels
  mx = mul dx 1800
  mx = div mx rx
  my = mul dy 1800
  my = div my rx
  if ne btn 0
    call rel_move btn mx my 0
  else
    if ne mx 0
      call rel_move 0 mx my 0
    else
      if ne my 0
        call rel_move 0 mx my 0
      end
    end
  end
endfn

; a report arrived for `slot` (physical address of the bytes, length)
fn hid_report slot:i64 pa:i64 len:i64 !hw
  kind = call xd_get slot 0
  if eq kind 1
    call hid_kbd slot pa
    ret
  end
  bp = call xd_get slot 13
  if eq kind 2
    if ne bp 0
      ; boot mouse: buttons, dx, dy
      b = call m8 pa
      pa1 = add pa 1
      dx = call m8 pa1
      pa2 = add pa 2
      dy = call m8 pa2
      dx = call sext_bits dx 8
      dy = call sext_bits dy 8
      wh = 0
      if ugt len 3
        pa3 = add pa 3
        wh = call m8 pa3
        wh = call sext_bits wh 8
      end
      call rel_move b dx dy wh
      ret
    end
  end
  rid = 0
  base = pa
  u = call xd_get slot 22
  if ne u 0
    rid = call m8 pa
    base = add pa 1
  end
  if eq kind 4
    call hid_touch slot base rid
    ret
  end
  if ugt kind 1
    call hid_pointer slot base rid kind
  end
endfn
