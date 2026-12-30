; AU4: the NeOS boot chime. 4 s at 22.05 kHz, stored as 44 KB of 4-bit IMA ADPCM (build/chimegen.p, made by
; tools/mkchime.py from assets/audio/neos-boot-chime.wav) and decoded to PCM the first time it is played.
static CHB 44160
static CHMT 512
static CHP 176416
static CHMW 16
; CHMW words: 0 decoded

fn chime_decode !hw
  w = static CHMW
  d = ld64 w 0
  if ne d 0
    ret
  end
  tb = static CHMT
  call chime_steps tb
  bb = static CHB
  call chime_load bb
  ta = addr tb
  tw = phys ta 356
  ba = addr bb
  bw = phys ba 44100
  pb = static CHP
  pa = addr pb
  pw = phys pa 176400
  pred = 0
  idx = 0
  for i 0 CHIME_N
    j = shr i 1
    by = ld8 bw j
    sh = and i 1
    sh = shl sh 2
    code = shr by sh
    code = and code 15
    step = ld32 tw idx
    df = shr step 3
    t = and code 1
    if ne t 0
      x = shr step 2
      df = add df x
    end
    t = and code 2
    if ne t 0
      x = shr step 1
      df = add df x
    end
    t = and code 4
    if ne t 0
      df = add df step
    end
    t = and code 8
    if ne t 0
      pred = sub pred df
    else
      pred = add pred df
    end
    if gt pred 32767
      pred = 32767
    end
    if lt pred -32768
      pred = -32768
    end
    m = and code 7
    if ult m 4
      idx = sub idx 1
    else
      x = sub m 3
      x = shl x 1
      idx = add idx x
    end
    if lt idx 0
      idx = 0
    end
    if gt idx 88
      idx = 88
    end
    o = and pred 0xffff
    st16 pw i o
  end
  st64 w 0 1
endfn

; start the chime on the mixer at volume 0..256; returns the voice (-1 when audio is not running)
fn chime_play vol:i64 -> i64 !hw
  call chime_decode
  pb = static CHP
  pa = addr pb
  v = call mix_play pa CHIME_N CHIME_RATE 1 vol
  ret v
endfn

; the address of the decoded chime (22.05 kHz mono s16) for the tests
fn chime_addr -> i64 !hw
  call chime_decode
  pb = static CHP
  pa = addr pb
  ret pa
endfn

; at boot: bring audio up and start the chime without waiting for it (the `nochime` switch skips it,
; `audtest` leaves the device to the audio test, `sndtest` to the sound module)
fn audio_boot !hw
  p = 0x656d6968636f6e
  x = call cmd_has p 7
  if ne x 0
    ret
  end
  p = 0x74736574647561
  x = call cmd_has p 7
  if ne x 0
    ret
  end
  ; `sndtest`: the card is the sound module's in that run (kernel/ktest10.p)
  p = 0x74736574646e73
  x = call cmd_has p 7
  if ne x 0
    ret
  end
  k = call mix_init
  if eq k 0
    ret
  end
  call pr_AU_BOOT
  call kdec k
  call knl
  call chime_play 256
endfn
