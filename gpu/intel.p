; gpu/intel.p: driver for the graphics inside Intel's Core processors of generation 9 (2015 to 2020: Skylake, Kaby Lake, Coffee Lake, Whiskey
; Lake, Comet Lake, Amber Lake). These chips draw without any firmware file. NEVER RUN YET, on a real chip or a stand-in: switched off (I9_ON).
; What is said to the chip, and why, is in docs/GPU-INTEL.md. The state commands and the compiled shaders are made ahead of time
; (gpu/intel/recipe.c, gpu/intel/data.py: table I9D); this file finds the chip, gives it memory, copies those blocks into its command buffer
; with the few numbers that change, and shows the result. Register names and the order of things follow Linux's i915 driver (MIT licence).
; Polled, no interrupts. Compact P-Type (lowered by `p op`).
static I9S 1024
; 0: switched off. It has not drawn a picture anywhere yet, not even on a stand-in: turn it on only to test it
const I9_ON 0
; I9S cells: 0 registers, 1 frames taken, 2 words in the command buffer, 3 bytes used for constants and tables, 4 binding tables used,
; 5 number of the last picture sent, 6 place in the ring, 7 top of the chip's page tables, 8 texture drawn to, 9 its viewport's place,
; 10 shader in use, 11 blend, 12 constants' place, 13 samplers' place, 14 1: tables to be sent before the next draw, 15 textures drawn into
; since they were last made readable (a bit each), 16 pipe whose screen is used, 17 screen's width, 18 height, 19 bytes from line to line,
; 20 1: lines lie in tiles, 21 the firmware's picture (the chip's address), 22 the second one or 0, 23 which is shown, 24 width of the finished
; picture on the screen, 25 height, 26 left, 27 top, 28 1 Skylake 2 later, 29 binding table's place, 30 the colours are the other way round,
; 31 why it stopped, 32 what was asked of the screen last, 33 first picture sent, 34 PCI place, 35 textures read since 15 was cleared,
; 64+t pages of texture t, 96+t its address for the chip
;
; The chip's own addresses. The processor sees the same memory at I9_CPU + address.
const I9_CPU 0x7400000000
const I9G_HWS 0x100000
const I9G_RING 0x101000
const I9G_LRC 0x110000
const I9G_HEAP 0x200000
const I9G_TABLES 0x300000
const I9G_SURFS 0x310000
const I9G_CMD 0x400000
const I9G_VAR 0x500000
const I9G_QUADS 0x600000
const I9G_MARK 0x2ff000
const I9G_TEX 0x1000000
const I9G_SCR 0x40000000
; where the first three, which the chip's front end reads, and the second picture for the screen lie in the table the display shares
const I9_GG 0x20000000
const I9_GGSCR 0x21000000
const I9_RINGN 16384
const I9_CMDW 262144
const I9_VARN 262144
; numbers of textures past those of gpu/draw.p: what the screen shows
const I9T_SCR 28

fn i9g k:i64 -> i64
  s = static I9S
  ret s.u64[k]
endfn
fn i9s k:i64 v:i64
  s = static I9S
  s.u64[k] = v
endfn
fn i9_r reg:i64 -> i64 !hw
  ad = i9g(0) + reg
  m = phys ad 4
  ret m.u32[0]
endfn
fn i9_w reg:i64 v:i64 !hw
  ad = i9g(0) + reg
  m = phys ad 4
  m.u32[0] = v
endfn
; until (register & mask) == v; 0 when it does not come to that
fn i9_until reg:i64 mask:i64 v:i64 -> i64 !hw
  for i 0 200000
    if (i9_r(reg) & mask) == v
      ret 1
    end
    pause
  end
  ret 0
endfn

; ---------------------------------------------------------------- memory
; the entry for address a in the chip's page tables, made when it is missing; returns where it lies, 0 without memory
fn i9_pte a:i64 -> i64 !hw
  t = i9g(7)
  sh = 39
  while sh > 12
    at = t + ((a >> sh) & 511) * 8
    e = phys at 8
    v = e.u64[0]
    if v == 0
      v = pmm_alloc()
      if v == 0
        ret 0
      end
      z = phys v 4096
      for i 0 512
        z.u64[i] = 0
      end
      i9s(1, i9g(1) + 1)
      v = v | 3
      e.u64[0] = v
    end
    t = v & 0xfffffff000
    sh = sh - 9
  end
  ret t + ((a >> 12) & 511) * 8
