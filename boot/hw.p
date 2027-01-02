; ---------------------------------------------------------------- NeBoot hardware layer, all P-Type
; Display: QEMU/Bochs VBE (PCI 1234:1111) linear framebuffer. Keyboard: PS/2 controller polled on ports 0x60/0x64.
; Drive: ATA PIO on the primary bus. Entropy: rdtsc jitter and the CMOS clock. Power: kernel/power.p.
; RAM disk (ISO boot): tools/build-iso.sh appends a marker sector and the whole drive image to the kernel file, at the
; address of the FIRST static, so GRUB loads it into DISK. If the marker is there, the drive is RAM: no IDE needed.
; 19 MiB: the 16 MiB in front of the volume and the volume's sealed start, which is all the disc brings (tools/mkdisk.py). A system on a
; drive carries this room unused, and a PC with 512 MB has little to spare in one piece at the start, so the rest of the RAM drive, up to
; RAM_SECTORS, is taken from free memory as it is written (ram_far, boot/ramfar.p)
static DISK 19922944
; 48 MiB without the marker sector: a volume of 32 MiB for the programs in /apps and what the user saves
const RAM_SECTORS 98303
const RD_MARK 0x4d4152534f454e
const SW 1920
const SH 1080
static FB 8294400
static BASE 8294400
mmio LFB 0xf4000000 8294400
const DBG 0xe9

fn vbe i:i64 v:i64 !hw
  outw 0x1ce i
  outw 0x1cf v
endfn

; BAR0 of the first PCI display with vendor 0x1234 device 0x1111, or 0
; Finds the first PCI VGA-class display (QEMU std, virtio-vga, QXL, Boxes/virt-manager defaults), moves its BAR0 to
; 0xf4000000 and turns memory decoding on, so the same constant-address framebuffer works everywhere. Returns the BAR.
; The network thread looks through the same registers at this moment, so the whole of it holds the kernel's lock.
fn findlfb -> i64 !hw
  f = call irq_save
  r = 0
  for dev 0 32
    a = shl dev 11
    a = or a 0x80000000
    outl 0xcf8 a
    id = inl 0xcfc
    if ne id 0xffffffff
      c = or a 8
      outl 0xcf8 c
      cl = inl 0xcfc
      cl = shr cl 16
      if eq cl 0x300
        if eq r 0
          cm = or a 4
          outl 0xcf8 cm
          outl 0xcfc 0
          b0 = or a 0x10
          ; the VMware card (VirtualBox calls it VMSVGA) has its ports in BAR0 and the picture in BAR1
          if eq id 0x040515ad
            b0 = or a 0x14
          end
          outl 0xcf8 b0
          old = inl 0xcfc
          outl 0xcfc 0xf4000000
          t = and old 6
          if eq t 4
            b1 = or a 0x14
            outl 0xcf8 b1
            outl 0xcfc 0
          end
          outl 0xcf8 cm
          outl 0xcfc 7
          r = 0xf4000000
        end
      end
    end
  end
  call irq_restore f
  ret r
endfn

; the mode on screen. NeBoot draws at SW x SH; the desktop can be set smaller and then draws rows of that width
static SCRM 16

fn scr_w -> i64
  s = static SCRM
  v = ld64 s 0
  if eq v 0
    v = SW
  end
  ret v
endfn

fn scr_h -> i64
  s = static SCRM
  v = ld64 s 1
  if eq v 0
    v = SH
  end
  ret v
endfn

fn video_mode w:i64 h:i64 !hw
  fw = call fw_on
  if ne fw 0
    call fw_mode w h
    s = static SCRM
    st64 s 0 w
    st64 s 1 h
    ret
  end
  call vbe 4 0
  call vbe 1 w
  call vbe 2 h
  call vbe 3 32
  call vbe 4 0x41
  s = static SCRM
  st64 s 0 w
  st64 s 1 h
endfn

fn video_init !hw
  call video_mode SW SH
endfn

