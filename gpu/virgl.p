; gpu/virgl.p: driver for virtio-gpu with 3D ("virgl"): QEMU -device virtio-vga-gl, GNOME Boxes and virt-manager with 3D on.
; The guest writes a stream of state and draw commands; the host replays it on its own graphics card through OpenGL.
; virtio 1.0 over PCI, control queue only, polled. Commands are described in the virtio specification (GPU device) and in
; virglrenderer's virgl_protocol.h. Compact P-Type (lowered by `p op`).
static VGS 512
static VGQ 16384
static VGR 24576
static VGC 1048576
static VGP 262144
; VGS cells: 0 common registers, 1 notify register of queue 0, 2 queue size, 3 available index, 4 used index seen, 5 bytes used in VGC,
; 6 words in VGP, 7 errors answered, 8 ring base, 9 first error (type << 32 | answer), 10 device registers, 11 shader bound,
; 12 texture drawn to, 13 commands sent
const VG_RESP 24
; object handles on the host: views 100+t, surfaces 200+t, shaders 300+i
const VGH_NEAR 400
const VGH_LIN 401
const VGH_OVER 410
const VGH_COPY 411
const VGH_DSA 412
const VGH_RAST 413
const VGH_VE 414
const VG_CORNER 40
const VG_QUADS 41

fn vgg k:i64 -> i64
  s = static VGS
  ret s.u64[k]
endfn
fn vgset k:i64 v:i64
  s = static VGS
  s.u64[k] = v
endfn

; one register window of the device: PCI capability of type ty; returns its address, or 0
fn vg_cap bdf:i64 ty:i64 -> i64 !hw
  p = pci_r32(bdf, 0x34) & 0xfc
  n = 0
  while p != 0
    n = n + 1
    if n > 40
      ret 0
    end
    v = pci_r32(bdf, p)
    if (v & 0xff) == 9
      if (v >> 24) == ty
        bar = pci_r32(bdf, p + 4) & 0xff
        ofs = pci_r32(bdf, p + 8)
        a = pci_bar(bdf, bar) + ofs
        if ty == 2
          vgset(14, pci_r32(bdf, p + 16))
        end
        ; the identity map reaches 4 GiB and all RAM; map the page when the firmware put the device higher
        if a >= 0x100000000
          pg = a & (0 - 4096)
          vm_map(pg, pg, 0x13)
        end
        ret a
      end
    end
    p = (v >> 8) & 0xfc
  end
  ret 0
endfn

; ---------------------------------------------------------------- the queue
; room for a command of n bytes, header filled in; returns its byte offset in VGC
fn vg_new ty:i64 n:i64 -> i64 !hw
  size = (n + 63) & (0 - 64)
  if vgg(5) + size > 1048576
    ok = vg_wait()
  end
  if vgg(3) - vgg(4) >= vgg(2) / 2 - 1
    ok = vg_wait()
  end
  a = vgg(5)
  vgset(5, a + size)
  c = static VGC
  k = a / 4
  words = (n + 3) / 4
  for i 0 words
    c.u32[k + i] = 0
  end
  c.u32[k] = ty
  c.u32[k + 4] = 1
  ret a
endfn

fn vg_w a:i64 i:i64 v:i64
  c = static VGC
  c.u32[a / 4 + i] = v
endfn

; hand the command at a (n bytes) to the device
fn vg_send a:i64 n:i64 !hw
  c = static VGC
  r = static VGR
  q = vgg(8)
  sz = vgg(2)
  d = phys q 8192
  i = vgg(3)
  s = i & (sz / 2 - 1)
  k = s * 2
  ca = addr c
  ra = addr r
  d.u64[k * 2] = ca + a
  d.u32[k * 4 + 2] = n
  d.u16[k * 8 + 6] = 1
  d.u16[k * 8 + 7] = k + 1
  d.u64[k * 2 + 2] = ra + s * VG_RESP
  d.u32[k * 4 + 6] = VG_RESP
  d.u16[k * 8 + 14] = 2
  d.u16[k * 8 + 15] = 0
  r.u32[s * 6] = c.u32[a / 4]
  r.u32[s * 6 + 1] = 0
  av = sz * 8
  d.u16[av + 2 + (i & (sz - 1))] = k
  fence
  d.u16[av + 1] = i + 1
  fence
  vgset(3, i + 1)
  vgset(13, vgg(13) + 1)
  ad = vgg(1)
  nt = phys ad 4
  nt.u16[0] = 0
