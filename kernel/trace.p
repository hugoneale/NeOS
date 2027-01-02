; The last words of a kernel that stops. A panic bundle goes to the screen and the serial line, and both are gone after a restart.
; So the few numbers that say what stopped the kernel and where are also put on the drive, in one sector outside the file system
; (a kernel that has just stopped cannot trust its file system). The next start finds them and turns them into a report in the
; user's files, in the same format as the report about a program or a service (shell/report.p).
;
; What is kept: the exception or the reason, the address it happened at, the address it touched, the time, and the return addresses
; up the stack. What is not kept: the registers. They can hold anything the kernel was working on, a key included, and this sector
; is not part of the sealed drive.
const KSTOP_LBA 8
const KSTOP_MAGIC 0x504f5453534f454e
const KS_KIND 2
const KS_CODE 3
const KS_ERR 4
const KS_RIP 5
const KS_CR2 6
const KS_TICKS 7
const KS_NBT 8
const KS_BT 9
; the clock when it stopped, hours * 100 + minutes: filled in by whoever keeps the record (the kernel alone has no clock chip code)
const KS_CLOCK 26
; which build stopped, filled in there too: 0 when it does not say
const KS_BUILD 27
static KSTOP 512
static KSTG 8

; kind 1: a processor exception (code is its number), 2: the kernel stopped itself (code is the reason of kernel/panic.p)
fn kstop_note kind:i64 code:i64 err:i64 rip:i64 a2:i64 bp:i64 !hw
  g = static KSTG
  v = ld64 g 0
  if ne v 0
    ret
  end
  st64 g 0 1
  k = static KSTOP
  for i 0 64
    st64 k i 0
  end
  st64 k 0 KSTOP_MAGIC
  st64 k 1 1
  st64 k KS_KIND kind
  st64 k KS_CODE code
  st64 k KS_ERR err
  st64 k KS_RIP rip
  st64 k KS_CR2 a2
  t = call kst_get 2
  st64 k KS_TICKS t
  n = 0
  while ult n 16
    if ult bp 0x200000
      break
    end
    if ugt bp 0x7fffffffff
      break
    end
    w = phys bp 16
    ra = ld64 w 1
    i = add KS_BT n
    st64 k i ra
    n = add n 1
    nb = ld64 w 0
    if ule nb bp
      break
    end
    bp = nb
  end
  st64 k KS_NBT n
  call panic_keep k
endfn