endfn

; chip address a shows memory pa. kind 0x80: shared with the processor through its last cache, 0x18: not cached (what the screen reads)
fn i9_point a:i64 pa:i64 kind:i64 -> i64 !hw
  at = i9_pte(a)
  if at == 0
    ret 0
  end
  e = phys at 8
  e.u64[0] = pa | kind | 3
  ret 1
endfn

; n bytes of zeroed memory at chip address a; 0 when there is none
fn i9_mem a:i64 n:i64 -> i64 !hw
  pages = (n + 4095) >> 12
  for i 0 pages
    pa = pmm_alloc()
    if pa == 0
      ret 0
    end
    va = I9_CPU + a + i * 4096
    vm_map(va, pa, PTE_NX | 2)
    z = phys va 4096
    for k 0 512
      z.u64[k] = 0
    end
    i9s(1, i9g(1) + 1)
    if i9_point(a + i * 4096, pa, 0x80) == 0
      ret 0
    end
  end
  ret 1
endfn

; give back the pages at chip address a
fn i9_unmem a:i64 n:i64 !hw
  pages = (n + 4095) >> 12
  for i 0 pages
    pa = vm_unmap(I9_CPU + a + i * 4096)
    if pa != 0
      pmm_free(pa)
      i9s(1, i9g(1) - 1)
      at = i9_pte(a + i * 4096)
      if at != 0
        e = phys at 8
        e.u64[0] = 0
      end
    end
  end
endfn

; the table the display and the front end use: 8 bytes a page, in the upper half of the registers' window
fn i9_gg a:i64 -> i64 !hw
  ad = i9g(0) + 0x800000 + (a >> 12) * 8
  e = phys ad 8
  ret e.u64[0]
endfn
fn i9_gg_set a:i64 v:i64 !hw
  ad = i9g(0) + 0x800000 + (a >> 12) * 8
  e = phys ad 8
  e.u64[0] = v
endfn

fn i9_bpp t:i64 -> i64
  f = gt_fmt(t)
  if f == 1
    ret 1
  end
  if f == 0
    ret 4
  end
  ret 8
endfn
fn i9_pitch t:i64 -> i64
  ret (gt_w(t) * i9_bpp(t) + 63) & (0 - 64)
endfn
; 1: this texture is used. What the old lamp kept is not
fn i9_has t:i64 -> i64
  if t >= GT_GUESS
    if t < GT_STRIP
      ret 0
    end
  end
  ret 1
endfn

; n words of the table I9D from word a on, to chip address g
fn i9_put a:i64 n:i64 g:i64 !hw
  d = static I9D
  ad = I9_CPU + g
  nby = n * 4
  m = phys ad nby
  for i 0 n
    m.u32[i] = d.u32[a + i]
  end
endfn

; surface state k: a picture of w x h in format f (gt_fmt) at chip address a
fn i9_surf k:i64 f:i64 a:i64 w:i64 h:i64 pitch:i64 !hw
  g = I9G_SURFS + k * 64
  i9_put(I9_SURF0 + f * 16, 16, g)
  ad = I9_CPU + g
  m = phys ad 64
  m.u32[2] = (w - 1) | ((h - 1) << 16)
  m.u32[3] = pitch - 1
  m.u32[IS_ADDR] = a
  m.u32[IS_ADDR + 1] = a >> 32
endfn

fn i9_textures -> i64 !hw
  g = I9G_TEX
  for t 0 GT_N
    if i9_has(t) != 0
      p = i9_pitch(t)
      n = p * gt_h(t)
      if i9_mem(g, n) == 0
        i9s(96 + t, g)
        i9s(64 + t, (n + 4095) >> 12)
        ret 0
      end
      i9s(96 + t, g)
      i9s(64 + t, (n + 4095) >> 12)
      i9_surf(t, gt_fmt(t), g, gt_w(t), gt_h(t), p)
      ; a page between two of them stays empty: what runs past the end is a fault that is seen
      g = (g + n + 8191) & (0 - 4096)
    end
  end
  ret 1
endfn
fn i9_no_textures !hw
  for t 0 GT_N
    n = i9g(64 + t)
    if n != 0
      i9_unmem(i9g(96 + t), n * 4096)
      i9s(64 + t, 0)
    end
  end