endfn

; the used ring starts at the second page
fn vg_used -> i64 !hw
  ad = vgg(8)
  d = phys ad 8192
  ret d.u16[2049]
endfn

; until the device has answered everything; looks at the answers. 0 when it is silent for 10 seconds
fn vg_wait -> i64 !hw
  t0 = kst_get(0) + kst_get(2)
  loop
    fence
    if vg_used() == (vgg(3) & 0xffff)
      break
    end
    if kst_get(0) + kst_get(2) - t0 > 1000
      ret 0
    end
    pause
  end
  r = static VGR
  sz = vgg(2)
  a = vgg(4)
  b = vgg(3)
  for i a b
    s = i & (sz / 2 - 1)
    t = r.u32[s * 6]
    if t >= 0x1200
      vgset(7, vgg(7) + 1)
      if vgg(9) == 0
        vgset(9, (i << 32) | t)
      end
    end
  end
  vgset(4, b)
  vgset(5, 0)
  ret 1
endfn

; ---------------------------------------------------------------- resources
; target 0 buffer, 2 texture; bind as in virgl_hw.h
fn vg_create id:i64 fmt:i64 bind:i64 w:i64 h:i64 !hw
  a = vg_new(0x204, 72)
  vg_w(a, 6, id)
  tg = 2
  if fmt == 0
    tg = 0
    fmt = 64
  end
  vg_w(a, 7, tg)
  vg_w(a, 8, fmt)
  vg_w(a, 9, bind)
  vg_w(a, 10, w)
  vg_w(a, 11, h)
  vg_w(a, 12, 1)
  vg_w(a, 13, 1)
  ; flags stay 0: row 0 is the top row in memory and on the card, and the host turns the picture for its window
  vg_send(a, 72)
  a = vg_new(0x202, 32)
  vg_w(a, 6, id)
  vg_send(a, 32)
endfn

; the guest memory behind a resource
fn vg_back id:i64 mem:i64 n:i64 !hw
  a = vg_new(0x106, 48)
  vg_w(a, 6, id)
  vg_w(a, 7, 1)
  vg_w(a, 8, mem)
  vg_w(a, 9, mem >> 32)
  vg_w(a, 10, n)
  vg_send(a, 48)
endfn

; dir 0x205 to the host, 0x206 from it
fn vg_move dir:i64 id:i64 ofs:i64 xy:i64 wh:i64 stride:i64 !hw
  a = vg_new(dir, 72)
  vg_w(a, 6, xy >> 16)
  vg_w(a, 7, xy & 0xffff)
  if id == VG_QUADS + 1
    vg_w(a, 6, 0)
    vg_w(a, 7, 0)
    vg_w(a, 9, wh)
    vg_w(a, 10, 1)
  else
    vg_w(a, 9, wh >> 16)
    vg_w(a, 10, wh & 0xffff)
  end
  vg_w(a, 11, 1)
  vg_w(a, 12, ofs)
  vg_w(a, 13, ofs >> 32)
  vg_w(a, 14, id)
  vg_w(a, 16, stride)
  vg_send(a, 72)
endfn

fn vg_upload t:i64 ofs:i64 xy:i64 wh:i64 stride:i64 !hw
  vg_move(0x205, t + 1, ofs, xy, wh, stride)
endfn

fn vg_fmt t:i64 -> i64
  f = gt_fmt(t)
  if f == 1
    ret 64
  end
  if f == 2
    ret 29
  end
  ret 1
endfn

; ---------------------------------------------------------------- the 3D command stream
fn vc v:i64
  p = static VGP
  n = vgg(6)
  p.u32[n] = v
  vgset(6, n + 1)