; Time for everything on the screen is real time: the processor's counter divided by how many cycles a millisecond has on this
; machine (ms_cycles below, measured once against the timer chip). Until 0.13.1 a millisecond was taken as 2^20 cycles, which is true
; at about 1 GHz only: on a 3 GHz machine every spring, fade and film ran three times too fast. Where the timer chip does not
; answer, that figure is still the fallback.
fn tsc_ms !hw -> i64
  cy = call ms_cycles
  t = rdtsc
  if eq cy 0
    t = shr t 20
    ret t
  end
  t = udiv t cy
  ret t
endfn

; milliseconds for the motion system (shell/motion.p). A start-up built for the recorder (NEOS_TS 27, tools/build-boot.sh) runs at
; quarter speed, and every animation with it
fn ms_now !hw -> i64
  t = call tsc_ms
  t = shr t NEOS_SLOW
  ret t
endfn

; the ticks the start-up and NeBoot's screens count in: 32 ms each
fn tick_now !hw -> i64
  t = call tsc_ms
  t = shr t NEOS_TICK
  ret t
endfn

; cycles of the processor's counter in a real millisecond, measured once against the timer chip (channel 2, 10 ms); 0 where
; that chip does not answer. Three measurements, the smallest counts: whatever interrupts one (another machine's turn on the
; processor under a hypervisor, a system management pause) only ever makes it longer.
static MSCAL 16
fn ms_measure !hw -> i64
  g = inb 0x61
  g = and g 0xfc
  g = or g 1
  outb 0x61 g
  outb 0x43 0xb0
  outb 0x42 0x9c
  outb 0x42 0x2e
  t0 = rdtsc
  r = 0
  loop
    g = inb 0x61
    g = and g 0x20
    t1 = rdtsc
    d = sub t1 t0
    if ne g 0
      r = udiv d 10
      break
    end
    if ugt d 0x100000000
      break
    end
  end
  ; under 100 MHz or over 20 GHz is not a measurement
  if ult r 100000
    r = 0
  end
  if ugt r 20000000
    r = 0
  end
  ret r
endfn
fn ms_cycles !hw -> i64
  c = static MSCAL
  v = ld64 c 0
  if ne v 0
    v = sub v 1
    ret v
  end
  r = 0
  for i 0 3
    m = call ms_measure
    if ne m 0
      if eq r 0
        r = m
      end
      if ult m r
        r = m
      end
    end
  end
  v = add r 1
  st64 c 0 v
  ret r
endfn
; once a desktop frame: tell the scene how long frames take in real time
fn scene_clock !hw
  cy = call ms_cycles
  if eq cy 0
    ret
  end
  t = call tsc_ms
  m = call mo_clock
  call sc_frame m t
endfn

fn present fb:buf !hw
  fw = call fw_on
  if ne fw 0
    call fw_rect fb 0 0 SW SH
    ret
  end
  lfb = mmio LFB
  m = mul SW SH
  for i 0 m
    c = ld32 fb i
    st32 lfb i c
  end
endfn

; only what changed reaches the screen: shadow holds what the display shows
fn present_diff fb:buf shadow:buf !hw
  fw = call fw_on
  if ne fw 0
    call fw_diff fb shadow
    ret
  end
  lfb = mmio LFB
  m = mul SW SH
  m = shr m 1
  for i 0 m
    v = ld64 fb i
    o = ld64 shadow i
    if ne v o
      st64 shadow i v
      st64 lfb i v
    end
  end
endfn

; ---- keyboard: returns 0 for nothing, else a code. 1..126 printable ascii, 8 backspace, 10 enter, 27 esc, 200 up, 201 down, 202 left, 203 right
static NKST 128
; KIN: 1 when the NeOS kernel owns the input hardware (PS/2 interrupts, xHCI): keys come from kbd_read, pointers from mouse_read and ptr_read
static KIN 8
; ---- PS/2 mouse (also what a trackpad or a captured VM pointer sends): 3-byte packets on the aux port
static MST 128
const M_PH 0
const M_B0 1
const M_B1 2
const M_X 3
const M_Y 4
const M_BT 5
; the buttons as mouse_dispatch (boot/main.p) last saw them
const M_PB 8
const M_MV 6
const M_ON 7
; turns of the wheel (up counts up) that mouse_dispatch has not passed on yet
const M_WH 9