endfn

; ---------------------------------------------------------------- the screen: the firmware's picture, kept as it is
fn i9_plane reg:i64 -> i64
  ret 0x70000 + i9g(16) * 0x1000 + reg
endfn

; look at the screen the firmware started. 1 when it is one this driver can draw on
fn i9_screen -> i64 !hw
  p = 3
  c = 0
  for i 0 3
    if p == 3
      c = i9_r(0x70180 + i * 0x1000)
      if c != 0xffffffff
        if c >> 31 == 1
          p = i
        end
      end
    end
  end
  if p == 3
    i9s(31, 2)
    ret 0
  end
  i9s(16, p)
  c = i9_r(i9_plane(0x180))
  ; 32 bits a pixel, upright, in lines or in X tiles
  if (c >> 24) & 15 != 4
    i9s(31, 3)
    ret 0
  end
  if c & 3 != 0
    i9s(31, 3)
    ret 0
  end
  tile = (c >> 10) & 7
  if tile > 1
    i9s(31, 3)
    ret 0
  end
  i9s(20, tile)
  i9s(30, (c >> 20) & 1)
  z = i9_r(i9_plane(0x190))
  w = (z & 0x1fff) + 1
  h = ((z >> 16) & 0xfff) + 1
  i9s(17, w)
  i9s(18, h)
  st = (i9_r(i9_plane(0x188)) & 0x3ff) * 64
  if tile == 1
    st = st * 8
  end
  i9s(19, st)
  if st < w * 4
    i9s(31, 3)
    ret 0
  end
  a = i9_r(i9_plane(0x19c)) & 0xfffff000
  i9s(21, a)
  i9s(23, 0)
  i9s(22, 0)
  ; the chip draws into the same memory: its pages are taken from the display's table
  rows = h
  if tile == 1
    rows = (h + 7) & (0 - 8)
  end
  n = (st * rows + 4095) >> 12
  e0 = i9_gg(a)
  if e0 & 1 == 0
    i9s(31, 4)
    ret 0
  end
  line = 1
  for i 0 n
    e = i9_gg(a + i * 4096)
    if e & 1 == 0
      i9s(31, 4)
      ret 0
    end
    if e != e0 + i * 4096
      line = 0
    end
    if i9_point(I9G_SCR + i * 4096, e & 0x7ffffff000, 0x18) == 0
      ret 0
    end
  end
  ; a second picture, so that nobody sees one being drawn: behind the first in the memory the firmware set aside for the chip, which
  ; the processor has never touched. The last 8 MiB of it are the firmware's own
  bdf = i9g(34)
  gms = (pci_r32(bdf, 0x50) >> 8) & 255
  size = gms << 25
  if gms >= 0xf0
    size = (gms - 0xef) << 22
  end
  base = pci_r32(bdf, 0x5c) & 0xfff00000
  pa = e0 & 0x7ffffff000
  b = (pa + n * 4096 + 0x3ffff) & (0 - 0x40000)
  ok = line
  if pa < base
    ok = 0
  end
  if b + n * 4096 + 0x800000 > base + size
    ok = 0
  end
  if ok == 1
    for i 0 n
      i9_gg_set(I9_GGSCR + i * 4096, (b + i * 4096) | (e0 & 0xfff))
      if i9_point(I9G_SCR + 0x10000000 + i * 4096, b + i * 4096, 0x18) == 0
        ret 0
      end
    end
    i9s(22, I9_GGSCR)
  end
  for k 0 2
    i9_surf(I9T_SCR + k, 0, I9G_SCR + k * 0x10000000, w, h, st)
    ad = I9_CPU + I9G_SURFS + (I9T_SCR + k) * 64
    m = phys ad 64
    if tile == 1
      m.u32[0] = (m.u32[0] & 0xffffcfff) | 0x2000
    end
    if i9g(30) != 0
      ; R8G8B8A8
      m.u32[0] = (m.u32[0] & 0xf803ffff) | (0xc7 << 18)
    end
    ; caching as the page table says: none
    m.u32[1] = (m.u32[1] & 0x80ffffff) | (2 << 24)
  end
  ret 1
endfn

