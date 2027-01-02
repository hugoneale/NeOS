; svc/smartsnd.p: the sound driver as a SmartDriver (kernel/smart.p, docs/SMART.md). What it may learn is one knob: how much sound is kept
; ready for the card. Level 0 is as the driver was written; 1, 2 and 3 keep more. More is heard a little later, less runs dry when this
; process gets the processor too late: a click, or a gap. Every level fits the card's ring, so a wrong one costs delay only.
;
; What is measured: how often the card caught up with the mixer while something played, in rounds of three seconds of sound. A round
; in which that never happened has nothing to improve, and nothing is tried: on a machine that plays cleanly nobody ever hears an
; experiment. Only where sound already breaks up is more kept ready, and it stays so when that helped.
; Whether the device does its work: the card has moved on through its ring.
const SQ_ROUND 300
; rounds without a gap after which the gaps before them are old news
const SQ_CLEAN 20
; SQS words: 0 learning is on, 1 gaps this round, 2 ticks of sound this round, 3 bytes played when the round began, 4 gaps counted so
; far, 5 the tick of the last look, 6 the event last printed, 7 the drive's record has been asked for, 8 rounds without a gap,
; 9 the tick the drive was last asked about, 10 cost of the last round
static SQS 128
static SQB 512

fn sq_g i:i64 -> i64
  s = static SQS
  v = ld64 s i
  ret v
endfn

fn sq_s i:i64 v:i64
  s = static SQS
  st64 s i v
endfn

; bytes to keep ready: as usual (low 0), or for a game (1)
fn sq_ahead low:i64 -> i64
  l = 0
  on = call sq_g 0
  if ne on 0
    l = call sm_level 0
    if ugt l 3
      l = 0
    end
  end
  if ne low 0
    ; 32, 48, 64 and 93 ms at 44100 a second
    r = 5632
    if eq l 1
      r = 8448
    end
    if eq l 2
      r = 11264
    end
    if eq l 3
      r = 16384
    end
    ret r
  end
  ; 139, 186, 232 and 279 ms; the ring holds 372
  r = mul l 8192
  r = add r MX_TARGET
  ret r
endfn

; the record goes to the kernel. A level of this knob is in force as soon as SMR says so: sq_ahead looks
fn sq_keep
  r = static SMR
  t = slice r 0 512
  x = syscall 39 1 t
endfn

; say what happened last, once
fn sq_say
  n = call sm_g SM_W_EVN
  p = call sq_g 6
  if eq n p
    ret
  end
  call sq_s 6 n
  e = call sm_g SM_W_EV
  call pr_SQ_HEAD
  if eq e SM_E_NEW
    call pr_SM_NEW
  end
  if eq e SM_E_FACTORY
    call pr_SM_FACTORY
  end
  if eq e SM_E_FORGOT
    call pr_SM_FORGOT
  end
  if eq e SM_E_TRY
    call pr_SM_TRY
  end
  if eq e SM_E_KEPT
    call pr_SM_KEPT
  end
  if eq e SM_E_WORSE
    call pr_SM_WORSE
  end
  if eq e SM_E_UNDONE
    call pr_SM_UNDONE
  end
  if eq e SM_E_UNSURE
    call pr_SM_UNSURE
  end
  if eq e SM_E_DIED
    call pr_SM_DIED
  end
  if eq e SM_E_NODATA
    call pr_SM_NODATA
  end
  if eq e SM_E_ADOPT
    call pr_SM_ADOPT
  end
  call pr_SM_LEVEL
  v = call sm_level 0
  call kdec v
  call pr_SM_COST
  v = call sq_g 10
  call kdec v
  call knl
endfn

