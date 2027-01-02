; Modules: drivers that are not part of the system image. A module is a signed package whose payload is a service image (what
; svc/SVCS builds). The kernel takes one in while it runs (mod_add), starts it when the machine has a device of its class
; (mod_scan, mod_load), and takes it out again (mod_unload, mod_remove), all without a restart. Loaded, a module is a service like
; any other: a ring 3 process with its one class of device, watched and started again when it ends (kernel/svc.p).
;
; The one interface between a module and the kernel is what a service has always had: the image header (kernel/proc.p), the device
; calls 30 to 38 (kernel/udev.p) and links (kernel/umsg.p). It has a number, MOD_IFACE. A module says which number it was built
; for, and one that names a number this kernel does not speak is refused before a byte of it runs.
;
; Whether a package is genuine is decided by pkg_check (kernel/pkg.p), the one check for every kind of signed package.
const MOD_MAX 8
const MOD_IFACE 1
const MOD_BIG 262144
; a service whose image number is this or more is module (number - MOD_IMG0)
const MOD_IMG0 64
; refusals of mod_add; -1 to -4 are pkg_check's own (PKG_E_FORM, PKG_E_SIG, PKG_E_HASH, PKG_E_FIELD)
const ME_KIND -5
const ME_IFACE -6
const ME_ROOM -7
const ME_IMAGE -8
const ME_NAME -9
const ME_STATE -10
; words of MDT, 16 for each module
const MD_STATE 0
const MD_ADDR 1
const MD_LEN 2
const MD_CLASS 3
const MD_IFACE 4
const MD_VER 5
const MD_NAME 6
const MD_SVC 7
const MD_LOADS 8
; a module that came inside the system image: its image number there, plus 1. It has no package and no copy in memory
const MD_BUILTIN 9
const MS_NONE 0
const MS_KNOWN 1
const MS_LOADED 2
static MDT 1024
; 1 while a package is being taken in: one at a time
static MDL 8

fn md_get m:i64 k:i64 -> i64
  b = static MDT
  i = shl m 4
  i = add i k
  r = ld64 b i
  ret r
endfn

fn md_set m:i64 k:i64 v:i64
  b = static MDT
  i = shl m 4
  i = add i k
  st64 b i v
endfn

; a row of the table nobody uses, or ME_ROOM
fn mod_free_row -> i64
  for m 0 MOD_MAX
    st = call md_get m MD_STATE
    if eq st MS_NONE
      ret m
    end
  end
  ret ME_ROOM
endfn

; the module with this name, or -1
fn mod_find name:i64 -> i64
  for m 0 MOD_MAX
    st = call md_get m MD_STATE
    if ne st MS_NONE
      x = call md_get m MD_NAME
      if eq x name
        ret m
      end
    end
  end
  ret -1
endfn

; may the genuine package b be a module here, and one that is not known yet? 0, or the refusal. pkg_check has passed it, so the
; heading says what NeOS signed; whether that is a driver for this kernel is asked here
fn mod_fits b:buf -> i64 !hw
  x = call pkg_field b PKG_KIND
  if ne x PKG_K_DRIVER
    ret ME_KIND
  end
  x = call pkg_field b PKG_B
  if eq x 0
    ret ME_IFACE
  end
  if ugt x MOD_IFACE
    ret ME_IFACE
  end
  ; the desktop's rights are for programs with a window; a service has none, so a driver that asks for one is a mistake
  x = call pkg_field b PKG_RIGHTS
  if ne x 0
    ret PKG_E_FIELD
  end
  x = call pkg_field b PKG_A
  if ugt x 0xffffff
    ret PKG_E_FIELD
  end
  ; the name its service answers to has 1 to 8 letters
  name = ld64 b 8
  if eq name 0
    ret PKG_E_FIELD
  end
  for i 9 12
    x = ld64 b i
    if ne x 0
      ret PKG_E_FIELD
    end
  end
  ; the payload has to be a program for ring 3; proc_create_img looks at the rest of its header when it is started
  x = call pkg_field b PKG_LEN
  if ult x 40
    ret ME_IMAGE
  end
  x = ld32 b 64
  if ne x 0x5253554e
    ret ME_IMAGE
  end
  ; one module for a name, and never the name of a service the system brought along
  x = call mod_find name
  if ge x 0
    ret ME_NAME
  end
  x = call svc_find name
  if ge x 0
    ret ME_NAME
  end
  ret 0
