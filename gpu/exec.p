; gpu/exec.p: turns the list of gpu/draw.p into passes on the graphics processor, and starts and stops the GPU.
; The driver behind the gb_ functions is chosen once by gpu_start: 1 virtio-gpu 3D (gpu/virgl.p), 2 VMware SVGA3D (gpu/svga.p),
; 3 the graphics inside an Intel processor (gpu/intel.p).
; Compact P-Type (lowered by `p op`).
static GXA 64
static GPC 512
static GXS 256
; GXS cells: 0 textures ready, 1 which water texture is current (GT_W0 or GT_W1), 2 frames shown, 3 the clock at the last look at
; the glass, 4 free, 5 rounds of light worked out for the glass, 6 the driver failed
const QTW 512
const QTH 320

fn gx k:i64 -> i64
  s = static GXS
  ret s.u64[k]
endfn
fn gx_set k:i64 v:i64
  s = static GXS
  s.u64[k] = v
endfn

; the bits of the 32-bit float n / 2^sh
fn fl32 n:i64 sh:i64 -> i64
  if n == 0
    ret 0
  end
  sg = 0
  if n < 0
    sg = 0x80000000
    n = 0 - n
  end
  e = 150 - sh
  while n >= 0x1000000
    n = n >> 1
    e = e + 1
  end
  while n < 0x800000
    n = n << 1
    e = e - 1
  end
  ret sg | (e << 23) | (n & 0x7fffff)
endfn

; pixel shader constant c, component k = n / 2^sh
fn gpc c:i64 k:i64 n:i64 sh:i64
  p = static GPC
  p.u32[c * 4 + k] = fl32(n, sh)
endfn
; ... = a / b
fn gpc_div c:i64 k:i64 a:i64 b:i64
  gpc(c, k, (a << 36) / b, 36)
endfn

fn gt_w t:i64 -> i64
  if t == GT_THUMB
    ret 1080
  end
  if t <= GT_OUT
    ret gget(G_W)
  end
  if t <= GT_QB
    ret QTW
  end
  if t == GT_PAINT
    ret 1920
  end
  if t <= GT_W1
    ret 241
  end
  if t <= GT_IMAGE
    ret 2048
  end
  if t == GT_PIC
    ret PIX_W
  end
  if t == GT_GUESS
    ret 768
  end
  if t <= GT_FL1
    ret 512
  end
  if t == GT_FLOW
    ret 2048
  end
  ret gget(G_W)
endfn
fn gt_h t:i64 -> i64
  if t == GT_THUMB
    ret 1376
  end
  if t <= GT_OUT
    ret gget(G_H)
  end
  if t <= GT_QB
    ret QTH
  end
  if t == GT_PAINT
    ret 1080
  end
  if t <= GT_W1
    ret 271
  end
  if t <= GT_IMAGE
    ret 2048
  end
  if t == GT_PIC
    ret PIX_H
  end
  if t == GT_GUESS
    ret 36
  end
  if t <= GT_FL1
    ret 64
  end
  if t == GT_FLOW
    ret 256
  end
  ret gget(G_H)
endfn
; 0 blue green red alpha bytes, 1 one byte, 2 two 32-bit floats, 3 four 16-bit floats
fn gt_fmt t:i64 -> i64
  if t == GT_GLYPH
    ret 1
  end
  if t == GT_GUESS
    ret 1
  end
  if t == GT_STRIP
    ret 0
  end
  if t >= GT_FLOW
    ret 3
  end
  if t >= GT_W0
    if t <= GT_W1
      ret 2
    end
  end
  ret 0
endfn
; the memory a texture is sent from: address and bytes, 0 when it only lives on the GPU
fn gt_mem t:i64 -> i64 !hw
  a = 0
  if t == GT_OLD
    b = static XOLD
    a = addr b
  end
  if t == GT_SCENE
    b = static FB
    a = addr b
  end
  if t >= GT_W0
    if t <= GT_W1
      b = static SNAP
      a = addr b
    end
  end
  if t == GT_GUESS
    b = static ASSETS
    a = addr b
  end
  if t == GT_STRIP
    b = static LVD
    a = addr b
  end
  if t == GT_FL0
    b = static FLV
    a = addr b
  end
  if t == GT_FL1
    b = static FLV
    a = addr b
  end
  if t == GT_PAINT
    b = static THW
    a = addr b
  end
  if t == GT_GLYPH
    b = static ASSETS
    a = addr b
  end
  if t == GT_IMAGE
    b = static ASSETS
    a = addr b
  end
  if t == GT_PIC
    a = pic_phys()
  end
  if t == GT_THUMB
    b = static THB
    a = addr b
  end
  ret a