; how the picture NeOS draws lies on the screen: as large as fits, in the middle
fn i9_fit
  W = i9g(17)
  H = i9g(18)
  w = gget(G_W)
  h = gget(G_H)
  dw = W
  dh = h * W / w
  if dh > H
    dh = H
    dw = w * H / h
  end
  i9s(24, dw)
  i9s(25, dh)
  i9s(26, (W - dw) / 2)
  i9s(27, (H - dh) / 2)
endfn

; ---------------------------------------------------------------- the chip
fn i9_wake on:i64 -> i64 !hw
  v = 0x10000 | on
  i9_w(0xa278, v)
  i9_w(0xa188, v)
  a = i9_until(0xd84, 1, on)
  b = i9_until(0x130044, 1, on)
  ret a & b
endfn

fn i9_reset -> i64 !hw
  i9_w(0x209c, 0x1000100)
  ok = i9_until(0x209c, 0x200, 0x200)
  i9_w(0x20d0, 0x10001)
  ok = i9_until(0x20d0, 2, 2)
  ; everything but the display
  i9_w(0x941c, 1)
  ok = i9_until(0x941c, 1, 0)
  i9_w(0x20d0, 0x10000)
  ret ok
endfn

fn i9_setup -> i64 !hw
  if i9_reset() == 0
    i9s(31, 6)
    ret 0
  end
  d = static I9D
  n = I9_GT_N / 3
  for i 0 n
    r = d.u32[I9_GT + i * 3]
    v = d.u32[I9_GT + i * 3 + 1]
    o = d.u32[I9_GT + i * 3 + 2]
    c = 0
    if v != 0xffffffff
      c = i9_r(r) & (v ^ 0xffffffff)
    end
    i9_w(r, c | o)
  end
  ; the speed the chip itself calls efficient (in steps of 50 MHz, asked for in thirds of one)
  f = (i9_r(0x145998) >> 8) & 255
  if f != 0
    i9_w(0xa168, 0xffffffff)
    i9_w(0xa008, (f * 3) << 23)
  end
  ; the pages the front end reads, in the display's table
  for i 0 40
    at = i9_pte(I9G_HWS + i * 4096)
    e = phys at 8
    if e.u64[0] != 0
      i9_gg_set(I9_GG + i * 4096, e.u64[0])
    end
  end
  i9_w(0x101008, 1)
  v = i9_r(0x101008)
  ; the context: its second page is a list of registers and values
  i9_put(I9_CTX, 256, I9G_LRC + 4096)
  ad = I9_CPU + I9G_LRC + 4096
  c = phys ad 1024
  pt = i9g(7)
  c.u32[5] = 0
  c.u32[7] = 0
  c.u32[9] = I9_GG + I9G_RING - I9G_HWS
  c.u32[11] = (I9_RINGN - 4096) | 1
  c.u32[0x31] = pt >> 32
  c.u32[0x33] = pt
  i9s(6, 0)
  i9s(33, 0)
  i9_w(0x2098, 0xffffffff)
  i9_w(0x20a8, 0xffffffff)
  i9_w(0x229c, 0x80008000)
  i9_w(0x209c, 0x1000000)
  i9_w(0x2080, I9_GG)
  v = i9_r(0x2080)
  i9_w(0x23a0, 0xffff0505)
  ret 1
endfn

; ---------------------------------------------------------------- the ring
fn i9_ring_w v:i64 !hw
  ad = I9_CPU + I9G_RING
  m = phys ad I9_RINGN
  n = i9g(6)
  m.u32[n / 4] = v
  i9s(6, (n + 4) & (I9_RINGN - 1))
endfn
fn i9_ring_put a:i64 n:i64 !hw
  d = static I9D
  for i 0 n
    i9_ring_w(d.u32[a + i])
  end
endfn