fn kbc_wait !hw
  for i 0 100000
    s = inb 0x64
    b = and s 2
    if eq b 0
      ret
    end
  end
endfn

fn mouse_init !hw
  m = static MST
  st64 m M_X 960
  st64 m M_Y 540
  kin = static KIN
  ki = ld64 kin 0
  if ne ki 0
    st64 m M_ON 1
    ret
  end
  call kbc_wait
  outb 0x64 0xa8
  call kbc_wait
  outb 0x64 0x20
  for i 0 100000
    s = inb 0x64
    b = and s 1
    if ne b 0
      break
    end
  end
  cfg = inb 0x60
  cfg = or cfg 2
  cfg = and cfg 0xdf
  call kbc_wait
  outb 0x64 0x60
  call kbc_wait
  outb 0x60 cfg
  call kbc_wait
  outb 0x64 0xd4
  call kbc_wait
  outb 0x60 0xf6
  call kbc_wait
  outb 0x64 0xd4
  call kbc_wait
  outb 0x60 0xf4
  st64 m M_ON 1
endfn

; one aux byte: assemble packets, move the pointer (with a little acceleration), clamp to the screen
fn mouse_byte c:i64 !hw
  m = static MST
  ph = ld64 m M_PH
  if eq ph 0
    if eq c 0xfa
      ret
    end
    b = and c 8
    if eq b 0
      ret
    end
    st64 m M_B0 c
    st64 m M_PH 1
    ret
  end
  if eq ph 1
    st64 m M_B1 c
    st64 m M_PH 2
    ret
  end
  st64 m M_PH 0
  b0 = ld64 m M_B0
  dx = ld64 m M_B1
  dy = c
  t = and b0 0x10
  if ne t 0
    dx = sub dx 256
  end
  t = and b0 0x20
  if ne t 0
    dy = sub dy 256
  end
  ; skip overflow packets
  t = and b0 0xc0
  if ne t 0
    ret
  end
  dy = sub 0 dy
  ax = dx
  if lt ax 0
    ax = sub 0 ax
  end
  if gt ax 6
    dx = mul dx 2
  end
  ay = dy
  if lt ay 0
    ay = sub 0 ay
  end
  if gt ay 6
    dy = mul dy 2
  end
  x = ld64 m M_X
  y = ld64 m M_Y
  x = add x dx
  y = add y dy
  if lt x 0
    x = 0
  end
  if lt y 0
    y = 0
  end
  xm = call scr_w
  xm = sub xm 1
  ym = call scr_h
  ym = sub ym 1
  if gt x xm
    x = xm
  end
  if gt y ym
    y = ym
  end
  st64 m M_X x
  st64 m M_Y y
  bt = and b0 7
  st64 m M_BT bt
  st64 m M_MV 1
endfn

; has a button gone down or up since the last mouse_dispatch
fn mouse_edge -> i64
  m = static MST
  a = ld64 m M_BT
  b = ld64 m M_PB
  r = 0
  if ne a b
    r = 1
  end
  ret r
endfn

