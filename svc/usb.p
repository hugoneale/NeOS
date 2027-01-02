; svc/usb.p: the USB service. The xHCI driver, hubs and plugging in and out (kernel/xhci.p, kernel/usb.p), keyboards, mice,
; tablets and touchpads (kernel/hid.p) and USB drives (kernel/usbms.p), the same sources the kernel's own tests and the installer
; run, as a process outside the kernel. It holds the USB controllers (up to four) and nothing else, and it is a module
; (kernel/mod.p): loaded when the machine has an xHCI controller.
;
; Keys and pointer events go to the kernel as they come (system call 38, kernel/input.p), so the desktop reads them where it
; always did. Drives are asked for on /run/usb by the kernel (kernel/usbcli.p). A request is five words: what, three values, and
; a number that comes back in the answer's first word, so that an answer that came late is never taken for another's. The
; sectors themselves do not go through messages: they are read into and written from one buffer of 8 KiB here, whose address
; the hello tells, and the kernel copies between it and the caller.
;
;   1 hello()                 answer: 0, controllers running, devices, the buffer's address, 8, then for each of the 8 places a
;                             drive can have: its state (0 none, 1 there, 2 gone for now) + 256 when it cannot be written, its
;                             sectors, and what its first sector adds up to (what a drive is known by)
;   2 read(drive, lba, n)     n sectors (at most 16) into the buffer: 0, -5 the drive failed, -19 it is gone
;   3 write(drive, lba, n)    from the buffer; -30 when it cannot be written
;   4 flush()                 every drive writes out what it holds in its own memory
;   5 stat(k)                 the counters of kernel/usbms.p (ublk_stat)
;   6 name(drive)             its maker and product, 24 bytes as the device wrote them
;   7 read(drive, lba, n)     as 2, of a drive nobody waits for: when it is pulled out, the answer is -19 at once
;
; A drive that is pulled out keeps its place, and a read or write waits here up to 15 seconds for it to come back
; (kernel/usbms.p). This process has one thread, so while it waits it does the USB thread's work itself (ublk_pause): keys still
; arrive, the drive is found when it returns, and the kernel's questions (1 and 5) are answered.
;
; When this process ends, the kernel lets go of every key and button it held, starts a new one (kernel/svc.p), and finds each
; drive again by its size and first sector, so whoever was reading or writing only sees a pause.
const USB_PHYS 0x9000000000
static UBQ 256
static UBA 256
static UBB 8192
; free frames: how many, then their addresses
static UFL 8192
; a line for the console, and how much of it is there
static ULN 256
static ULS 16
static UNM 32

; ---- what the driver finds under its feet out here ----
; the addresses the driver keeps are the controller's. Its frames are mapped that much higher; the controller's registers are
; mapped elsewhere and already given as the address to use
fn dma_va a:i64 -> i64
  if ult a 0x100000000
    a = add a USB_PHYS
  end
  ret a
endfn

fn pmm_alloc_low -> i64
  f = static UFL
  n = ld64 f 0
  if ne n 0
    pa = ld64 f n
    n = sub n 1
    st64 f 0 n
    ret pa
  end
  r = syscall 37 1
  if lt r 0
    r = 0
  end
  ret r
endfn

; a frame goes back to this process's own heap of them: the kernel takes them all back when the process ends
fn pmm_free pa:i64
  f = static UFL
  n = ld64 f 0
  if ult n 1000
    n = add n 1
    st64 f n pa
    st64 f 0 n
  end
endfn

fn ticks_now -> i64
  r = syscall 6
  ret r
endfn

fn sched_sleep n:i64
  r = syscall 3 n
endfn

fn sched_yield
  r = syscall 2
endfn

; nothing sensible is left to do: end, and be started again
fn kpanic n:i64
  c = add n 100
  r = syscall 0 c
endfn

; no block table here: the kernel keeps the rows (kernel/usbcli.p)
fn blk_add kind:i64 sectors:i64 w2:i64 w3:i64 w4:i64 -> i64
  ret -1
endfn

; keys and pointer events: to the kernel's rings
fn ptr_push w:i64
  r = syscall 38 1 w
endfn

fn kbd_put b:i64
  r = syscall 38 0 b
endfn

fn mouse_put b0:i64 cx:i64 cy:i64
  v = and b0 255
  x = and cx 255
  x = shl x 8
  v = or v x
  x = and cy 255
  x = shl x 16
  v = or v x
  r = syscall 38 2 v
endfn

; a game controller's state, and its coming and going (kernel/pad.p)
fn pad_put k:i64 v:i64
  r = syscall 38 k v
endfn

; the console: a line is gathered and written in one piece, so that it stays one line among the kernel's
fn putc c:i64
  b = static ULN
  s = static ULS
  n = ld64 s 0
  if ult n 250
    st8 b n c
    n = add n 1
    st64 s 0 n
  end
endfn

fn knl
  b = static ULN
  s = static ULS
  call putc 10
  n = ld64 s 0
  t = slice b 0 n
  r = syscall 1 1 t
  st64 s 0 0
