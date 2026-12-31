; Sound, as seen from the kernel's side (the desktop's thread still lives there): every function asks the sound service over a link
; (svc/sound.p has the list of requests). When the service is not there (no card, the module taken out, or between its end and
; its new start) each of them says so at once or within half a second, and nothing waits longer: sound must never hold the
; desktop up. sc_epoch goes up each time a new link is made, so whoever set the volume knows to set it again.
static SNCS 64
; SNCS words: 0 the link's end + 1, 1 epoch, 2 taken, 3 the last call got no answer, 4 where the service keeps the sounds it is
; handed, 5 how many bytes that is, 6 the epoch those two were learnt in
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

; ---------------------------------------------------------------- the sounds the desktop hands over (shell/sound.p, svc/cues.p)
; how many bytes of sounds the service takes, or -1 without a service. Asked once for each new link
fn sc_bank -> i64 !hw
  s = static SNCS
  call sc_take
  e = ld64 s 0
  ep = ld64 s 1
  le = ld64 s 6
  if ne e 0
    if eq le ep
      n = ld64 s 5
      call sc_give
      ret n
    end
  end
  r = call sc_rpc 13 0
  x = ld64 s 3
  n = -1
  if eq x 0
    a = static SNCA
    n = ld64 a 1
    st64 s 4 r
    st64 s 5 n
    ep = ld64 s 1
    st64 s 6 ep
  end
  call sc_give
  ret n
endfn

; copy the n bytes of src to byte off of the service's sounds; 0 when done. Sixteen KiB at a time: the link is looked at with
; interrupts off, so the service's memory cannot go away in the middle, and that must not last
fn sc_copy src:buf off:i64 n:i64 -> i64 !hw
  s = static SNCS
  cap = len src
  if ugt n cap
    ret -1
  end
  call sc_take
  i = 0
  r = 0
  while ult i n
    k = sub n i
    if ugt k 16384
      k = 16384
    end
    w = slice src i k
    f = call irq_save
    e = ld64 s 0
    ep = ld64 s 1
    le = ld64 s 6
    va = ld64 s 4
    room = ld64 s 5
    r = -1
    if ne e 0
      if eq le ep
        x = add off i
        x = add x k
        if ule x room
          e = sub e 1
          pid = call kl_peer e
          if gt pid 0
            va = add va off
            va = add va i
            r = call ucopy_out pid va w k
          end
        end
      end
    end
    call irq_restore f
    if ne r 0
      i = n
    else
      i = add i k
    end
  end
  if ne r 0
    ; gone, or not the service these numbers came from: let go of the link, and the next call looks for the service again
    e = ld64 s 0
    if ne e 0
      e = sub e 1
      call kl_unlink e
      st64 s 0 0
    end
    st64 s 3 1
  end
  call sc_give
  ret r
endfn

; 1 when the last call got no answer: the service is gone, or was a moment ago
fn sc_gone -> i64
  s = static SNCS
  r = ld64 s 3
  ret r
endfn

; play sound n of the bank at volume 0 to 256: the voice it plays on, or -1
fn sc_cue n:i64 vol:i64 -> i64 !hw
  v = shl vol 8
  v = or v n
  r = call sc_ask 14 v -1
  ret r
endfn

; how loud the mix has been since this was last asked, 0 to 32767 (0 without a service); sounds playing now go to sc_cached 2
fn sc_loud -> i64 !hw
  call sc_take
  r = call sc_rpc 15 0
  s = static SNCS
  x = ld64 s 3
  if ne x 0
    r = 0
  else
    a = static SNCA
    c = static SNCC
    v = ld64 a 1
    st64 c 2 v
  end
  call sc_give
  ret r
endfn