; pointer input from the kernel rings: relative packets (PS/2 mice, USB mice, touchpads) and absolute events (USB tablet).
; One change of a button for each round of the desktop, the rest stays in the rings: a click shorter than a frame is still a press and
; a release
fn kin_pointer !hw
  m = static MST
  for i 0 16
    eg = call mouse_edge
    if ne eg 0
      ret
    end
    q = call mouse_read
    if lt q 0
      break
    end
    b0 = and q 255
    call mouse_byte b0
    b1 = shr q 8
    b1 = and b1 255
    call mouse_byte b1
    b2 = shr q 16
    b2 = and b2 255
    call mouse_byte b2
  end
  for i 0 16
    eg = call mouse_edge
    if ne eg 0
      ret
    end
    e = call ptr_read
    if lt e 0
      break
    end
    ; the wheel comes with either kind; the movement of a relative one came as a packet above
    wh = shr e 48
    wh = and wh 255
    if ne wh 0
      if ge wh 128
        wh = sub wh 256
      end
      ow = ld64 m M_WH
      wh = add wh ow
      st64 m M_WH wh
    end
    k = and e 15
    if eq k 1
      bt = shr e 4
      bt = and bt 7
      x = shr e 16
      x = and x 0xffff
      y = shr e 32
      y = and y 0xffff
      xm = call scr_w
      xm = sub xm 1
      ym = call scr_h
      ym = sub ym 1
      x = mul x xm
      x = shr x 15
      y = mul y ym
      y = shr y 15
      st64 m M_X x
      st64 m M_Y y
      st64 m M_BT bt
      st64 m M_MV 1
    end
  end
endfn

; the key codes of the desktop (shell/fkeys.p) for the scan codes that come after e0, 0 for any other
fn media_key sc:i64 -> i64
  if eq sc 0x20
    ret 225
  end
  if eq sc 0x2e
    ret 226
  end
  if eq sc 0x30
    ret 227
  end
  if eq sc 0x22
    ret 228
  end
  if eq sc 0x19
    ret 229
  end
  if eq sc 0x10
    ret 230
  end
  if eq sc 0x24
    ret 231
  end
  if eq sc 76
    ret 232
  end
  if eq sc 84
    ret 233
  end
  ret 0
endfn

; the same for the F keys that have no older code of their own
fn f_key sc:i64 -> i64
  if eq sc 0x3b
    ret 218
  end
  if eq sc 0x3f
    ret 219
  end
  if eq sc 0x41
    ret 220
  end
  if eq sc 0x43
    ret 221
  end
  if eq sc 0x44
    ret 222
  end
  if eq sc 0x57
    ret 223
  end
  if eq sc 0x58
    ret 224
  end
  ret 0
endfn

