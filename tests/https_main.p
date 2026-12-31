; kernel/https.p's https_talk against a connection that does what the test wants (tests/test_bridge.py; tools/build_bridge.sh takes
; https_talk itself out of kernel/https.p and puts it before this). The connection's steps, in HTC: 0 how many reads there were,
; 1 bytes that wait, 2 the state (2 open, 5 the server closed), 3 which case.
; Case 0: the answer and the server's close arrive in the moment a wait ends without a byte. Case 1: the server closes and sends nothing.
; Exit code: 0 both right, 1 the answer was lost, 2 the close without an answer was not taken for the end.
static HTC 64
static HTD 64

fn tg6 i:i64 -> i64
  ret 0
endfn
fn tls_send a:i64 n:i64 -> i64
  ret n
endfn
fn tls_close
endfn
fn tl_state s:i64 -> i64
  c = static HTC
  r = ld64 c 2
  ret r
endfn
fn tl_avail s:i64 -> i64
  c = static HTC
  r = ld64 c 1
  ret r
endfn
fn tls_recv dst:i64 mx:i64 ticks:i64 -> i64
  c = static HTC
  k = ld64 c 0
  k1 = add k 1
  st64 c 0 k1
  if eq k 0
    st64 c 2 5
    w = ld64 c 3
    if eq w 0
      st64 c 1 12
    end
    ret 0
  end
  n = ld64 c 1
  if eq n 0
    ret 0
  end
  st64 c 1 0
  d = static HTD
  st64 d 0 0x312e312f50545448
  st32 d 2 0x30303220
  ret n
endfn

fn talk w:i64 -> i64
  c = static HTC
  st64 c 0 0
  st64 c 1 0
  st64 c 2 2
  st64 c 3 w
  h = static HTPS
  st64 h 6 40
  st64 h 7 512
  r = call https_talk 0 1 0 0 0
  ret r
endfn

fn main -> i64 !os
  r = call talk 0
  if ne r 200
    syscall 60 1
  end
  r = call talk 1
  c = static HTC
  k = ld64 c 0
  if ne r 0
    syscall 60 2
  end
  if ne k 1
    syscall 60 2
  end
  ret 0
endfn
