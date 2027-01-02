; gpu/svga.p: driver for the VMware SVGA II card with DirectX 10 commands, the card VirtualBox calls VMSVGA (3D acceleration on).
; The guest fills command buffers in its own memory and writes their address to a port; the host replays them on its own graphics
; card. Everything the card reads lives in "MOBs", stretches of guest memory with a number. Register and command layouts:
; VMware's public svga_reg.h, svga3d_cmd.h and svga3d_dx.h. Polled, no interrupts. Compact P-Type (lowered by `p op`).
static SVS 512
static SVC 1380352
static SVX 16781312
static SVH 262144
; SVS cells: 0 I/O port, 1 page-aligned base of SVC, 2 words in the open command stream, 3 constant slots used, 4 buffers waiting,
; 5 errors, 6 first error (offset << 8 | status), 7 base of SVX, 8 quads' lead (bytes from the MOB's start), 9 command being built,
; 10 words of the short stream that goes first, 11 frames sent, 12 context made, 16+t lead of the source memory of texture t
;
; SVC, in pages from its base: 0 buffer headers, 1 object tables (6), 7 context tables (11), 18 context (2), 20 short stream,
; 21 constants (32), 53 corner points, 64 command stream (256 = 1 MiB)
const SV_CONST 86016
const SV_CORNER 217088
const SV_CMD 262144
const SV_CMDW 262144
const SV_SLOTS 256
; numbers of surfaces: 1+t texture, 32+t source memory of texture t, then these
const SV_QUADS 60
const SV_CB 61
const SV_CORN 62
; numbers of MOBs: 1+n context table n, 32+t source memory of texture t, then these
const SVM_CTX 20
const SVM_BACK 21
const SVM_SH 22
const SVM_QUADS 60
const SVM_CB 61
const SVM_CORN 62
const SV_BGRA 141
const SV_ID 0x90000002

fn svg k:i64 -> i64
  s = static SVS
  ret s.u64[k]
endfn
fn svset k:i64 v:i64
  s = static SVS
  s.u64[k] = v
endfn

fn sv_out r:i64 v:i64 !hw
  p = svg(0)
  q = p + 1
  outl p r
  outl q v
endfn
fn sv_in r:i64 -> i64 !hw
  p = svg(0)
  q = p + 1
  outl p r
  v = inl q
  ret v & 0xffffffff
endfn

; ---------------------------------------------------------------- command stream
; one word of the open stream
fn sc v:i64 !hw
  a = svg(1) + SV_CMD
  c = phys a 1048576
  n = svg(2)
  c.u32[n] = v
  svset(2, n + 1)
endfn
; a command of n words follows
fn sc_head cmd:i64 n:i64 !hw
  if svg(2) + n > SV_CMDW - 1024
    ok = sv_flush()
  end
  sc(cmd)
  sc(n * 4)
endfn
fn sc3 a:i64 b:i64 c:i64 !hw
  sc(a)
  sc(b)
  sc(c)
endfn
fn sc4 a:i64 b:i64 c:i64 d:i64 !hw
  sc3(a, b, c)
  sc(d)
endfn
; the box x y w h of one layer
fn sc_box x:i64 y:i64 w:i64 h:i64 !hw
  sc3(x, y, 0)
  sc3(w, h, 1)
endfn
fn sc64 v:i64 !hw
  sc(v)
  sc(v >> 32)
endfn

; hand n bytes at address a to the device through header h. dx: the commands belong to the drawing context
fn sv_give h:i64 a:i64 n:i64 q:i64 dx:i64 !hw
  ha = svg(1) + h * 64
  b = phys ha 64
  for i 0 8
    b.u64[i] = 0
  end
  b.u64[1] = svg(11)
  b.u32[4] = 1 | (dx << 1)
  b.u32[5] = n
  b.u64[3] = a
  if dx == 0
    b.u32[9] = 0xffffffff
  end
  fence
  sv_out(49, ha >> 32)
  sv_out(48, (ha & 0xffffffff) | q)
endfn

; the device's answer for header h: 1 good, 0 silent for 10 seconds or refused
fn sv_answer h:i64 -> i64 !hw
  ha = svg(1) + h * 64
  b = phys ha 64
  t0 = kst_get(0) + kst_get(2)
  loop
    fence
    if b.u32[0] != 0
      break
    end
    if kst_get(0) + kst_get(2) - t0 > 1000
      ret 0
    end
    pause
  end
  if b.u32[0] != 1
    svset(5, svg(5) + 1)
    if svg(6) == 0
      svset(6, (b.u32[1] << 8) | b.u32[0])
    end
  end
  ret 1
