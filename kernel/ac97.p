; AU2: Intel AC'97 (QEMU `-device AC97`): mixer registers through the NAM I/O BAR, the PCM-out bus master box through
; the NABM BAR. 32 buffer descriptors of 2048 bytes make the same 64 KiB ring the HDA driver uses; the last-valid
; index is kept one entry behind the current one so playback never stops.
static ACS 64
; ACS words: 0 NAM base, 1 NABM base, 2 sample rate, 3 ring address, 4 the descriptor list (device memory, as the ring)

fn ac_nam_r reg:i64 -> i64 !hw
  s = static ACS
  b = ld64 s 0
  p = add b reg
  v = inw p
  v = and v 0xffff
  ret v
endfn

fn ac_nam_w reg:i64 v:i64 !hw
  s = static ACS
  b = ld64 s 0
  p = add b reg
  outw p v
endfn

; master and PCM-out attenuation for volume 0..100 (0 = muted)
fn ac97_setvol v:i64 !hw
  s = static ACS
  a = 100
  a = sub a v
  a = mul a 31
  a = udiv a 100
  x = shl a 8
  x = or x a
  if eq v 0
    x = 0x8000
    x = or x 0x1f1f
  end
  call ac_nam_w 0x02 x
  call ac_nam_w 0x18 x
endfn

fn ac97_init bdf:i64 -> i64 !hw
  s = static ACS
  call pci_enable bdf
  nam = call pci_bar bdf 0
  nab = call pci_bar bdf 1
  if eq nam 0
    ret 0
  end
  if eq nab 0
    ret 0
  end
  st64 s 0 nam
  st64 s 1 nab
  p = add nab 0x2c
  outl p 2
  call au_wait 2
  call ac_nam_w 0 0
  call au_wait 2
  ; variable rate: ask for 44.1 kHz, take what the codec reports
  e = call ac_nam_r 0x2a
  e = or e 1
  call ac_nam_w 0x2a e
  call ac_nam_w 0x2c 44100
  r = call ac_nam_r 0x2c
  if eq r 0
    r = 48000
  end
  st64 s 2 r
  call ac97_setvol 100
  ret 1
endfn

fn ac97_start ring:i64 !hw
  s = static ACS
  nab = ld64 s 1
  st64 s 3 ring
  ba = ld64 s 4
  if eq ba 0
    ba = call dma_alloc 4096
    st64 s 4 ba
  end
  if eq ba 0
    ret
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
  cr = add nab 0x1b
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
  p = add nab 0x10
  bp = call dma_pa ba
  outl p bp
  p = add nab 0x15
  outb p 31
  outb cr 1
endfn

fn ac97_tick !hw
  s = static ACS
  nab = ld64 s 1
  p = add nab 0x14
  c = inb p
  c = and c 31
  c = add c 31
  c = and c 31
  p = add nab 0x15
  outb p c
endfn

; byte position of the card inside the ring. Which descriptor it is at and how much of it is left are two registers, and the
; card moves on between two reads: the descriptor is read again after the rest, until it is the same before and after
fn ac97_pos -> i64 !hw
  s = static ACS
  nab = ld64 s 1
  p = add nab 0x14
  q = add nab 0x18
  c = inb p
  c = and c 31
  pb = 0
  for turn 0 8
    pb = inw q
    c2 = inb p
    c2 = and c2 31
    if eq c2 c
      break
    end
    c = c2
  end
  pb = and pb 0xffff
  if ugt pb 1024
    pb = 1024
  end
  r = sub 1024 pb
  r = shl r 1
  o = mul c 2048
  r = add r o
  ret r
endfn

fn ac97_stop !hw
  s = static ACS
  nab = ld64 s 1
  p = add nab 0x1b
  outb p 0
endfn