; send the command buffer
fn i9_submit !hw
  ; a command does not go round the end of the ring
  if i9g(6) > I9_RINGN - 1024
    while i9g(6) != 0
      i9_ring_w(0)
    end
  end
  i9_ring_put(I9_FRESH, I9_FRESH_N)
  if i9g(33) == 0
    i9_ring_put(I9_LRI, I9_LRI_N)
    if i9g(28) == 2
      i9_ring_put(I9_LRI2, I9_LRI2_N)
    end
    i9_ring_put(I9_REGS, I9_REGS_N)
  end
  i9_ring_w(0x18800101)
  i9_ring_w(I9G_CMD)
  i9_ring_w(0)
  i9_ring_w(0)
  if i9g(6) & 7 != 0
    i9_ring_w(0)
  end
  ad = I9_CPU + I9G_LRC + 4096
  c = phys ad 1024
  c.u32[7] = i9g(6)
  if i9g(33) == 1
    ; the chip has saved the context once: from now on it brings it back
    c.u32[3] = 0x000f0008
  end
  if i9g(33) < 2
    i9s(33, i9g(33) + 1)
  end
  fence
  ; nothing in the second place, the context in the first: upper half, lower half. 64-bit page tables, shared with the processor's cache
  i9_w(0x2230, 0)
  i9_w(0x2230, 0)
  i9_w(0x2230, 0x100)
  i9_w(0x2230, (I9_GG + I9G_LRC - I9G_HWS) | 0x139)
  v = i9_r(0x2234)
endfn

; until the chip has drawn what it was given; 0 when it is silent for three seconds
fn i9_wait -> i64 !hw
  ad = I9_CPU + I9G_MARK
  m = phys ad 8
  t0 = kst_get(0) + kst_get(2)
  want = i9g(5)
  loop
    fence
    if m.u32[0] == want
      break
    end
    if kst_get(0) + kst_get(2) - t0 > 300
      i9_why()
      ret 0
    end
    pause
  end
  ; the context goes back into memory: short, and not worth failing for
  ok = i9_until(0x2234, 0xc018, 0)
  w = i9_r(0x23a0) & 7
  i9_w(0x23a0, 0x7000000 | (w << 8))
  ret 1
endfn

; what the chip was doing when it stopped, for the log: IPEHR, ACTHD, ESR, EIR, fault
fn i9_why !hw
  i9s(31, 7)
  i9_say(105, 0x2068)
  i9_say(97, 0x2074)
  i9_say(101, 0x20b0)
  i9_say(102, 0x4094)
endfn
fn i9_say c:i64 reg:i64 !hw
  putc(c)
  v = i9_r(reg)
  for i 0 8
    k = (v >> (28 - i * 4)) & 15
    if k > 9
      k = k + 39
    end
    putc(k + 48)
  end
endfn

; ---------------------------------------------------------------- the command buffer
fn i9_cmd -> i64 !hw
  ret I9G_CMD + i9g(2) * 4
endfn
; block a of n words at the end; returns where it starts, as an address for the processor
fn i9_add a:i64 n:i64 -> i64 !hw
  k = i9g(2)
  if k + n > I9_CMDW - 64
    ; full: this and what follows is written over and over in the last place before the end, and left out
    i9s(31, 8)
    k = I9_CMDW - 64 - n
  end
  g = I9G_CMD + k * 4
  i9_put(a, n, g)
  i9s(2, k + n)
  ret I9_CPU + g
endfn

; n bytes for states and constants, at a multiple of 64
fn i9_var n:i64 -> i64
  a = i9g(3)
  if a + n > I9_VARN
    a = 0
    i9s(31, 8)
  end
  i9s(3, (a + n + 63) & (0 - 64))
  ret I9G_VAR + a
endfn

fn i9_begin !hw
  i9s(2, 0)
  i9s(3, 0)
  i9s(4, 0)
  i9s(15, 0)
  i9s(35, 0)
  i9s(8, 0 - 1)
  i9s(10, 0 - 1)
  a = i9_add(I9_INIT, I9_INIT_N)
  nby = I9_INIT_N * 4
  m = phys a nby
  q = static GQI
  qa = addr q
  m.u32[II_QUADS] = I9G_QUADS + (qa & 4095)
endfn

