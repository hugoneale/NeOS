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
;   6 bank()          where the desktop is to copy NeOS's sounds (svc/cues.p): the address here, how many bytes, how many sounds
;   7 cue(n + vol * 256)  play sound n (1 to 15) of that bank at volume 0 to 256; its voice, or -1: no such sound in the bank as
;                     it is now, or all eight voices busy
;   8 level()         how loud the mix has been since this was last asked, 0 to 32767, and how many sounds play now. The colours
;                     of the desktop follow it (apps/alive.p)
;
; The chime it brought along; the fifteen sounds are handed to it. Sound from a program needs a way to hand samples over as they
; are made; the mixer here is ready for it and no request does it yet.
static SNQ 256
static SNA 256

; a short wait in timer ticks for the drivers: out here that is a sleep
fn au_wait n:i64
  call svc_sleep n
endfn

fn sn_serve -> i64 !hw
  q = static SNQ
  a = static SNA
  op = ld64 q 0
  a1 = ld64 q 1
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
    for i 0 8
      call mix_stop i
    end
    st64 a 0 0
  end
  if eq op 6
    b = static SNB
    x = addr b
    st64 a 0 x
    st64 a 1 SNB_BYTES
    st64 a 2 SND_N
  end
  if eq op 7
    n = and a1 255
    v = shr a1 8
    if ugt v 256
      v = 256
    end
    v = call snd_play n v
    st64 a 0 v
  end
  if eq op 8
    v = call mix_level
    st64 a 0 v
    n = call mix_nbusy
    st64 a 1 n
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
  q = static SNQ
  a = static SNA
  loop
    busy = 0
    for l 0 4
      rq = slice q 0 256
      n = syscall 19 l rq 0
      if eq n -32
        x = syscall 20 l
      end
      if ge n 40
        ln = call sn_serve
        ans = slice a 0 ln
        x = syscall 18 l ans 0
        busy = 1
      end
    end
    x = call mix_poll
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
      call svc_nap w
    end
  end
  ret 0
endfn