endfn

; take in the package of n bytes at a. The module's number, or a refusal. Nothing of it runs here.
; It is copied first and the copy is what is checked and kept, so changing the original afterwards changes nothing. The check takes a
; while and is done without the kernel's lock. It works in the static buffers of kernel/ed25519.p and sha.p, which TLS uses too: until
; those have a lock of their own, this must not run at the same time as a TLS connection on another thread
fn mod_add a:i64 n:i64 -> i64 !hw
  if ult n PKG_HEAD
    ret PKG_E_FORM
  end
  lim = add MOD_BIG PKG_HEAD
  if ugt n lim
    ret PKG_E_FORM
  end
  l = static MDL
  loop
    x = acas l 0 0 1
    if eq x 0
      break
    end
    call sched_sleep 1
  end
  va = call kmalloc n
  r = ME_ROOM
  if ne va 0
    s = phys a n
    d = phys va n
    for i 0 n
      c = ld8 s i
      st8 d i c
    end
    r = call pkg_check d n
    f = call irq_save
    if eq r 0
      r = call mod_fits d
    end
    if eq r 0
      r = call mod_free_row
    end
    if ge r 0
      for k 0 16
        call md_set r k 0
      end
      call md_set r MD_ADDR va
      x = call pkg_field d PKG_LEN
      call md_set r MD_LEN x
      x = call pkg_field d PKG_A
      call md_set r MD_CLASS x
      x = call pkg_field d PKG_B
      call md_set r MD_IFACE x
      x = call pkg_field d PKG_VER
      call md_set r MD_VER x
      x = ld64 d 8
      call md_set r MD_NAME x
      call md_set r MD_STATE MS_KNOWN
    end
    call irq_restore f
    if lt r 0
      call kfree va
    end
  end
  x = acas l 0 1 0
  ret r
endfn

; write module m's image into dst (kernel/svc.p, when it starts the service); its length, or 0
fn mod_image m:i64 dst:buf -> i64 !hw
  if uge m MOD_MAX
    ret 0
  end
  st = call md_get m MD_STATE
  if eq st MS_NONE
    ret 0
  end
  bi = call md_get m MD_BUILTIN
  if ne bi 0
    bi = sub bi 1
    len = call svc_load bi dst
    ret len
  end
  va = call md_get m MD_ADDR
  va = add va PKG_HEAD
  len = call md_get m MD_LEN
  s = phys va len
  for i 0 len
    c = ld8 s i
    st8 dst i c
  end
  ret len
endfn

; make a service image that came inside the system image a module: known, not started, and from then on loaded and taken out like
; one from a package. It needs no check of its own: whatever checked the system image checked it. img is its number there, cls the
; PCI class as a package names it. The module's number, or a refusal
fn mod_builtin img:i64 cls:i64 name:i64 -> i64 !hw
  f = call irq_save
  r = ME_ROOM
  x = call mod_find name
  if ge x 0
    r = ME_NAME
  else
    x = call svc_find name
    if ge x 0
      r = ME_NAME
    else
      r = call mod_free_row
    end
  end
  if ge r 0
    for k 0 16
      call md_set r k 0
    end
    bi = add img 1
    call md_set r MD_BUILTIN bi
    call md_set r MD_CLASS cls
    call md_set r MD_IFACE MOD_IFACE
    call md_set r MD_NAME name
    call md_set r MD_STATE MS_KNOWN
  end
  call irq_restore f
  ret r