; the card is up (kind 1 HDA, 2 AC'97): declare the knob and take over what was learned before
fn sq_start kind:i64 !hw
  cs = 0x0403
  if eq kind 2
    cs = 0x0401
  end
  vd = 0
  bdf = call pci_find_cs cs 0
  if ge bdf 0
    vd = call pci_r32 bdf 0
  end
  key = shl kind 32
  key = or key vd
  key = or key 0x20000000000
  call sm_begin key
  x = call sm_knob 4 0
  b = static SQB
  for i 0 64
    st64 b i 0
  end
  t = slice b 0 512
  x = syscall 39 0 t
  r = call sm_load b
  call sq_keep
  if ne r 1
    call sq_say
  end
  n = call sm_g SM_W_EVN
  call sq_s 6 n
  now = syscall 6
  call sq_s 5 now
  call sq_s 0 1
endfn

; the drive opens after this driver has started, when somebody signs in. Once it is open, what was learned before this start of the PC is
; taken over; until then nothing may be tried, because the note could not be kept
fn sq_drive now:i64
  done = call sq_g 7
  if ne done 0
    ret
  end
  lk = call sq_g 9
  d = sub now lk
  if ult d 50
    ret
  end
  call sq_s 9 now
  b = static SQB
  t = slice b 0 512
  m = syscall 39 2 t
  if eq m 2
    ret
  end
  call sq_s 7 1
  r = syscall 39 3 t
  if ne r 1
    ret
  end
  r = call sm_adopt b
  if lt r 0
    ret
  end
  call sq_s 6 -1
  call sq_keep
  call sq_say
endfn

fn sq_end !hw
  gaps = call sq_g 1
  pl = call mix_get 5
  p0 = call sq_g 3
  works = 1
  if eq pl p0
    works = 0
  end
  st = call sm_g SM_W_STATE
  cost = 0
  if ne gaps 0
    cost = shl gaps 4
  end
  if eq st SM_TRYING
    ; a round without a gap is the best a trial can show, not nothing
    cost = add cost 1
  end
  call sq_s 10 cost
  c = call sq_g 8
  c = add c 1
  if ne gaps 0
    c = 0
  end
  if uge c SQ_CLEAN
    c = 0
    if eq st SM_STEADY
      call sm_s SM_W_QUIET 0
      call sm_s SM_W_SCORE 0
      x = call sm_seal
    end
  end
  call sq_s 8 c
  done = call sq_g 7
  h = xor done 1
  call sm_hold h
  r = call sm_round works cost
  r = and r 1
  if ne r 0
    call sq_keep
  end
  call sq_say
  call sq_s 1 0
  call sq_s 2 0
  call sq_s 3 pl
endfn

; once a tick at most, after the ring was filled
fn sq_tick now:i64 !hw
  on = call sq_g 0
  if eq on 0
    ret
  end
  call sq_drive now
  u = call mix_get 8
  was = call sq_g 4
  call sq_s 4 u
  t0 = call sq_g 5
  call sq_s 5 now
  n = call mix_nbusy
  if eq n 0
    ; a gap in silence is no gap
    ret
  end
  d = sub u was
  g = call sq_g 1
  g = add g d
  call sq_s 1 g
  d = sub now t0
  if ugt d 50
    d = 50
  end
  t = call sq_g 2
  if eq t 0
    pl = call mix_get 5
    call sq_s 3 pl
  end
  t = add t d
  call sq_s 2 t
  if uge t SQ_ROUND
    call sq_end
  end
endfn

; request 16: what 0 word a of the record, 1 learning on (a 1) or off (0), 2 forget everything, 3 bytes kept ready as usual (a 0) or for
; a game (1)
fn sq_ask what:i64 a:i64 -> i64
  on = call sq_g 0
  if eq on 0
    ret -19
  end
  if eq what 0
    if uge a 64
      ret -22
    end
    r = call sm_g a
    ret r
  end
  if eq what 1
    r = call sm_learn a
    if ne r 0
      call sq_keep
    end
    ret 0
  end
  if eq what 2
    r = call sm_forget
    call sq_keep
    call sq_s 10 0
    call sq_s 8 0
    call sq_say
    ret 0
  end
  if eq what 3
    r = call sq_ahead a
    ret r
  end
  ret -22
endfn