endfn

; send the open stream. In a drawing stream the quads and constants it uses go first, in a stream of their own
fn sv_send dx:i64 !hw
  n = svg(2)
  if n == 0
    ret
  end
  base = svg(1)
  if dx != 0
    a = base + 81920
    c = phys a 4096
    k = 0
    q = gq_get(1) * 64
    if q > 0
      c.u32[0] = 1101
      c.u32[1] = 36
      c.u32[2] = SV_QUADS
      c.u32[3] = 0
      c.u32[4] = 0
      c.u32[5] = svg(8)
      c.u32[6] = 0
      c.u32[7] = 0
      c.u32[8] = q
      c.u32[9] = 1
      c.u32[10] = 1
      k = 11
    end
    if svg(3) > 0
      c.u32[k] = 1101
      c.u32[k + 1] = 36
      c.u32[k + 2] = SV_CB
      c.u32[k + 3] = 0
      c.u32[k + 4] = 0
      c.u32[k + 5] = 0
      c.u32[k + 6] = 0
      c.u32[k + 7] = 0
      c.u32[k + 8] = svg(3) * 512
      c.u32[k + 9] = 1
      c.u32[k + 10] = 1
      k = k + 11
    end
    if k > 0
      sv_give(1, a, k * 4, 0, 0)
      svset(4, svg(4) | 2)
    end
  end
  sv_give(0, base + SV_CMD, n * 4, 0, dx)
  svset(4, svg(4) | 1)
  svset(2, 0)
endfn

; until the device has taken everything it was given
fn sv_wait -> i64 !hw
  w = svg(4)
  ok = 1
  if (w & 2) != 0
    ok = sv_answer(1)
  end
  if (w & 1) != 0
    if ok != 0
      ok = sv_answer(0)
    end
  end
  svset(4, 0)
  svset(3, 0)
  ; a card that turned a command down would show a broken desktop: let the processor draw instead
  if svg(5) != 0
    ok = 0
  end
  ret ok
endfn

; the streams are full in the middle of a frame: send and wait
fn sv_flush -> i64 !hw
  sv_send(1)
  r = sv_wait()
  ret r
endfn

; ---------------------------------------------------------------- memory and surfaces
; MOB id over n bytes at address a; returns how far a lies behind its start (a MOB starts on a page)
fn sv_mob id:i64 a:i64 n:i64 -> i64 !hw
  lead = a & 4095
  ; one contiguous stretch
  sc_head(1135, 5)
  sc(id)
  sc(3)
  sc64((a - lead) >> 12)
  sc(((n + lead) + 4095) & (0 - 4096))
  ret lead
endfn

fn sv_surface id:i64 flags:i64 fmt:i64 w:i64 h:i64 mob:i64 !hw
  sc_head(1134, 11)
  sc(id)
  sc3(flags, fmt, 1)
  sc3(0, 0, w)
  sc3(h, 1, 0)
  sc(0)
  sc_head(1099, 2)
  sc(id)
  sc(mob)
endfn

; a surface of plain bytes, n rounded up to 16
fn sv_bytes id:i64 flags:i64 n:i64 mob:i64 !hw
  sv_surface(id, flags, 37, (n + 15) & (0 - 16), 1, mob)
endfn

fn sv_fmt t:i64 -> i64
  f = gt_fmt(t)
  if f == 1
    ret 93
  end
  if f == 2
    ret 125
  end
  if f == 3
    ret 123
  end
  ret SV_BGRA
endfn

; ---------------------------------------------------------------- objects of the drawing context
fn sv_blend id:i64 on:i64 !hw
  sc_head(1193, 26)
  sc(id)
  sc(0)
  for i 0 8
    ; enable, source one, destination 1 - source alpha, add; the same for alpha; write all
    if on != 0
      sc(1 | (2 << 8) | (6 << 16) | (1 << 24))
      sc(2 | (6 << 8) | (1 << 16) | (15 << 24))
    else
      sc((2 << 8) | (1 << 16) | (1 << 24))
      sc(2 | (1 << 8) | (1 << 16) | (15 << 24))
    end
    ; no logic operation; the field still wants a valid number
    sc(0)
  end
endfn

