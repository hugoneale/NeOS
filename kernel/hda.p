; AU1: Intel High Definition Audio (QEMU `-device intel-hda -device hda-duplex`, ICH6 and later controllers).
; MMIO BAR0. Commands go through the Immediate Command interface (no CORB/RIRB rings). One output stream plays a
; looping 64 KiB ring described by a 32 entry buffer descriptor list; the mixer (mixer.p) keeps the ring filled.
; The codec path is found by walking the widget tree: audio function group -> output pin -> (mixer) -> DAC.
; The same source runs inside the kernel (its own tests) and as the sound service (svc/sound.p): the list and the ring are memory
; asked for with dma_alloc, and the controller is told dma_pa of them.
static HDS 256
; HDS words: 0 mmio base, 1 codec address, 2 DAC node, 3 output pin node, 4 stream descriptor offset, 5 afg node,
; 6 DAC amp steps, 7 pin devtype, 8 ring address, 9 codec vendor id, 10 amp offset (0 dB step), 11 the descriptor list
const AU_RING 65536
; pin devtype of a card that has neither a speaker nor a socket, only HDMI or DisplayPort
const HDA_SCREEN 15
const AU_CHUNK 2048

fn hd_r32 off:i64 -> i64 !hw
  s = static HDS
  b = ld64 s 0
  w = phys b 8192
  i = shr off 2
  v = ld32 w i
  ret v
endfn

fn hd_r16 off:i64 -> i64 !hw
  s = static HDS
  b = ld64 s 0
  w = phys b 8192
  i = shr off 1
  v = ld16 w i
  ret v
endfn

fn hd_r8 off:i64 -> i64 !hw
  s = static HDS
  b = ld64 s 0
  w = phys b 8192
  v = ld8 w off
  ret v
endfn

fn hd_w32 off:i64 v:i64 !hw
  s = static HDS
  b = ld64 s 0
  w = phys b 8192
  i = shr off 2
  st32 w i v
endfn

fn hd_w16 off:i64 v:i64 !hw
  s = static HDS
  b = ld64 s 0
  w = phys b 8192
  i = shr off 1
  st16 w i v
endfn

fn hd_w8 off:i64 v:i64 !hw
  s = static HDS
  b = ld64 s 0
  w = phys b 8192
  st8 w off v
endfn

; send one verb (20 bits: 12-bit verb and 8-bit payload, or 4-bit verb and 16-bit payload) through the immediate
; command registers; returns the 32-bit response or -1 on time-out
fn hda_verb nid:i64 v20:i64 -> i64 !hw
  s = static HDS
  cad = ld64 s 1
  t = 0
  loop
    st = call hd_r16 0x68
    b = and st 1
    if eq b 0
      break
    end
    t = add t 1
    if ugt t 200000
      ret -1
    end
    pause
  end
  call hd_w16 0x68 2
  c = shl cad 28
  n = shl nid 20
  c = or c n
  c = or c v20
  call hd_w32 0x60 c
  call hd_w16 0x68 1
  t = 0
  loop
    st = call hd_r16 0x68
    b = and st 3
    if eq b 2
      break
    end
    t = add t 1
    if ugt t 200000
      ret -1
    end
    pause
  end
  r = call hd_r32 0x64
  ret r
endfn

fn hda_param nid:i64 p:i64 -> i64 !hw
  v = or 0xf0000 p
  r = call hda_verb nid v
  ret r
endfn

; widget type: 0 output (DAC), 1 input, 2 mixer, 3 selector, 4 pin complex
fn hda_wtype nid:i64 -> i64 !hw
  c = call hda_param nid 9
  if lt c 0
    ret -1
  end
  t = shr c 20
  t = and t 15
  ret t
endfn

; the first node (and count) of the nodes below `nid`: returns start << 8 | count
fn hda_subs nid:i64 -> i64 !hw
  n = call hda_param nid 4
  if lt n 0
    ret 0
  end
  st = shr n 16
  st = and st 255
  c = and n 255
  st = shl st 8
  r = or st c
  ret r
endfn

; locate the audio function group, an output pin and the DAC behind it. Fills HDS 2 3 5 7; returns 1 when found.
fn hda_walk -> i64 !hw
  s = static HDS
  r = call hda_subs 0
  st = shr r 8
  cnt = and r 255
  afg = 0
  for i 0 cnt
    f = add st i
    t = call hda_param f 5
    t = and t 255
    if eq t 1
      if eq afg 0
        afg = f
      end
    end
  end
  if eq afg 0
    ret 0
  end
  st64 s 5 afg
  call hda_verb afg 0x70500
  call au_wait 1
  r = call hda_subs afg
  st = shr r 8
  cnt = and r 255
  pin = 0
  anyp = 0
  dac0 = 0
  for i 0 cnt
    w = add st i
    t = call hda_wtype w
    if eq t 0
      if eq dac0 0
        dac0 = w
      end
    end
    if eq t 4
      pc = call hda_param w 12
      oc = and pc 16
      if ne oc 0
        cfg = call hda_verb w 0xf1c00
        cn = shr cfg 30
        cn = and cn 3
        dv = shr cfg 20
        dv = and dv 15
        if eq anyp 0
          anyp = w
        end
        if eq pin 0
          if ne cn 1
            if lt dv 3
              pin = w
              st64 s 7 dv
            end
          end
        end
      end
    end
  end
  if eq pin 0
    ; nothing but a screen's cable: kernel/mixer.p looks for a better card first
    pin = anyp
    st64 s 7 HDA_SCREEN
  end
  if eq pin 0
    ret 0
  end
  dac = 0
  c0 = call hda_verb pin 0xf0200
  c0 = and c0 255
  t0 = call hda_wtype c0
  if eq t0 0
    dac = c0
  end
  if eq dac 0
    if ge t0 2
      if le t0 3
        call hda_verb c0 0x70100
        c1 = call hda_verb c0 0xf0200
        c1 = and c1 255
        t1 = call hda_wtype c1
        if eq t1 0
          dac = c1
          ; open the mixer's first input
          call hda_verb c0 0x37000
        end
      end
    end
  end
  if eq dac 0
    dac = dac0
  end
  if eq dac 0
    ret 0
  end
  st64 s 2 dac
  st64 s 3 pin
  ret 1
