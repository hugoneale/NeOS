; shell/sound.p: the sounds of NeOS, as the desktop asks for them. The glass music (start-up, log in, log out, shutdown, reboot)
; and the small sounds are made by tools/mkmusic.py and travel in the asset pack at A_SND as 4-bit IMA ADPCM at 22.05 kHz. The
; card, the mixer and the unpacking belong to the sound service (svc/sound.p, svc/cues.p), a process of its own that can end and
; start again. So a sound is played in two steps: its part of the bank is copied into the service's memory, once for each
; service that comes, and then the service is asked for it by number (kernel/sndcli.p).
; Anything in the shell or an app plays one with  sys_set SYS_SNDCUE n  (numbers in shell/pstbump.p); snd_tick in
; shell/persist.p picks that up on the next tick. Code that may touch hardware can call snd_play itself.
; SNDS words: 0..15 the service's epoch + 1 in which cue i was handed over, 16 the same for the head of the bank,
; 32 cues played since the start
static SNDS 512

; one word of the record of cue c (0 based): 0 where its data starts in the bank, 1 frames, 2 channels
fn snd_rec c:i64 k:i64 -> i64
  a = static ASSETS
  q = shl c 4
  q = add q 384
  q = add q A_SND
  q = shr q 2
  q = add q k
  r = ld32 a q
  ret r
endfn

; hand bytes off..off+n of the bank to the service; 0 when done
fn snd_hand off:i64 n:i64 -> i64 !hw
  x = add off n
  if ugt x SND_BYTES
    ret -1
  end
  a = static ASSETS
  o = add A_SND off
  w = slice a o n
  r = call sc_copy w off n
  ret r
endfn

; play sound n (1..SND_N) at volume 0..256. Returns its voice, or -1 when there is no sound service, no such sound or no free
; voice. One of the five pieces that is still sounding is left alone; a small sound starts again from its beginning.
fn snd_play n:i64 vol:i64 -> i64 !hw
  if lt n 1
    ret -1
  end
  if gt n SND_N
    ret -1
  end
  c = sub n 1
  w = static SNDS
  ; twice at most: a service that ended and came back in the middle is handed the sound again
  for try 0 2
    room = call sc_bank
    if lt room SND_BYTES
      ret -1
    end
    ep = call sc_epoch
    ep = add ep 1
    r = 0
    h = ld64 w 16
    if ne h ep
      ; the head: the mark, the table of steps and every sound's record, up to where the first sound begins
      x = call snd_rec 0 0
      r = call snd_hand 0 x
      if eq r 0
        st64 w 16 ep
      end
    end
    h = ld64 w c
    if eq r 0
      if ne h ep
        off = call snd_rec c 0
        nb = call snd_rec c 1
        ch = call snd_rec c 2
        nb = add nb 1
        nb = shr nb 1
        nb = mul nb ch
        r = call snd_hand off nb
        if eq r 0
          st64 w c ep
        end
      end
    end
    if eq r 0
      v = call sc_cue n vol
      g = call sc_gone
      if eq g 0
        if ge v 0
          x = ld64 w 32
          x = add x 1
          st64 w 32 x
        end
        ret v
      end
    end
  end
  ret -1
endfn
