; The start-up log on the screen. A PC has no serial port to read, so what the kernel says can be shown on the picture the firmware
; left on: with `bootlog` on the kernel command line from the start until the first screen, and always when the kernel stops with
; a panic, so that a photo of the screen says what happened. White 8 x 16 letters (kernel/confont.p), doubled on a wide screen.
static SCL 128
; SCL words: 0 on, 1 where the picture is, 2 dots from line to line, 3 width, 4 height, 5 size of a dot, 6 columns, 7 rows,
;   8 column, 9 row, 10 the picture is known, 11 letters loaded

fn scl_get i:i64 -> i64
  s = static SCL
  r = ld64 s i
  ret r
endfn

fn scl_set i:i64 v:i64
  s = static SCL
  st64 s i v
endfn

; the picture: va where it is mapped, pitch dots from line to line, w x h dots of 32 bits
fn scl_setup va:i64 pitch:i64 w:i64 h:i64
  if eq va 0
    ret
  end
  if ult w 320
    ret
  end
  if ult h 200
    ret
  end
  k = 1
  if uge w 1600
    k = 2
  end
  call scl_set 1 va
  call scl_set 2 pitch
  call scl_set 3 w
  call scl_set 4 h
  call scl_set 5 k
  c = shl k 3
  c = udiv w c
  call scl_set 6 c
  r = shl k 4
  r = udiv h r
  call scl_set 7 r
  call scl_set 10 1
endfn

; one text row made black
fn scl_clear_row row:i64 !hw
  va = call scl_get 1
  pitch = call scl_get 2
  w = call scl_get 3
  k = call scl_get 5
  n = shl k 4
  y0 = mul row n
  wb = shl w 2
  for j 0 n
    y = add y0 j
    o = mul y pitch
    o = shl o 2
    a = add va o
    l = phys a wb
    for x 0 w
      st32 l x 0
    end
  end
endfn

fn scl_draw ch:i64 col:i64 row:i64 !hw
  f = static SCF
  va = call scl_get 1
  pitch = call scl_get 2
  w = call scl_get 3
  k = call scl_get 5
  g = sub ch 32
  if uge g 95
    g = 31
  end
  g = shl g 1
  wb = shl w 2
  x0 = shl col 3
  x0 = mul x0 k
  for gy 0 16
    half = shr gy 3
    gi = add g half
    v = ld64 f gi
    sh = and gy 7
    sh = shl sh 3
    bits = shr v sh
    bits = and bits 255
    for s 0 k
      y = shl row 4
      y = add y gy
      y = mul y k
      y = add y s
      o = mul y pitch
      o = shl o 2
      a = add va o
      l = phys a wb
      for gx 0 8
        b = sub 7 gx
        b = shr bits b
        b = and b 1
        px = 0
        if ne b 0
          px = 0xffffff
        end
        for t 0 k
          x = mul gx k
          x = add x x0
          x = add x t
          st32 l x px
        end
      end
    end
  end
endfn

fn scl_newline !hw
  rows = call scl_get 7
  r = call scl_get 9
  r = add r 1
  if uge r rows
    r = 0
  end
  call scl_set 9 r
  call scl_set 8 0
  ; the row that is written next and the one after it are emptied: the gap shows where the log goes on once it has wrapped
  call scl_clear_row r
  n = add r 1
  if ult n rows
    call scl_clear_row n
  end
endfn

; every byte the kernel prints comes through here (kernel/hw.p putc)
; The picture is mapped in the kernel's own address space only (kernel/vm.p fw_map). A byte printed for a process, while its
; address space is the loaded one (a service saying what it found), is drawn with the kernel's loaded for that moment
fn scl_putc c:i64 !hw
  on = call scl_get 0
  if eq on 0
    ret
  end
  kr = call vm_kernel_cr3
  hf = call irq_save
  was = cr3
  if ne was kr
    setcr3 kr
  end
  call scl_put1 c
  if ne was kr
    setcr3 was
  end
  call irq_restore hf
endfn

fn scl_put1 c:i64 !hw
  if eq c 10
    call scl_newline
    ret
  end
  if ult c 32
    ret
  end
  col = call scl_get 8
  cols = call scl_get 6
  if uge col cols
    call scl_newline
    col = 0
  end
  row = call scl_get 9
  call scl_draw c col row
  col = add col 1
  call scl_set 8 col
endfn

; show the log from now on, starting with the last `back` bytes of what was said before
fn scl_on back:i64 !hw
  k = call scl_get 10
  if eq k 0
    ret
  end
  on = call scl_get 0
  if ne on 0
    ret
  end
  have = call scl_get 11
  if eq have 0
    call scf_init
    call scl_set 11 1
  end
  rows = call scl_get 7
  for r 0 rows
    call scl_clear_row r
  end
  call scl_set 8 0
  call scl_set 9 0
  call scl_set 0 1
  n = call klog_total
  from = 0
  if ugt n back
    from = sub n back
  end
  i = from
  while ult i n
    c = call klog_byte i
    call scl_putc c
    i = add i 1
  end
endfn

; the screen goes back to the desktop: black, as the desktop expects to find it
fn scl_off !hw
  on = call scl_get 0
  if eq on 0
    ret
  end
  call scl_set 0 0
  rows = call scl_get 7
  for r 0 rows
    call scl_clear_row r
  end
endfn
