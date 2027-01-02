; svc/smartnet.p: the network driver as a SmartDriver (kernel/smart.p, docs/SMART.md). What it may learn is one knob: after how
; many frames the adapter is told that its receive buffers are free again. Level 0 is each frame, as the drivers were written;
; 1, 2 and 3 are every 2, 4 and 8 frames. Every level is allowed by the adapter (kernel/nic.p), so a wrong one costs speed only.
; An RTL8125 is not told by a register at all: it gets a knob with one level, which is nothing to learn.
;
; What is measured: processor cycles spent asking the adapter, for each frame it handed over, in rounds of 256 frames.
; Whether the device does its work: the gateway answers a ping. That is asked at a start, at once when a level is tried, and
; at the end of each round of a trial.
const SN_ROUND 256
const SN_TIME 300
const SN_WAIT 50
; ticks a new level waits for its note to reach the drive
const SN_DRIVE 1000
; SNS words: 0 learning is on, 1 frames this round, 2 cycles this round, 3 when the round began, 4 a ping is out, 5 when it was
; sent, 6 how many were sent, 7 the count of answers before it, 8 check at once, 9 the event last printed, 10 cost of the last round
static SNS 128
static SNB 512
static SNL 256
static SNC 16
static SNM 32

fn putc c:i64
  b = static SNL
  s = static SNC
  n = ld64 s 0
  if ult n 250
    st8 b n c
    n = add n 1
    st64 s 0 n
  end
endfn

; up to eight letters in a word, the first one lowest
fn putw w:i64
  x = w
  loop
    c = and x 255
    if eq c 0
      break
    end
    call putc c
    x = shr x 8
  end
endfn

fn knl
  b = static SNL
  s = static SNC
  call putc 10
  n = ld64 s 0
  t = slice b 0 n
  r = syscall 1 1 t
  st64 s 0 0
endfn

fn kdec v:i64
  b = static SNM
  n = 0
  x = v
  loop
    q = urem x 10
    x = udiv x 10
    c = add q 48
    st8 b n c
    n = add n 1
    if eq x 0
      break
    end
  end
  loop
    if eq n 0
      break
    end
    n = sub n 1
    c = ld8 b n
    call putc c
  end
endfn

fn sn_g i:i64 -> i64
  s = static SNS
  v = ld64 s i
  ret v
endfn

fn sn_s i:i64 v:i64
  s = static SNS
  st64 s i v
endfn

; SNP: 0 a level is written down as being tried and not applied yet, 1 since when, 2 how often the adapter was started again
static SNP 32

; the record goes to the kernel, which still has it when this process has been started again
fn sn_keep
  r = static SMR
  t = slice r 0 512
  x = syscall 39 1 t
endfn

fn sn_apply
  l = call sm_level 0
  if ugt l 3
    l = 0
  end
  ev = shl 1 l
  call nic_set 9 ev
endfn

; has the record reached the drive? 1 yes, or this kernel keeps none there; 0 not yet; 2 it cannot: there is no open drive
fn sn_saved -> i64
  b = static SNB
  t = slice b 0 512
  r = syscall 39 2 t
  ret r
endfn

; the adapter from the beginning, as at a start: reset, rings, registers. A level that stopped it may have left it, or the driver,
; in a state no level puts right. Connections stay: for them it is a pause
fn sn_restart !hw
  ok = call dma_again
  if eq ok 0
    ret
  end
  p = static SNP
  n = ld64 p 2
  n = add n 1
  st64 p 2 n
  call nic_set 10 0
  k = call nic_init
  call pr_SM_HEAD
  call pr_SM_RESTART
  call knl
endfn

; what a call of the frame asks for: store the record (bit 0), then apply the levels (bit 1). A new level waits until the record is on the
; drive (sn_tick): should it stop the whole PC, the next start still finds the note. Going back waits for nothing
fn sn_act r:i64 !hw
  b = and r 1
  if ne b 0
    call sn_keep
  end
  b = and r 2
  if eq b 0
    ret
  end
  st = call sm_g SM_W_STATE
  p = static SNP
  if eq st SM_TRYING
    now = call net_now
    st64 p 0 1
    st64 p 1 now
    ret
  end
  st64 p 0 0
  if eq st SM_RECHECK
    call sn_restart
  end
  call sn_apply