endfn
fn gt_bytes t:i64 -> i64
  if t == GT_STRIP
    ret 8294400
  end
  k = 0
  if t >= GT_GLYPH
    if t <= GT_IMAGE
      k = 1
    end
  end
  if t == GT_GUESS
    k = 1
  end
  if k != 0
    b = static ASSETS
    n = len b
    ret n
  end
  if t >= GT_FL0
    if t <= GT_FL1
      ret 262144
    end
  end
  n = gt_w(t) * gt_h(t) * 4
  if gt_fmt(t) == 2
    n = n * 2
  end
  ret n
endfn
; 1 when the texture is drawn to
fn gt_target t:i64 -> i64
  if t == GT_STRIP
    ret 0
  end
  if t <= GT_QB
    ret 1
  end
  if t >= GT_W0
    if t <= GT_W1
      ret 1
    end
  end
  if t >= GT_FLOW
    ret 1
  end
  ret 0
endfn

; ---------------------------------------------------------------- the driver, one of three
fn gb_kind -> i64
  ret gq_get(24)
endfn
; draw into texture t from now on
fn gb_target t:i64 !hw
  gb_targets(t, 1)
endfn
; ... into n textures of one size at once: t, t + 1 ...
fn gb_targets t:i64 n:i64 !hw
  if gb_kind() == 1
    vg_target(t, n)
  end
  if gb_kind() == 2
    sv_target(t, n)
  end
  if gb_kind() == 3
    i9_target(t)
  end
  if gb_kind() == 4
    am_target(t)
  end
endfn
; how many textures shader sh reads; those behind the second are always the same
fn gx_reads sh:i64 -> i64
  a = static GXA
  if sh == SH_QUAD
    a.u64[2] = GT_SNAP
    a.u64[3] = GT_PAINT
    a.u64[4] = GT_PIC
    a.u64[5] = GT_THUMB
    ret 6
  end
  if sh == SH_LAMP
    for i 0 4
      a.u64[2 + i] = GT_WAY + i
    end
    a.u64[6] = GT_FLOW
    ret 7
  end
  if a.u64[1] < 0
    ret 1
  end
  ret 2
endfn
; the shader and the first two textures it reads (-1 for no second); blend: 1 lays the result over what is there
fn gb_use sh:i64 t0:i64 t1:i64 blend:i64 !hw
  a = static GXA
  a.u64[0] = t0
  a.u64[1] = t1
  if gb_kind() == 1
    vg_use(sh, blend)
  end
  if gb_kind() == 2
    sv_use(sh, blend)
  end
  if gb_kind() == 3
    i9_use(sh, blend)
  end
  if gb_kind() == 4
    am_use(sh, blend)
  end
endfn
; send the first n constants
fn gb_const n:i64 !hw
  if gb_kind() == 1
    vg_const(n)
  end
  if gb_kind() == 2
    sv_const(n)
  end
  if gb_kind() == 3
    i9_const(n)
  end
  if gb_kind() == 4
    am_const(n)
  end
endfn
fn gb_draw first:i64 n:i64 !hw
  if gb_kind() == 1
    vg_draw(first, n)
  end
  if gb_kind() == 2
    sv_draw(first, n)
  end
  if gb_kind() == 3
    i9_draw(first, n)
  end
  if gb_kind() == 4
    am_draw(first, n)
  end
endfn
; copy the rectangle x y w h from texture s to the same place in d
fn gb_copy d:i64 s:i64 x:i64 y:i64 w:i64 h:i64 !hw
  W = gget(G_W)
  H = gget(G_H)
  x1 = clamp(x + w, 0, W)
  y1 = clamp(y + h, 0, H)
  x = clamp(x, 0, W)
  y = clamp(y, 0, H)
  if x1 > x
    if y1 > y
      if gb_kind() == 1
        vg_copy(d, s, x, y, x1 - x, y1 - y)
      end
      if gb_kind() == 2
        sv_copy(d, s, x, y, x1 - x, y1 - y)
      end
      if gb_kind() == 3
        i9_copy(d, s, x, y, x1 - x, y1 - y)
      end
      if gb_kind() == 4
        am_copy(d, s, x, y, x1 - x, y1 - y)
      end
    end
  end
