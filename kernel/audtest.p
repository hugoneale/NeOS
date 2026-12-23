; Audio boot test (kernel switch `audtest`; tests/test_audio.py boots QEMU once with Intel HDA and once with AC'97,
; captures the sound card to a WAV file on the host and checks what was played).
; Timeline: tone (two voices) 0.5 s, silence, a muted tone 0.5 s, silence, the boot chime 4 s.
static AUDTONE 176416
static AUT 64

fn tone_fill !hw
  tb = static AUDTONE
  ta = addr tb
  w = phys ta 176400
  ph = 0
  for f 0 44100
    v = shr ph 2
    v = sub v 8192
    v = and v 0xffff
    j = shl f 1
    st16 w j v
    j = add j 1
    st16 w j v
    ph = add ph 1486
    ph = and ph 0xffff
  end
endfn

fn audio_tests !hw
  p = 0x74736574647561
  x = call cmd_has p 7
  if eq x 0
    ret
  end
  k = call mix_init
  if eq k 0
    call pr_AU_NONE
    call knl
    call t_begin 0
    call pr_T_AUDEV
    call knl
    ret
  end
  call pr_AU_KIND
  call kdec k
  call pr_AU_RATE
  r = call mix_get 2
  call kdec r
  call knl
  call t_begin 1
  call pr_T_AUDEV
  call knl
  call tone_fill
  tb = static AUDTONE
  ta = addr tb
  ; two voices at different pitches
  v1 = call mix_play ta 22050 44100 2 160
  v2 = call mix_play ta 22050 33075 2 96
  ok = 0
  if ge v1 0
    if ge v2 0
      if ne v1 v2
        ok = 1
      end
    end
  end
  p1 = call aud_pos
  call wait_lticks 12
  p2 = call aud_pos
  mv = 0
  if ne p1 p2
    mv = 1
  end
  call mix_drain
  nb = call mix_nbusy
  if ne nb 0
    ok = 0
  end
  call t_begin ok
  call pr_T_AUTONE
  call knl
  call t_begin mv
  call pr_T_AUPOS
  call knl
  call wait_lticks 30
  ; muted tone
  call mix_mute 1
  v1 = call mix_play ta 22050 44100 2 256
  ok = 0
  if ge v1 0
    ok = 1
  end
  call mix_drain
  call mix_mute 0
  call t_begin ok
  call pr_T_AUMUTE
  call knl
  call wait_lticks 30
  ; the boot chime
  v1 = call chime_play 256
  ok = 0
  if ge v1 0
    ok = 1
  end
  call mix_drain
  nb = call mix_nbusy
  if ne nb 0
    ok = 0
  end
  call t_begin ok
  call pr_T_AUCHIME
  call knl
  ; every slot is free again: eight voices start, a ninth is refused, all end
  ok = 1
  for i 0 8
    v = call mix_play ta 441 44100 2 64
    if lt v 0
      ok = 0
    end
  end
  v = call mix_play ta 441 44100 2 64
  if ge v 0
    ok = 0
  end
  call mix_drain
  nb = call mix_nbusy
  if ne nb 0
    ok = 0
  end
  call t_begin ok
  call pr_T_AUVOICE
  call knl
  call pr_AU_UND
  u = call mix_get 8
  call kdec u
  call knl
endfn
