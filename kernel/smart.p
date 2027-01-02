; SmartDrivers: the part of a driver that learns. docs/SMART.md has the design and its limits.
;
; A driver's code is fixed. What it may learn is a short list of knobs it names itself, each with a handful of levels, and every
; level of every knob is a setting the device's own rules allow: a wrong choice costs speed, never data or hardware. What is
; written to a drive, firmware, voltages, fans and temperatures are never knobs. This file picks levels, and it is the same code
; in every driver; the driver says what a level means, measures, and applies.
;
; Nothing here trusts what it learned. Three things stand between a bad level and the user:
;   1. The limits. A level outside a knob's list does not exist, wherever it came from: a saved record, another device, a person.
;   2. The trial. A new level is written down as "being tried" before it is applied. It is kept only when the device still does
;      its work (the driver's own check) and measures clearly better over two rounds. When the check fails, the driver goes back
;      to the last levels that worked and checks again: fine now means the level was at fault and it is never tried again; still
;      bad means something else is wrong and the level is not blamed. When the driver's process ends or hangs in the middle,
;      the next start finds the note and does the same.
;   3. The start count. Every start is counted until the device has been seen working. Three starts without that, and the
;      driver goes back to the levels it was written with and stops learning for a good while: what was learned may itself
;      have gone bad. Or the cable was out three times: so what was learned is kept as a suggestion, and has to pass a trial
;      again like any other.
;
; The record is 64 words. It lives outside the driver's process (kernel/udev.p keeps it for a service), so it is still there after
; the process has been started again. A driver calls, in this order: sm_begin, sm_knob for each knob, sm_load with what was kept
; (or zeros), then sm_level to learn what to apply, and sm_round at the end of every round of measuring. Whenever a call says the
; record changed (bit 0) the driver stores it before it applies anything (bit 1).
const SM_MAGIC 0x31524d53
const SM_KNOBS 8
const SM_LEVELS 16
; words of the record
const SM_W_MAGIC 0
const SM_W_KEY 1
const SM_W_TABLE 2
const SM_W_STATE 3
const SM_W_TK 4
const SM_W_TL 5
const SM_W_TN 6
const SM_W_TSUM 7
const SM_W_TIDLE 8
const SM_W_SCORE 9
const SM_W_QUIET 10
const SM_W_STARTS 11
const SM_W_TRIALS 12
const SM_W_KEPT 13
const SM_W_UNDONE 14
const SM_W_DIED 15
const SM_W_FACTORY 16
const SM_W_EV 17
const SM_W_EVK 18
const SM_W_EVL 19
const SM_W_OFK 20
const SM_W_OFL 21
const SM_W_PAUSE 22
const SM_W_NEXT 23
const SM_W_BAD 24
const SM_W_AGE 25
const SM_W_EVN 26
; 1: the user switched learning off. The levels in use stay, and nothing is tried
const SM_W_OFF 27
; four words for each knob from here: the level that works, levels never to try again, levels that measured no better
const SM_W_KNOB 28
const SM_W_SUM 63
; states
const SM_STEADY 0
const SM_TRYING 1
const SM_RECHECK 2
; what happened last (SM_W_EV), with the knob and level it happened to
const SM_E_NONE 0
const SM_E_TRY 1
const SM_E_KEPT 2
const SM_E_WORSE 3
const SM_E_UNDONE 4
const SM_E_UNSURE 5
const SM_E_DIED 6
const SM_E_FACTORY 7
const SM_E_NODATA 8
const SM_E_NEW 9
const SM_E_FORGOT 10
const SM_E_ADOPT 11
; rounds a driver stays as it is between two trials, rounds a trial is measured for, rounds a trial may go without anything to
; measure, and how long learning rests after a return to the written levels
const SM_SETTLE 4
const SM_TROUNDS 2
const SM_TIDLE 6
const SM_REST 64
static SMR 512
; the knobs as the driver declared them: levels and the written level, two words each
static SMK 128
; SMN: 0 how many knobs, 1 no trial may begin now (sm_hold)
static SMN 16

fn sm_g i:i64 -> i64
  r = static SMR
  v = ld64 r i
  ret v
endfn

fn sm_s i:i64 v:i64
  r = static SMR
  st64 r i v
endfn

fn sm_kw k:i64 w:i64 -> i64
  i = shl k 2
  i = add i SM_W_KNOB
  i = add i w
  ret i
endfn

fn sm_sum -> i64
  r = static SMR
  h = 0x534d415254
  for i 0 SM_W_SUM
    v = ld64 r i
    h = xor h v
    h = mul h 0x100000001b3
    h = rotl h 23
  end
  ret h
endfn

fn sm_event e:i64 k:i64 l:i64
  call sm_s SM_W_EV e
  call sm_s SM_W_EVK k
  call sm_s SM_W_EVL l
  n = call sm_g SM_W_EVN
  n = add n 1
  call sm_s SM_W_EVN n
endfn

; start declaring: which device and driver this is (vendor, device, revision and the driver's own number, as the driver packs them)
fn sm_begin key:i64
  n = static SMN
  st64 n 0 0
  k = static SMK
  for i 0 16
    st64 k i 0
  end
  r = static SMR
  for i 0 64
    st64 r i 0
  end
  st64 r SM_W_KEY key
endfn

; one knob: how many levels it has (1 to 16; 1 means nothing to learn on this device) and the level the driver was written with.
; Its number, or -1 when there is no room or the numbers make no sense
fn sm_knob levels:i64 written:i64 -> i64
  n = static SMN
  c = ld64 n 0
  if uge c SM_KNOBS
    ret -1
  end
  if eq levels 0
    ret -1
  end
  if ugt levels SM_LEVELS
    ret -1
  end
  if uge written levels
    ret -1
  end
  k = static SMK
  i = shl c 1
  st64 k i levels
  i = add i 1
  st64 k i written
  x = add c 1
  st64 n 0 x
  ret c
endfn

fn sm_count -> i64
  n = static SMN
  c = ld64 n 0
  ret c
endfn

fn sm_levels k:i64 -> i64
  c = call sm_count
  if uge k c
    ret 0
  end
  t = static SMK
  i = shl k 1
  v = ld64 t i
  ret v
endfn

fn sm_written k:i64 -> i64
  c = call sm_count
  if uge k c
    ret 0
  end
  t = static SMK
  i = shl k 1
  i = add i 1
  v = ld64 t i
  ret v
endfn

; a number that changes when the list of knobs does: what was learned for another list is not used
fn sm_table -> i64
  c = call sm_count
  h = add c 0x7461626c
  for k 0 c
    v = call sm_levels k
    h = mul h 31
    h = add h v
    v = call sm_written k
    h = mul h 31
    h = add h v
  end
  ret h
endfn

; the record as a driver starts with when nothing usable was kept
fn sm_fresh
  key = call sm_g SM_W_KEY
  r = static SMR
  for i 0 64
    st64 r i 0
  end
  st64 r SM_W_MAGIC SM_MAGIC
  st64 r SM_W_KEY key
  t = call sm_table
  st64 r SM_W_TABLE t
  c = call sm_count
  for k 0 c
    w = call sm_written k
    i = call sm_kw k 0
    st64 r i w
  end
endfn

; back to the levels the driver was written with; what was refused stays refused, and the first level that was learned becomes
; the next suggestion
fn sm_factory
  c = call sm_count
  for k 0 c
    w = call sm_written k
    i = call sm_kw k 0
    g = call sm_g i
    if ne g w
      x = add k 1
      call sm_s SM_W_OFK x
      call sm_s SM_W_OFL g
      break
    end
  end
  for k 0 c
    w = call sm_written k
    i = call sm_kw k 0
    call sm_s i w
    i = call sm_kw k 2
    call sm_s i 0
  end
  call sm_s SM_W_STATE SM_STEADY
  call sm_s SM_W_SCORE 0
  call sm_s SM_W_QUIET 0
  call sm_s SM_W_STARTS 0
  call sm_s SM_W_BAD 0
  call sm_s SM_W_PAUSE SM_REST
  n = call sm_g SM_W_FACTORY
  n = add n 1
  call sm_s SM_W_FACTORY n
  call sm_event SM_E_FACTORY 0 0
endfn

; is the record in SMR one this driver wrote for this device and this list of knobs, with every number inside its limits?
fn sm_valid key:i64 -> i64
  m = call sm_g SM_W_MAGIC
  if ne m SM_MAGIC
    ret 0
  end
  s = call sm_g SM_W_SUM
  h = call sm_sum
  if ne s h
    ret 0
  end
  k = call sm_g SM_W_KEY
  if ne k key
    ret 0
  end
  t = call sm_g SM_W_TABLE
  h = call sm_table
  if ne t h
    ret 0
  end
  st = call sm_g SM_W_STATE
  if ugt st SM_RECHECK
    ret 0
  end
  c = call sm_count
  for k 0 c
    i = call sm_kw k 0
    v = call sm_g i
    n = call sm_levels k
    if uge v n
      ret 0
    end
  end
  if ne st SM_STEADY
    tk = call sm_g SM_W_TK
    if uge tk c
      ret 0
    end
    tl = call sm_g SM_W_TL
    n = call sm_levels tk
    if uge tl n
      ret 0
    end
  end
  ret 1
endfn

fn sm_refuse k:i64 l:i64
  i = call sm_kw k 1
  m = call sm_g i
  b = shl 1 l
  m = or m b
  call sm_s i m
endfn

; Take over what was kept: `kept` is the 64 words the store gave back (zeros when it had none). Counts this start. Afterwards
; SMR is the record to store, always. What it found: 0 nothing usable, started new; 1 taken over; 2 the driver ended in the
; middle of a trial, which is undone and its level refused; 3 too many starts without the device seen working, back to the
; written levels
fn sm_load kept:buf -> i64
  key = call sm_g SM_W_KEY
  r = static SMR
  for i 0 64
    v = ld64 kept i
    st64 r i v
  end
  ok = call sm_valid key
  if eq ok 0
    st64 r SM_W_KEY key
    call sm_fresh
    call sm_event SM_E_NEW 0 0
    call sm_s SM_W_STARTS 1
    x = call sm_seal
    ret 0
  end
  res = 1
  st = call sm_g SM_W_STATE
  if eq st SM_TRYING
    tk = call sm_g SM_W_TK
    tl = call sm_g SM_W_TL
    call sm_refuse tk tl
    n = call sm_g SM_W_DIED
    n = add n 1
    call sm_s SM_W_DIED n
    call sm_event SM_E_DIED tk tl
    res = 2
  end
  ; ended while checking again after going back: nobody knows which was at fault, and the level is refused to be safe
  if eq st SM_RECHECK
    tk = call sm_g SM_W_TK
    tl = call sm_g SM_W_TL
    call sm_refuse tk tl
    n = call sm_g SM_W_DIED
    n = add n 1
    call sm_s SM_W_DIED n
    call sm_event SM_E_DIED tk tl
    res = 2
  end
  call sm_s SM_W_STATE SM_STEADY
  call sm_s SM_W_QUIET 0
  call sm_s SM_W_BAD 0
  n = call sm_g SM_W_STARTS
  n = add n 1
  call sm_s SM_W_STARTS n
  if uge n 3
    call sm_factory
    res = 3
  end
  x = call sm_seal
  ret res
endfn

; A record found later than the start, on the drive that was locked until now: take it over when it is this driver's for this
; device, as sm_load does, and say so (1 to 3). -1: it is not, and the driver goes on with what it has
static SMT 512
fn sm_adopt kept:buf -> i64
  key = call sm_g SM_W_KEY
  r = static SMR
  t = static SMT
  for i 0 64
    v = ld64 r i
    st64 t i v
    v = ld64 kept i
    st64 r i v
  end
  ok = call sm_valid key
  for i 0 64
    v = ld64 t i
    st64 r i v
  end
  if eq ok 0
    ret -1
  end
  x = call sm_load kept
  if eq x 1
    call sm_event SM_E_ADOPT 0 0
    s = call sm_seal
  end
  ret x
endfn

; 1: no trial may begin from now on, because it could not be written down where it would still be found (the driver knows). 0: it may
fn sm_hold on:i64
  n = static SMN
  st64 n 1 on
endfn

; A trial that was written down and not applied after all. Nothing is known about its level. The record has to be stored
fn sm_cancel
  st = call sm_g SM_W_STATE
  if eq st SM_TRYING
    call sm_s SM_W_STATE SM_STEADY
  end
  call sm_s SM_W_QUIET 0
  x = call sm_seal
endfn

; the user switches learning on (1) or off (0). Answers as sm_round does
fn sm_learn on:i64 -> i64
  off = 1
  if ne on 0
    off = 0
  end
  was = call sm_g SM_W_OFF
  if eq was off
    ret 0
  end
  call sm_s SM_W_OFF off
  r = 1
  st = call sm_g SM_W_STATE
  if eq st SM_TRYING
    r = 3
  end
  call sm_cancel
  ret r
endfn

; the user wants everything forgotten, refusals too: the written levels, as on the first day. Answers as sm_round does
fn sm_forget -> i64
  off = call sm_g SM_W_OFF
  n = call sm_g SM_W_EVN
  call sm_fresh
  call sm_s SM_W_OFF off
  call sm_s SM_W_EVN n
  call sm_event SM_E_FORGOT 0 0
  x = call sm_seal
  ret 3
endfn

; put the sum on the record; a driver stores SMR after this
fn sm_seal -> i64
  h = call sm_sum
  call sm_s SM_W_SUM h
  ret h
endfn

; the level of knob k to apply now
fn sm_level k:i64 -> i64
  c = call sm_count
  if uge k c
    ret 0
  end
  st = call sm_g SM_W_STATE
  if eq st SM_TRYING
    tk = call sm_g SM_W_TK
    if eq tk k
      v = call sm_g SM_W_TL
      ret v
    end
  end
  i = call sm_kw k 0
  v = call sm_g i
  ret v
endfn

; may level l of knob k be tried? Inside the limits, not the one in use, never refused
fn sm_may k:i64 l:i64 -> i64
  n = call sm_levels k
  if uge l n
    ret 0
  end
  i = call sm_kw k 0
  g = call sm_g i
  if eq l g
    ret 0
  end
  i = call sm_kw k 1
  m = call sm_g i
  m = shr m l
  m = and m 1
  if ne m 0
    ret 0
  end
  ret 1
endfn

; A level somebody else suggests: another device that has the same adapter, or a person. It is not applied. It becomes the
; next trial, and has to pass it like any other. 0 taken as the next trial, -1 not a level of this driver, -2 refused here
; before, -3 the one already in use, -4 another suggestion is waiting
fn sm_offer k:i64 l:i64 -> i64
  c = call sm_count
  if uge k c
    ret -1
  end
  n = call sm_levels k
  if uge l n
    ret -1
  end
  i = call sm_kw k 0
  g = call sm_g i
  if eq l g
    ret -3
  end
  ok = call sm_may k l
  if eq ok 0
    ret -2
  end
  o = call sm_g SM_W_OFK
  if ne o 0
    ret -4
  end
  x = add k 1
  call sm_s SM_W_OFK x
  call sm_s SM_W_OFL l
  x = call sm_seal
  ret 0
endfn

; the next level worth a trial, as knob * 16 + level, or -1: a suggestion first, then the neighbours of what is in use, knob
; after knob
fn sm_pick -> i64
  c = call sm_count
  o = call sm_g SM_W_OFK
  if ne o 0
    call sm_s SM_W_OFK 0
    k = sub o 1
    l = call sm_g SM_W_OFL
    ok = call sm_may k l
    if ne ok 0
      r = shl k 4
      r = or r l
      ret r
    end
  end
  nx = call sm_g SM_W_NEXT
  for j 0 c
    k = add nx j
    k = urem k c
    i = call sm_kw k 0
    g = call sm_g i
    i = call sm_kw k 2
    worse = call sm_g i
    for d 0 2
      l = add g 1
      if eq d 1
        l = sub g 1
      end
      if ge l 0
        ok = call sm_may k l
        w = shr worse l
        w = and w 1
        if ne w 0
          ok = 0
        end
        if ne ok 0
          x = add k 1
          call sm_s SM_W_NEXT x
          r = shl k 4
          r = or r l
          ret r
        end
      end
    end
  end
  ret -1
endfn

; The end of a round of measuring. works: 1 the device does its work (the driver checked), 0 it does not, 2 the driver cannot
; tell (no cable, nobody to ask). cost: what the driver measured for the levels in use, smaller is better, 0 when there was
; nothing to measure. Returns bit 0: the record changed, store it; bit 1: the levels changed, apply them (after storing).
fn sm_round works:i64 cost:i64 -> i64
  st = call sm_g SM_W_STATE
  ch = 0
  if eq st SM_RECHECK
    ; back on the levels that worked, checked again
    tk = call sm_g SM_W_TK
    tl = call sm_g SM_W_TL
    if eq works 1
      call sm_refuse tk tl
      n = call sm_g SM_W_UNDONE
      n = add n 1
      call sm_s SM_W_UNDONE n
      call sm_event SM_E_UNDONE tk tl
    else
      ; still not working without it: the level is not blamed, and nothing is tried while it stays like this
      call sm_event SM_E_UNSURE tk tl
      call sm_s SM_W_BAD 1
    end
    call sm_s SM_W_STATE SM_STEADY
    call sm_s SM_W_QUIET 0
    x = call sm_seal
    ret 1
  end
  if eq st SM_TRYING
    tk = call sm_g SM_W_TK
    tl = call sm_g SM_W_TL
    if eq works 0
      call sm_s SM_W_STATE SM_RECHECK
      x = call sm_seal
      ret 3
    end
    idle = 0
    if eq works 2
      idle = 1
    end
    if eq cost 0
      idle = 1
    end
    if ne idle 0
      n = call sm_g SM_W_TIDLE
      n = add n 1
      call sm_s SM_W_TIDLE n
      lim = SM_TIDLE
      if eq works 2
        lim = 1
      end
      if uge n lim
        call sm_event SM_E_NODATA tk tl
        call sm_s SM_W_STATE SM_STEADY
        call sm_s SM_W_QUIET 0
        x = call sm_seal
        ret 3
      end
      ret 0
    end
    n = call sm_g SM_W_TN
    n = add n 1
    call sm_s SM_W_TN n
    s = call sm_g SM_W_TSUM
    s = add s cost
    call sm_s SM_W_TSUM s
    if ult n SM_TROUNDS
      ret 0
    end
    avg = udiv s n
    good = call sm_g SM_W_SCORE
    ; clearly better: an eighth or more
    a8 = mul avg 8
    g7 = mul good 7
    call sm_s SM_W_STATE SM_STEADY
    call sm_s SM_W_QUIET 0
    if ule a8 g7
      i = call sm_kw tk 0
      call sm_s i tl
      i = call sm_kw tk 2
      call sm_s i 0
      call sm_s SM_W_SCORE avg
      n = call sm_g SM_W_KEPT
      n = add n 1
      call sm_s SM_W_KEPT n
      call sm_event SM_E_KEPT tk tl
      x = call sm_seal
      ret 1
    end
    i = call sm_kw tk 2
    m = call sm_g i
    b = shl 1 tl
    m = or m b
    call sm_s i m
    call sm_event SM_E_WORSE tk tl
    x = call sm_seal
    ret 3
  end
  ; steady
  if eq works 0
    n = call sm_g SM_W_BAD
    n = add n 1
    call sm_s SM_W_BAD n
    call sm_s SM_W_QUIET 0
    ret 0
  end
  if eq works 2
    call sm_s SM_W_QUIET 0
    ret 0
  end
  call sm_s SM_W_BAD 0
  n = call sm_g SM_W_STARTS
  if ne n 0
    ; seen working: this start counts as a good one
    call sm_s SM_W_STARTS 0
    ch = 1
  end
  p = call sm_g SM_W_PAUSE
  if ne p 0
    p = sub p 1
    call sm_s SM_W_PAUSE p
    if eq p 0
      ch = 1
    end
    if ne ch 0
      x = call sm_seal
    end
    ret ch
  end
  ; what measured no better is forgotten after a long while: the machine around the device changes
  a = call sm_g SM_W_AGE
  a = add a 1
  if uge a 4096
    a = 0
    c = call sm_count
    for k 0 c
      i = call sm_kw k 2
      call sm_s i 0
    end
  end
  call sm_s SM_W_AGE a
  if eq cost 0
    if ne ch 0
      x = call sm_seal
    end
    ret ch
  end
  good = call sm_g SM_W_SCORE
  if eq good 0
    good = cost
  else
    ; three parts old, one part new
    g3 = mul good 3
    good = add g3 cost
    good = shr good 2
  end
  call sm_s SM_W_SCORE good
  q = call sm_g SM_W_QUIET
  q = add q 1
  call sm_s SM_W_QUIET q
  hb = static SMN
  h = ld64 hb 1
  off = call sm_g SM_W_OFF
  h = or h off
  if ne h 0
    q = 0
    call sm_s SM_W_QUIET 0
  end
  if ult q SM_SETTLE
    if ne ch 0
      x = call sm_seal
    end
    ret ch
  end
  pk = call sm_pick
  if lt pk 0
    call sm_s SM_W_QUIET 0
    if ne ch 0
      x = call sm_seal
    end
    ret ch
  end
  tk = shr pk 4
  tl = and pk 15
  call sm_s SM_W_STATE SM_TRYING
  call sm_s SM_W_TK tk
  call sm_s SM_W_TL tl
  call sm_s SM_W_TN 0
  call sm_s SM_W_TSUM 0
  call sm_s SM_W_TIDLE 0
  n = call sm_g SM_W_TRIALS
  n = add n 1
  call sm_s SM_W_TRIALS n
  call sm_event SM_E_TRY tk tl
  x = call sm_seal
  ret 3
endfn
