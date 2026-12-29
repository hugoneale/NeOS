; Modules: drivers that are not part of the system image. A module is a signed package whose payload is a service image (what
; svc/SVCS builds). The kernel takes one in while it runs (mod_add), starts it when the machine has a device of its class
; (mod_scan, mod_load), and takes it out again (mod_unload, mod_remove), all without a restart. Loaded, a module is a service like
; any other: a ring 3 process with its one class of device, watched and started again when it ends (kernel/svc.p).
;
; The one interface between a module and the kernel is what a service has always had: the image header (kernel/proc.p), the device
; calls 30 to 36 (kernel/udev.p) and links (kernel/umsg.p). It has a number, MOD_IFACE. A module says which number it was built
; for, and one that names a number this kernel does not speak is refused before a byte of it runs.
;
; Whether a package is genuine is decided in one place, mod_verify. It is to become a call to the signed package check of roadmap
; step 5.11 (pkg_check) as soon as that is in the tree; the heading it reads here has the layout agreed for that check.
const MOD_MAX 8
const MOD_IFACE 1
const MOD_HEAD 256
const MOD_BIG 262144
; a service whose image number is this or more is module (number - MOD_IMG0)
const MOD_IMG0 64
; refusals of mod_add; -1 to -4 are the package check's own
const ME_FORM -1
const ME_SIG -2
const ME_HASH -3
const ME_FIELD -4
const ME_KIND -5
const ME_IFACE -6
const ME_ROOM -7
const ME_IMAGE -8
const ME_NAME -9
const ME_STATE -10
; words of the heading
const MH_KIND 1
const MH_VER 2
const MH_LEN 3
const MH_RIGHTS 4
const MH_A 5
const MH_B 6
const MH_ZERO 7
const MH_NAME 8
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
static MDK 32
static MDH 64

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

; is the package of n bytes at a genuine: 0, or ME_FORM (not a package, or its lengths do not fit), ME_SIG, ME_HASH, ME_FIELD.
; The heading: 0 "NEOSPKG1", 8 kind (2 a driver), 16 version, 24 bytes of payload, 32 rights, 40 field a (for a driver the PCI class
; as class*65536 + subclass*256 + interface), 48 field b (for a driver the interface number), 56 zero, 64 name, 96 folder,
; 128 SHA-512 of the payload, 192 Ed25519 signature of bytes 0 to 191. The payload follows from byte 256.
fn mod_verify a:i64 n:i64 -> i64 !hw
  if ult n MOD_HEAD
    ret ME_FORM
  end
  h = phys a MOD_HEAD
  m = ld64 h 0
  if ne m 0x31474b50534f454e
    ret ME_FORM
  end
  len = ld64 h MH_LEN
  if ugt len MOD_BIG
    ret ME_FORM
  end
  t = add len MOD_HEAD
  if ugt t n
    ret ME_FORM
  end
  k = static MDK
  call upd_pubkey k
  ka = addr k
  sa = add a 192
  r = call ed25519_verify sa a 192 ka
  if ne r 1
    ret ME_SIG
  end
  o = static MDH
  oa = addr o
  pa = add a MOD_HEAD
  call hash512 pa len oa
  bad = 0
  for i 0 8
    j = add i 16
    x = ld64 h j
    y = ld64 o i
    if ne x y
      bad = 1
    end
  end
  if ne bad 0
    ret ME_HASH
  end
  z = ld64 h MH_ZERO
  if ne z 0
    ret ME_FIELD
  end
  kind = ld64 h MH_KIND
  if eq kind 0
    ret ME_FIELD
  end
  if ugt kind 4
    ret ME_FIELD
  end
  ret 0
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

; take in the package of n bytes at a. Its bytes are copied, so where it came from can go. The module's number, or a refusal.
; Nothing of it runs here
fn mod_add a:i64 n:i64 -> i64 !hw
  f = call irq_save
  r = call mod_verify a n
  if eq r 0
    h = phys a MOD_HEAD
    kind = ld64 h MH_KIND
    ifv = ld64 h MH_B
    name = ld64 h MH_NAME
    len = ld64 h MH_LEN
    cls = ld64 h MH_A
    ver = ld64 h MH_VER
    if ne kind 2
      r = ME_KIND
    end
    if eq r 0
      if eq ifv 0
        r = ME_IFACE
      end
      if ugt ifv MOD_IFACE
        r = ME_IFACE
      end
    end
    if eq r 0
      if eq name 0
        r = ME_FIELD
      end
      if ugt cls 0xffffff
        r = ME_FIELD
      end
    end
    if eq r 0
      ; the payload has to be a program for ring 3; proc_create_img looks at the rest of its header when it is started
      if ult len 40
        r = ME_IMAGE
      else
        pa = add a MOD_HEAD
        p = phys pa 8
        mg = ld32 p 0
        if ne mg 0x5253554e
          r = ME_IMAGE
        end
      end
    end
    if eq r 0
      ; one module for a name, and never the name of a service the system brought along
      x = call mod_find name
      if ge x 0
        r = ME_NAME
      end
      x = call svc_find name
      if ge x 0
        r = ME_NAME
      end
    end
    if eq r 0
      r = ME_ROOM
      for m 0 MOD_MAX
        st = call md_get m MD_STATE
        if eq st MS_NONE
          if lt r 0
            r = m
          end
        end
      end
    end
    if ge r 0
      va = call kmalloc len
      if eq va 0
        r = ME_ROOM
      else
        src = add a MOD_HEAD
        s = phys src len
        d = phys va len
        for i 0 len
          c = ld8 s i
          st8 d i c
        end
        for k 0 16
          call md_set r k 0
        end
        call md_set r MD_ADDR va
        call md_set r MD_LEN len
        call md_set r MD_CLASS cls
        call md_set r MD_IFACE ifv
        call md_set r MD_VER ver
        call md_set r MD_NAME name
        call md_set r MD_STATE MS_KNOWN
      end
    end
  end
  call irq_restore f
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
      for m 0 MOD_MAX
        st = call md_get m MD_STATE
        if eq st MS_NONE
          if lt r 0
            r = m
          end
        end
      end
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

; has this machine a device the module drives: any device of its class. The subclass a module names is not looked at yet
fn mod_wanted m:i64 -> i64
  cls = call md_get m MD_CLASS
  cls = shr cls 16
  n = call pci_count
  for i 0 n
    x = call ud_match i cls
    if ne x 0
      ret 1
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

; is boot module i a package (it starts with the package's eight letters)
fn mod_boot_is i:i64 -> i64 !hw
  a = call mod_start i
  e = call mod_end i
  n = sub e a
  if ult n MOD_HEAD
    ret 0
  end
  h = phys a 8
  m = ld64 h 0
  if ne m 0x31474b50534f454e
    ret 0
  end
  ret 1
endfn

; take in every package the boot loader handed over; how many were accepted
fn mod_boot -> i64 !hw
  c = call mod_count
  n = 0
  for i 0 c
    x = call mod_boot_is i
    if ne x 0
      a = call mod_start i
      e = call mod_end i
      len = sub e a
      r = call mod_add a len
      if ge r 0
        n = add n 1
      end
    end
  end
  ret n
endfn