endfn

; a level is waiting for the drive: 1 while it does
fn sn_wait -> i64 !hw
  p = static SNP
  w = ld64 p 0
  if eq w 0
    ret 0
  end
  s = call sn_saved
  if eq s 1
    st64 p 0 0
    call sn_apply
  else
    now = call net_now
    t = ld64 p 1
    dt = sub now t
    if eq s 0
      if ult dt SN_DRIVE
        ret 1
      end
    end
    ; what cannot be written down is not tried
    st64 p 0 0
    call sm_cancel
    call sn_keep
    call pr_SM_HEAD
    call pr_SM_NOTE
    call knl
  end
  now = call net_now
  call sn_s 1 0
  call sn_s 2 0
  call sn_s 3 now
  ret 0
endfn

; say what happened last, once
fn sn_say
  n = call sm_g SM_W_EVN
  p = call sn_g 9
  if eq n p
    ret
  end
  call sn_s 9 n
  e = call sm_g SM_W_EV
  call pr_SM_HEAD
  if eq e SM_E_NEW
    call pr_SM_NEW
    call knl
    ret
  end
  if eq e SM_E_FACTORY
    call pr_SM_FACTORY
    call knl
    ret
  end
  if eq e SM_E_FORGOT
    call pr_SM_FORGOT
    call knl
    ret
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
    call pr_SM_LEVEL
    v = call sm_level 0
    call kdec v
    call knl
    ret
  end
  call pr_SM_KNOB
  v = call sm_g SM_W_EVK
  call kdec v
  call pr_SM_LEVEL
  v = call sm_g SM_W_EVL
  call kdec v
  call pr_SM_COST
  v = call sn_g 10
  call kdec v
  call pr_SM_WAS
  v = call sm_g SM_W_SCORE
  call kdec v
  call knl
endfn

; the adapter is up: declare the knob, take over what was learned before, apply it
fn sn_start kind:i64 !hw
  bdf = call nic_get 8
  vd = call pci_r32 bdf 0
  rev = call pci_r32 bdf 8
  rev = and rev 255
  key = shl rev 32
  key = or key vd
  key = or key 0x10000000000
  call sm_begin key
  n = 4
  if eq kind 4
    n = 1
  end
  x = call sm_knob n 0
  b = static SNB
  for i 0 64
    st64 b i 0
  end
  t = slice b 0 512
  x = syscall 39 0 t
  r = call sm_load b
  call sn_keep
  call sn_apply
  if ne r 1
    call sn_say
  end
  n = call sm_g SM_W_EVN
  call sn_s 9 n
  now = call net_now
  call sn_s 3 now
  call sn_s 8 1
  call sn_s 0 1
endfn

; after a poll that took cnt frames: c0 is what nic_get 11 said before it
fn sn_meter cnt:i64 c0:i64
  if eq cnt 0
    ret
  end
  c1 = call nic_get 11
  d = sub c1 c0
  f = call sn_g 1
  f = add f cnt
  call sn_s 1 f
  c = call sn_g 2
  c = add c d
  call sn_s 2 c
endfn

; the round is over and the driver knows whether the device works (1 yes, 0 no, 2 cannot tell)
fn sn_end works:i64 !hw
  f = call sn_g 1
  c = call sn_g 2
  cost = 0
  if uge f 64
    cost = udiv c f
    if eq cost 0
      cost = 1
    end
  end
  call sn_s 10 cost
  st0 = call sm_g SM_W_STATE
  h = call sn_saved
  h = shr h 1
  call sm_hold h
  r = call sm_round works cost
  st = call sm_g SM_W_STATE
  if ne st SM_STEADY
    if ne st st0
      ; a level is on trial, or was just taken back: do not wait a round to learn whether the device works
      call sn_s 8 1
      if eq st SM_RECHECK
        call pr_SM_HEAD
        call pr_SM_BACK
        call knl
      end
    end
  end
  call sn_act r
  call sn_say
  now = call net_now
  call sn_s 1 0
  call sn_s 2 0
  call sn_s 3 now