; draw into picture k from now on: w x h pixels of it from ox oy on
fn i9_to k:i64 ox:i64 oy:i64 w:i64 h:i64 !hw
  if (i9g(35) >> k) & 1 != 0
    ; what was drawn before may still be reading it
    z = i9_add(I9_SETTLE, I9_SETTLE_N)
    i9s(15, 0)
    i9s(35, 0)
  end
  i9s(8, k)
  v = i9_var(64)
  i9_put(I9_VIEW, 16, v)
  ad = I9_CPU + v
  m = phys ad 64
  m.u32[IV_M00] = fl32(w, 1)
  m.u32[IV_M11] = fl32(h, 1)
  m.u32[IV_M30] = fl32(ox * 2 + w, 1)
  m.u32[IV_M31] = fl32(oy * 2 + h, 1)
  gx = (16384 << 20) / w
  gy = (16384 << 20) / h
  m.u32[IV_GX0] = fl32(0 - gx, 20)
  m.u32[IV_GX1] = fl32(gx, 20)
  m.u32[IV_GY0] = fl32(0 - gy, 20)
  m.u32[IV_GY1] = fl32(gy, 20)
  m.u32[IV_X1 - 1] = fl32(ox, 0)
  m.u32[IV_X1] = fl32(ox + w - 1, 0)
  m.u32[IV_Y1 - 1] = fl32(oy, 0)
  m.u32[IV_Y1] = fl32(oy + h - 1, 0)
  c = i9_var(64)
  ad = I9_CPU + c
  m = phys ad 64
  m.u32[0] = fl32((2 << 36) / w, 36)
  m.u32[1] = fl32((2 << 36) / h, 36)
  m.u32[2] = 0xbf800000
  m.u32[3] = 0xbf800000
  a = i9_add(I9_TARGET, I9_TARGET_N)
  nby = I9_TARGET_N * 4
  m = phys a nby
  m.u32[IT_VIEW] = v - I9G_HEAP
  m.u32[IT_CONST] = c
  i9s(14, 1)
endfn

fn i9_target t:i64 !hw
  i9_to(t, 0, 0, gt_w(t), gt_h(t))
endfn

; n textures, listed in GXA, for the shader in use; lin: a bit for each that is read between its pixels
fn i9_reads n:i64 lin:i64 !hw
  g = static GXA
  d = static I9D
  s = i9_var(128)
  ad = I9_CPU + s
  m = phys ad 128
  k = i9g(4)
  if k > 2040
    k = 2040
    i9s(31, 8)
  end
  i9s(4, k + 1)
  tb = I9G_TABLES + k * 32
  ad = I9_CPU + tb
  b = phys ad 32
  b.u32[0] = I9G_SURFS - I9G_TABLES + i9g(8) * 64
  for i 0 n
    t = g.u64[i]
    b.u32[i + 1] = I9G_SURFS - I9G_TABLES + t * 64
    at = I9_SAMP_NEAR
    if (lin >> i) & 1 != 0
      at = I9_SAMP_LIN
    end
    for j 0 4
      m.u32[i * 4 + j] = d.u32[at + j]
    end
    if (i9g(15) >> t) & 1 != 0
      z = i9_add(I9_SETTLE, I9_SETTLE_N)
      i9s(15, 0)
      i9s(35, 0)
    end
  end
  for i 0 n
    t = g.u64[i]
    i9s(35, i9g(35) | (1 << t))
  end
  i9s(13, s)
  i9s(29, tb)
endfn

fn i9_shader sh:i64 blend:i64 -> i64 !hw
  d = static I9D
  n = d.u32[I9_SHADERS + sh * 2 + 1] & 0xffff
  i9s(10, sh)
  i9s(14, 1)
  if n == 0
    ret 0
  end
  if blend != 0
    z = i9_add(I9_BLEND1, I9_BLEND1_N)
  else
    z = i9_add(I9_BLEND0, I9_BLEND0_N)
  end
  z = i9_add(d.u32[I9_SHADERS + sh * 2], n)
  ret 1
endfn

fn i9_use sh:i64 blend:i64 !hw
  a = static GXA
  n = gx_reads(sh)
  lin = 0
  for i 0 n
    if vg_state(i, a.u64[i]) == VGH_LIN
      lin = lin | (1 << i)
    end
  end
  if i9_shader(sh, blend) != 0
    i9_reads(n, lin)
  end
endfn

; the constants as they are now
fn i9_const n:i64 !hw
  c = i9_var(192)
  p = static GPC
  ad = I9_CPU + c
  m = phys ad 192
  for i 0 48
    m.u32[i] = p.u32[i]
  end
  i9s(12, c)
  i9s(14, 1)
endfn

fn i9_draw first:i64 n:i64 !hw
  if n <= 0
    ret
  end
  d = static I9D
  f = d.u32[I9_SHADERS + i9g(10) * 2 + 1]
  if f == 0
    ret
  end
  if i9g(14) != 0
    a = i9_add(I9_USE, I9_USE_N)
    nby = I9_USE_N * 4
    m = phys a nby
    m.u32[IU_CONST] = i9g(12)
    m.u32[IU_LEN] = f & 0xffff0000
    m.u32[IU_SAMP] = i9g(13) - I9G_HEAP
    m.u32[IU_TABLE] = i9g(29) - I9G_TABLES
    i9s(14, 0)
  end
  a = i9_add(I9_DRAW, I9_DRAW_N)
  nby = I9_DRAW_N * 4
  m = phys a nby
  m.u32[ID_N] = n
  m.u32[ID_FIRST] = first
  i9s(15, i9g(15) | (1 << i9g(8)))