endfn
fn vc_head cmd:i64 obj:i64 n:i64
  vc(cmd | (obj << 8) | (n << 16))
endfn
fn vc4 a:i64 b:i64 c:i64 d:i64
  vc(a)
  vc(b)
  vc(c)
  vc(d)
endfn

; send the stream collected so far
fn vg_submit !hw
  n = vgg(6)
  if n == 0
    ret
  end
  a = vg_new(0x207, 32 + n * 4)
  vg_w(a, 6, n * 4)
  c = static VGC
  p = static VGP
  k = a / 4 + 8
  for i 0 n
    c.u32[k + i] = p.u32[i]
  end
  vg_send(a, 32 + n * 4)
  vgset(6, 0)
endfn

fn vg_shader i:i64 !hw
  b = static VGP
  n = gs_n(0, i)
  w = (n + 3) / 4
  ty = 1
  if i == SH_VS
    ty = 0
  end
  vc_head(1, 4, w + 5)
  vc4(300 + i, ty, n, 16384)
  vc(0)
  at = vgg(6)
  ; the text is written as 64-bit words: into a scratch buffer, then behind the header
  z = static SNAP
  gs_put(0, i, z)
  for k 0 w
    b.u32[at + k] = z.u32[k]
  end
  vgset(6, at + w)
  vg_submit()
endfn

fn vg_sampler h:i64 wrap:i64 lin:i64
  vc_head(1, 7, 9)
  ; clamp to edge is 2, repeat 0; min and mag filter; no mip levels (2)
  vc(h)
  vc(wrap | (2 << 3) | (2 << 6) | (lin << 9) | (2 << 11) | (lin << 13))
  for i 0 7
    vc(0)
  end
endfn

fn vg_blend h:i64 s2:i64
  vc_head(1, 1, 11)
  vc(h)
  vc(0)
  vc(0)
  for i 0 8
    vc(s2)
  end
endfn

fn vg_objects !hw
  for i 0 SH_N
    vg_shader(i)
  end
  for t 0 GT_N
    vc_head(1, 6, 6)
    vc4(100 + t, t + 1, vg_fmt(t), 0)
    vc(0)
    ; swizzle red green blue alpha
    vc(0 | (1 << 3) | (2 << 6) | (3 << 9))
    if gt_target(t) != 0
      vc_head(1, 8, 5)
      vc4(200 + t, t + 1, vg_fmt(t), 0)
      vc(0)
    end
  end
  vg_sampler(VGH_NEAR, 2, 0)
  vg_sampler(VGH_LIN, 2, 1)
  ; source as it is, over what is there by 1 - source alpha
  vg_blend(VGH_OVER, 1 | (1 << 4) | (0x13 << 9) | (1 << 17) | (0x13 << 22) | (15 << 27))
  vg_blend(VGH_COPY, 15 << 27)
  vc_head(1, 3, 5)
  vc4(VGH_DSA, 0, 0, 0)
  vc(0)
  vc_head(1, 2, 9)
  ; half pixel centres, bottom edge rule left alone, no culling
  vc4(VGH_RAST, (1 << 1) | (1 << 29), 0x3f800000, 0)
  vc4(0, 0x3f800000, 0, 0)
  vc(0)
  vc_head(1, 5, 21)
  vc(VGH_VE)
  vc4(0, 0, 0, 198)
  for i 0 4
    vc4(i * 16, 1, 1, 200)
  end
  vc_head(2, 1, 1)
  vc(VGH_COPY)
  vc_head(2, 3, 1)
  vc(VGH_DSA)
  vc_head(2, 2, 1)
  vc(VGH_RAST)
  vc_head(2, 5, 1)
  vc(VGH_VE)
  vc_head(31, 0, 2)
  vc(300 + SH_VS)
  vc(0)
  vg_submit()
endfn