fn kbd_poll !hw -> i64
  kin = static KIN
  ki = ld64 kin 0
  sc = 0
  if ne ki 0
    call kin_pointer
    sc = call kin_scan
    if lt sc 0
      ret 0
    end
  else
    st = inb 0x64
    s1 = and st 1
    if eq s1 0
      ret 0
    end
    aux = and st 0x20
    if ne aux 0
      mb = inb 0x60
      call mouse_byte mb
      ret 0
    end
    sc = inb 0x60
  end
  k = static NKST
  if eq sc 0xe0
    st64 k 1 1
    ret 0
  end
  e0 = ld64 k 1
  st64 k 1 0
  ; which keys are down, for a game (kernel/game.p)
  gk = and sc 127
  if ne e0 0
    gk = or gk 128
  end
  gu = shr sc 7
  gu = xor gu 1
  call gm_key gk gu
  if ge sc 0x80
    rel = sub sc 0x80
    if ne e0 0
      if eq rel 0x5b
        st64 k 3 0
        ; Super by itself, down and up with no key between: the app drawer. Super+T and the like are not that
        lone = ld64 k 6
        st64 k 6 0
        if ne lone 0
          ret 255
        end
        ; Super+comma shows the desktop for as long as Super is held
        peek = ld64 k 8
        st64 k 8 0
        if ne peek 0
          ret 253
        end
      end
    end
    if eq rel 0x1d
      st64 k 4 0
    end
    if eq rel 0x38
      st64 k 5 0
      ; after Alt+Tab the desktop waits for Alt to be let go
      tabbed = ld64 k 7
      st64 k 7 0
      if ne tabbed 0
        ret 254
      end
    end
    if eq rel 0x2a
      st64 k 0 0
    end
    if eq rel 0x36
      st64 k 0 0
    end
    ret 0
  end
  if eq sc 0x2a
    st64 k 0 1
    ret 0
  end
  if eq sc 0x36
    st64 k 0 1
    ret 0
  end
  if eq e0 0
    st64 k 6 0
  end
  ; entropy: every key press mixes the cycle counter
  t = rdtsc
  e = ld64 k 2
  e = rotl e 13
  e = xor e t
  e = mul e 0x9e3779b97f4a7c15
  st64 k 2 e
  if eq sc 0x1d
    st64 k 4 1
    ret 0
  end
  if eq sc 0x38
    st64 k 5 1
    ret 0
  end
  if ne e0 0
    if eq sc 0x5b
      ; held down, the key repeats: only the first press starts it
      was = ld64 k 3
      st64 k 3 1
      if eq was 0
        st64 k 6 1
      end
      ret 0
    end
    st64 k 6 0
    if eq sc 0x48
      ret 200
    end
    if eq sc 0x50
      ret 201
    end
    if eq sc 0x4b
      ret 202
    end
    if eq sc 0x4d
      ret 203
    end
    if eq sc 0x47
      ret 208
    end
    if eq sc 0x49
      ret 210
    end
    if eq sc 0x51
      ret 211
    end
    if eq sc 0x4f
      ret 214
    end
    ; the keys with pictures: silence, quieter, louder, play, next, before, stop (shell/fkeys.p)
    mk = call media_key sc
    if ne mk 0
      ret mk
    end
    ; Print Screen: the desktop keeps a picture of the screen (shell/shot.p)
    if eq sc 0x37
      ret 209
    end
    if eq sc 0x5d
      ret 216
    end
    ; Delete: Files, the editors and the Task Manager take it as 127
    if eq sc 0x53
      ret 127
    end
    ret 0
  end
  if eq sc 0x1c
    ret 10
  end
  if eq sc 0x0e
    ret 8
  end
  if eq sc 0x01
    ret 27
  end
  if eq sc 0x0f
    al = ld64 k 5
    if ne al 0
      st64 k 7 1
    end
    ret 9
  end
  if eq sc 0x42
    ret 204
  end
  if eq sc 0x44
    ; F10 with Shift is the menu key of a keyboard that has none
    shf = ld64 k 0
    if ne shf 0
      ret 216
    end
  end
  ; F6: the ring round the controls, also where Ctrl+Tab goes from tab to tab
  if eq sc 0x40
    ret 217
  end
  if eq sc 0x3c
    ret 205
  end
  if eq sc 0x3d
    ret 206
  end
  if eq sc 0x3e
    ret 207
  end
  ; F1, F5, F7, F9 to F12 (shell/fkeys.p)
  mk = call f_key sc
  if ne mk 0
    ret mk
  end
  if eq sc 0x33
    su = ld64 k 3
    if ne su 0
      st64 k 8 1
    end
  end
  a = static KMAP
  shf = ld64 k 0
  if ne shf 0
    a = static KMAPS
  end
  c = ld8 a sc
  ret c
endfn

; register r of the PC's clock. The certificate check reads it from another thread: number and value stay together
fn cmos r:i64 -> i64 !hw
  f = call irq_save
  outb 0x70 r
  v = inb 0x71
  call irq_restore f
  ret v
endfn

fn entropy_word !hw -> i64
  k = static NKST
  e = ld64 k 2
  t = rdtsc
  e = xor e t
  s = call cmos 0
  s = shl s 40
  e = xor e s
  s = call cmos 2
  s = shl s 48
  e = xor e s
  r = call hw_random
  e = xor e r
  ret e
endfn

; ---- ATA PIO (primary bus, master). All return 1 on success.
; Waits are measured in time, as in kernel/hw.p: a round of a loop says nothing. A drive may take many seconds to put on its plates
; what it was given (FLUSH CACHE has 30 by the standard), and one that is only slow must not pass for a broken one.
; up to g steps of ms_now (a third of a millisecond at 3 GHz) for the drive to be free
fn ata_free g:i64 !hw -> i64
  t0 = call ms_now
  loop
    s = inb 0x1f7
    if eq s 0xff
      ret 0
    end
    b = and s 0x80
    if eq b 0
      ret 1
    end
    t = call ms_now
    t = sub t t0
    if ugt t g
      break
    end
  end
  ret 0
