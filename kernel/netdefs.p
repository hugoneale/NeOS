; What the network stack, its drivers and those who ask the network service have in common: copying bytes, and the states of a
; TCP connection as tcp_state reports them.
const TS_FREE 0
const TS_SYNSENT 1
const TS_EST 2
const TS_FIN1 3
const TS_FIN2 4
const TS_CLOSEWAIT 5
const TS_LASTACK 6
const TS_TIMEWAIT 7
const TS_LISTEN 8
const TS_SYNRCVD 9
const TS_CLOSED 10
; copy n bytes between two physical addresses
fn mem_copy dst:i64 src:i64 n:i64 !hw
  if eq n 0
    ret
  end
  s = phys src n
  d = phys dst n
  for i 0 n
    c = ld8 s i
    st8 d i c
  end
endfn

fn mem_zero dst:i64 n:i64 !hw
  if eq n 0
    ret
  end
  d = phys dst n
  for i 0 n
    st8 d i 0
  end
endfn

; big-endian access to memory at physical address a
fn pk8 a:i64 off:i64 -> i64 !hw
  p = add a off
  w = phys p 1
  v = ld8 w 0
  ret v
endfn

fn pk16 a:i64 off:i64 -> i64 !hw
  p = add a off
  w = phys p 2
  h = ld8 w 0
  l = ld8 w 1
  h = shl h 8
  v = or h l
  ret v
endfn

fn pk32 a:i64 off:i64 -> i64 !hw
  p = add a off
  w = phys p 4
  v = 0
  for i 0 4
    c = ld8 w i
    v = shl v 8
    v = or v c
  end
  ret v
endfn

fn pt8 a:i64 off:i64 v:i64 !hw
  p = add a off
  w = phys p 1
  st8 w 0 v
endfn

fn pt16 a:i64 off:i64 v:i64 !hw
  p = add a off
  w = phys p 2
  h = shr v 8
  st8 w 0 h
  st8 w 1 v
endfn

fn pt32 a:i64 off:i64 v:i64 !hw
  p = add a off
  w = phys p 4
  for i 0 4
    s = sub 3 i
    s = shl s 3
    c = shr v s
    st8 w i c
  end
endfn