endfn

fn sn_ping !hw
  gw = call net_get 2
  c0 = call net_get 9
  call sn_s 7 c0
  seq = call net_get 11
  seq = add seq 1
  seq = and seq 0xffff
  call net_set 11 seq
  x = call icmp_ping gw 0x534d seq
  now = call net_now
  call sn_s 5 now
  call sn_s 4 1
  n = call sn_g 6
  n = add n 1
  call sn_s 6 n
endfn

; once around the service's loop
fn sn_tick !hw
  on = call sn_g 0
  if eq on 0
    ret
  end
  w = call sn_wait
  if ne w 0
    ret
  end
  now = call net_now
  w = call sn_g 4
  if ne w 0
    c = call net_get 9
    c0 = call sn_g 7
    if ne c c0
      call sn_s 4 0
      call sn_s 6 0
      call sn_end 1
      ret
    end
    t = call sn_g 5
    dt = sub now t
    if ult dt SN_WAIT
      ret
    end
    ; a busy adapter can lose an answer: several are asked for before the device counts as not working. Going back to what
    ; worked is given more time to show that it works than a new level is
    lim = 6
    st = call sm_g SM_W_STATE
    if eq st SM_RECHECK
      lim = 8
    end
    n = call sn_g 6
    if ult n lim
      call sn_ping
      ret
    end
    call sn_s 4 0
    call sn_s 6 0
    call sn_end 0
    ret
  end
  over = call sn_g 8
  f = call sn_g 1
  if uge f SN_ROUND
    over = 1
  end
  t = call sn_g 3
  dt = sub now t
  if uge dt SN_TIME
    over = 1
  end
  if eq over 0
    ret
  end
  call sn_s 8 0
  gw = call net_get 2
  my = call net_get 0
  if eq gw 0
    call sn_end 2
    ret
  end
  if eq my 0
    call sn_end 2
    ret
  end
  ask = 0
  st = call sm_g SM_W_STATE
  if ne st SM_STEADY
    ask = 1
  end
  x = call sm_g SM_W_STARTS
  if ne x 0
    ask = 1
  end
  x = call sm_g SM_W_BAD
  if ne x 0
    ask = 1
  end
  if ne ask 0
    call sn_ping
    ret
  end
  ; as it was, and frames are coming in: that is the device doing its work. A quiet cable says nothing either way
  w = 1
  if eq f 0
    w = 2
  end
  call sn_end w
endfn

; the service's request 22: what 0 a word of the record, 1 a level suggested from outside (knob, level), 2 the level in use,
; 3 how many levels a knob has, 4 learning on (1) or off (0), 5 forget everything, 6 the drive is open now: take over what was
; learned before this start of the PC, 7 how often the adapter was started again after a level
fn sn_ask what:i64 a:i64 b:i64 -> i64 !hw
  on = call sn_g 0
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
    r = call sm_offer a b
    if eq r 0
      call sn_keep
    end
    ret r
  end
  if eq what 2
    r = call sm_level a
    ret r
  end
  if eq what 3
    r = call sm_levels a
    ret r
  end
  if eq what 4
    r = call sm_learn a
    call sn_act r
    ret 0
  end
  if eq what 5
    r = call sm_forget
    call sn_act r
    call sn_say
    ret 0
  end
  if eq what 6
    kb = static SNB
    t = slice kb 0 512
    x = syscall 39 3 t
    if ne x 1
      ret -2
    end
    r = call sm_adopt kb
    if lt r 0
      ret r
    end
    ; said whatever number the record came with
    call sn_s 9 -1
    call sn_act 3
    call sn_say
    ; and looked at now: does the device work with it?
    call sn_s 4 0
    call sn_s 6 0
    call sn_s 8 1
    ret r
  end
  if eq what 7
    p = static SNP
    r = ld64 p 2
    ret r
  end
  ret -22
endfn