endfn

; about 20 seconds at 3 GHz
fn ata_wait !hw -> i64
  r = call ata_free 65536
  ret r
endfn

fn ram_on -> i64
  d = static DISK
  m = ld64 d 0
  if eq m RD_MARK
    ret 1
  end
  ret 0
endfn

; sector lba of the RAM drive, 64 quadwords at DISK + 512 + lba*512
fn ram_get lba:i64 b:buf -> i64 !hw
  d = static DISK
  top = len d
  top = shr top 9
  top = sub top 1
  if uge lba top
    o = sub lba top
    r = call ram_far o b 0
    ret r
  end
  q = shl lba 6
  q = add q 64
  for i 0 64
    j = add q i
    v = ld64 d j
    st64 b i v
  end
  ret 1
endfn

fn ram_put lba:i64 b:buf -> i64 !hw
  d = static DISK
  top = len d
  top = shr top 9
  top = sub top 1
  if uge lba top
    o = sub lba top
    r = call ram_far o b 1
    ret r
  end
  q = shl lba 6
  q = add q 64
  for i 0 64
    j = add q i
    v = ld64 b i
    st64 d j v
  end
  ret 1
endfn

fn ata_present !hw -> i64
  rm = call ram_on
  if ne rm 0
    ret 1
  end
  call dsk_init
  d = static DSK
  m = ld64 d 1
  if ne m 0
    ret 1
  end
  ret 0
endfn

fn ata_setup lba:i64 cmd:i64 !hw
  r = shr lba 24
  r = and r 0xf
  r = or r 0xe0
  outb 0x1f6 r
  outb 0x1f2 1
  outb 0x1f3 lba
  r = shr lba 8
  outb 0x1f4 r
  r = shr lba 16
  outb 0x1f5 r
  outb 0x1f7 cmd
endfn

fn ata_drq !hw -> i64
  t0 = call ms_now
  loop
    s = inb 0x1f7
    d = and s 8
    if ne d 0
      ret 1
    end
    e = and s 1
    if ne e 0
      ret 0
    end
    t = call ms_now
    t = sub t t0
    if ugt t 65536
      break
    end
  end
  ret 0
endfn

fn pio_read lba:i64 buf512:buf !hw -> i64
  w = call ata_wait
  if eq w 0
    ret 0
  end
  call ata_setup lba 0x20
  d = call ata_drq
  if eq d 0
    ret 0
  end
  for i 0 256
    x = inw 0x1f0
    st16 buf512 i x
  end
  ret 1
endfn

; how many sectors the drive on the old-style port has (IDENTIFY DEVICE, words 60 and 61), or 0 when it does not say
static ATID 512
fn pio_sectors !hw -> i64
  w = call ata_wait
  if eq w 0
    ret 0
  end
  outb 0x1f6 0xe0
  outb 0x1f2 0
  outb 0x1f3 0
  outb 0x1f4 0
  outb 0x1f5 0
  outb 0x1f7 0xec
  d = call ata_drq
  if eq d 0
    ret 0
  end
  b = static ATID
  for i 0 256
    x = inw 0x1f0
    st16 b i x
  end
  n = ld32 b 30
  ret n
endfn

static RO 8
; set while Bedrock runs: every write to the drive is refused
fn ata_ro on:i64
  r = static RO
  st64 r 0 on
endfn

fn pio_write lba:i64 buf512:buf !hw -> i64
  w = call ata_wait
  if eq w 0
    ret 0
  end
  call ata_setup lba 0x30
  d = call ata_drq
  if eq d 0
    ret 0
  end
  for i 0 256
    x = ld16 buf512 i
    outw 0x1f0 x
  end
  w = call ata_wait
  p = static PIOD
  st64 p 0 1
  ret w
endfn