endfn

; has this machine a device the module drives. A module that names only a class (0x020000: any network adapter) wants any
; device of it; one that names more (0x0c0330: an xHCI USB controller, not any serial bus) wants exactly that kind
fn mod_wanted m:i64 -> i64
  full = call md_get m MD_CLASS
  cls = shr full 16
  low = and full 0xffff
  if eq cls 256
    ; trackpads and touch screens on I2C: the ACPI tables say so, not the PCI bus (kernel/i2cdev.p)
    n = call ih_count
    ret n
  end
  n = call pci_count
  for i 0 n
    if eq low 0
      x = call ud_match i cls
      if ne x 0
        ret 1
      end
    else
      c = call pci_get i 2
      c = and c 0xffffff
      if eq c full
        ret 1
      end
    end
  end
  ret 0
endfn

; start module m as a service with its class of device and its name. Its pid, or negative
fn mod_load m:i64 -> i64 !hw
  if uge m MOD_MAX
    ret ME_STATE
  end
  f = call irq_save
  r = 0
  st = call md_get m MD_STATE
  if ne st MS_KNOWN
    r = ME_STATE
  end
  name = call md_get m MD_NAME
  if eq r 0
    x = call svc_find name
    if ge x 0
      r = ME_NAME
    end
  end
  if eq r 0
    cls = call md_get m MD_CLASS
    cls = shr cls 16
    img = add m MOD_IMG0
    sv = call svc_add img cls name
    if lt sv 0
      r = ME_ROOM
    else
      r = call svc_start sv
      if lt r 0
        call sv_set sv SV_STATE SS_NONE
      else
        call md_set m MD_SVC sv
        call md_set m MD_STATE MS_LOADED
        l = call md_get m MD_LOADS
        l = add l 1
        call md_set m MD_LOADS l
      end
    end
  end
  call irq_restore f
  ret r
endfn

; take module m out while the system runs: its process is ended, which gives its device, its ports and its memory back
; (kernel/udev.p), and the watcher is told first so that it does not start it again. The module stays known and can be loaded again
fn mod_unload m:i64 -> i64 !hw
  if uge m MOD_MAX
    ret ME_STATE
  end
  f = call irq_save
  st = call md_get m MD_STATE
  if ne st MS_LOADED
    call irq_restore f
    ret ME_STATE
  end
  sv = call md_get m MD_SVC
  a = call svc_alive sv
  pid = call sv_get sv SV_PID
  call sv_set sv SV_STATE SS_STOPPED
  call irq_restore f
  if ne a 0
    call proc_kill pid -9
    x = call proc_wait pid 100
    call sched_sleep 2
  end
  f = call irq_save
  call sv_set sv SV_STATE SS_NONE
  call md_set m MD_STATE MS_KNOWN
  call irq_restore f
  ret 0
endfn

; forget module m and give its image's memory back. A loaded one has to be taken out first
fn mod_remove m:i64 -> i64 !hw
  if uge m MOD_MAX
    ret ME_STATE
  end
  f = call irq_save
  r = ME_STATE
  st = call md_get m MD_STATE
  bi = call md_get m MD_BUILTIN
  if ne bi 0
    ; what came with the system stays known
    st = MS_NONE
  end
  if eq st MS_KNOWN
    va = call md_get m MD_ADDR
    call kfree va
    for k 0 16
      call md_set m k 0
    end
    r = 0
  end
  call irq_restore f
  ret r
endfn

; load every known module this machine has a device for; how many were started
fn mod_scan -> i64 !hw
  n = 0
  for m 0 MOD_MAX
    st = call md_get m MD_STATE
    if eq st MS_KNOWN
      w = call mod_wanted m
      if ne w 0
        p = call mod_load m
        if ge p 0
          n = add n 1
        end
      end
    end
  end
  ret n
endfn
