; Sound coming in: the microphone or the line input of the card the mixer plays on (kernel/hda.p, kernel/ac97.p). The card
; writes 44.1 kHz (or what the AC'97 codec takes), 16 bits, two channels into a ring of 64 KiB of device memory, round and
; round; cap_pos says where it is. Whoever uses this (svc/sound.p) reads the ring behind the card often enough: it holds 370 ms.
;   r = cap_open     the rate, or 0 when the card has no input (or there is no card)        cap_close
;   p = cap_pos      the byte in the ring the card writes next                               a = cap_ring   the ring's address
static CPS 128
; CPS words: 0 running, 1 the ring, 2 HDA: the converter (ADC), 3 its pin, 4 the descriptor list, 5 rate, 6 found (1 yes, 2 no),
; 7 AC'97: the descriptor list, 8 the selector between converter and pin (0: none), 9 which input of the converter, 10 of the selector,
; 11 kind of pin (10 microphone, 8 line)

; how good an input pin is: 0 not one, 1 some input, 2 line in, 3 microphone; its kind goes to CPS 11 when it is taken
fn hdi_pin w:i64 -> i64 !hw
  t = call hda_wtype w
  if ne t 4
    ret 0
  end
  pc = call hda_param w 12
  pc = and pc 0x20
  if eq pc 0
    ret 0
  end
  cfg = call hda_verb w 0xf1c00
  cn = shr cfg 30
  cn = and cn 3
  if eq cn 1
    ret 0
  end
  dv = shr cfg 20
  dv = and dv 15
  if eq dv 10
    ret 3
  end
  if eq dv 8
    ret 2
  end
  ret 1
endfn

; input k of widget w
fn hdi_conn w:i64 k:i64 -> i64 !hw
  v = and k 0xfc
  v = or v 0xf0200
  r = call hda_verb w v
  s = and k 3
  s = shl s 3
  r = shr r s
  r = and r 255
  ret r
endfn

fn hdi_nconn w:i64 -> i64 !hw
  n = call hda_param w 14
  if lt n 0
    ret 0
  end
  l = and n 0x80
  if ne l 0
    ; long entries: not on the codecs this was written for
    ret 0
  end
  n = and n 0x7f
  if ugt n 8
    n = 8
  end
  ret n
endfn

; find a converter with an input pin behind it, straight or through one selector or mixer. 1 when found
fn hdi_find -> i64 !hw
  c = static CPS
  h = static HDS
  afg = ld64 h 5
  if eq afg 0
    ret 0
  end
  r = call hda_subs afg
  st = shr r 8
  cnt = and r 255
  best = 0
  for i 0 cnt
    w = add st i
    t = call hda_wtype w
    if eq t 1
      n = call hdi_nconn w
      for k 0 n
        x = call hdi_conn w k
        g = call hdi_pin x
        if gt g best
          best = g
          st64 c 2 w
          st64 c 3 x
          st64 c 8 0
          st64 c 9 k
        end
        t2 = call hda_wtype x
        mid = 0
        if eq t2 2
          mid = 1
        end
        if eq t2 3
          mid = 1
        end
        if ne mid 0
          n2 = call hdi_nconn x
          for k2 0 n2
            y = call hdi_pin_at x k2
            g = shr y 8
            if gt g best
              best = g
              y = and y 255
              st64 c 2 w
              st64 c 3 y
              st64 c 8 x
              st64 c 9 k
              st64 c 10 k2
            end
          end
        end
      end
    end
  end
  if eq best 0
    ret 0
  end
  ret 1
endfn

; input k of widget w as a pin: how good << 8 | the pin
fn hdi_pin_at w:i64 k:i64 -> i64 !hw
  y = call hdi_conn w k
  g = call hdi_pin y
  g = shl g 8
  g = or g y
  ret g
endfn

; open input k of widget w at no gain and no loss
fn hdi_amp w:i64 k:i64 !hw
  h = static HDS
  ac = call hda_param w 13
  if eq ac 0
    afg = ld64 h 5
    ac = call hda_param afg 13
  end
  po = and ac 0x7f
  v = shl k 8
  v = or v po
  v = or v 0x37000
  call hda_verb w v
endfn

fn hdi_start ring:i64 -> i64 !hw
  c = static CPS
  f = ld64 c 6
  if eq f 0
    f = 2
    gc = call hd_r16 0
    iss = shr gc 8
    iss = and iss 15
    if ne iss 0
      x = call hdi_find
      if ne x 0
        f = 1
      end
    end
    st64 c 6 f
  end
  if ne f 1
    ret 0
  end
  adc = ld64 c 2
  pin = ld64 c 3
  mid = ld64 c 8
  k = ld64 c 9
  call hda_verb adc 0x70500
  call hda_verb pin 0x70500
  ; the pin listens; a microphone gets its supply
  cfg = call hda_verb pin 0xf1c00
  dv = shr cfg 20
  dv = and dv 15
  pcl = 0x70720
  if eq dv 10
    pcl = 0x70724
  end
  call hda_verb pin pcl
  v = or 0x70100 k
  call hda_verb adc v
  call hdi_amp adc k
  if ne mid 0
    call hda_verb mid 0x70500
    k2 = ld64 c 10
    v = or 0x70100 k2
    call hda_verb mid v
    call hdi_amp mid k2
  end
  ; 44.1 kHz, 16 bits, two channels; stream tag 2
  call hda_verb adc 0x24011
  call hda_verb adc 0x70620
  ; the first input stream: reset, the list of 32 pieces of the ring, and run
  sd = 0x80
  call hd_w8 sd 1
  t = 0
  loop
    x = call hd_r8 sd
    x = and x 1
    if ne x 0
      break
    end
    t = add t 1
    if ugt t 200000
      break
    end
    pause
  end
  call hd_w8 sd 0
  t = 0
  loop
    x = call hd_r8 sd
    x = and x 1
    if eq x 0
      break
    end
    t = add t 1
    if ugt t 200000
      break
    end
    pause
  end
  ba = ld64 c 4
  if eq ba 0
    ba = call dma_alloc 4096
    st64 c 4 ba
  end
  if eq ba 0
    ret 0
  end
  bw = phys ba 512
  for i 0 32
    a = mul i 2048
    a = add a ring
    a = call dma_pa a
    j = shl i 1
    st64 bw j a
    l = shl i 2
    l = add l 2
    st32 bw l 2048
    l = add l 1
    st32 bw l 0
  end
  bp = call dma_pa ba
  call hd_w32 0x98 bp
  bp = shr bp 32
  call hd_w32 0x9c bp
  call hd_w32 0x88 65536
  call hd_w16 0x8c 31
  call hd_w16 0x92 0x4011
  call hd_w8 0x82 0x20
  call hd_w8 sd 2
  ret 44100
endfn

fn aci_start ring:i64 -> i64 !hw
  c = static CPS
  s = static ACS
  nab = ld64 s 1
  ba = ld64 c 7
  if eq ba 0
    ba = call dma_alloc 4096
    st64 c 7 ba
  end
  if eq ba 0
    ret 0
  end
  bw = phys ba 256
  for i 0 32
    a = mul i 2048
    a = add a ring
    a = call dma_pa a
    k = shl i 1
    st32 bw k a
    k = add k 1
    st32 bw k 1024
  end
  ; the microphone, at the rate the output runs at. Its gain: 12 dB, the middle of what the codec has, which a microphone
  ; needs on a real card; QEMU's card takes the same number as a volume, where nothing would be silence
  call ac_nam_w 0x1a 0
  call ac_nam_w 0x1c 0x0808
  call ac_nam_w 0x0e 0x0008
  r = ld64 s 2
  x = call ac_nam_r 0x32
  if ne x r
    call ac_nam_w 0x32 r
  end
  r = call ac_nam_r 0x32
  if eq r 0
    r = 48000
  end
  cr = add nab 0x0b
  outb cr 2
  t = 0
  loop
    x = inb cr
    x = and x 2
    if eq x 0
      break
    end
    t = add t 1
    if ugt t 100000
      break
    end
    pause
  end
  bp = call dma_pa ba
  outl nab bp
  p = add nab 0x05
  outb p 31
  outb cr 1
  ret r
endfn

fn cap_open -> i64 !hw
  c = static CPS
  run = ld64 c 0
  if ne run 0
    r = ld64 c 5
    ret r
  end
  k = call mix_get 1
  if eq k 0
    ret 0
  end
  ring = ld64 c 1
  if eq ring 0
    ring = call dma_alloc 65536
    st64 c 1 ring
  end
  if eq ring 0
    ret 0
  end
  rw = phys ring 65536
  for i 0 8192
    st64 rw i 0
  end
  r = 0
  if eq k 1
    r = call hdi_start ring
  end
  if eq k 2
    r = call aci_start ring
  end
  if eq r 0
    ret 0
  end
  st64 c 5 r
  st64 c 0 1
  ret r
endfn

fn cap_close !hw
  c = static CPS
  run = ld64 c 0
  if eq run 0
    ret
  end
  st64 c 0 0
  k = call mix_get 1
  if eq k 1
    call hd_w8 0x80 0
  end
  if eq k 2
    s = static ACS
    nab = ld64 s 1
    p = add nab 0x0b
    outb p 0
  end
endfn

fn cap_ring -> i64
  c = static CPS
  r = ld64 c 1
  ret r
endfn

fn cap_pos -> i64 !hw
  c = static CPS
  run = ld64 c 0
  if eq run 0
    ret 0
  end
  k = call mix_get 1
  if eq k 1
    p = call hd_r32 0x84
    p = and p 0xffff
    ret p
  end
  s = static ACS
  nab = ld64 s 1
  p = add nab 0x04
  q = add nab 0x08
  ci = inb p
  ci = and ci 31
  pb = 0
  for turn 0 8
    pb = inw q
    c2 = inb p
    c2 = and c2 31
    if eq c2 ci
      break
    end
    ci = c2
  end
  ; keep the card going: the last piece it may fill is the one before where it is
  l = add ci 31
  l = and l 31
  x = add nab 0x05
  outb x l
  pb = and pb 0xffff
  if ugt pb 1024
    pb = 1024
  end
  r = sub 1024 pb
  r = shl r 1
  o = mul ci 2048
  r = add r o
  ret r
endfn
