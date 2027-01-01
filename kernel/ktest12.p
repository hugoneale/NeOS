; Boot test for sound from programs (the kernel switches `sndtest pcm`; tests/test_pcm.py boots QEMU with a sound card, hands
; the kernel build/mod/sound.mod as a boot module and records what the card plays). Called by snd_tests (kernel/ktest10.p)
; once the sound module runs. Programs in ring 3 (user/sndplay.p) link to the sound service and play: one at the card's rate,
; one at half of it on one channel, one that pauses, two at the same time, one that was not given the right to, one with little delay,
; and one with little delay that is late again and again.
static M12 64

; start user/sndplay.p with the rate and what to do; may: 1 when it is given the right to link to the sound service
fn p12_start rate:i64 how:i64 may:i64 -> i64 !hw
  f = call irq_save
  p = call proc_create UI_SNDPLAY -1
  if gt p 0
    b = static UTX
    ; "/run/sound"
    st64 b 0 0x756f732f6e75722f
    st64 b 1 0x646e
    if ne may 0
      g = call usrv_grant p b 10 MAY_LINK
    end
    a = static M12
    st64 a 0 rate
    st64 a 1 how
    call usrv_args p a 16
  end
  call irq_restore f
  ret p
endfn

; start user/sndrec.p for one or two channels; hear: 1 when it is given the right to the microphone
fn p12_rec ch:i64 hear:i64 -> i64 !hw
  f = call irq_save
  p = call proc_create UI_SNDREC -1
  if gt p 0
    b = static UTX
    st64 b 0 0x756f732f6e75722f
    st64 b 1 0x646e
    g = call usrv_grant p b 10 MAY_LINK
    if ne hear 0
      g = call usrv_grant p b 10 MAY_HEAR
    end
    a = static M12
    st64 a 0 ch
    call usrv_args p a 8
  end
  call irq_restore f
  ret p
endfn

; `sndtest pcm rec`: a program records. What it heard is printed for tests/test_pcm.py, which knows what was played to the card
fn rec_tests !hw
  p = call p12_rec 2 1
  r = call proc_wait p 1500
  call pr_P12_HEARD
  call m9_num r
  call knl
  p = call p12_rec 1 1
  r = call proc_wait p 1500
  call pr_P12_HEARD1
  call m9_num r
  call knl
  ; two at once: the second is told that another is recording, and the first is not disturbed
  p = call p12_rec 2 1
  call sched_sleep 50
  q = call p12_rec 2 1
  r2 = call proc_wait q 1500
  r = call proc_wait p 1500
  ok = 0
  if eq r2 20
    if gt r 1000000
      ok = 1
    end
  end
  call t_begin ok
  call pr_T_P12_RECTWO
  call knl
  ; one that may play and was not given the microphone
  p = call p12_rec 2 0
  r = call proc_wait p 1500
  ok = 0
  if eq r 18
    ok = 1
  end
  call t_begin ok
  call pr_T_P12_RECDENY
  call knl
endfn

; say how a program ended, and count the check
fn p12_say r:i64 want:i64 !hw
  call pr_P12_CODE
  call m9_num r
  call knl
  ok = 0
  if eq r want
    ok = 1
  end
  call t_begin ok
endfn

fn pcm_tests !hw
  p = 0x636572
  x = call cmd_has p 3
  if ne x 0
    call rec_tests
    ret
  end
  p = call p12_start 44100 2 1
  r = call proc_wait p 1500
  call p12_say r 0
  call pr_T_P12_EXACT
  call knl
  call sched_sleep 60
  p = call p12_start 22050 1 1
  r = call proc_wait p 1500
  call p12_say r 0
  call pr_T_P12_MONO
  call knl
  call sched_sleep 60
  p = call p12_start 48000 6 1
  r = call proc_wait p 1500
  call p12_say r 0
  call pr_T_P12_PAUSE
  call knl
  call sched_sleep 60
  p = call p12_start 32000 2 1
  q = call p12_start 44100 1 1
  r = call proc_wait p 1500
  r2 = call proc_wait q 1500
  if eq r 0
    r = r2
  end
  call p12_say r 0
  call pr_T_P12_TWO
  call knl
  call sched_sleep 60
  p = call p12_start 44100 2 0
  r = call proc_wait p 1500
  call p12_say r E_ACCES
  call pr_T_P12_DENY
  call knl
  call sched_sleep 60
  p = call p12_start 44100 10 1
  r = call proc_wait p 1500
  call p12_say r 0
  call pr_T_P12_LOW
  call knl
  call sched_sleep 60
  p = call p12_start 44100 26 1
  r = call proc_wait p 1500
  call p12_say r 0
  call pr_T_P12_LATE
  call knl
  ; the service is still well, and nothing plays any more
  call sched_sleep 30
  k = call sc_status
  n = call sc_cached 2
  ok = 0
  if ne k 0
    if eq n 0
      ok = 1
    end
  end
  call t_begin ok
  call pr_T_P12_AFTER
  call knl
endfn