; ---------------------------------------------------------------- what gpu/exec.p calls
fn vg_target t:i64 !hw
  w = gt_w(t)
  h = gt_h(t)
  vc_head(5, 0, 3)
  vc(1)
  vc(0)
  vc(200 + t)
  vc_head(4, 0, 7)
  vc(0)
  vc(fl32(w, 1))
  vc(fl32(h, 1))
  vc(0x3f000000)
  vc(fl32(w, 1))
  vc(fl32(h, 1))
  vc(0x3f000000)
  ; vertex constants: pixels to the clip square, row 0 at -1
  vc_head(12, 0, 6)
  vc(0)
  vc(0)
  vc4(fl32((2 << 36) / w, 36), fl32((2 << 36) / h, 36), 0xbf800000, 0xbf800000)
endfn

fn vg_state slot:i64 t:i64 -> i64
  if t == GT_QA
    ret VGH_LIN
  end
  if t == GT_LAVA
    ret VGH_LIN
  end
  if t == GT_GLASS
    ret VGH_LIN
  end
  ; the lens and the ripples read between pixels, everything else reads whole ones
  if t == GT_COPY
    ret VGH_LIN
  end
  if t == GT_PAINT
    if slot == 1
      ret VGH_LIN
    end
  end
  if t >= GT_W0
    if t <= GT_W1
      ret VGH_LIN
    end
  end
  ret VGH_NEAR
endfn

fn vg_use sh:i64 blend:i64 !hw
  a = static GXA
  n = 2
  if a.u64[1] < 0
    n = 1
  end
  if sh == SH_QUAD
    n = 6
    a.u64[2] = GT_SNAP
    a.u64[3] = GT_PAINT
    a.u64[4] = GT_PIC
    a.u64[5] = GT_THUMB
  end
  vc_head(31, 0, 2)
  vc(300 + sh)
  vc(1)
  vc_head(10, 0, n + 2)
  vc(1)
  vc(0)
  for i 0 n
    vc(100 + a.u64[i])
  end
  vc_head(18, 0, n + 2)
  vc(1)
  vc(0)
  for i 0 n
    vc(vg_state(i, a.u64[i]))
  end
  vc_head(2, 1, 1)
  h = VGH_COPY
  if blend != 0
    h = VGH_OVER
  end
  vc(h)
endfn

fn vg_const n:i64 !hw
  p = static GPC
  vc_head(12, 0, 2 + n * 4)
  vc(1)
  vc(0)
  words = n * 4
  for i 0 words
    vc(p.u32[i])
  end
endfn

; quads first..first+n: four corners each, one instance per quad
fn vg_draw first:i64 n:i64 !hw
  if n <= 0
    ret
  end
  vc_head(6, 0, 6)
  vc(8)
  vc(0)
  vc(VG_CORNER + 1)
  vc(64)
  vc(first * 64)
  vc(VG_QUADS + 1)
  vc_head(8, 0, 12)
  ; start, count, triangle strip, not indexed, instances
  vc4(0, 4, 5, 0)
  vc4(n, 0, 0, 0)
  vc4(0, 0, 3, 0)
endfn

fn vg_copy d:i64 s:i64 x:i64 y:i64 w:i64 h:i64 !hw
  vc_head(17, 0, 13)
  vc4(d + 1, 0, x, y)
  vc4(0, s + 1, 0, x)
  vc4(y, 0, w, h)
  vc(1)
endfn

fn vg_show !hw
  vg_move(0x205, VG_QUADS + 1, 0, 0, gq_get(1) * 64, 0)
  vg_submit()
  a = vg_new(0x104, 48)
  vg_w(a, 8, gget(G_W))
  vg_w(a, 9, gget(G_H))
  vg_w(a, 10, GT_OUT + 1)
  vg_send(a, 48)
endfn

fn vg_scanout id:i64 !hw
  a = vg_new(0x103, 48)
  vg_w(a, 8, gget(G_W))
  vg_w(a, 9, gget(G_H))
  vg_w(a, 11, id)
  vg_send(a, 48)
endfn

; ---------------------------------------------------------------- start and stop
fn vg_status v:i64 !hw
  ad = vgg(0)
  c = phys ad 64
  c.u8[20] = v
