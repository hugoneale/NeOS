; svc/cues.p: the sounds of NeOS, played by the sound service. The glass music (start-up, log in, log out, shutdown, reboot) and
; the small sounds are made by tools/mkmusic.py: 4-bit IMA ADPCM at 22.05 kHz, 593 KiB in all. That is more than a service's image
; may hold, so the service does not bring them along: the desktop, which has them in its asset pack, copies the bank into SNB here
; (request 6 tells it where, shell/sound.p does it) and then asks for a sound by its number (request 7). A sound is unpacked to
; 16-bit PCM in SNDPCM the first time it is played and handed to the mixer. Nothing in the bank is believed before snd_ok has
; looked at it: a bank that is not there yet, or not whole, plays nothing.
; SNDS words: 0..15 cue i is unpacked, 16..31 the voice of cue i + 1, 32 cues played since the start
; the first five are the pieces: one that still sounds is left alone when it is asked for again
const CUE_PIECES 5
const A_SND 0
static SNDS 512

; one word of the record of cue c (0 based): 0 where its data starts in the bank, 1 frames, 2 channels, 3 first sample in SNDPCM
fn snd_rec c:i64 k:i64 -> i64
  a = static SNB
  q = shl c 4
  q = add q 384
  q = add q A_SND
  q = shr q 2
  q = add q k
  r = ld32 a q
  ret r
endfn

fn snd_rate -> i64
  a = static SNB
  q = add A_SND 12
  q = shr q 2
  r = ld32 a q
  ret r
endfn

fn snd_unpack c:i64
  w = static SNDS
  d = ld64 w c
  if ne d 0
    ret
  end
  a = static SNB
  pb = static SNDPCM
  off = call snd_rec c 0
  frames = call snd_rec c 1
  ch = call snd_rec c 2
  ps = call snd_rec c 3
  sb = add A_SND 16
  sb = shr sb 2
  nb = add frames 1
  nb = shr nb 1
  for k 0 ch
    base = mul k nb
    base = add base off
    base = add base A_SND
    pred = 0
    idx = 0
    o = add ps k
    for i 0 frames
      j = shr i 1
      j = add j base
      by = ld8 a j
      sh = and i 1
      sh = shl sh 2
      code = shr by sh
      code = and code 15
      q = add sb idx
      step = ld32 a q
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
      x = and pred 0xffff
      st16 pb o x
      o = add o ch
    end
  end
  st64 w c 1
endfn

; play sound n (1..SND_N) at volume 0..256. Returns its voice, or -1 when there is no sound card, no such sound or no free voice.
; One of the five pieces that is still sounding is left alone; a small sound starts again from its beginning.
fn snd_play n:i64 vol:i64 -> i64 !hw
  if lt n 1
    ret -1
  end
  if gt n SND_N
    ret -1
  end
  k = call mix_init
  if eq k 0
    ret -1
  end
  c = sub n 1
  ok = call snd_ok c
  if eq ok 0
    ret -1
  end
  w = static SNDS
  o = add c 16
  v = ld64 w o
  if ne v 0
    v = sub v 1
    b = call mix_busy v
    if ne b 0
      if ule n CUE_PIECES
        ret v
      end
      call mix_stop v
    end
    st64 w o 0
  end
  call snd_unpack c
  frames = call snd_rec c 1
  ch = call snd_rec c 2
  ps = call snd_rec c 3
  rate = call snd_rate
  pb = static SNDPCM
  src = addr pb
  ps = shl ps 1
  src = add src ps
  v = call mix_play src frames rate ch vol
  if lt v 0
    ret v
  end
  ; the voice may have belonged to a sound that ended
  v1 = add v 1
  for i 0 16
    q = add i 16
    x = ld64 w q
    if eq x v1
      st64 w q 0
    end
  end
  st64 w o v1
  x = ld64 w 32
  x = add x 1
  st64 w 32 x
  ret v
endfn

; 1 while sound n can still be heard
fn snd_busy n:i64 -> i64 !hw
  w = static SNDS
  o = add n 15
  v = ld64 w o
  if eq v 0
    ret 0
  end
  v = sub v 1
  b = call mix_busy v
  if ne b 0
    b = 1
  end
  ret b
endfn

; is the record of cue c (0 based) one that can be played from this bank: the bank's mark is there, and its sound and what it
; unpacks to lie inside SNB and SNDPCM
fn snd_ok c:i64 -> i64
  a = static SNB
  m = ld32 a 0
  if ne m 0x534f454e
    ret 0
  end
  n = ld32 a 2
  if ne n SND_N
    ret 0
  end
  off = call snd_rec c 0
  frames = call snd_rec c 1
  ch = call snd_rec c 2
  ps = call snd_rec c 3
  if eq frames 0
    ret 0
  end
  if ugt frames 4194304
    ret 0
  end
  if eq ch 0
    ret 0
  end
  if ugt ch 2
    ret 0
  end
  if ult off 624
    ret 0
  end
  nb = add frames 1
  nb = shr nb 1
  nb = mul nb ch
  e = add off nb
  if ugt e SNB_BYTES
    ret 0
  end
  e = mul frames ch
  e = add e ps
  if ugt e SND_PCM
    ret 0
  end
  ret 1
endfn
