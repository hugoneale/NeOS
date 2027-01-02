; AU3: audio device selection and the software mixer.
; The mixer owns a 64 KiB looping ring (device memory from dma_alloc, shared with the HDA or AC'97 driver), mixes up to 8 voices into
; it as 16-bit stereo at the device rate and keeps about 24 KiB (140 ms) of audio queued. It is poll driven, like the
; network stack: call mix_poll often (wait_ticks and the shell loop do). Voices are 16-bit signed PCM, mono or stereo,
; any sample rate (linear interpolation), with a volume of 0..256 and an optional loop.
;   mix_init -> device kind (0 none, 1 hda, 2 ac97)      mix_play src frames rate ch vol -> voice or -1
;   mix_set v field value (0 volume, 1 loop)             mix_stop v      mix_busy v      mix_drain
;   mix_master v (0..100, hardware amp)  mix_mute m      mix_poll        mix_get what
static MXA 65536
static MXV 1024
static MXS 128
; MXS words: 0 running, 1 kind, 2 device rate, 3 bytes written, 4 last hardware position, 5 bytes played,
; 6 master volume, 7 muted, 8 underruns, 9 byte count at which the last voice sample ends, 10 ring address,
; 11 polls that rendered, 12 a poll is running, 13 the loudest sample mixed since mix_level last asked,
; 14 how many bytes to keep queued instead of MX_TARGET (0: MX_TARGET; svc/sound.p sets it for games)
; voice words (8 each): 0 active, 1 source address, 2 frames, 3 channels, 4 position (16.16), 5 step (16.16),
; 6 volume, 7 loop
const MX_TARGET 24576
const MX_MAXF 4096

fn aud_pos -> i64 !hw
  s = static MXS
  k = ld64 s 1
  p = 0
  if eq k 1
    p = call hda_pos
  end
  if eq k 2
    p = call ac97_pos
  end
  ret p
endfn

fn aud_hwvol v:i64 !hw
  s = static MXS
  k = ld64 s 1
  if eq k 1
    call hda_setvol v
  end
  if eq k 2
    call ac97_setvol v
  end
endfn

fn aud_rate -> i64 !hw
  s = static MXS
  k = ld64 s 1
  r = 44100
  if eq k 2
    a = static ACS
    r = ld64 a 2
  end
  ret r
endfn

fn mix_init -> i64 !hw
  s = static MXS
  k = ld64 s 1
  if ne k 0
    ret k
  end
  call pci_scan
  kind = 0
  ; a laptop or a PC with a graphics card has two or more of these, and the first is often the screen's (HDMI): the first one with a speaker
  ; or a socket is taken, and a screen's only when there is no other
  spare = -1
  for i 0 4
    bdf = call pci_find_cs 0x0403 i
    if lt bdf 0
      break
    end
    ok = call hda_init bdf
    if ne ok 0
      hs = static HDS
      dv = ld64 hs 7
      if ne dv HDA_SCREEN
        kind = 1
        break
      end
      if lt spare 0
        spare = bdf
      end
    end
  end
  if eq kind 0
    if ge spare 0
      ok = call hda_init spare
      if ne ok 0
        kind = 1
      end
    end
  end
  if eq kind 0
    bdf = call pci_find_cs 0x0401 0
    if ge bdf 0
      ok = call ac97_init bdf
      if ne ok 0
        kind = 2
      end
    end
  end
  if eq kind 0
    ret 0
  end
  st64 s 1 kind
  r = call aud_rate
  st64 s 2 r
  ra = call dma_alloc 65536
  if eq ra 0
    st64 s 1 0
    ret 0
  end
  st64 s 10 ra
  rw = phys ra 65536
  for i 0 8192
    st64 rw i 0
  end
  st64 s 3 MX_TARGET
  st64 s 4 0
  st64 s 5 0
  st64 s 6 100
  st64 s 7 0
  if eq kind 1
    call hda_start ra
  else
    call ac97_start ra
  end
  st64 s 0 1
  ret kind
endfn

fn mix_get what:i64 -> i64
  s = static MXS
  r = ld64 s what
  ret r
endfn

fn mix_master v:i64 !hw
  s = static MXS
  if ugt v 100
    v = 100
  end
  st64 s 6 v
  m = ld64 s 7
  if eq m 0
    call aud_hwvol v
  end
endfn

fn mix_mute m:i64 !hw
  s = static MXS
  st64 s 7 m
  v = ld64 s 6
  if ne m 0
    v = 0
  end
  call aud_hwvol v
endfn

; start a voice: source address (16-bit PCM, ch interleaved channels), frame count, sample rate, volume 0..256.
; Returns the voice number, or -1 when all 8 are busy or the mixer is not running.
fn mix_play src:i64 frames:i64 rate:i64 ch:i64 vol:i64 -> i64 !hw
  s = static MXS
  run = ld64 s 0
  if eq run 0
    ret -1
  end
  if eq frames 0
    ret -1
  end
  v = static MXV
  f = -1
  for i 0 8
    b = shl i 3
    a = ld64 v b
    if eq a 0
      if lt f 0
        f = i
      end
    end
  end
  if lt f 0
    ret -1
  end
  b = shl f 3
  dr = ld64 s 2
  st = shl rate 16
  st = udiv st dr
  o = add b 1
  st64 v o src
  o = add b 2
  st64 v o frames
  o = add b 3
  st64 v o ch
  o = add b 4
  st64 v o 0
  o = add b 5
  st64 v o st
  o = add b 6
  st64 v o vol
  o = add b 7
  st64 v o 0
  st64 v b 1
  ret f
endfn

fn mix_set vn:i64 field:i64 val:i64 !hw
  v = static MXV
  b = shl vn 3
  b = add b field
  b = add b 6
  st64 v b val
endfn

fn mix_stop vn:i64 !hw
  v = static MXV
  b = shl vn 3
  st64 v b 0
endfn

fn mix_busy vn:i64 -> i64 !hw
  v = static MXV
  b = shl vn 3
  r = ld64 v b
  ret r
endfn

fn mix_nbusy -> i64 !hw
  v = static MXV
  n = 0
  for i 0 8
    b = shl i 3
    a = ld64 v b
    if ne a 0
      n = add n 1
    end
  end
  ret n
endfn

; add n frames of voice vn to the accumulator (L, R as two 64-bit words per frame)
fn mx_voice vn:i64 n:i64 !hw
  v = static MXV
  acc = static MXA
  b = shl vn 3
  o = add b 1
  src = ld64 v o
  o = add b 2
  nf = ld64 v o
  o = add b 3
  ch = ld64 v o
  o = add b 4
  pos = ld64 v o
  o = add b 5
  step = ld64 v o
  o = add b 6
  gain = ld64 v o
  o = add b 7
  lp = ld64 v o
  by = mul nf ch
  by = shl by 1
  w = phys src by
  nfs = shl nf 16
  alive = 1
  for k 0 n
    if ne alive 0
      if uge pos nfs
        if ne lp 0
          pos = sub pos nfs
        else
          alive = 0
        end
      end
    end
    if ne alive 0
      i = shr pos 16
      fr = and pos 0xffff
      i1 = add i 1
      if uge i1 nf
        i1 = i
        if ne lp 0
          i1 = 0
        end
      end
      l = 0
      r = 0
      if eq ch 1
        a = ld16 w i
        a = shl a 48
        a = sar a 48
        c = ld16 w i1
        c = shl c 48
        c = sar c 48
        d = sub c a
        d = mul d fr
        d = sar d 16
        l = add a d
        r = l
      else
        j = shl i 1
        j1 = shl i1 1
        a = ld16 w j
        a = shl a 48
        a = sar a 48
        c = ld16 w j1
        c = shl c 48
        c = sar c 48
        d = sub c a
        d = mul d fr
        d = sar d 16
        l = add a d
        j = add j 1
        j1 = add j1 1
        a = ld16 w j
        a = shl a 48
        a = sar a 48
        c = ld16 w j1
        c = shl c 48
        c = sar c 48
        d = sub c a
        d = mul d fr
        d = sar d 16
        r = add a d
      end
      l = mul l gain
      l = sar l 8
      r = mul r gain
      r = sar r 8
      q = shl k 1
      x = ld64 acc q
      x = add x l
      st64 acc q x
      q = add q 1
      x = ld64 acc q
      x = add x r
      st64 acc q x
      pos = add pos step
    end
  end
  o = add b 4
  st64 v o pos
  if eq alive 0
    st64 v b 0
  else
    if uge pos nfs
      if eq lp 0
        st64 v b 0
      end
    end
  end
endfn

fn mx_clamp x:i64 -> i64
  y = x
  if gt y 32767
    y = 32767
  end
  if lt y -32768
    y = -32768
  end
  y = and y 0xffff
  ret y
endfn

; render n frames at the write position
fn mx_render n:i64 !hw
  s = static MXS
  acc = static MXA
  na = shl n 1
  for i 0 na
    st64 acc i 0
  end
  busy = 0
  for vn 0 8
    a = call mix_busy vn
    if ne a 0
      busy = 1
      call mx_voice vn n
    end
  end
  wp = ld64 s 3
  ra = ld64 s 10
  rw = phys ra 65536
  pk = ld64 s 13
  for k 0 n
    q = shl k 1
    l = ld64 acc q
    q = add q 1
    r = ld64 acc q
    ; the loudest sample, for the colours that follow the sound (mix_level)
    a = l
    if lt a 0
      a = sub 0 a
    end
    if gt a pk
      pk = a
    end
    a = r
    if lt a 0
      a = sub 0 a
    end
    if gt a pk
      pk = a
    end
    l = call mx_clamp l
    r = call mx_clamp r
    r = shl r 16
    p = or l r
    o = add wp 0
    o = and o 65535
    o = shr o 2
    o = add o k
    o = and o 16383
    st32 rw o p
  end
  e = shl n 2
  e = add e wp
  if ne busy 0
    st64 s 9 e
  end
  st64 s 3 e
  st64 s 13 pk
endfn

; how loud the mix has been since this was last asked: the loudest sample, 0..32767 (0 when muted). The colours of the desktop
; follow it (apps/alive.p). The mix runs about 140 ms ahead of the loudspeaker, so the light comes a moment before the sound
fn mix_level -> i64
  s = static MXS
  pk = ld64 s 13
  st64 s 13 0
  m = ld64 s 7
  if ne m 0
    pk = 0
  end
  if gt pk 32767
    pk = 32767
  end
  ret pk
endfn

; keep the ring filled; returns the number of frames rendered
fn mix_poll -> i64 !hw
  s = static MXS
  run = ld64 s 0
  if eq run 0
    ret 0
  end
  ; the timer tick polls too (kernel/sched.p): it must not come in between while the shell or a wait is in here
  b = ld64 s 12
  if ne b 0
    ret 0
  end
  st64 s 12 1
  k = ld64 s 1
  if eq k 2
    call ac97_tick
  end
  pos = call aud_pos
  last = ld64 s 4
  d = sub pos last
  d = and d 65535
  pl = ld64 s 5
  pl = add pl d
  st64 s 5 pl
  st64 s 4 pos
  ; what the card has played is taken out of the ring. The ring is a third of a second long, and a card that overtakes the mixer
  ; (a poll that came late) plays what lies there: silence now, and no longer the sound of a third of a second before
  ra = ld64 s 10
  rw = phys ra 65536
  o = shr last 2
  n = shr pos 2
  n = sub n o
  n = and n 16383
  for i 0 n
    q = add o i
    q = and q 16383
    st32 rw q 0
  end
  wp = ld64 s 3
  lead = sub wp pl
  if lt lead 0
    ; the hardware overtook us: skip ahead to the play position
    u = ld64 s 8
    u = add u 1
    st64 s 8 u
    wp = and pl -4
    st64 s 3 wp
    lead = 0
  end
  tg = ld64 s 14
  if eq tg 0
    tg = MX_TARGET
  end
  want = sub tg lead
  ; more is queued than wanted: the wish has just become smaller
  if le want 0
    st64 s 12 0
    ret 0
  end
  fr = shr want 2
  if ult fr 64
    st64 s 12 0
    ret 0
  end
  if ugt fr MX_MAXF
    fr = MX_MAXF
  end
  ; keep each block inside the ring without wrapping across its end
  o = and wp 65535
  room = sub 65536 o
  room = shr room 2
  if ugt fr room
    fr = room
  end
  call mx_render fr
  st64 s 12 0
  ret fr
endfn

; play until every voice has ended and its last sample has left the ring
fn mix_drain !hw
  t = 0
  loop
    call mix_poll
    s = static MXS
    nb = call mix_nbusy
    pl = ld64 s 5
    e = ld64 s 9
    if eq nb 0
      if uge pl e
        break
      end
    end
    t = add t 1
    if ugt t 2000
      break
    end
    sti
    hlt
  end
endfn