endfn

fn kdec v:i64
  b = static UNM
  n = 0
  x = v
  loop
    q = urem x 10
    x = udiv x 10
    c = add q 48
    st8 b n c
    n = add n 1
    if eq x 0
      break
    end
  end
  loop
    if eq n 0
      break
    end
    n = sub n 1
    c = ld8 b n
    call putc c
  end
endfn

fn khex v:i64 nd:i64
  for i 0 nd
    sh = sub nd i
    sh = sub sh 1
    sh = mul sh 4
    x = shr v sh
    x = and x 15
    c = add x 48
    if uge x 10
      c = add x 87
    end
    call putc c
  end
endfn

; ---- requests ----
; read or write n sectors of drive i through the buffer; what kernel/usbms.p says. how: 0 read, 1 write, UD_NOWAIT a read that does
; not wait for a drive that is pulled out
fn ub_rw i:i64 how:i64 lba:i64 n:i64 -> i64 !hw
  b = static UBB
  if uge i UD_MAX
    ret -19
  end
  x = sub n 1
  if uge x 16
    ret -22
  end
  st = call umd_get i 0
  if eq st 0
    ret -19
  end
  sec = call umd_get i 3
  e = add lba n
  if ugt e sec
    ret -22
  end
  if uge lba sec
    ret -22
  end
  iw = shl i 1
  iw = or iw how
  done = 0
  while ult done n
    c = sub n done
    if ugt c 8
      c = 8
    end
    off = shl done 6
    l = add lba done
    rc = call ublk_chunk iw l c b off
    if ne rc 0
      ret rc
    end
    done = add done c
  end
  ret 0
endfn

; answer the request in UBQ; the length of the answer in UBA. quick: only the questions that take no time (while a read or
; write waits for its drive)
fn ub_serve quick:i64 -> i64 !hw
  q = static UBQ
  a = static UBA
  op = ld64 q 0
  a1 = ld64 q 1
  a2 = ld64 q 2
  a3 = ld64 q 3
  seq = ld64 q 4
  st64 a 0 seq
  st64 a 1 -38
  if eq op 1
    st64 a 1 0
    n = call usb_controllers
    st64 a 2 n
    n = call usb_count
    st64 a 3 n
    bb = static UBB
    ba = addr bb
    st64 a 4 ba
    st64 a 5 UD_MAX
    for i 0 UD_MAX
      j = mul i 3
      j = add j 6
      st = call umd_get i 0
      ro = call umd_get i 6
      if ne ro 0
        st = or st 256
      end
      st64 a j st
      j = add j 1
      x = call umd_get i 3
      st64 a j x
      j = add j 1
      x = call umd_get i 4
      st64 a j x
    end
    ret 240
  end
  if eq op 5
    r = call ublk_stat a1
    st64 a 1 r
    ret 16
  end
  if eq op 6
    ; what drive a1 says it is: its maker and product, 24 bytes as the device wrote them
    st64 a 1 0
    for k 0 3
      x = call umd_name a1 k
      j = add k 2
      st64 a j x
    end
    ret 40
  end
  if ne quick 0
    ; one read or write at a time: the kernel does not ask for a second, and would be told to ask again
    st64 a 1 -11
    ret 16
  end
  if eq op 2
    r = call ub_rw a1 0 a2 a3
    st64 a 1 r
  end
  if eq op 7
    r = call ub_rw a1 UD_NOWAIT a2 a3
    st64 a 1 r
  end
  if eq op 3
    r = call ub_rw a1 1 a2 a3
    st64 a 1 r
  end
  if eq op 4
    call ublk_flush
    st64 a 1 0
  end
  ret 16
endfn

; every request that waits on a link; 1 when there was one
fn ub_requests quick:i64 -> i64 !hw
  q = static UBQ
  a = static UBA
  busy = 0
  for l 0 4
    rq = slice q 0 256
    n = syscall 19 l rq 0
    if eq n -32
      x = syscall 20 l
    end
    if ge n 40
      ln = call ub_serve quick
      ans = slice a 0 ln
      x = syscall 18 l ans 0
      busy = 1
    end
  end
  ret busy
endfn

; n ticks in which the USB thread's work is done here: events read, devices plugged in and pulled out dealt with, and the quick
; questions answered. Called by a read or write that waits for its drive, with the drive's lock given back
fn ublk_pause n:i64 !hw
  for k 0 n
    x = call ub_requests 1
    call xhci_poll
    call usb_service
    r = syscall 3 1
  end
  ; a sign of life for the watcher: a long wait is not a hang
  r = syscall 30 -1 0
endfn

fn main -> i64 !hw
  call hid_map_init
  ; waits sleep from the start: nothing else of this process could use the time
  call ug_set 5 1
  n = call xhci_init
  if ne n 0
    call usb_enumerate
  end
  loop
    busy = call ub_requests 0
    call xhci_poll
    call usb_service
    if eq busy 0
      call svc_nap 1
    end
  end
  ret 0
endfn
