target user
; test program for the sound service (svc/sound.p): a program that plays sound of its own. Started with two words: the rate and
; what to do (bits 0 and 1: the channels; 4: pause half way for half a second and go on at half the volume; 8: little delay, and
; never more than 62 ms of sound sent and not heard yet; 16: late every tenth of a second, by two to six ticks in turn). It plays three
; seconds of a tone that climbs, each sample a whole-number rule tests/test_pcm.py knows too, left and right opposed.
; Returns 0, or what went wrong.
static B 1024
static S 64

; one request; the first word of the answer (the rest stays in B from word 9), or -99 when none came
fn rq l:i64 op:i64 a1:i64 a2:i64 -> i64 !os
  b = static B
  st64 b 0 op
  st64 b 1 a1
  st64 b 2 a2
  st64 b 3 0
  st64 b 4 0
  m = slice b 0 40
  r = syscall 18 l m 1
  if lt r 0
    ret -99
  end
  a = slice b 64 64
  r = syscall 19 l a 1
  if lt r 32
    ret -99
  end
  r = ld64 b 8
  ret r
endfn

; the next sample: a triangle whose pace goes up by one every 32 samples
fn tone -> i64
  s = static S
  ph = ld64 s 0
  st = ld64 s 1
  n = ld64 s 2
  ph = add ph st
  n = add n 1
  x = and n 31
  if eq x 0
    st = add st 1
  end
  st64 s 0 ph
  st64 s 1 st
  st64 s 2 n
  t = and ph 65535
  v = sub t 16384
  if uge t 32768
    v = sub 49152 t
  end
  ret v
endfn

fn main -> i64 !hw !os
  b = static B
  s = static S
  q = slice b 512 16
  g = syscall 16 q
  rate = ld64 b 64
  how = ld64 b 65
  ch = and how 3
  ; "/run/sound"
  st64 b 0 0x756f732f6e75722f
  st64 b 1 0x646e
  p = slice b 0 10
  l = syscall 17 p
  if lt l 0
    ret l
  end
  k = call rq l 1 0 0
  if le k 0
    ret 20
  end
  ; the card's volume is not a program's to set
  r = call rq l 2 0 0
  if ne r -13
    ret 21
  end
  r = call rq l 6 rate ch
  if ne r 0
    ret 22
  end
  most = ld64 b 9
  if ult most 20000
    ret 23
  end
  low = and how 8
  if ne low 0
    r = call rq l 8 4 1
    if ne r 0
      ret 29
    end
    ; what was queued before that is silence: it has to leave the card first
    x = syscall 3 20
  end
  st64 s 0 0
  st64 s 1 200
  st64 s 2 0
  total = mul rate 3
  half = shr total 1
  sent = 0
  paused = 0
  late = and how 16
  nap = 2
  due = udiv rate 10
  loop
    if uge sent total
      break
    end
    w = call rq l 7 0 0
    if lt w 0
      ret 24
    end
    room = ld64 b 10
    if ult room 62
      x = syscall 3 1
    end
    ; at most half a second ahead, so that a pause is heard at once
    ahead = sub w 0
    hd = ld64 b 9
    ahead = sub ahead hd
    lim = shr rate 1
    if ne low 0
      lim = shr rate 4
      lim = sub lim 62
    end
    if ne late 0
      if uge sent due
        ; a game that was held up after it asked and before it sends: meanwhile the mixer passes the end of what was sent
        x = syscall 3 nap
        nap = add nap 1
        if ugt nap 6
          nap = 2
        end
        x = udiv rate 10
        due = add due x
      end
    end
    while uge room 62
      if uge sent total
        break
      end
      if ne late 0
        if uge sent due
          break
        end
      end
      if ugt ahead lim
        x = syscall 3 1
        break
      end
      pz = and how 4
      if ne pz 0
        if eq paused 0
          if uge sent half
            ; wait until all of the first half was heard, then silence for half a second, then on at half the volume
            for t 0 300
              w = call rq l 7 0 0
              hd = ld64 b 9
              if uge hd w
                break
              end
              x = syscall 3 1
            end
            r = call rq l 8 1 1
            x = syscall 3 50
            r = call rq l 8 0 128
            r = call rq l 8 1 0
            paused = 1
            break
          end
        end
      end
      st64 b 16 9
      i = 68
      for f 0 62
        v = call tone
        st16 b i v
        i = add i 1
        if eq ch 2
          v = sub 0 v
          st16 b i v
          i = add i 1
        end
      end
      n = mul ch 124
      n = add n 8
      m = slice b 128 n
      r = syscall 18 l m 1
      if lt r 0
        ret 25
      end
      sent = add sent 62
      room = sub room 62
      ahead = add ahead 62
    end
  end
  ; it never ran dry (but once, where it was made to before the pause) and no frame was thrown away
  w = call rq l 7 0 0
  u = ld64 b 11
  if ne late 0
    ; it was late often enough to run dry
    if ult u 5
      ret 30
    end
    u = paused
  end
  if ne u paused
    ret 26
  end
  ; until the last frame has been heard
  for t 0 400
    w = call rq l 7 0 0
    hd = ld64 b 9
    if uge hd w
      break
    end
    x = syscall 3 1
  end
  r = call rq l 8 3 0
  if ne r 0
    ret 27
  end
  r = call rq l 7 0 0
  if ne r -9
    ret 28
  end
  ret 0
endfn