endfn

; picture s into the place drawn to, one quad at xy of size wh; the whole of s is as large as size there. Pairs are packed, the first
; number in the upper half
fn i9_lay s:i64 xy:i64 wh:i64 size:i64 lin:i64 !hw
  x = xy >> 16
  y = xy & 0xffff
  w = wh >> 16
  h = wh & 0xffff
  sw = size >> 16
  sh = size & 0xffff
  k = gq_quad(x, y, w, h, 0)
  gq_set(4, gq_get(1))
  g = static GXA
  g.u64[0] = s
  ok = i9_shader(SH_COPY, 0)
  i9_reads(1, lin)
  old = i9g(12)
  c = i9_var(64)
  ad = I9_CPU + c
  m = phys ad 64
  m.u32[4] = fl32((1 << 36) / sw, 36)
  m.u32[5] = fl32((1 << 36) / sh, 36)
  i9s(12, c)
  i9_draw(k / 16, 1)
  i9s(12, old)
endfn

fn i9_copy d:i64 s:i64 x:i64 y:i64 w:i64 h:i64 !hw
  t = i9g(8)
  i9_target(d)
  i9_lay(s, (x << 16) | y, (w << 16) | h, (gt_w(s) << 16) | gt_h(s), 0)
  if t >= 0
    i9_target(t)
  end
endfn

; the processor puts it there itself: the chip reads the same memory. Nothing is being drawn at this time (gpu_frame has waited)
fn i9_upload t:i64 ofs:i64 xy:i64 wh:i64 stride:i64 !hw
  from = gt_mem(t)
  if i9_has(t) == 0
    ret
  end
  if from == 0
    ret
  end
  b = i9_bpp(t)
  p = i9_pitch(t)
  x = xy >> 16
  y = xy & 0xffff
  w = imin(wh >> 16, gt_w(t) - x)
  h = imin(wh & 0xffff, gt_h(t) - y)
  n = w * b
  if n <= 0
    ret
  end
  words = n / 8
  rest = n - words * 8
  for j 0 h
    sa = from + ofs + j * stride
    da = I9_CPU + i9g(96 + t) + (y + j) * p + x * b
    s = phys sa n
    d = phys da n
    for i 0 words
      d.u64[i] = s.u64[i]
    end
    for i 0 rest
      d[words * 8 + i] = s[words * 8 + i]
    end
  end
endfn

; the finished picture onto the screen: into the one that is not shown, then the display is told
fn i9_show !hw
  k = 0
  if i9g(22) != 0
    k = 1 - i9g(23)
    ; the display changes at the end of a screenful: until then the other one is still being read
    for i 0 20000
      if i9_r(i9_plane(0x1ac)) & 0xfffff000 == i9g(32)
        break
      end
      pause
    end
  end
  W = i9g(17)
  H = i9g(18)
  if i9g(24) * i9g(25) != W * H
    ; what the picture leaves free is black
    i9_to(I9T_SCR + k, 0, 0, W, H)
    q = gq_quad(0, 0, W, H, GK_FILL)
    gq_put(q + 5, 256)
    gq_put(q + 10, W)
    gq_put(q + 11, H)
    gq_set(4, gq_get(1))
    i9s(12, i9_var(192))
    a = static GXA
    a.u64[0] = GT_GLYPH
    a.u64[1] = GT_IMAGE
    i9_use(SH_QUAD, 0)
    i9_draw(q / 16, 1)
  end
  dw = i9g(24)
  dh = i9g(25)
  lin = 1
  if dw == gget(G_W)
    lin = 0
  end
  i9_to(I9T_SCR + k, i9g(26), i9g(27), dw, dh)
  i9_lay(GT_OUT, 0, (dw << 16) | dh, (dw << 16) | dh, lin)
  i9_end()
  i9_submit()
  if i9_wait() == 0
    ret
  end
  if i9g(22) != 0
    a = i9g(21)
    if k == 1
      a = i9g(22)
    end
    i9_w(i9_plane(0x19c), a)
    i9s(32, a)
    i9s(23, k)
  end
  i9_begin()