fn sv_sampler id:i64 mode:i64 lin:i64 !hw
  sc_head(1199, 11)
  sc3(id, lin * 20, mode | (mode << 8) | (mode << 16))
  sc3(0, 1 | (8 << 8), 0)
  sc3(0, 0, 0)
  sc(0)
  sc(0)
endfn

fn sv_objects !hw
  for t 0 GT_N
    sc_head(1185, 8)
    sc4(t, t + 1, sv_fmt(t), 3)
    sc4(0, 0, 1, 1)
    if gt_target(t) != 0
      sc_head(1187, 7)
      sc4(t, t + 1, sv_fmt(t), 3)
      sc3(0, 0, 1)
    end
  end
  sv_sampler(0, 3, 0)
  sv_sampler(1, 3, 1)
  sv_blend(0, 0)
  sv_blend(1, 1)
  ; depth and stencil off
  sc_head(1195, 5)
  sc(0)
  sc(8 << 16)
  sc(0xffff << 16)
  sc(1 | (1 << 8) | (1 << 16) | (8 << 24))
  sc(1 | (1 << 8) | (1 << 16) | (8 << 24))
  ; fill, no culling
  sc_head(1197, 8)
  sc(0)
  sc(3 | (1 << 8))
  sc3(0, 0, 0)
  sc3(1, 0x3f800000, 0)
  ; what a quad is made of: its corner, then four groups of four numbers
  sc_head(1191, 31)
  sc(0)
  sc3(0, 0, 59)
  sc3(0, 0, 0)
  for i 0 4
    sc3(1, i * 16, 48)
    sc3(1, 1, i + 1)
  end
  b = static SVH
  at = 0
  z = static SNAP
  for i 0 SH_N
    n = gs_n(1, i)
    ty = 2
    if i == SH_VS
      ty = 1
    end
    gs_put(1, i, z)
    w = n / 4
    for k 0 w
      b.u32[(svg(13) + at) / 4 + k] = z.u32[k]
    end
    sc_head(1201, 3)
    sc3(i, ty, n)
    sc_head(1203, 4)
    sc4(0, i, SVM_SH, at)
    at = (at + n + 255) & (0 - 256)
  end
  ; what never changes
  sc_head(1157, 1)
  sc(0)
  sc_head(1160, 1)
  sc(5)
  sc_head(1163, 2)
  sc(0)
  sc(0)
  sc_head(1164, 1)
  sc(0)
  sc_head(1150, 2)
  sc(SH_VS)
  sc(1)
endfn

; ---------------------------------------------------------------- what gpu/exec.p calls
; put n constants into a slot of their own and point the shader stage at it
fn sv_slot stage:i64 n:i64 -> i64 !hw
  if svg(3) >= SV_SLOTS
    ok = sv_flush()
  end
  k = svg(3)
  svset(3, k + 1)
  sc_head(1148, 5)
  sc(0)
  sc4(stage, SV_CB, k * 512, n * 16)
  ret svg(1) + SV_CONST + k * 512
endfn

fn sv_target t:i64 n:i64 !hw
  w = gt_w(t)
  h = gt_h(t)
  ; one of them may still be bound for reading, and the card does not draw into what it reads
  sc_head(1149, 9)
  sc(0)
  sc(2)
  for i 0 7
    sc(0xffffffff)
  end
  sc_head(1161, 1 + n)
  sc(0xffffffff)
  for i 0 n
    sc(t + i)
  end
  sc_head(1174, 7)
  sc3(0, 0, 0)
  sc4(fl32(w, 0), fl32(h, 0), 0, 0x3f800000)
  ; pixels to the clip square; row 0 is at the top, which is +1 here
  a = sv_slot(1, 1)
  c = phys a 16
  c.u32[0] = fl32((2 << 36) / w, 36)
  c.u32[1] = fl32(0 - (2 << 36) / h, 36)
  c.u32[2] = 0xbf800000
  c.u32[3] = 0x3f800000
endfn

fn sv_use sh:i64 blend:i64 !hw
  a = static GXA
  n = gx_reads(sh)
  sc_head(1150, 2)
  sc(sh)
  sc(2)
  ; all seven places every time: nothing is left over from the last pass
  sc_head(1149, 9)
  sc(0)
  sc(2)
  for i 0 7
    if i < n
      sc(a.u64[i])
    else
      sc(0xffffffff)
    end
  end
  sc_head(1151, 2 + n)
  sc(0)
  sc(2)
  for i 0 n
    sc(vg_state(i, a.u64[i]) - VGH_NEAR)
  end
  sc_head(1162, 6)
  sc(blend)
  sc4(0, 0, 0, 0)
  sc(0xffffffff)