endfn

fn vg_init -> i64 !hw
  for i 0 15
    vgset(i, 0)
  end
  if pci_count() == 0
    pci_scan()
  end
  bdf = pci_find_id(0x10501af4, 0)
  if bdf < 0
    ret 0
  end
  pci_enable(bdf)
  vgset(0, vg_cap(bdf, 1))
  nt = vg_cap(bdf, 2)
  vgset(10, vg_cap(bdf, 4))
  if vgg(0) == 0
    ret 0
  end
  if nt == 0
    ret 0
  end
  ad = vgg(0)
  c = phys ad 64
  ; reset, then say hello. A card nobody has used is left as it is: QEMU can lock up for good when it is reset while its window
  ; redraws the VGA picture (its main thread waits for this processor, which waits in the reset for the main thread)
  if c.u8[20] != 0
    c.u8[20] = 0
    while c.u8[20] != 0
      pause
    end
  end
  c.u8[20] = 1
  c.u8[20] = 3
  c.u32[0] = 0
  if (c.u32[1] & 1) == 0
    ; a virtio-gpu without 3D on the host
    c.u8[20] = 0
    ret 0
  end
  c.u32[2] = 0
  c.u32[3] = 1
  c.u32[2] = 1
  c.u32[3] = 1
  c.u8[20] = 11
  if (c.u8[20] & 8) == 0
    c.u8[20] = 0
    ret 0
  end
  c.u16[11] = 0
  n = c.u16[12]
  if n > 128
    n = 128
    c.u16[12] = n
  end
  vgset(2, n)
  qb = static VGQ
  qa = addr qb
  q = (qa + 4095) & (0 - 4096)
  vgset(8, q)
  z = phys q 8192
  for i 0 1024
    z.u64[i] = 0
  end
  c.u32[8] = q
  c.u32[9] = q >> 32
  c.u32[10] = q + n * 16
  c.u32[11] = (q + n * 16) >> 32
  c.u32[12] = q + 4096
  c.u32[13] = (q + 4096) >> 32
  c.u16[14] = 1
  vgset(1, nt + c.u16[15] * vgg(14))
  c.u8[20] = 15
  ; a context, the textures, the quads
  a = vg_new(0x200, 96)
  vg_w(a, 6, 4)
  vg_w(a, 8, 0x534f654e)
  vg_send(a, 96)
  for t 0 GT_N
    bind = 8
    if gt_target(t) != 0
      bind = 10
    end
    if t == GT_OUT
      bind = 10 | (1 << 18)
    end
    vg_create(t + 1, vg_fmt(t), bind, gt_w(t), gt_h(t))
    m = gt_mem(t)
    if m != 0
      vg_back(t + 1, m, gt_bytes(t))
    end
  end
  vg_create(VG_CORNER + 1, 0, 16, 32, 1)
  vg_create(VG_QUADS + 1, 0, 16, GQ_MAX * 64, 1)
  qi = static GQI
  qia = addr qi
  vg_back(VG_QUADS + 1, qia, GQ_MAX * 64)
  ; the corners of a quad, as a strip
  vc_head(9, 0, 19)
  vc4(VG_CORNER + 1, 0, 0, 0)
  vc4(0, 0, 0, 0)
  vc4(32, 1, 1, 0)
  vc4(0, 1, 0, 0)
  vc(1)
  vc(1)
  vc(1)
  vg_objects()
  if vg_wait() == 0
    vg_status(0)
    ret 0
  end
  if vgg(7) != 0
    vg_status(0)
    ret 0
  end
  vg_scanout(GT_OUT + 1)
  ret 1
endfn

; the last frame back into FB, then reset: the display falls back to the VGA frame buffer
fn vg_stop failed:i64 !hw
  if failed == 0
    vg_move(0x206, GT_SCENE + 1, 0, 0, (gget(G_W) << 16) | gget(G_H), gget(G_W) * 4)
    ok = vg_wait()
  end
  vg_status(0)
endfn