endfn

fn i9_end !hw
  n = i9g(5) + 1
  i9s(5, n)
  a = i9_add(I9_END, I9_END_N)
  nby = I9_END_N * 4
  m = phys a nby
  m.u32[IE_MARK] = n
endfn

; ---------------------------------------------------------------- start and stop
fn i9_find -> i64 !hw
  if pci_count() == 0
    pci_scan()
  end
  n = pci_count()
  for i 0 n
    bdf = pci_get(i, 0)
    v = pci_r32(bdf, 0)
    if v & 0xffff == 0x8086
      if pci_r32(bdf, 8) >> 24 == 3
        k = i9_knows(v >> 16)
        if k != 0
          i9s(28, k)
          ret bdf
        end
      end
    end
  end
  ret 0 - 1
endfn

; how many frames the textures and the rest take
fn i9_need -> i64
  n = 1200
  for t 0 GT_N
    if i9_has(t) != 0
      n = n + i9_pitch(t) * gt_h(t) / 4096 + 2
    end
  end
  ret n
endfn

fn i9_init -> i64 !hw
  if I9_ON == 0
    ret 0
  end
  if i9g(31) != 0
    ; it failed before
    ret 0
  end
  if i9g(0) == 0
    bdf = i9_find()
    if bdf < 0
      ret 0
    end
    i9s(34, bdf)
  end
  if pmm_free_count() < i9_need() + bud_reserve()
    ret 0
  end
  pci_enable(i9g(34))
  if i9g(0) == 0
    i9s(0, pci_bar(i9g(34), 0))
    if i9g(0) == 0
      i9s(31, 1)
      ret 0
    end
    i9_data()
    top = pmm_alloc()
    if top == 0
      ret 0
    end
    z = phys top 4096
    for i 0 512
      z.u64[i] = 0
    end
    i9s(7, top)
    ok = i9_mem(I9G_HWS, 0x28000)
    ok = ok & i9_mem(I9G_HEAP, 0x100000)
    ok = ok & i9_mem(I9G_TABLES, 0x20000)
    ok = ok & i9_mem(I9G_CMD, I9_CMDW * 4)
    ok = ok & i9_mem(I9G_VAR, I9_VARN)
    q = static GQI
    qa = addr q
    ql = len q
    pages = (ql + (qa & 4095) + 4095) >> 12
    for i 0 pages
      ok = ok & i9_point(I9G_QUADS + i * 4096, (qa & (0 - 4096)) + i * 4096, 0x80)
    end
    if ok == 0
      i9s(31, 5)
      ret 0
    end
    i9_put(I9_HEAP, I9_HEAP_N, I9G_HEAP)
  end
  if i9_screen() == 0
    ret 0
  end
  i9_fit()
  if i9_textures() == 0
    i9_no_textures()
    ret 0
  end
  if i9_wake(1) == 0
    i9s(31, 6)
    i9_no_textures()
    ret 0
  end
  ok = i9_setup()
  if ok != 0
    ; does it answer? Commands that draw nothing
    i9s(32, i9g(21))
    i9_begin()
    i9_end()
    i9_submit()
    ok = i9_wait()
    i9_begin()
  end
  if ok == 0
    i9_stop(1)
  end
  ret ok
endfn

; the last frame back into FB, and the screen back to the firmware's picture, where the processor draws from now on
fn i9_stop failed:i64 !hw
  if failed == 0
    ok = i9_wait()
    fb = static FB
    W = gget(G_W)
    H = gget(G_H)
    p = i9_pitch(GT_SCENE)
    for j 0 H
      sa = I9_CPU + i9g(96 + GT_SCENE) + j * p
      nby = W * 4
      s = phys sa nby
      for i 0 W
        fb.u32[j * W + i] = s.u32[i]
      end
    end
  end
  i9_w(i9_plane(0x19c), i9g(21))
  for i 0 20000
    if i9_r(i9_plane(0x1ac)) & 0xfffff000 == i9g(21)
      break
    end
    pause
  end
  ok = i9_reset()
  i9_w(0x229c, 0x80000000)
  ok = i9_wake(0)
  i9_no_textures()
endfn
