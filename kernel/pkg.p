; Signed packages (roadmap 5.11, docs/SECURITY.md): the one form in which a program, a driver, a model or an agent that is not part of the
; system image is taken in. A package is a heading of 256 bytes and a payload (tools/mkpkg.py):
;   0 "NEOSPKG1"   8 kind (1 app, 2 driver, 3 model, 4 agent)   16 version   24 bytes of the payload   32 rights   40 a   48 b   56 zero
;   64 name (32 bytes)   96 folder (32 bytes)   128 SHA-512 of the payload   192 Ed25519 signature of bytes 0 to 191
; The heading is signed with NeOS's package key (build/pkgkey.p), and it names the payload's hash, so one check covers both. What a
; package may do is in its heading and nowhere else: pkg_start gives the new process the rights the signed heading names and no others,
; and the desktop's own check on every request (kernel/usrv.p) then refuses whatever was not declared.
const PKG_HEAD 256
const PKG_KIND 1
const PKG_VER 2
const PKG_LEN 3
const PKG_RIGHTS 4
const PKG_A 5
const PKG_B 6
const PKG_K_APP 1
const PKG_K_DRIVER 2
const PKG_K_MODEL 3
const PKG_K_AGENT 4
; the rights anybody knows (prog/PROGS and the window right): a bit outside these is a package for some other NeOS
const PKG_RIGHTS_KNOWN 133119
const PKG_E_FORM -1
const PKG_E_SIG -2
const PKG_E_HASH -3
const PKG_E_FIELD -4
static PGH 256
static PGB 4096
static PGC 224
static PGD 64
static PGK 32

fn pkg_field b:buf k:i64 -> i64
  r = ld64 b k
  ret r
endfn

; is b (n bytes) a package signed by NeOS, whole and of a kind this system knows? 0, or why not:
;   PKG_E_FORM   not a package, or its lengths do not fit the n bytes
;   PKG_E_SIG    the heading is not signed with NeOS's package key (or was changed after signing)
;   PKG_E_HASH   the payload is not the one the heading names
;   PKG_E_FIELD  signed, but it names a kind or a right nobody knows
; The order matters: nothing in the heading is believed before its signature holds.
fn pkg_check b:buf n:i64 -> i64 !hw
  if ult n PKG_HEAD
    ret PKG_E_FORM
  end
  cap = len b
  if ugt n cap
    ret PKG_E_FORM
  end
  x = ld64 b 0
  if ne x 0x31474b50534f454e
    ret PKG_E_FORM
  end
  h = static PGH
  for i 0 32
    x = ld64 b i
    st64 h i x
  end
  ha = addr h
  sa = add ha 192
  k = static PGK
  call pkg_pubkey k
  ka = addr k
  r = call ed25519_verify sa ha 192 ka
  if ne r 1
    ret PKG_E_SIG
  end
  pl = ld64 h PKG_LEN
  room = sub n PKG_HEAD
  if ne pl room
    ret PKG_E_FORM
  end
  c = static PGC
  ca = addr c
  w = static PGB
  wa = addr w
  call sha5_init ca
  done = 0
  while ult done pl
    m = sub pl done
    if ugt m 4096
      m = 4096
    end
    o = add done PKG_HEAD
    for i 0 m
      j = add o i
      x = ld8 b j
      st8 w i x
    end
    call sha5_update ca wa m
    done = add done m
  end
  d = static PGD
  da = addr d
  call sha5_final ca da
  ok = 1
  for i 0 8
    j = add i 16
    x = ld64 h j
    y = ld64 d i
    if ne x y
      ok = 0
    end
  end
  if eq ok 0
    ret PKG_E_HASH
  end
  kd = ld64 h PKG_KIND
  if eq kd 0
    ret PKG_E_FIELD
  end
  if ugt kd PKG_K_AGENT
    ret PKG_E_FIELD
  end
  rt = ld64 h PKG_RIGHTS
  x = or rt PKG_RIGHTS_KNOWN
  if ne x PKG_RIGHTS_KNOWN
    ret PKG_E_FIELD
  end
  z = ld64 h 7
  if ne z 0
    ret PKG_E_FIELD
  end
  ret 0
endfn

; check the package b (n bytes) and start its payload as a process with exactly the rights its heading names, on CPU aff (-1: any).
; The pid, or a negative number: one of pkg_check's, or the loader's own. A package that is not a program (a model) is PKG_E_FIELD here.
fn pkg_start b:buf n:i64 aff:i64 -> i64 !hw
  r = call pkg_check b n
  if lt r 0
    ret r
  end
  kd = ld64 b PKG_KIND
  if eq kd PKG_K_MODEL
    ret PKG_E_FIELD
  end
  pl = ld64 b PKG_LEN
  im = static UIMG
  cap = len im
  if ugt pl cap
    ret PKG_E_FORM
  end
  ; the lock is held until the new process has its rights: it may start on another CPU at once
  f = call irq_save
  for i 0 pl
    j = add i PKG_HEAD
    x = ld8 b j
    st8 im i x
  end
  pid = call proc_create_img pl aff
  if gt pid 0
    rt = ld64 b PKG_RIGHTS
    call uv_set pid UV_MAY rt
  end
  call irq_restore f
  ret pid
endfn