endfn

fn sv_const n:i64 !hw
  a = sv_slot(2, n)
  c = phys a 512
  p = static GPC
  words = n * 4
  for i 0 words
    c.u32[i] = p.u32[i]
  end
endfn

fn sv_draw first:i64 n:i64 !hw
  if n <= 0
    ret
  end
  sc_head(1158, 7)
  sc(0)
  sc3(SV_CORN, 8, 0)
  sc3(SV_QUADS, 64, svg(8) + first * 64)
  sc_head(1154, 4)
  sc4(4, n, 0, 0)
endfn

fn sv_copy d:i64 s:i64 x:i64 y:i64 w:i64 h:i64 !hw
  sc_head(1178, 13)
  sc4(d + 1, 0, s + 1, 0)
  sc_box(x, y, w, h)
  sc3(x, y, 0)
endfn

; first the bytes from guest memory into the source buffer, then from there into the texture
fn sv_upload t:i64 ofs:i64 xy:i64 wh:i64 stride:i64 !hw
  w = wh >> 16
  h = wh & 0xffff
  px = gt_fmt(t) * 4
  if px == 0
    px = 4
  end
  if gt_fmt(t) == 1
    px = 1
  end
  o = svg(16 + t) + ofs
  sc_head(1101, 9)
  sc3(32 + t, 0, 0)
  sc_box(o, 0, stride * (h - 1) + w * px, 1)
  sc_head(1210, 12)
  sc4(32 + t, o, stride, 0)
  sc(t + 1)
  sc(0)
  sc_box(xy >> 16, xy & 0xffff, w, h)
endfn

fn sv_show !hw
  sc_head(1127, 5)
  sc(0)
  sc4(0, 0, gget(G_W), gget(G_H))
  svset(11, svg(11) + 1)
  sv_send(1)
endfn

; ---------------------------------------------------------------- start and stop
fn sv_begin io:i64 fifo:i64 -> i64 !hw
  svset(0, io)
  sv_out(0, SV_ID)
  if sv_in(0) != SV_ID
    ret 0
  end
  ; command buffers, guest-backed objects and DirectX 10 commands: the host offers them only with 3D acceleration on
  if (sv_in(17) & 0x19000000) != 0x19000000
    ret 0
  end
  sv_out(52, 95)
  if sv_in(52) == 0
    ret 0
  end
  ; the old command ring stays empty, but the device wants to see a valid one before it starts
  f = phys fifo 4096
  size = sv_in(19) & (0 - 4096)
  if size < 65536
    ret 0
  end
  f.u32[0] = 4096
  f.u32[1] = size
  f.u32[2] = 4096
  f.u32[3] = 4096
  fence
  sv_out(1, 1)
  sv_out(20, 1)
  ; allow command buffers on queue 0: a stream for the device itself, answered at once
  a = svg(1) + 81920
  c = phys a 16
  c.u32[0] = 1
  c.u32[1] = 1
  c.u32[2] = 0
  sv_give(2, a, 12, 0x3f, 0)
  if sv_answer(2) == 0
    ret 0
  end
  ret 1
endfn

