; Sound, as seen from the kernel's side (the desktop's thread still lives there): every function asks the sound service over a link
; (svc/sound.p has the list of requests). When the service is not there (no card, the module taken out, or between its end and
; its new start) each of them says so at once or within half a second, and nothing waits longer: sound must never hold the
; desktop up. sc_epoch goes up each time a new link is made, so whoever set the volume knows to set it again.
static SNCS 64
; SNCS words: 0 the link's end + 1, 1 epoch, 2 taken, 3 the last call got no answer
static SNCQ 64
static SNCA 64
static SNCN 16
; what sc_status saw last: the card, its rate, sounds playing, times the ring ran dry
static SNCC 32

fn sc_epoch -> i64
  s = static SNCS
  r = ld64 s 1
  ret r
endfn

fn sc_take !hw
  s = static SNCS
  loop
    f = call irq_save
    l = ld64 s 2
    if eq l 0
      st64 s 2 1
      call irq_restore f
      ret
    end
    call irq_restore f
    call sched_sleep 1
  end
endfn

fn sc_give
  s = static SNCS
  st64 s 2 0
endfn

; one request; the answer is in SNCA and its first word is returned. Word 3 of SNCS says whether an answer came at all
fn sc_rpc op:i64 a1:i64 -> i64 !hw
  s = static SNCS
  q = static SNCQ
  a = static SNCA
  st64 s 3 1
  e = ld64 s 0
  if eq e 0
    nm = static SNCN
    st64 nm 0 0x756f732f6e75722f
    st64 nm 1 0x646e
    e = call kl_link nm 10
    if lt e 0
      ret -1
    end
    e = add e 1
    st64 s 0 e
    ep = ld64 s 1
    ep = add ep 1
    st64 s 1 ep
  end
  e = sub e 1
  st64 q 0 op
  st64 q 1 a1
  st64 q 2 0
  st64 q 3 0
  st64 q 4 0
  r = call kl_send e q 40 10
  if eq r 0
    r = call kl_recv e a 64 50
  end
  if lt r 32
    ; gone, or silent: let go of the link. The next call looks for the service again
    call kl_unlink e
    st64 s 0 0
    ret -1
  end
  st64 s 3 0
  r = ld64 a 0
  ret r
endfn

; a call whose answer is one number; `bad` when the service gave none
fn sc_ask op:i64 a1:i64 bad:i64 -> i64 !hw
  call sc_take
  r = call sc_rpc op a1
  s = static SNCS
  x = ld64 s 3
  if ne x 0
    r = bad
  end
  call sc_give
  ret r
endfn

; the card: 0 none (or no service), 1 Intel HDA, 2 AC'97. The rest of the answer is kept for sc_cached
fn sc_status -> i64 !hw
  call sc_take
  r = call sc_rpc 1 0
  s = static SNCS
  x = ld64 s 3
  c = static SNCC
  if ne x 0
    r = 0
    for i 0 4
      st64 c i 0
    end
  else
    a = static SNCA
    for i 0 4
      v = ld64 a i
      st64 c i v
    end
  end
  call sc_give
  ret r
endfn

; what sc_status saw last: 0 the card, 1 its rate, 2 sounds playing, 3 times the ring ran dry
fn sc_cached i:i64 -> i64
  c = static SNCC
  r = ld64 c i
  ret r
endfn

; 0 when the service took it, -1 when there is none
fn sc_master v:i64 -> i64 !hw
  r = call sc_ask 2 v -1
  ret r
endfn

fn sc_mute m:i64 -> i64 !hw
  r = call sc_ask 3 m -1
  ret r
endfn

; the NeOS chime at volume 0 to 256: the voice it plays on, or -1
fn sc_chime vol:i64 -> i64 !hw
  r = call sc_ask 4 vol -1
  ret r
endfn

fn sc_quiet -> i64 !hw
  r = call sc_ask 5 0 -1
  ret r
endfn