endfn

; amp gain for volume 0..100 on the DAC output amp
fn hda_setvol v:i64 !hw
  s = static HDS
  dac = ld64 s 2
  steps = ld64 s 6
  off = ld64 s 10
  g = mul steps v
  g = udiv g 100
  p = 0xb000
  if eq v 0
    p = or p 0x80
  end
  if eq steps 0
    g = off
  end
  p = or p g
  p = or p 0x30000
  call hda_verb dac p
endfn

; reset the controller, find the codec, set up the converter. Returns 1 when ready.
fn hda_init bdf:i64 -> i64 !hw
  s = static HDS
  call pci_enable bdf
  bar = call pci_bar bdf 0
  if eq bar 0
    ret 0
  end
  st64 s 0 bar
  ; AMD's controllers read the processor's caches only when they are told to
  v = call pci_r32 bdf 0
  v = and v 0xffff
  amd = 0
  if eq v 0x1002
    amd = 1
  end
  if eq v 0x1022
    amd = 1
  end
  if ne amd 0
    v = call pci_r16 bdf 0x42
    v = and v 0xfff8
    v = or v 2
    call pci_w16 bdf 0x42 v
  end
  call hd_w32 8 0
  call au_wait 1
  call hd_w32 8 1
  t = 0
  loop
    g = call hd_r32 8
    g = and g 1
    if ne g 0
      break
    end
    t = add t 1
    if ugt t 500000
      ret 0
    end
    pause
  end
  call au_wait 2
  sts = call hd_r16 0x0e
  sts = and sts 0x7fff
  if eq sts 0
    ret 0
  end
  cad = 0
  for i 0 15
    b = shr sts i
    b = and b 1
    if ne b 0
      if eq cad 0
        cad = add i 1
      end
    end
  end
  cad = sub cad 1
  st64 s 1 cad
  vid = call hda_param 0 0
  st64 s 9 vid
  ok = call hda_walk
  if eq ok 0
    ret 0
  end
  dac = ld64 s 2
  pin = ld64 s 3
  afg = ld64 s 5
  ; power, amps
  call hda_verb dac 0x70500
  call hda_verb pin 0x70500
  dv = ld64 s 7
  pcl = 0x40
  if eq dv 2
    pcl = 0xc0
  end
  pcl = or pcl 0x70700
  call hda_verb pin pcl
  call hda_verb pin 0x70100
  pc = call hda_param pin 12
  ea = and pc 0x10000
  if ne ea 0
    call hda_verb pin 0x70c02
  end
  ac = call hda_param pin 18
  if eq ac 0
    ac = call hda_param afg 18
  end
  po = and ac 0x7f
  pp = or 0x3b000 po
  call hda_verb pin pp
  ac = call hda_param dac 18
  if eq ac 0
    ac = call hda_param afg 18
  end
  po = and ac 0x7f
  st = shr ac 8
  st = and st 0x7f
  st64 s 10 po
  st64 s 6 st
  call hda_setvol 100
  ; stream format: 44.1 kHz, 16 bit, 2 channels; stream tag 1, channel 0
  call hda_verb dac 0x24011
  call hda_verb dac 0x70610
  ; output stream descriptors follow the input ones
  gc = call hd_r16 0
  iss = shr gc 8
  iss = and iss 15
  sd = mul iss 32
  sd = add sd 0x80
  st64 s 4 sd
  ret 1
endfn

; point the stream at the ring (64 KiB of device memory) and start it
fn hda_start ring:i64 !hw
  s = static HDS
  sd = ld64 s 4
  st64 s 8 ring
  ; stream reset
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
  ; buffer descriptor list: 32 entries (address 8, length 4, flags 4)
  ba = ld64 s 11
  if eq ba 0
    ba = call dma_alloc 4096
    st64 s 11 ba
  end
  if eq ba 0
    ret
  end
  bw = phys ba 512
  for i 0 32
    a = mul i AU_CHUNK
    a = add a ring
    a = call dma_pa a
    k = shl i 1
    st64 bw k a
    l = shl i 2
    l = add l 2
    st32 bw l AU_CHUNK
    l = add l 1
    st32 bw l 0
  end
  bp = call dma_pa ba
  sdo = add sd 0x18
  call hd_w32 sdo bp
  bp = shr bp 32
  sdo = add sd 0x1c
  call hd_w32 sdo bp
  sdo = add sd 0x08
  call hd_w32 sdo AU_RING
  sdo = add sd 0x0c
  call hd_w16 sdo 31
  sdo = add sd 0x12
  call hd_w16 sdo 0x4011
  ; stream tag 1 in the top nibble of the third control byte, then run
  sdo = add sd 2
  call hd_w8 sdo 0x10
  call hd_w8 sd 2
endfn

; byte position of the controller inside the ring
fn hda_pos -> i64 !hw
  s = static HDS
  sd = ld64 s 4
  o = add sd 4
  p = call hd_r32 o
  p = and p 0xffff
  ret p
endfn

fn hda_stop !hw
  s = static HDS
  sd = ld64 s 4
  call hd_w8 sd 0
endfn
