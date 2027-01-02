; tests/test_smartdrv.py, first half: the learning frame (kernel/smart.p) as a Linux program, with no device at all. main returns 0,
; or the number of the first check that did not hold.
static HF 8
static HK 512
static HZ 512

fn wipe
  k = static HK
  for i 0 64
    st64 k i 0
  end
endfn

fn chk id:i64 ok:i64
  f = static HF
  v = ld64 f 0
  if eq v 0
    if eq ok 0
      st64 f 0 id
    end
  end
endfn

fn is id:i64 a:i64 b:i64
  ok = 0
  if eq a b
    ok = 1
  end
  call chk id ok
endfn

; what a driver does at a start: declare, then take over what the store kept
fn start -> i64
  k = static HK
  call sm_begin 0x1234
  x = call sm_knob 4 0
  r = call sm_load k
  ret r
endfn

; what a driver does when a call says the record changed
fn keep
  k = static HK
  r = static SMR
  for i 0 64
    v = ld64 r i
    st64 k i v
  end
endfn

fn rounds n:i64 works:i64 cost:i64 -> i64
  r = 0
  for i 0 n
    r = call sm_round works cost
    b = and r 1
    if ne b 0
      call keep
    end
  end
  ret r
endfn

fn main -> i64
  ; nothing kept: a new record with the written level, one start counted
  r = call start
  call keep
  call is 1 r 0
  l = call sm_level 0
  call is 2 l 0
  v = call sm_g SM_W_STARTS
  call is 3 v 1
  ; a knob that makes no sense is not taken
  x = call sm_knob 0 0
  call is 4 x -1
  x = call sm_knob 17 0
  call is 5 x -1
  x = call sm_knob 4 4
  call is 6 x -1
  ; the device is seen working: the start counts as good. After four measured rounds the neighbour is tried
  r = call rounds 3 1 1000
  v = call sm_g SM_W_STARTS
  call is 7 v 0
  l = call sm_level 0
  call is 8 l 0
  r = call rounds 1 1 1000
  call is 9 r 3
  l = call sm_level 0
  call is 10 l 1
  v = call sm_g SM_W_STATE
  call is 11 v SM_TRYING
  ; a fifth better over two rounds: kept
  r = call rounds 2 1 800
  v = call sm_g SM_W_EV
  call is 12 v SM_E_KEPT
  l = call sm_level 0
  call is 13 l 1
  ; the next neighbour measures the same: not kept, and the driver is back on what it had
  r = call rounds 4 1 800
  l = call sm_level 0
  call is 14 l 2
  r = call rounds 2 1 790
  call is 15 r 3
  v = call sm_g SM_W_EV
  call is 16 v SM_E_WORSE
  l = call sm_level 0
  call is 17 l 1
  ; and the one below is much worse
  r = call rounds 4 1 800
  l = call sm_level 0
  call is 18 l 0
  r = call rounds 2 1 1000
  l = call sm_level 0
  call is 19 l 1
  ; nothing is left to try: the driver stays as it is
  r = call rounds 12 1 800
  v = call sm_g SM_W_STATE
  call is 20 v SM_STEADY
  v = call sm_g SM_W_TRIALS
  call is 21 v 3
  ; a level from outside that is no level
  x = call sm_offer 0 4
  call is 22 x -1
  x = call sm_offer 1 0
  call is 23 x -1
  x = call sm_offer 0 1
  call is 24 x -3
  ; a level from outside is tried, not applied
  x = call sm_offer 0 3
  call is 25 x 0
  call keep
  l = call sm_level 0
  call is 26 l 1
  x = call sm_offer 0 2
  call is 27 x -4
  r = call rounds 4 1 800
  l = call sm_level 0
  call is 28 l 3
  ; the device stops working with it: back at once, and when it works again without it the level is refused for good
  r = call rounds 1 0 0
  call is 29 r 3
  l = call sm_level 0
  call is 30 l 1
  r = call rounds 1 1 0
  v = call sm_g SM_W_EV
  call is 31 v SM_E_UNDONE
  x = call sm_offer 0 3
  call is 32 x -2
  ; the device stops working during a trial and stays that way without it: the level is not blamed
  x = call sm_offer 0 2
  call is 33 x 0
  r = call rounds 4 1 800
  l = call sm_level 0
  call is 34 l 2
  r = call rounds 1 0 0
  r = call rounds 1 0 0
  v = call sm_g SM_W_EV
  call is 35 v SM_E_UNSURE
  l = call sm_level 0
  call is 36 l 1
  ; nothing is tried while the driver cannot tell or the device does not work
  x = call sm_offer 0 2
  call is 37 x 0
  r = call rounds 8 2 800
  r = call rounds 8 0 800
  l = call sm_level 0
  call is 38 l 1
  ; the driver's process ends in the middle of a trial: the next start finds the note, goes back, refuses the level
  r = call rounds 4 1 800
  l = call sm_level 0
  call is 39 l 2
  r = call start
  call keep
  call is 40 r 2
  l = call sm_level 0
  call is 41 l 1
  x = call sm_offer 0 2
  call is 42 x -2
  v = call sm_g SM_W_DIED
  call is 43 v 1
  ; a second and a third start without the device seen working: back to the written level, learning rests
  r = call start
  call keep
  call is 44 r 1
  r = call start
  call keep
  call is 45 r 3
  l = call sm_level 0
  call is 46 l 0
  r = call rounds 40 1 800
  v = call sm_g SM_W_TRIALS
  call is 47 v 6
  l = call sm_level 0
  call is 48 l 0
  ; after the rest it learns again, and still does not touch what was refused
  r = call rounds 28 1 800
  v = call sm_g SM_W_TRIALS
  call is 49 v 7
  r = call rounds 2 1 500
  l = call sm_level 0
  call is 50 l 1
  r = call rounds 60 1 500
  l = call sm_level 0
  call is 51 l 1
  v = call sm_g SM_W_TRIALS
  call is 52 v 8
  ; a record with a damaged word, one for another device, and one whose level is outside the limits are not taken
  k = static HK
  v = ld64 k SM_W_SCORE
  v = xor v 1
  st64 k SM_W_SCORE v
  r = call start
  call is 53 r 0
  l = call sm_level 0
  call is 54 l 0
  call keep
  call sm_begin 0x9999
  x = call sm_knob 4 0
  r = call sm_load k
  call is 55 r 0
  r = call start
  call keep
  i = call sm_kw 0 0
  call sm_s i 9
  x = call sm_seal
  call keep
  r = call start
  call is 56 r 0
  l = call sm_level 0
  call is 57 l 0
  ; a list of knobs that changed: what was learned for the old one is not used
  call keep
  call sm_begin 0x1234
  x = call sm_knob 5 0
  r = call sm_load k
  call is 58 r 0
  ; the level a return to the written ones left behind is not lost: it is the next trial once the rest is over
  call wipe
  r = call start
  call keep
  r = call rounds 4 1 1000
  r = call rounds 2 1 800
  l = call sm_level 0
  call is 59 l 1
  r = call start
  call keep
  r = call start
  call keep
  r = call start
  call keep
  call is 60 r 3
  l = call sm_level 0
  call is 61 l 0
  v = call sm_g SM_W_OFK
  call is 62 v 1
  r = call rounds 68 1 1000
  l = call sm_level 0
  call is 63 l 1
  r = call rounds 2 1 800
  l = call sm_level 0
  call is 64 l 1
  v = call sm_g SM_W_EV
  call is 65 v SM_E_KEPT
  ; nothing begins while a trial could not be written down, and it goes on afterwards
  call sm_hold 1
  n = call sm_g SM_W_TRIALS
  r = call rounds 20 1 800
  v = call sm_g SM_W_TRIALS
  call is 66 v n
  call sm_hold 0
  r = call rounds 4 1 800
  v = call sm_g SM_W_STATE
  call is 67 v SM_TRYING
  ; a trial that never reached the device is called off and its level not blamed
  call sm_cancel
  call keep
  l = call sm_level 0
  call is 68 l 1
  x = call sm_offer 0 2
  call is 69 x 0
  ; switched off in the middle of a trial: back, and nothing more is tried. A suggestion waits
  r = call rounds 4 1 800
  l = call sm_level 0
  call is 70 l 2
  r = call sm_learn 0
  call keep
  call is 71 r 3
  l = call sm_level 0
  call is 72 l 1
  n = call sm_g SM_W_TRIALS
  r = call rounds 20 1 800
  v = call sm_g SM_W_TRIALS
  call is 73 v n
  r = call sm_learn 0
  call is 74 r 0
  ; it is still off after a restart, and what was learned is still in use
  r = call start
  call keep
  v = call sm_g SM_W_OFF
  call is 75 v 1
  l = call sm_level 0
  call is 76 l 1
  ; found on the drive after the start: taken over when it is this device's, and not when it is damaged
  k = static HK
  call sm_begin 0x1234
  x = call sm_knob 4 0
  z = static HZ
  r = call sm_load z
  call is 77 r 0
  r = call sm_adopt k
  call is 78 r 1
  l = call sm_level 0
  call is 79 l 1
  v = ld64 k SM_W_TRIALS
  v = xor v 1
  st64 k SM_W_TRIALS v
  r = call sm_adopt k
  call is 80 r -1
  l = call sm_level 0
  call is 81 l 1
  ; forgotten: the written level, no refusal left, and off stays off
  call sm_refuse 0 3
  r = call sm_forget
  call is 82 r 3
  l = call sm_level 0
  call is 83 l 0
  x = call sm_may 0 3
  call is 84 x 1
  v = call sm_g SM_W_OFF
  call is 85 v 1
  f = static HF
  r = ld64 f 0
  ret r
endfn