; what was written leaves the drive's own memory (FLUSH CACHE). Not after each sector, which would take a plate drive a turn for
; every 512 bytes, but where the order counts: dsk_sync and blk_flush
static PIOD 8
fn pio_flush !hw
  p = static PIOD
  m = ld64 p 0
  if eq m 0
    ret
  end
  st64 p 0 0
  w = call ata_wait
  if eq w 0
    ret
  end
  outb 0x1f6 0xe0
  outb 0x1f7 0xe7
  w = call ata_wait
endfn

; ---- power
; the PC's ACPI tables first (kernel/power.p); what follows is for a virtual machine that has none
fn poweroff !hw
  call dsk_flush
  call acpi_off
  outw 0x604 0x2000
  outb EXITPORT 0
  loop
    hlt
  end
endfn

fn reboot !hw
  call dsk_flush
  call pc_reset
  loop
    hlt
  end
endfn

; copy a rectangle of FB to the screen
fn present_rect x:i64 y:i64 w:i64 h:i64 !hw
  fb = static FB
  fw = call fw_on
  if ne fw 0
    call fw_rect fb x y w h
    ret
  end
  lfb = mmio LFB
  sw = call scr_w
  for j 0 h
    yy = add y j
    row = mul yy sw
    row = add row x
    for i 0 w
      k = add row i
      c = ld32 fb k
      st32 lfb k c
    end
  end
endfn

; ---- the drive NeOS was installed on (see install/): not a RAM disk, so find it once. The NeOS drive is the partition of
; type NEPART in the GPT, or of type 0xda in the MBR of drives installed before that; every drive sector number NeBoot uses is relative to its start. A drive
; without such an MBR (tools/mkdisk.py images) is used from sector 0. The drive is reached through ATA PIO when a legacy IDE
; disk answers, else through the kernel's block drivers (boot/blkglue.p: virtio, AHCI, NVMe, IDE, USB drives).
static DSK 40
; partition type 4e654f53-6472-6976-a5e1-7d1c0b9f2a36 as it lies on the drive
const NEPART0 0x697664724e654f53
const NEPART1 0x362a9f0b1c7de1a5
; DSK words: 0 probed, 1 mode (1 PIO, 2 block layer), 2 base sector, 3 scratch lba, 4 sectors in the NeOS partition (0: no partition)

fn dsk_raw_read lba:i64 b:buf -> i64 !hw
  d = static DSK
  m = ld64 d 1
  if eq m 1
    r = call pio_read lba b
    ret r
  end
  if eq m 2
    r = call dsk_blk_rw 0 lba 1 b
    if eq r 0
      ret 1
    end
  end
  ret 0
endfn

; look for the NeOS partition on the drive that DSK word 1 (and boot/blkglue.p) points at; 1 when there is one
fn dsk_find -> i64 !hw
  d = static DSK
  t = static SECT
  r = call dsk_raw_read 0 t
  if eq r 0
    ret 0
  end
  sg = ld16 t 255
  if ne sg 0xaa55
    ret 0
  end
  gpt = 0
  for e 0 4
    o = mul e 16
    o = add o 450
    ty = ld8 t o
    if eq ty 0xee
      gpt = 1
    end
    if eq ty 0xda
      q = mul e 8
      q = add q 227
      lo = ld16 t q
      q = add q 1
      hi = ld16 t q
      hi = shl hi 16
      lo = or lo hi
      st64 d 2 lo
      q = add q 1
      lo = ld16 t q
      q = add q 1
      hi = ld16 t q
      hi = shl hi 16
      lo = or lo hi
      st64 d 4 lo
      ret 1
    end
  end
  if eq gpt 0
    ret 0
  end
  ; the first header, then all 128 partitions of 128 bytes: beside another system NeOS's own can stand anywhere in the table
  r = call dsk_raw_read 1 t
  if eq r 0
    ret 0
  end
  m = ld64 t 0
  if ne m 0x5452415020494645
    ret 0
  end
  es = ld32 t 21
  if ne es 128
    ret 0
  end
  at = ld64 t 9
  for i 0 32
    l = add at i
    r = call dsk_raw_read l t
    if eq r 0
      ret 0
    end
    for e 0 4
      q = shl e 4
      x = ld64 t q
      if eq x NEPART0
        q = add q 1
        x = ld64 t q
        if eq x NEPART1
          q = add q 3
          lo = ld64 t q
          q = add q 1
          hi = ld64 t q
          st64 d 2 lo
          hi = sub hi lo
          hi = add hi 1
          st64 d 4 hi
          ret 1
        end
      end
    end
  end
  ret 0