endfn
; bytes ofs.. of the texture's memory, stride bytes a row, into x y w h
fn gb_upload t:i64 ofs:i64 xy:i64 wh:i64 stride:i64 !hw
  if gb_kind() == 1
    vg_upload(t, ofs, xy, wh, stride)
  end
  if gb_kind() == 2
    sv_upload(t, ofs, xy, wh, stride)
  end
  if gb_kind() == 3
    i9_upload(t, ofs, xy, wh, stride)
  end
  if gb_kind() == 4
    am_upload(t, ofs, xy, wh, stride)
  end
endfn
; wait until the GPU has read everything it was given; 0 when it does not answer
fn gb_wait -> i64 !hw
  r = 0
  if gb_kind() == 1
    r = vg_wait()
  end
  if gb_kind() == 2
    r = sv_wait()
  end
  if gb_kind() == 3
    r = i9_wait()
  end
  if gb_kind() == 4
    r = am_wait()
  end
  ret r
endfn
fn gb_show !hw
  if gb_kind() == 1
    vg_show()
  end
  if gb_kind() == 2
    sv_show()
  end
  if gb_kind() == 3
    i9_show()
  end
  if gb_kind() == 4
    am_show()
  end
endfn

; ---------------------------------------------------------------- passes
; a quad for a pass of its own: covers w x h, second rectangle in r
fn gx_quad w:i64 h:i64 -> i64
  k = gq_quad(0, 0, w, h, 0)
  gq_set(4, gq_get(1))
  ret k
endfn

fn gx_scene !hw
  gb_target(GT_SCENE)
endfn

; the quad shader reads six textures: the other four are fixed
fn gx_draw first:i64 n:i64 !hw
  gpc_div(1, 0, 1, gget(G_W))
  gpc_div(1, 1, 1, gget(G_H))
  gpc(1, 2, PIX_W, 0)
  gpc(1, 3, PIX_H, 0)
  gb_use(SH_QUAD, GT_GLYPH, GT_IMAGE, 1)
  gb_const(2)
  gb_draw(first, n)
endfn

fn gx_small q:i64 sh:i64 from:i64 to:i64 !hw
  gb_target(to)
  gb_use(sh, from, 0 - 1, 0)
  gb_draw(q, 1)
endfn

; glass: copy the frame around the panel, make it small and blur it twice, then draw the slab
fn gx_glass i:i64 !hw
  q = static GQI
  k = i * 16
  x = (q.u32[k] ^ 0x80000000) - 0x80000000
  y = (q.u32[k + 1] ^ 0x80000000) - 0x80000000
  w = q.u32[k + 2]
  h = q.u32[k + 3]
  W = gget(G_W)
  H = gget(G_H)
  sw = imin((w + 48) / 4 + 2, QTW)
  sh = imin((h + 48) / 4 + 2, QTH)
  gb_copy(GT_COPY, GT_SCENE, x - 32, y - 32, w + 64, h + 64)
  a = gx_quad(sw, sh)
  gq_put(a + 8, x - 24)
  gq_put(a + 9, y - 24)
  gq_put(a + 10, W)
  gq_put(a + 11, H)
  b = gx_quad(sw, sh)
  gq_put(b + 10, sw)
  gq_put(b + 11, sh)
  gpc_div(1, 0, 1, QTW)
  gpc_div(1, 1, 1, QTH)
  gpc_div(1, 2, 1, W)
  gpc_div(1, 3, 1, H)
  gb_target(GT_QA)
  gb_use(SH_DOWN, GT_COPY, 0 - 1, 0)
  gb_const(2)
  gb_draw(a / 16, 1)
  gx_small(b / 16, SH_BLURH, GT_QA, GT_QB)
  gx_small(b / 16, SH_BLURV, GT_QB, GT_QA)
  gx_small(b / 16, SH_BLURH, GT_QA, GT_QB)
  gx_small(b / 16, SH_BLURR, GT_QB, GT_QA)
  gx_scene()
  gb_use(SH_GLASS, GT_COPY, GT_QA, 1)
  gb_draw(i, 1)
endfn

; run the water: the steps the clock asks for, each with up to four waiting drops
fn gx_waves !hw
  n = gq_get(13)
  gq_set(13, 0)
  if n > 6
    n = 6
  end
  s = static LQS
  damp = 32
  if s.u64[7] != 0
    damp = 12
  end
  d = static GQD
  at = 0
  for i 0 n
    gpc_div(2, 0, damp - 1, damp)
    for k 0 4
      gpc(8 + k, 0, 0, 0)
      gpc(8 + k, 1, 0, 0)
      gpc(8 + k, 2, 0, 0)
      gpc(8 + k, 3, 0, 0)
      if at < gq_get(14)
        gpc(8 + k, 0, d.u64[at * 3], 0)
        gpc(8 + k, 1, d.u64[at * 3 + 1], 0)
        gpc(8 + k, 2, d.u64[at * 3 + 2], 0)
        at = at + 1
      end
    end
    c = gx(1)
    o = GT_W0 + GT_W1 - c
    q = gx_quad(241, 271)
    gb_target(o)
    gb_use(SH_WAVE, c, 0 - 1, 0)
    gb_const(12)
    gb_draw(q / 16, 1)
    gx_set(1, o)
  end
  ; keep the drops that found no step
  m = gq_get(14)
  for i at m
    for j 0 3
      d.u64[(i - at) * 3 + j] = d.u64[i * 3 + j]
    end
  end
  gq_set(14, m - at)
