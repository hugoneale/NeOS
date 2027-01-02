; svc/sound.p: the sound service. The drivers for Intel HDA and AC'97 cards (kernel/hda.p, kernel/ac97.p), the mixer of eight
; voices (kernel/mixer.p) and the NeOS chime (kernel/chime.p), the same sources the kernel's own tests run, as a process outside
; the kernel. It holds the sound card (PCI class 4) and nothing else, and it is a module (kernel/mod.p): loaded when the machine has
; a card, taken out and loaded again while NeOS runs.
;
; Nobody has to feed it: it keeps the card's ring filled by itself, and sleeps longer while nothing plays. It answers on
; /run/sound. A request is five words (what, and four values), the answer four words (the result and three values):
;
;   1 status()        the card: 0 none, 1 Intel HDA, 2 AC'97; then its rate, how many sounds play now, how often the ring ran dry
;   2 master(v)       how loud the card is, 0 to 100
;   3 mute(m)         1 silent, 0 not
;   4 chime(vol)      play the NeOS chime at volume 0 to 256; the voice it plays on, or -1 when all eight are busy
;   5 quiet()         stop every sound
;
; The chime it brought along; the fifteen sounds are handed to it.
;
; A program that was given the right to (prog/PROGS: sn) links to /run/sound too and plays sound of its own, one stream for
; each link. It may ask 1, 4 and 6 to 12; 2, 3, 5 and 13 to 16 are the desktop's alone (-13).
;
;   6 play(rate, ch)  open this link's stream: 16 bits, 1 or 2 channels, 4000 to 192000 a second. Answers 0, then how many
;                     frames the service keeps for it at most (more than a second) and the card's rate; -16 with no voice free
;   7 state()         frames taken so far, how many of them have been heard, how many more it takes now, and how often
;                     the stream ran dry (frames thrown away because they did not fit, << 32)
;   8 set(what, v)    0 volume 0 to 256; 1 pause (1) and go on (0); 2 forget what has not been heard yet; 3 close;
;                     4 little delay (1) or as usual (0), for games: while such a stream is open the card's ring holds
;                     32 ms of sound (more where it learned that this is too little, svc/smartsnd.p) instead of 140 ms, and the first frames after silence are not held back. The
;                     program then has to bring its frames in time, a tick or two before they are due
;   9                 not a request and never answered: the word 9, then frames of sound, at most 248 bytes of them. A program
;                     sends what `state` said fits; what does not fit is thrown away, so the service never waits for a program
;
; And it records, when the card has an input (kernel/audin.p): the microphone, or the line input where there is none. Only for a
; program that was given the right to listen as well (prog/PROGS: mi); any other gets -13. One program at a time; the sound is the card's rate, 16 bits.
;
;  10 listen(ch)      start: 1 or 2 channels (1: the mean of left and right). Answers 0, then the rate; -19 when the card has no
;                     input, -16 when another program is recording
;  11 take(most)      the answer says how many frames follow (at most `most`, and at most seven messages' worth), then how many
;                     more wait and how often frames were lost because nobody fetched them for six seconds; then come the
;                     frames, each message the word 9 and up to 248 bytes of them
;  12 enough()        stop recording
;
; A stream that gets nothing plays silence, and the next frames are heard at once. What `state` says lets a player know
; which of its frames is in the air now: the frames it sent, less taken, plus heard.
;
; The desktop's alone, like 2, 3 and 5 (-13 for anybody else):
;
;  13 bank()          where the desktop is to copy NeOS's sounds (svc/cues.p): the address here, how many bytes, how many sounds
;  14 cue(n + vol * 256)  play sound n (1 to 15) of that bank at volume 0 to 256; its voice, or -1: no such sound in the bank as
;                     it is now, or all eight voices busy
;  15 level()         how loud the mix has been since this was last asked, 0 to 32767, and how many sounds play now. The colours
;                     of the desktop follow it (apps/alive.p)
;  16 learned(what + a * 256)  what the driver learned (svc/smartsnd.p, sq_ask): read it, switch learning on or off, have it forgotten
static SNQ 256
static SNA 256
static SNE 64
; the frames of each link's stream: a ring of ST_N frames of two channels
const ST_N 65536
static SNR 1048576
; SNT words, 32 for each link
static SNT 1024
; who is at the other end: 0 not known yet, 1 the kernel (the desktop), 2 a program
const ST_WHO 0
const ST_OPEN 1
const ST_VOICE 2
const ST_RATE 3
const ST_CH 4
; frames written and frames the mixer has gone through, both counted from the start; where the voice stood last
const ST_W 5
const ST_R 6
const ST_LAST 7
; up to here the ring holds nothing old ahead of what was written
const ST_Z 8
const ST_UNDER 9
const ST_PAUSE 10
const ST_VOL 11
const ST_LOST 12
const ST_STEP 13
; how far the mixer can read ahead in one go, and so how much silence is kept after the last frame
const ST_AHEAD 14
const ST_DRY 15
; after silence the first frames are held back until a twentieth of a second has come, or three ticks have passed: the
; mixer takes a tick's worth at a time and would run dry again between the first frames and the next
const ST_HOLD 16
const ST_HOLDT 17
; 1: little delay (set 4)
const ST_LOW 18
; 1: this program may record, says the kernel with the news of the link
const ST_HEAR 19
; what was recorded and not fetched yet: a ring of 262144 frames of two channels, six seconds
static SNC 1048576
static SNCT 64
static SNM 256
; SNCT words: the link that records + 1, its channels, frames recorded and frames handed out, where the card's ring was read
; up to, how often frames were lost, the rate
const RC_OWNER 0
const RC_CH 1
const RC_W 2
const RC_R 3
const RC_LAST 4
const RC_OVER 5
const RC_RATE 6
; frames to send after the answer that is on its way
const RC_OWE 7

; a short wait in timer ticks for the drivers: out here that is a sleep
fn au_wait n:i64
  call svc_sleep n
endfn

fn st_get l:i64 k:i64 -> i64
  t = static SNT
  i = shl l 5
  i = add i k
  r = ld64 t i
  ret r
endfn

fn st_set l:i64 k:i64 v:i64
  t = static SNT
  i = shl l 5
  i = add i k
  st64 t i v
endfn

; silence in frames [a, b) of link l's ring
fn st_zero l:i64 a:i64 b:i64
  w = static SNR
  ch = call st_get l ST_CH
  base = shl l 17
  while lt a b
    f = and a 65535
    o = mul f ch
    o = add o base
    st16 w o 0
    if eq ch 2
      o = add o 1
      st16 w o 0
    end
    a = add a 1
  end
endfn

; let link l's voice run, or stand still while it is paused or held back
fn st_run l:i64
  v = call st_get l ST_VOICE
  mv = static MXV
  b = shl v 3
  b = add b 5
  x = call st_get l ST_STEP
  p = call st_get l ST_PAUSE
  h = call st_get l ST_HOLD
  p = or p h
  if ne p 0
    x = 0
  end
  st64 mv b x
endfn

fn st_close l:i64 !hw
  o = call st_get l ST_OPEN
  if ne o 0
    v = call st_get l ST_VOICE
    call mix_stop v
  end
  call st_set l ST_OPEN 0
endfn

; how many more frames link l's stream takes now
fn st_room l:i64 -> i64
  w = call st_get l ST_W
  r = call st_get l ST_R
  a = call st_get l ST_AHEAD
  n = sub ST_N a
  n = sub n 64
  if gt w r
    n = sub n w
    n = add n r
  end
  if lt n 0
    n = 0
  end
  ret n
endfn

fn st_open l:i64 rate:i64 ch:i64 -> i64 !hw
  call st_close l
  if ult rate 4000
    ret -22
  end
  if ugt rate 192000
    ret -22
  end
  if eq ch 0
    ret -22
  end
  if ugt ch 2
    ret -22
  end
  dr = call mix_get 2
  if eq dr 0
    ret -19
  end
  w = static SNR
  base = shl l 15
  for i 0 32768
    j = add base i
    st64 w j 0
  end
  rb = slice w 0 8
  pa = addr rb
  o = shl l 18
  pa = add pa o
  v = call mix_play pa ST_N rate ch 256
  if lt v 0
    ret -16
  end
  call mix_set v 1 1
  mv = static MXV
  b = shl v 3
  b = add b 5
  step = ld64 mv b
  ; the mixer makes at most 4096 frames at the card's rate in one go
  a = mul rate 4096
  a = udiv a dr
  a = add a 64
  call st_set l ST_VOICE v
  call st_set l ST_RATE rate
  call st_set l ST_CH ch
  call st_set l ST_W 0
  call st_set l ST_R 0
  call st_set l ST_LAST 0
  call st_set l ST_Z ST_N
  call st_set l ST_UNDER 0
  call st_set l ST_PAUSE 0
  call st_set l ST_VOL 256
  call st_set l ST_LOST 0
  call st_set l ST_STEP step
  call st_set l ST_AHEAD a
  call st_set l ST_DRY 1
  call st_set l ST_HOLD 0
  call st_set l ST_LOW 0
  call st_set l ST_OPEN 1
  ret 0
endfn

; the frames of the message of n bytes in SNQ go into link l's ring
fn st_write l:i64 n:i64
  o = call st_get l ST_OPEN
  if eq o 0
    ret
  end
  q = static SNQ
  w = static SNR
  ch = call st_get l ST_CH
  fr = sub n 8
  fr = shr fr ch
  ; the mixer may have passed the end of the stream since it was looked at last: what is written there now would never be heard
  call st_tend l
  dry = call st_get l ST_DRY
  if ne dry 0
    ; silence was playing: these frames go where the mixer is now, after the frame it may be part of the way through,
    ; and the mixer stands still until enough of them have come
    r = call st_get l ST_R
    r = add r 2
    x = call st_get l ST_W
    if gt r x
      call st_set l ST_W r
    end
    h = call st_get l ST_HOLD
    lw = call st_get l ST_LOW
    h = or h lw
    if eq h 0
      call st_set l ST_HOLD 1
      now = syscall 6
      call st_set l ST_HOLDT now
      call st_run l
    end
  end
  room = call st_room l
  if ugt fr room
    x = call st_get l ST_LOST
    x = add x fr
    x = sub x room
    call st_set l ST_LOST x
    fr = room
  end
  at = call st_get l ST_W
  base = shl l 17
  i = 4
  for k 0 fr
    f = add at k
    f = and f 65535
    o = mul f ch
    o = add o base
    v = ld16 q i
    st16 w o v
    i = add i 1
    if eq ch 2
      o = add o 1
      v = ld16 q i
      st16 w o v
      i = add i 1
    end
  end
  at = add at fr
  call st_set l ST_W at
  if ne fr 0
    call st_set l ST_DRY 0
  end
endfn

; see how far the mixer has read link l's stream, and keep silence ahead of what was written
fn st_tend l:i64
  o = call st_get l ST_OPEN
  if eq o 0
    ret
  end
  v = call st_get l ST_VOICE
  mv = static MXV
  b = shl v 3
  b = add b 4
  pos = ld64 mv b
  cur = shr pos 16
  cur = and cur 65535
  last = call st_get l ST_LAST
  d = sub cur last
  d = and d 65535
  r = call st_get l ST_R
  r = add r d
  call st_set l ST_R r
  call st_set l ST_LAST cur
  w = call st_get l ST_W
  if gt r w
    ; it ran dry: silence is heard until the next frames come
    dry = call st_get l ST_DRY
    if eq dry 0
      u = call st_get l ST_UNDER
      u = add u 1
      call st_set l ST_UNDER u
      call st_set l ST_DRY 1
    end
    w = r
  end
  z = call st_get l ST_Z
  if lt z w
    z = w
  end
  t = call st_get l ST_AHEAD
  t = add t w
  if lt z t
    call st_zero l z t
    z = t
  end
  call st_set l ST_Z z
  h = call st_get l ST_HOLD
  if ne h 0
    go = 0
    have = sub w r
    x = call st_get l ST_RATE
    x = udiv x 20
    if uge have x
      go = 1
    end
    now = syscall 6
    t0 = call st_get l ST_HOLDT
    now = sub now t0
    if uge now 3
      go = 1
    end
    if ne go 0
      call st_set l ST_HOLD 0
      call st_run l
    end
  end
endfn

; how many of the frames taken have been heard: those the mixer went through, less what still waits in the card's ring
fn st_heard l:i64 -> i64
  r = call st_get l ST_R
  wp = call mix_get 3
  pl = call mix_get 5
  lead = sub wp pl
  if lt lead 0
    lead = 0
  end
  lead = shr lead 2
  rate = call st_get l ST_RATE
  dr = call mix_get 2
  lead = mul lead rate
  lead = udiv lead dr
  r = sub r lead
  if lt r 0
    r = 0
  end
  w = call st_get l ST_W
  if gt r w
    r = w
  end
  ret r
endfn

fn st_ctl l:i64 what:i64 val:i64 -> i64 !hw
  o = call st_get l ST_OPEN
  if eq o 0
    ret -9
  end
  v = call st_get l ST_VOICE
  mv = static MXV
  b = shl v 3
  b = add b 5
  if eq what 0
    if ugt val 256
      val = 256
    end
    call st_set l ST_VOL val
    p = call st_get l ST_PAUSE
    if eq p 0
      call mix_set v 0 val
    end
    ret 0
  end
  if eq what 1
    if ne val 0
      call st_set l ST_PAUSE 1
      call mix_set v 0 0
    else
      call st_set l ST_PAUSE 0
      x = call st_get l ST_VOL
      call mix_set v 0 x
    end
    call st_run l
    ret 0
  end
  if eq what 2
    call st_tend l
    r = call st_get l ST_R
    call st_set l ST_W r
    call st_set l ST_Z r
    call st_set l ST_DRY 1
    call st_set l ST_HOLD 0
    call st_run l
    call st_tend l
    ret 0
  end
  if eq what 3
    call st_close l
    ret 0
  end
  if eq what 4
    if ne val 0
      val = 1
    end
    call st_set l ST_LOW val
    if ne val 0
      call st_set l ST_HOLD 0
      call st_run l
    end
    ret 0
  end
  ret -22
endfn

; 1 while a stream with little delay is open; the mixer is told how much to keep queued
fn st_low -> i64
  r = 0
  for l 0 4
    o = call st_get l ST_OPEN
    x = call st_get l ST_LOW
    if ne o 0
      r = or r x
    end
  end
  s = static MXS
  t = call sq_ahead r
  st64 s 14 t
  ret r
endfn

; ---- sound coming in (kernel/audin.p) ----
fn rc_get k:i64 -> i64
  t = static SNCT
  r = ld64 t k
  ret r
endfn

fn rc_set k:i64 v:i64
  t = static SNCT
  st64 t k v
endfn

; take what the card has written since the last look into the service's own, longer ring
fn rc_tend !hw
  o = call rc_get RC_OWNER
  if eq o 0
    ret
  end
  pos = call cap_pos
  last = call rc_get RC_LAST
  d = sub pos last
  d = and d 65535
  d = shr d 2
  if eq d 0
    ret
  end
  ra = call cap_ring
  rw = phys ra 65536
  sw = static SNC
  cw = call rc_get RC_W
  li = shr last 2
  for i 0 d
    j = add li i
    j = and j 16383
    v = ld32 rw j
    j = add cw i
    j = and j 262143
    st32 sw j v
  end
  cw = add cw d
  call rc_set RC_W cw
  d = shl d 2
  last = add last d
  last = and last 65535
  call rc_set RC_LAST last
  ; what nobody fetched in six seconds is lost
  cr = call rc_get RC_R
  x = sub cw cr
  if ugt x 262080
    cr = sub cw 262080
    call rc_set RC_R cr
    n = call rc_get RC_OVER
    n = add n 1
    call rc_set RC_OVER n
  end
endfn

fn rc_close l:i64 !hw
  o = call rc_get RC_OWNER
  x = add l 1
  if eq o x
    call cap_close
    call rc_set RC_OWNER 0
  end
endfn

fn rc_open l:i64 ch:i64 -> i64 !hw
  o = call rc_get RC_OWNER
  x = add l 1
  if ne o 0
    if ne o x
      ret -16
    end
  end
  if eq ch 0
    ret -22
  end
  if ugt ch 2
    ret -22
  end
  r = call cap_open
  if eq r 0
    ret -19
  end
  call rc_set RC_OWNER x
  call rc_set RC_CH ch
  call rc_set RC_W 0
  call rc_set RC_R 0
  call rc_set RC_OVER 0
  call rc_set RC_RATE r
  p = call cap_pos
  p = and p 65532
  call rc_set RC_LAST p
  ret 0
endfn

; how many frames go out for a wish of `most`: what waits, and no more than seven messages' worth after the answer
fn rc_count l:i64 most:i64 -> i64 !hw
  o = call rc_get RC_OWNER
  x = add l 1
  if ne o x
    ret -9
  end
  call rc_tend
  cw = call rc_get RC_W
  cr = call rc_get RC_R
  n = sub cw cr
  if ugt n most
    n = most
  end
  ch = call rc_get RC_CH
  per = 868
  if eq ch 2
    per = 434
  end
  if ugt n per
    n = per
  end
  ret n
endfn

; send n frames to link l: the word 9, then the frames, 62 of two channels or 124 of one in a message
fn rc_send l:i64 n:i64 !hw
  m = static SNM
  sw = static SNC
  ch = call rc_get RC_CH
  cr = call rc_get RC_R
  per = 124
  if eq ch 2
    per = 62
  end
  while gt n 0
    k = n
    if ugt k per
      k = per
    end
    st64 m 0 9
    i = 4
    for f 0 k
      j = add cr f
      j = and j 262143
      v = ld32 sw j
      a = and v 0xffff
      b = shr v 16
      b = and b 0xffff
      if eq ch 2
        st16 m i a
        i = add i 1
        st16 m i b
        i = add i 1
      else
        ; one channel: the mean of the two
        a = shl a 48
        a = sar a 48
        b = shl b 48
        b = sar b 48
        a = add a b
        a = sar a 1
        st16 m i a
        i = add i 1
      end
    end
    by = shl i 1
    s = slice m 0 by
    x = syscall 18 l s 0
    cr = add cr k
    n = sub n k
  end
  call rc_set RC_R cr
endfn

fn sn_serve l:i64 -> i64 !hw
  q = static SNQ
  a = static SNA
  op = ld64 q 0
  a1 = ld64 q 1
  a2 = ld64 q 2
  who = call st_get l ST_WHO
  st64 a 0 -38
  st64 a 1 0
  st64 a 2 0
  st64 a 3 0
  if eq op 1
    k = call mix_get 1
    st64 a 0 k
    r = call mix_get 2
    st64 a 1 r
    n = call mix_nbusy
    st64 a 2 n
    u = call mix_get 8
    st64 a 3 u
  end
  hear = call st_get l ST_HEAR
  if eq hear 0
    if uge op 10
      if ule op 12
        st64 a 0 -13
        ret 32
      end
    end
  end
  if ne who 1
    ; how loud the card is, silencing everything, and NeOS's own sounds are the desktop's to say
    x = 0
    if eq op 2
      x = 1
    end
    if eq op 3
      x = 1
    end
    if eq op 5
      x = 1
    end
    if eq op 13
      x = 1
    end
    if eq op 14
      x = 1
    end
    if eq op 15
      x = 1
    end
    if eq op 16
      x = 1
    end
    if ne x 0
      st64 a 0 -13
      ret 32
    end
  end
  if eq op 2
    call mix_master a1
    st64 a 0 0
  end
  if eq op 3
    m = 0
    if ne a1 0
      m = 1
    end
    call mix_mute m
    st64 a 0 0
  end
  if eq op 4
    if ugt a1 256
      a1 = 256
    end
    v = call chime_play a1
    st64 a 0 v
  end
  if eq op 5
    ; the sounds of the system; what programs play is theirs to stop
    for i 0 8
      mine = 1
      for k 0 4
        o = call st_get k ST_OPEN
        v = call st_get k ST_VOICE
        if ne o 0
          if eq v i
            mine = 0
          end
        end
      end
      if ne mine 0
        call mix_stop i
      end
    end
    st64 a 0 0
  end
  if eq op 6
    r = call st_open l a1 a2
    st64 a 0 r
    if eq r 0
      n = call st_room l
      st64 a 1 n
      n = call mix_get 2
      st64 a 2 n
    end
  end
  if eq op 7
    o = call st_get l ST_OPEN
    st64 a 0 -9
    if ne o 0
      call st_tend l
      n = call st_get l ST_W
      st64 a 0 n
      n = call st_heard l
      st64 a 1 n
      n = call st_room l
      st64 a 2 n
      n = call st_get l ST_LOST
      n = shl n 32
      u = call st_get l ST_UNDER
      n = or n u
      st64 a 3 n
    end
  end
  if eq op 8
    r = call st_ctl l a1 a2
    st64 a 0 r
  end
  if eq op 10
    r = call rc_open l a1
    st64 a 0 r
    if eq r 0
      n = call rc_get RC_RATE
      st64 a 1 n
    end
  end
  if eq op 11
    n = call rc_count l a1
    st64 a 0 n
    if ge n 0
      call rc_set RC_OWE n
      w = call rc_get RC_W
      r = call rc_get RC_R
      w = sub w r
      w = sub w n
      st64 a 1 w
      r = call rc_get RC_OVER
      st64 a 2 r
    end
  end
  if eq op 12
    call rc_close l
    st64 a 0 0
  end
  if eq op 13
    b = static SNB
    x = addr b
    st64 a 0 x
    st64 a 1 SNB_BYTES
    st64 a 2 SND_N
  end
  if eq op 14
    n = and a1 255
    v = shr a1 8
    if ugt v 256
      v = 256
    end
    v = call snd_play n v
    st64 a 0 v
  end
  if eq op 15
    v = call mix_level
    st64 a 0 v
    n = call mix_nbusy
    st64 a 1 n
  end
  if eq op 16
    w = and a1 255
    v = shr a1 8
    v = call sq_ask w v
    st64 a 0 v
  end
  ret 32
endfn

; is anything still to be heard: a voice that plays, or its last samples on their way through the ring
fn sn_playing -> i64 !hw
  n = call mix_nbusy
  if ne n 0
    ret 1
  end
  pl = call mix_get 5
  e = call mix_get 9
  if ult pl e
    ret 1
  end
  ret 0
endfn

fn main -> i64 !hw
  k = call mix_init
  if ne k 0
    call sq_start k
  end
  q = static SNQ
  a = static SNA
  e = static SNE
  loop
    busy = 0
    ; who has come and who has gone
    for turn 0 16
      ev = slice e 0 32
      n = syscall 10 ev 0
      if ne n 1
        break
      end
      kind = ld64 e 0
      l = ld64 e 1
      what = ld64 e 2
      pid = ld64 e 3
      if eq kind 6
        if ult l 4
          if eq what 1
            call st_close l
            call rc_close l
            who = 2
            if eq pid 0
              who = 1
            end
            call st_set l ST_WHO who
            h = shr pid 32
            call st_set l ST_HEAR h
          end
        end
      end
    end
    for l 0 4
      ; as much as waits on a link, in order: its mailbox holds eight
      for turn 0 8
        rq = slice q 0 256
        n = syscall 19 l rq 0
        if eq n -32
          call st_close l
          call rc_close l
          call st_set l ST_WHO 0
          call st_set l ST_HEAR 0
          x = syscall 20 l
        end
        if lt n 8
          break
        end
        op = ld64 q 0
        if eq op 9
          call st_write l n
        else
          if ge n 40
            call rc_set RC_OWE 0
            ln = call sn_serve l
            ans = slice a 0 ln
            x = syscall 18 l ans 0
            owe = call rc_get RC_OWE
            if ne owe 0
              call rc_send l owe
            end
          end
        end
        busy = 1
      end
    end
    for l 0 4
      call st_tend l
    end
    ; the card is looked at once a tick at most, however much mail there is
    now = syscall 6
    last = ld64 e 4
    if ne now last
      st64 e 4 now
      x = call st_low
      x = call mix_poll
      call sq_tick now
      call rc_tend
    end
    if eq busy 0
      ; the ring holds about 140 ms: twice in that time while something plays, and seldom while all is silent
      w = 8
      if eq k 0
        w = 100
      end
      p = call sn_playing
      if ne p 0
        w = 2
      end
      p = call rc_get RC_OWNER
      if ne p 0
        w = 2
      end
      p = call st_low
      if ne p 0
        w = 1
      end
      call svc_nap w
    end
  end
  ret 0
endfn
