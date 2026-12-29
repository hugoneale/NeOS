; svc/rt.p: what driver code finds under its feet when it runs as a service, outside the kernel. The names are the ones the same
; code uses inside the kernel (kernel/pci.p, kernel/hwmem.p, kernel/idt.p), so a driver is one source for both. Here each of them
; asks the kernel (kernel/udev.p), which answers only for the device this service was given.

; the kernel's counters: only the clock (2: ticks, 100 a second) means anything out here
fn kst_get i:i64 -> i64
  r = syscall 6
  ret r
endfn

fn svc_sleep n:i64
  r = syscall 3 n
endfn

; sleep until n ticks have passed or a message has come
fn svc_nap n:i64
  r = syscall 36 n
  if eq r 0
    r = syscall 2
  end
endfn

; the devices this service may drive are the only ones it can see
fn pci_scan
endfn

fn pci_count -> i64
  r = syscall 30 -1 0
  if lt r 0
    r = 0
  end
  ret r
endfn

fn pci_get n:i64 f:i64 -> i64
  r = syscall 30 n f
  ret r
endfn

; switching a device on is claiming it: from then on it is this service's alone
fn pci_enable bdf:i64
  r = syscall 31 bdf
endfn

fn pci_bar bdf:i64 k:i64 -> i64
  r = syscall 32 bdf k
  if lt r 0
    r = 0
  end
  ret r
endfn

fn pci_r32 bdf:i64 off:i64 -> i64
  r = syscall 33 bdf off 0 0
  ret r
endfn

fn pci_r16 bdf:i64 off:i64 -> i64
  r = syscall 33 bdf off 1 0
  ret r
endfn

fn pci_w32 bdf:i64 off:i64 v:i64
  r = syscall 33 bdf off 2 v
endfn

fn pci_w16 bdf:i64 off:i64 v:i64
  r = syscall 33 bdf off 3 v
endfn

; memory the device reads and writes by itself, and where the device finds it
fn dma_alloc bytes:i64 -> i64
  p = add bytes 4095
  p = shr p 12
  r = syscall 34 p
  if lt r 0
    r = 0
  end
  ret r
endfn

fn dma_pa va:i64 -> i64
  r = syscall 35 va
  ret r
endfn

; inside the kernel these keep other threads out; a service has one thread and nobody else in its memory
fn irq_save -> i64
  ret 0
endfn

fn irq_restore f:i64
endfn
