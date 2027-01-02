; svc/touch.p: the service for trackpads and touch screens inside a laptop that hang on an I2C bus. The bus and the devices are
; kernel/i2chid.p's, the fingers kernel/touch.p's. It is a module (kernel/mod.p), loaded when the PC's ACPI tables name such a device
; (kernel/i2cdev.p), and is given the registers of the one or two bus controllers they are on and the right to say where the
; pointer is (kernel/udev.p). It has no memory the hardware could write to, no port, and no other device.
;
; It answers nobody: what it finds goes to the console, one line for each device. Compact P-Type.
static TBA 32
static TSAID 32
static TLN 256
static TLS 16

fn dw_rd i off -> i64 !hw
  b = static TBA
  a = b.u64[i]
  w = phys a 4096
  k = off >> 2
  ret w.u32[k] & 0xffffffff
endfn

fn dw_wr i off v !hw
  b = static TBA
  a = b.u64[i]
  w = phys a 4096
  k = off >> 2
  w.u32[k] = v
endfn

fn ticks_now -> i64
  r = syscall 6
  ret r
endfn

fn ih_nap n
  ; a sleep that the watcher sees: a start takes a second when the device is slow
  r = syscall 3 n
  r = syscall 30 -1 0
endfn

fn ptr_push w
  r = syscall 38 1 w
endfn

fn mouse_put b0 cx cy
  v = (b0 & 255) | ((cx & 255) << 8) | ((cy & 255) << 16)
  r = syscall 38 2 v
endfn

; the console: a line is gathered and written in one piece
fn putc c
  b = static TLN
  s = static TLS
  n = s.u64[0]
  if n u< 250
    b[n] = c
    s.u64[0] = n + 1
  end
endfn

fn putw v
  x = v
  while x != 0
    putc(x & 255)
    x = x >> 8
  end
endfn

fn th_line
  b = static TLN
  s = static TLS
  putc(10)
  n = s.u64[0]
  t = slice b 0 n
  r = syscall 1 1 t
  s.u64[0] = 0
endfn

fn th_hex v n
  for i 0 n
    k = n - 1 - i
    x = (v >> (k * 4)) & 15
    if x u>= 10
      x += 39
    end
    putc(x + 48)
  end
endfn

; one line when a device starts, when it does not (the first time), and when it is lost
fn th_say i
  s = static TSAID
  on = ic_get(i, IC_ON)
  was = s.u64[i]
  if on == 1
    if was == 1
      ret
    end
    s.u64[i] = 1
    pr_I2C_HEAD()
    has = tu_get(i, TU_HAS)
    if (has & TP_PAD) != 0
      if tu_get(i, TU_MSIZE) != 0
        pr_I2C_PAD()
      else
        pr_I2C_MOUSE()
      end
    else
      if (has & TP_MOUSE) != 0
        pr_I2C_MOUSE()
      end
    end
    if (has & TP_SCREEN) != 0
      pr_I2C_SCREEN()
    end
    if (has & TP_PEN) != 0
      pr_I2C_PEN()
    end
    th_hex(ic_get(i, IC_VEN), 4)
    putc(58)
    th_hex(ic_get(i, IC_PRO), 4)
    th_line()
    ret
  end
  if ic_get(i, IC_FAILS) == 0
    ret
  end
  if was == 2
    ret
  end
  s.u64[i] = 2
  pr_I2C_HEAD()
  if was == 1
    pr_I2C_LOST()
  else
    pr_I2C_NO()
  end
  th_hex(ih_get(i, IH_ADDR), 2)
  pr_I2C_STEP()
  th_hex(ic_get(i, IC_STEP), 1)
  pr_I2C_ERR()
  th_hex(ic_get(i, IC_ERR), 8)
  th_line()
endfn

fn main -> i64 !hw
  b = static TBA
  n = syscall 30 -1 0
  m = 0
  for i 0 4
    if i >= n break
    r = syscall 31 i
    if r != 0 break
    a = syscall 32 i 0
    if a <= 0 break
    b.u64[i] = a
    for k 0 10
      v = syscall 30 i k
      ih_set(i, k, v)
    end
    ic_set(i, IC_ON, 2)
    m = i + 1
  end
  loop
    w = 50
    for i 0 m
      now = ticks_now()
      x = ic_poll(i, now)
      th_say(i)
      if ic_get(i, IC_ON) == 1
        w = 1
      end
    end
    svc_nap(w)
  end
  ret 0
endfn