fn sv_init -> i64 !hw
  for i 0 40
    svset(i, 0)
  end
  bdf = pci_find_id(0x040515ad, 0)
  if bdf < 0
    ret 0
  end
  if gget(G_W) == 0
    ret 0
  end
  pci_enable(bdf)
  sb = static SVC
  sa = addr sb
  base = (sa + 4095) & (0 - 4096)
  svset(1, base)
  z = phys base 262144
  for i 0 32768
    z.u64[i] = 0
  end
  io = pci_bar(bdf, 0)
  fifo = pci_bar(bdf, 2)
  if sv_begin(io, fifo) == 0
    ret 0
  end
  if svg(5) != 0
    sv_off()
    ret 0
  end
  ; the tables in which the device keeps its objects, a page each
  for i 0 6
    sc_head(1115, 6)
    sc(i)
    sc64((base >> 12) + 1 + i)
    sc3(4096, 0, 4)
  end
  for i 0 11
    ok = sv_mob(1 + i, base + (7 + i) * 4096, 4096)
  end
  ok = sv_mob(SVM_CTX, base + 73728, 8192)
  xb = static SVX
  xa = addr xb
  xa = (xa + 4095) & (0 - 4096)
  svset(7, xa)
  ok = sv_mob(SVM_BACK, xa, 16777216)
  hb = static SVH
  ha = addr hb
  hp = (ha + 4095) & (0 - 4096)
  svset(13, hp - ha)
  ok = sv_mob(SVM_SH, hp, 258048)
  qi = static GQI
  qa = addr qi
  svset(8, sv_mob(SVM_QUADS, qa, GQ_MAX * 64))
  ok = sv_mob(SVM_CB, base + SV_CONST, SV_SLOTS * 512)
  ok = sv_mob(SVM_CORN, base + SV_CORNER, 4096)
  ; textures: every one can be read, some are drawn to, one is what the screen shows
  for t 0 GT_N
    fl = 0x800020
    if gt_target(t) != 0
      fl = 0x1800060
    end
    if t == GT_OUT
      fl = 0x1810060
    end
    sv_surface(t + 1, fl, sv_fmt(t), gt_w(t), gt_h(t), SVM_BACK)
    m = gt_mem(t)
    if m != 0
      n = gt_bytes(t)
      svset(16 + t, sv_mob(32 + t, m, n))
      sv_bytes(32 + t, 0x100010, n + svg(16 + t), 32 + t)
    end
  end
  sv_bytes(SV_QUADS, 0x100010, GQ_MAX * 64 + svg(8), SVM_QUADS)
  sv_bytes(SV_CB, 0x400000, SV_SLOTS * 512, SVM_CB)
  sv_bytes(SV_CORN, 0x100010, 32, SVM_CORN)
  ; the corners of a quad, as a strip
  ca = base + SV_CORNER
  c = phys ca 32
  c.u32[2] = 1
  c.u32[5] = 1
  c.u32[6] = 1
  c.u32[7] = 1
  sc_head(1101, 9)
  sc3(SV_CORN, 0, 0)
  sc_box(0, 0, 32, 1)
  ; the drawing context and its tables
  sc_head(1143, 1)
  sc(0)
  sc_head(1145, 3)
  sc3(0, SVM_CTX, 0)
  for i 0 11
    sc_head(1207, 4)
    sc4(0, 1 + i, i, 0)
  end
  svset(12, 1)
  sv_send(0)
  if sv_wait() != 0
    if svg(5) == 0
      sv_objects()
      gq_set(1, 0)
      sv_send(1)
      if sv_wait() != 0
        if svg(5) == 0
          ; the screen
          sc_head(1124, 7)
          sc3(0, gget(G_W), gget(G_H))
          sc3(0, 0, 1)
          sc(0)
          sc_head(1126, 4)
          sc4(0, GT_OUT + 1, 0, 0)
          sv_send(0)
          if sv_wait() != 0
            if svg(5) == 0
              ret 1
            end
          end
        end
      end
    end
  end
  sv_off()
  ret 0
endfn

; back to the plain display; the device forgets what it was told
fn sv_off !hw
  sv_out(20, 0)
  sv_out(1, 0)
endfn

fn sv_drop cmd:i64 id:i64 !hw
  sc_head(cmd, 1)
  sc(id)
endfn

; the last frame back into FB, then give up every object so that a later start finds the card empty
; the frame as the card holds it, before its light and its pointer, into FB: 1 when it came
fn sv_read -> i64 !hw
  sc_head(1104, 1)
  sc(GT_SCENE + 1)
  sv_send(0)
  if sv_wait() == 0
    ret 0
  end
  xa = svg(7)
  n = gget(G_W) * gget(G_H) / 2
  f = static FB
  x = phys xa 8294400
  for i 0 n
    f.u64[i] = x.u64[i]
  end
  ret 1
endfn
fn sv_stop failed:i64 !hw
  if failed == 0
    ok = sv_read()
    sc_head(1125, 1)
    sc(0)
    sc_head(1144, 1)
    sc(0)
    for t 0 GT_N
      sv_drop(1098, t + 1)
      if gt_mem(t) != 0
        sv_drop(1098, 32 + t)
        sv_drop(1094, 32 + t)
      end
    end
    for i 60 63
      sv_drop(1098, i)
      sv_drop(1094, i)
    end
    for i 1 12
      sv_drop(1094, i)
    end
    for i SVM_CTX 23
      sv_drop(1094, i)
    end
    sv_send(0)
    ok = sv_wait()
  end
  sv_off()
endfn