endfn

; the glass of the lamp, at the screen's own fineness. It stands still, so each ray of light is followed once and the result is
; kept: 16 rounds, each through another place in the pixels. The first round is done at once; the others follow a band of an
; eighth of the screen a frame, so that the desktop starts at full speed and the glass gets its last smoothness in two seconds
const GX_ROUNDS 16
const GX_BANDS 8
fn gx_trace i:i64 !hw
  n = gx(5)
  f = static FLC
  d = f.u64[6] - gx(3)
  gx_set(3, f.u64[6])
  top = GX_ROUNDS
  if d > 60
    ; a slow card: a quarter of the rounds has to do
    top = GX_ROUNDS / 4
  end
  if n >= top * GX_BANDS
    ret
  end
  q = static GQI
  H = gget(G_H)
  r = n / GX_BANDS
  a = n % GX_BANDS
  b = a + 1
  if r == 0
    b = GX_BANDS
  end
  ; the middle of the pixel first; the ways of the lava are kept from there
  ; the places of the others are spread evenly, however many there will be
  gpc(2, 0, (r * 193 + 128) & 255, 8)
  gpc(2, 1, (r * 146 + 128) & 255, 8)
  gpc_div(2, 2, 1, r + 1)
  gpc(2, 3, 0, 0)
  if r == 0
    gb_targets(GT_LIGHT, 6)
    gb_use(SH_TRACE, GT_GUESS, 0 - 1, 0)
  else
    gb_targets(GT_LIGHT, 2)
    gb_use(SH_TRACE, GT_GUESS, 0 - 1, 1)
  end
  gb_const(3)
  for k a b
    y = H * k / GX_BANDS
    z = gq_quad(0, y, gget(G_W), H * (k + 1) / GX_BANDS - y, 0)
    gq_put(z + 14, q.u32[i * 16 + 14])
    gq_put(z + 15, q.u32[i * 16 + 15])
    gb_draw(z / 16, 1)
  end
  gq_set(4, gq_get(1))
  gx_set(5, n + b - a)
endfn

fn gx_lamp i:i64 !hw
  ; The strip is lit by the processor (shell/lava.p): path traced glass and the soda's real surface are worked out there, and the
  ; card shows that picture. The size of a pixel for the shader; nothing sways, the glass stands still
  gpc_div(1, 2, 1, gget(G_W))
  gpc_div(1, 3, 1, gget(G_H))
  gx_scene()
  for k 0 4
    gpc(2, k, 0, 0)
  end
  gb_use(SH_SWAY, GT_STRIP, 0 - 1, 0)
  gb_const(3)
  gb_draw(i, 1)
endfn

; the pointer (shell/cursor.p)
fn gx_cursor !hw
  m = static MST
  if m.u64[M_ON] == 0
    ret
  end
  ; a game that fills the screen draws its own pointer when it wants one
  if gf_win() != 0
    ret
  end
  a = gq_get(1)
  ht = cur_hot()
  gq_image(cur_pic(), m.u64[M_X] - (ht >> 16), m.u64[M_Y] - (ht & 65535), (I_CUR_W << 16) | I_CUR_W, 256)
  gx_draw(a, gq_get(1) - a)
endfn

; The list of quads (GQI) and what goes into textures is read by the GPU from NeOS's memory some time after gpu_frame has returned.
; Called before the next frame is noted, so that the frame still on its way is not drawn with parts of the next one (it flickered).
; A GPU that does not answer is noticed by gpu_frame
fn gpu_idle !hw
  ok = gb_wait()
endfn

