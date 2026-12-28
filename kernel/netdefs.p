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