endfn

fn dsk_init !hw
  d = static DSK
  st = ld64 d 0
  if ne st 0
    ret
  end
  st64 d 0 1
  t = static SECT
  m = 0
  s = inb 0x1f7
  if ne s 0xff
    outb 0x1f6 0xa0
    ; nothing may be there at all: that is not waited for as long
    w = call ata_free 8192
    if ne w 0
      r = call pio_read 0 t
      if ne r 0
        m = 1
      end
    end
  end
  if eq m 0
    ok = call dsk_blk_ok
    if ne ok 0
      m = 2
    end
  end
  st64 d 1 m
  if eq m 0
    ret
  end
  r = call dsk_find
  if eq r 0
    if eq m 1
      ; the IDE disk is not NeOS's: a USB drive with NeOS on it comes before it
      r = call dsk_usb_ok
    end
  end
endfn

static SECT 512

fn ata_read lba:i64 buf512:buf !hw -> i64
  rm = call ram_on
  if ne rm 0
    r = call ram_get lba buf512
    ret r
  end
  call dsk_init
  d = static DSK
  b = ld64 d 2
  l = add lba b
  r = call dsk_raw_read l buf512
  ret r
endfn

fn ata_write lba:i64 buf512:buf !hw -> i64
  ro = static RO
  q = ld64 ro 0
  if ne q 0
    ret 0
  end
  rm = call ram_on
  if ne rm 0
    r = call ram_put lba buf512
    ret r
  end
  call dsk_init
  d = static DSK
  b = ld64 d 2
  l = add lba b
  m = ld64 d 1
  if eq m 1
    r = call pio_write l buf512
    ret r
  end
  if eq m 2
    r = call dsk_blk_rw 1 l 1 buf512
    if eq r 0
      ret 1
    end
  end
  ret 0
endfn

; read n sectors starting at lba into b (which holds at least n*512 bytes)
fn ata_read_n lba:i64 n:i64 b:buf !hw -> i64
  rm = call ram_on
  if ne rm 0
    for k 0 n
      sl = add lba k
      off = shl k 9
      sb = slice b off 512
      r = call ram_get sl sb
      if eq r 0
        ret 0
      end
    end
    ret 1
  end
  call dsk_init
  d = static DSK
  bs = ld64 d 2
  m = ld64 d 1
  if eq m 2
    l = add lba bs
    r = call dsk_blk_rw 0 l n b
    if eq r 0
      ret 1
    end
    ret 0
  end
  for k 0 n
    sl = add lba k
    sl = add sl bs
    off = shl k 9
    sb = slice b off 512
    r = call pio_read sl sb
    if eq r 0
      ret 0
    end
  end
  ret 1
endfn

; CMOS clock: hours*100 + minutes (BCD decoded)
fn rtc_hm !hw -> i64
  h = call cmos 4
  m = call cmos 2
  hh = shr h 4
  hh = mul hh 10
  h = and h 15
  hh = add hh h
  mm = shr m 4
  mm = mul mm 10
  m = and m 15
  mm = add mm m
  r = mul hh 100
  r = add r mm
  ret r
endfn

fn rtc_sec !hw -> i64
  s = call cmos 0
  ret s
endfn

; modifier state for the NeOS shell: 1 Super, 2 Alt, 4 Ctrl, 8 Shift
fn kbd_mods -> i64
  k = static NKST
  m = 0
  h = ld64 k 0
  if ne h 0
    m = 8
  end
  s = ld64 k 3
  if ne s 0
    m = or m 1
  end
  a = ld64 k 5
  if ne a 0
    m = or m 2
  end
  c = ld64 k 4
  if ne c 0
    m = or m 4
  end
  ret m
endfn

