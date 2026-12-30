; Memory a device reads and writes by itself (rings, buffers). A driver asks for it with dma_alloc and tells the device dma_pa of
; it. Inside the kernel an address is where the memory is, so the two are the same number; a driver built as a service gets both
; from the kernel instead (svc/rt.p, kernel/udev.p). Whole pages, zeroed, never given back: a driver takes its memory once.
static DMAP 524288
static DMAN 8

fn dma_alloc bytes:i64 -> i64 !hw
  ; two drivers may start at once: the count is read and written under the kernel's lock
  f = call irq_save
  r = call dma_take bytes
  call irq_restore f
  ret r
endfn

fn dma_take bytes:i64 -> i64 !hw
  n = static DMAN
  u = ld64 n 0
  b = static DMAP
  base = addr b
  a = add base u
  a = add a 4095
  a = and a -4096
  sz = add bytes 4095
  sz = and sz -4096
  e = add a sz
  lim = add base 524288
  if ugt e lim
    ret 0
  end
  u = sub e base
  st64 n 0 u
  ret a
endfn

fn dma_pa va:i64 -> i64
  ret va
endfn

; The USB driver (kernel/xhci.p and what sits on it) keeps the addresses the controller uses, and reaches memory through this:
; inside the kernel the two are the same number. As a service it has its frames mapped at a fixed distance (svc/usb.p).
fn dma_va a:i64 -> i64
  ret a
endfn

; a caller of a USB drive waits for it with the drive's lock given back: inside the kernel the USB thread works meanwhile. The
; USB service has one thread, and does that work itself here (svc/usb.p)
fn ublk_pause n:i64 !hw
  call sched_sleep n
endfn