; the noted frame, on the GPU and then on the screen. 0 when the GPU stopped answering.
; Draws only collect in the driver's command buffer; gb_show sends all quads first, then the commands
fn gpu_frame -> i64 !hw
  if gb_wait() == 0
    ret 0
  end
  ; the pointer's picture has to be on the card before the uploads below go out
  z = gq_find(GT_IMAGE, cur_pic(), I_CUR_W, I_CUR_W)
  u = static GQU
  n = gq_get(3)
  for i 0 n
    k = i * 5
    gb_upload(u.u64[k], u.u64[k + 1], u.u64[k + 2], u.u64[k + 3], u.u64[k + 4])
  end
  if gq_get(12) != 0
    gb_copy(GT_OLD, GT_SCENE, 0, 0, 1920, 1080)
  end
  gx_waves()
  gx_scene()
  c = static GQC
  m = gq_get(2)
  for i 0 m
    k = i * 8
    t = c.u64[k]
    a = c.u64[k + 1]
    b = c.u64[k + 2]
    if t == GC_DRAW
      gx_draw(a, b)
    end
    if t == GC_GLASS
      gx_glass(a)
    end
    if t == GC_SNAP
      gb_copy(GT_SNAP, GT_SCENE, a, b, c.u64[k + 3], c.u64[k + 4])
    end
    if t == GC_LAMP
      gx_lamp(a)
    end
    if t == GC_STONE
      gb_use(SH_RIPPLE, gx(1), GT_PAINT, 0)
      gb_draw(a, 1)
    end
  end
  ; to the screen, through the fade, the brightness and the night light
  br = gq_get(21)
  gpc_div(1, 2, 1, gget(G_W))
  gpc_div(1, 3, 1, gget(G_H))
  gpc(4, 0, br >> 18, 8)
  gpc(4, 1, (br >> 9) & 511, 8)
  gpc(4, 2, br & 511, 8)
  gpc(4, 3, gq_get(20), 8)
  gb_target(GT_OUT)
  q = gx_quad(gget(G_W), gget(G_H))
  gb_use(SH_SHOW, GT_SCENE, GT_OLD, 0)
  gb_const(5)
  gb_draw(q / 16, 1)
  gx_cursor()
  gb_show()
  gx_set(2, gx(2) + 1)
  ret 1
endfn

; ---------------------------------------------------------------- start and stop
; look for a GPU and take the screen over. The desktop starts on the picture in XOLD. 1 when the GPU draws from now on
fn gpu_start -> i64 !hw
  if gx(6) != 0
    ret 0
  end
  for i 0 6
    gx_set(i, 0)
  end
  gx_set(1, GT_W0)
  gq_set(24, 1)
  ok = vg_init()
  if ok == 0
    gq_set(24, 2)
    ok = sv_init()
  end
  if ok == 0
    gq_set(24, 3)
    ok = i9_init()
  end
  if ok == 0
    gq_set(24, 4)
    ok = am_init()
  end
  if ok == 0
    gq_set(24, 0)
    gx_set(6, 1)
    ret 0
  end
  gq_forget()
  gq_set(13, 0)
  gq_set(14, 0)
  gq_set(19, 0)
  ; the painted wallpapers live in GPU memory now: have them painted and sent again
  gq_set(16, 0)
  gq_set(17, 0)
  t = static THS
  t.u64[0] = 0
  gq_set(23, 1)
  ; still water
  z = static SNAP
  for i 0 65311
    z.u64[i] = 0
  end
  gb_upload(GT_W0, 0, 0, (241 << 16) | 271, 1928)
  gb_upload(GT_W1, 0, 0, (241 << 16) | 271, 1928)
  gb_upload(GT_OLD, 0, 0, (gget(G_W) << 16) | gget(G_H), gget(G_W) * 4)
  gb_upload(GT_SCENE, 0, 0, (gget(G_W) << 16) | gget(G_H), gget(G_W) * 4)
  ret 1
endfn

; a screenshot (shell/snip.p): the frame that was just shown, from the card into FB. 1 when it came
fn gpu_read -> i64 !hw
  if gb_wait() == 0
    ret 0
  end
  if gb_kind() == 1
    ret vg_read()
  end
  ret sv_read()
endfn

; give the screen back to the plain frame buffer; the last frame is left in FB. failed: do not try this GPU again
fn gpu_stop failed:i64 !hw
  if gq_get(23) == 0
    ret
  end
  if gb_kind() == 1
    vg_stop(failed)
  end
  if gb_kind() == 2
    sv_stop(failed)
  end
  if gb_kind() == 3
    i9_stop(failed)
  end
  if gb_kind() == 4
    am_stop(failed)
  end
  gq_set(23, 0)
  gq_set(0, 0)
  gx_set(6, failed)
  ; the processor paints its own wallpapers again
  t = static THS
  t.u64[0] = 0
endfn
