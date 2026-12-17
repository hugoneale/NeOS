; K3: capabilities. A capability is one 64-bit word held in a thread's capability space (16 slots per thread):
;   bit 62 valid | bits 32-47 generation | bits 16-31 rights | bits 0-15 object index
; Objects live in a global table with a kind, two payload words and a generation. Revoking an object bumps its
; generation, which kills every capability to it at once. A capability can only be copied with equal or fewer
; rights, and only if it carries the GRANT right.
const MAXOBJ 256
const OSTRIDE 8
const O_KIND 0
const O_A 1
const O_B 2
const O_GEN 3
const O_SENDQ 4
const O_RECVQ 5
const K_EP 1
const K_MEM 2
const K_THREAD 3
const R_SEND 1
const R_RECV 2
const R_GRANT 4
const R_READ 8
const R_WRITE 16
const R_MAP 32
const R_REVOKE 64
const R_ALL 127
const CSLOTS 16
static OBJ 16384
static CSP 8192

fn oget o:i64 f:i64 -> i64
  b = static OBJ
  i = mul o OSTRIDE
  i = add i f
  r = ld64 b i
  ret r
endfn

fn oset o:i64 f:i64 x:i64
  b = static OBJ
  i = mul o OSTRIDE
  i = add i f
  st64 b i x
endfn

; new kernel object; returns its index or -1
fn obj_create kind:i64 a:i64 b:i64 -> i64 !hw
  f = call irq_save
  r = -1
  for o 1 MAXOBJ
    k = call oget o O_KIND
    if eq k 0
      if lt r 0
        r = o
      end
    end
  end
  if ge r 0
    call oset r O_KIND kind
    call oset r O_A a
    call oset r O_B b
    call oset r O_SENDQ -1
    call oset r O_RECVQ -1
  end
  call irq_restore f
  ret r
endfn

fn cap_make o:i64 rights:i64 -> i64
  g = call oget o O_GEN
  g = and g 0xffff
  g = shl g 32
  r = shl rights 16
  r = or r o
  r = or r g
  x = shl 1 62
  r = or r x
  ret r
endfn

fn cs_get t:i64 s:i64 -> i64
  b = static CSP
  i = mul t CSLOTS
  i = add i s
  r = ld64 b i
  ret r
endfn

fn cs_set t:i64 s:i64 x:i64
  b = static CSP
  i = mul t CSLOTS
  i = add i s
  st64 b i x
endfn

; put a capability in the first free slot of thread t; slot or -1
fn cap_install t:i64 c:i64 -> i64
  r = -1
  for s 0 CSLOTS
    x = call cs_get t s
    if eq x 0
      if lt r 0
        r = s
      end
    end
  end
  if ge r 0
    call cs_set t r c
  end
  ret r
endfn

; the object behind slot s of thread t when the capability is valid, has the rights and the kind, else -1
fn cap_check t:i64 s:i64 need:i64 kind:i64 -> i64
  if uge s CSLOTS
    ret -1
  end
  c = call cs_get t s
  v = shr c 62
  v = and v 1
  if eq v 0
    ret -1
  end
  o = and c 0xffff
  rt = shr c 16
  rt = and rt 0xffff
  gn = shr c 32
  gn = and gn 0xffff
  og = call oget o O_GEN
  og = and og 0xffff
  if ne gn og
    ret -1
  end
  k = call oget o O_KIND
  if ne k kind
    ret -1
  end
  m = and rt need
  if ne m need
    ret -1
  end
  ret o
endfn

; copy slot src of thread t into thread d with rights masked down; new slot or -1
fn cap_derive t:i64 src:i64 d:i64 mask:i64 -> i64
  if uge src CSLOTS
    ret -1
  end
  c = call cs_get t src
  v = shr c 62
  v = and v 1
  if eq v 0
    ret -1
  end
  rt = shr c 16
  rt = and rt 0xffff
  g = and rt R_GRANT
  if eq g 0
    ret -1
  end
  nr = and rt mask
  o = and c 0xffff
  gn = shr c 32
  gn = and gn 0xffff
  og = call oget o O_GEN
  og = and og 0xffff
  if ne gn og
    ret -1
  end
  nc = call cap_make o nr
  r = call cap_install d nc
  ret r
endfn

fn cap_delete t:i64 s:i64
  call cs_set t s 0
endfn

; kill every capability to the object behind slot s (needs the REVOKE right)
fn cap_revoke t:i64 s:i64 kind:i64 -> i64
  o = call cap_check t s R_REVOKE kind
  if lt o 0
    ret -1
  end
  g = call oget o O_GEN
  g = add g 1
  call oset o O_GEN g
  ret o
endfn

fn caps_clear t:i64
  for s 0 CSLOTS
    call cs_set t s 0
  end
endfn
