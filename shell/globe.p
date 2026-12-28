; globe.p: the plasma globe behind the desktop. See docs/DEPTH.md.
;
; A hollow sphere of clear glass on a stand, an electrode in its middle, and thin streamers of glowing gas from the electrode to the glass.
;   * The glass, its reflections, the electrode, the stand and the floor stand still. They are traced once, when NeOS is built
;     (tools/bake_globe.py), and come from assets/globe.bin.
;   * The streamers move. Where each one meets the glass is worked out as it goes (pg_step): they push each other away as like charges do,
;     drift upwards as hot gas does, are drawn to the pointer as to a finger on the glass, and strike anew when they have lived or risen long
;     enough. Between electrode and glass each follows a bowed, wavering path (pg_path).
;   * The gas only gives light, it takes none. The light a thin streamer sends to the eye is its brightness summed along the line of sight,
;     which for a thread with a Gaussian core is again a Gaussian across the thread, brighter the more the thread points at the eye. So a
;     streamer is drawn as a soft line of exactly that width and brightness (pg_line), and nothing is lost against walking every ray.
;   * All light is added up as light (262144 is 1.0) and only then turned into what a screen shows: the ACES curve, then gamma 2.2.
; Whole numbers only, on the processor; a card gets the finished picture (theme_gpu). shell/scene.p says when a new picture is due.
; Compact P-Type (lowered by `p op`).

; where the globe is on the 1920 x 1080 painting, and the square around it that takes its light (a multiple of 4 each way)
const PG_CX 960
const PG_CY 459
const PG_X0 508
const PG_Y0 7
const PG_N 904
const PG_Q 226
const PG_HALF 452
; how far the light reaches from the middle, and how far the inside of the glass does, in pixels
const PG_REACH 450
const PG_SEEN 400
const PG_IN 386
const PG_NF 22
const PG_SEG 32
const PG_CELLS 24
; the electrode and the inside of the glass, 4096 is 1
const PG_RE 1393
const PG_R2 8008

; the still picture of the square, as it comes from the disc
static PGS 3268864
; light of the streamers' cores, three numbers a pixel
static PGL 9806592
; the soft light around them and the glow, at a quarter of the size, and a second sheet to blur in
static PGQ 612912
static PGB 612912
static PGT 612912
; the streamers: PG_CELLS numbers each
;   0 1 2 where it meets the glass (a direction, 16384 long)   3 4 5 how fast that moves, a second   6..9 four angles of its wavering (2^24 a turn)
;   10 ms left to live   11 how much of it is there, 0..256   12 brightness, 256 is 1   13 where it forks (4096 is the glass; more: never)
;   14 15 which way the fork leaves   16..19 how fast the four angles turn
static PGF 4224
; the path being drawn: 33 points of 8 numbers (x, y in sixteenths of a pixel of the square, sigma in sixteenths, red, green, blue of the core, visible, s)
static PGP 2112
; what pg_line reads
static PGV 512
static PGG 4096
static PGH 16384
static PGW 264
; 0 made, 1 clock of the last step, 2 random number, 3 a first picture is on the card
static PGC 64
static PGLN 5440

fn pg_rnd -> i64
  c = static PGC
  v = (c.u64[2] * 1664525 + 1013904223) & 0xffffffff
  c.u64[2] = v
  ret v >> 16
endfn
; a part of assets/globe.bin: 1 the small picture, 2 the sharp pixels, 3 the tables
fn pg_part k:i64 -> i64
  a = static ASSETS
  ret A_GLOBE + a.u32[A_GLOBE / 4 + k]
endfn

; ---------------------------------------------------------------- the still picture
; the small picture stretched eight times, with a grain of half a step so that the dark does not band; then the sharp pixels over it.
; tools/bake_globe.py (stretch) does the same sum, so the two agree to the last bit before the grain
fn pg_still
  w = static THW
  a = static ASSETS
  p = pg_part(1)
  for y 0 1080
    f = (y * 2 + 1) * 16 - 128
    ya = clamp(f / 256, 0, 134)
    yb = clamp(f / 256 + 1, 0, 134)
    fy = f & 255
    if f < 0
      fy = 0
      ya = 0
      yb = 0
    end
    for x 0 1920
      f = (x * 2 + 1) * 16 - 128
      xa = clamp(f / 256, 0, 239)
      xb = clamp(f / 256 + 1, 0, 239)
      fx = f & 255
      if f < 0
        fx = 0
        xa = 0
        xb = 0
      end
      o0 = p + (ya * 240 + xa) * 3
      o1 = p + (ya * 240 + xb) * 3
      o2 = p + (yb * 240 + xa) * 3
      o3 = p + (yb * 240 + xb) * 3
      g = (hash(x, y) & 0x7fff) + 16384
      v = 0
      for c 0 3
        t = (a[o0 + c] * (256 - fx) + a[o1 + c] * fx) * (256 - fy) + (a[o2 + c] * (256 - fx) + a[o3 + c] * fx) * fy
        v = v << 8 | (t + g) >> 16
      end
      w.u32[y * 1920 + x] = v
    end
  end
  q = pg_part(2)
  for y 0 1080
    ; pixels are three bytes, so the numbers between them lie at any place: byte by byte
    n = a[q] | a[q + 1] << 8
    q = q + 2
    x = 0
    for i 0 n
      x = x + (a[q] | a[q + 1] << 8)
      m = a[q + 2] | a[q + 3] << 8
      q = q + 4
      for j 0 m
        w.u32[y * 1920 + x + j] = a[q] << 16 | a[q + 1] << 8 | a[q + 2]
        q = q + 3
      end
      x = x + m
    end
  end
  s = static PGS
  for y 0 PG_N
    for x 0 PG_N
      s.u32[y * PG_N + x] = w.u32[(y + PG_Y0) * 1920 + x + PG_X0]
    end
  end
endfn

; ---------------------------------------------------------------- tables
fn pg_tables
  g = static PGG
  h = static PGH
  ; exp(-i / 128): each is the one before times exp(-1 / 128)
  v = 65536 << 14
  for i 0 1024
    g.u32[i] = v >> 14
    v = v * 1065385519 >> 30
  end
  ; (1 + i / 64) ^ -1.5
  for i 0 4096
    x = 4096 + i * 64
    h.u32[i] = (65536 << 12) / (x * isqrt(x * 4096) / 4096)
  end
  t = static PGW
  t.u64[0] = 0 
  t.u64[1] = 256 
  t.u64[2] = 446 
  t.u64[3] = 617 
  t.u64[4] = 776 
  t.u64[5] = 928 
  t.u64[6] = 1073 
  t.u64[7] = 1214 
  t.u64[8] = 1351 
  t.u64[9] = 1485 
  t.u64[10] = 1615 
  t.u64[11] = 1743 
  t.u64[12] = 1869 
  t.u64[13] = 1992 
  t.u64[14] = 2114 
  t.u64[15] = 2234 
  t.u64[16] = 2353 
  t.u64[17] = 2469 
  t.u64[18] = 2585 
  t.u64[19] = 2699 
  t.u64[20] = 2812 
  t.u64[21] = 2924 
  t.u64[22] = 3035 
  t.u64[23] = 3145 
  t.u64[24] = 3254 
  t.u64[25] = 3362 
  t.u64[26] = 3469 
  t.u64[27] = 3575 
  t.u64[28] = 3681 
  t.u64[29] = 3786 
  t.u64[30] = 3890 
  t.u64[31] = 3993 
  t.u64[32] = 4096
endfn
; 0 below a, 4096 above b, smooth in between
fn pg_smooth a:i64 b:i64 x:i64 -> i64
  if x <= a
    ret 0
  end
  if x >= b
    ret 4096
  end
  t = (x - a) * 4096 / (b - a)
  ret t * t / 4096 * (12288 - 2 * t) / 4096
endfn

; ---------------------------------------------------------------- the streamers
; a new place on the glass for streamer k, and a new character
fn pg_strike k:i64
  f = static PGF
  o = k * PG_CELLS
  ; anywhere from near the top to well above the stand
  y = 13900 - pg_rnd() * 24000 / 65536
  az = pg_rnd()
  r = isqrt(16384 * 16384 - y * y)
  f.u64[o] = r * lv_sin(az + 16384) / 4096
  f.u64[o + 1] = y
  f.u64[o + 2] = r * lv_sin(az) / 4096
  for i 3 6
    f.u64[o + i] = 0
  end
  for i 0 4
    f.u64[o + 6 + i] = pg_rnd() << 8
    ; a turn in 5 to 12 seconds, either way
    v = 1400 + pg_rnd() * 2000 / 65536
    if (pg_rnd() & 1) != 0
      v = 0 - v
    end
    f.u64[o + 16 + i] = v
  end
  f.u64[o + 10] = 5000 + pg_rnd() * 9000 / 65536
  f.u64[o + 11] = 0
  f.u64[o + 12] = 141 + pg_rnd() * 154 / 65536
  f.u64[o + 13] = 8192
  if pg_rnd() < 45875
    f.u64[o + 13] = 2048 + pg_rnd() * 1434 / 65536
  end
  az = pg_rnd()
  f.u64[o + 14] = lv_sin(az + 16384) * 1229 / 4096
  f.u64[o + 15] = lv_sin(az) * 1229 / 4096
endfn

fn pg_start
  c = static PGC
  f = static PGF
  c.u64[0] = 1
  c.u64[2] = 5
  pg_tables()
  for k 0 PG_NF
    pg_strike(k)
    ; the first ones are spread evenly, as a spiral from the top down, and are all there at once
    o = k * PG_CELLS
    y = 16384 - 26542 * (k * 2 + 1) / (PG_NF * 2) + (pg_rnd() - 32768) * 1638 / 65536
    az = k * 25033 + (pg_rnd() - 32768) / 12
    r = isqrt(16384 * 16384 - y * y)
    f.u64[o] = r * lv_sin(az + 16384) / 4096
    f.u64[o + 1] = y
    f.u64[o + 2] = r * lv_sin(az) / 4096
    f.u64[o + 11] = 256
  end
endfn

; the direction on the glass that the pointer is over, on the side of the eye; 0 in cell 3 when it is not over the globe
fn pg_finger
  v = static PGV
  x = gget(G_MX) + (1920 - gget(G_W)) / 2 - PG_CX
  y = PG_CY - (gget(G_MY) + (1080 - gget(G_H)) / 2)
  v.u64[35] = 0
  d = x * x + y * y
  if d >= PG_IN * PG_IN
    ret
  end
  if gget(G_STAGE) != ST_DESK
    ret
  end
  ; a pointer on a window is not on the glass
  for i 1 WMAXW
    if wget(i, W_USED) != 0
      if win_visible(i) != 0
        if gget(G_MX) - wget(i, W_X) >= 0
          if gget(G_MX) - wget(i, W_X) < wget(i, W_W)
            if gget(G_MY) - wget(i, W_Y) >= 0
              if gget(G_MY) - wget(i, W_Y) < wget(i, W_H)
                ret
              end
            end
          end
        end
      end
    end
  end
  v.u64[32] = x * 16384 / PG_IN
  v.u64[33] = y * 16384 / PG_IN
  v.u64[34] = 0 - isqrt(PG_IN * PG_IN - d) * 16384 / PG_IN
  v.u64[35] = 1
endfn

; move every streamer's place on the glass on by dt ms
fn pg_move dt:i64
  f = static PGF
  v = static PGV
  pg_finger()
  for k 0 PG_NF
    o = k * PG_CELLS
    x = f.u64[o]
    y = f.u64[o + 1]
    z = f.u64[o + 2]
    ; like charges: every other streamer pushes this one away, with the square of the distance
    ax = 0
    ay = 0
    az = 0
    for j 0 PG_NF
      if j != k
        p = j * PG_CELLS
        qx = x - f.u64[p]
        qy = y - f.u64[p + 1]
        qz = z - f.u64[p + 2]
        n2 = qx * qx + qy * qy + qz * qz + 1048576
        n = isqrt(n2)
        m = f.u64[p + 11] * 9000000
        ax = ax + qx * m / n2 * 64 / n
        ay = ay + qy * m / n2 * 64 / n
        az = az + qz * m / n2 * 64 / n
      end
    end
    ; hot gas rises
    ay = ay + 300
    ; a finger on the glass draws them
    if v.u64[35] != 0
      qx = v.u64[32] - x
      qy = v.u64[33] - y
      qz = v.u64[34] - z
      n2 = qx * qx + qy * qy + qz * qz + 16777216
      ax = ax + qx * 12000 / (n2 / 4096)
      ay = ay + qy * 12000 / (n2 / 4096)
      az = az + qz * 12000 / (n2 / 4096)
    end
    ; and the air is never still
    ax = ax + (pg_rnd() - 32768) / 12
    ay = ay + (pg_rnd() - 32768) / 12
    az = az + (pg_rnd() - 32768) / 12
    vx = f.u64[o + 3] + ax * dt / 1000
    vy = f.u64[o + 4] + ay * dt / 1000
    vz = f.u64[o + 5] + az * dt / 1000
    ; the gas holds them back: half the speed is gone in 0.7 s
    vx = vx - vx * dt / 1000
    vy = vy - vy * dt / 1000
    vz = vz - vz * dt / 1000
    x = x + vx * dt / 1000
    y = y + vy * dt / 1000
    z = z + vz * dt / 1000
    n = isqrt(x * x + y * y + z * z)
    if n == 0
      n = 1
    end
    x = x * 16384 / n
    y = y * 16384 / n
    z = z * 16384 / n
    ; what speed pointed off the glass is gone
    d = (vx * x + vy * y + vz * z) / 16384
    f.u64[o] = x
    f.u64[o + 1] = y
    f.u64[o + 2] = z
    f.u64[o + 3] = vx - d * x / 16384
    f.u64[o + 4] = vy - d * y / 16384
    f.u64[o + 5] = vz - d * z / 16384
    for i 0 4
      f.u64[o + 6 + i] = (f.u64[o + 6 + i] + f.u64[o + 16 + i] * dt) & 0xffffff
    end
    ; one that has lived its time, or has risen to the top or sunk to the stand, fades in a fifth of a second and strikes anew
    life = f.u64[o + 10] - dt
    if y > 15400
      life = 0
    end
    if y < 0 - 12800
      life = 0
    end
    a = f.u64[o + 11]
    if life <= 0
      life = 0
      a = a - dt * 256 / 200
      if a <= 0
        pg_strike(k)
        life = f.u64[o + 10]
        a = 0
      end
    else
      a = imin(a + dt * 256 / 300, 256)
    end
    f.u64[o + 10] = life
    f.u64[o + 11] = a
  end
endfn

; bring the streamers to the time ms. A clock that stands still moves nothing
fn pg_step ms:i64
  c = static PGC
  d = ms - c.u64[1]
  c.u64[1] = ms
  if d <= 0
    ret
  end
  if d > 400
    d = 33
  end
  while d > 0
    pg_move(imin(d, 50))
    d = d - 50
  end
endfn

; the path of streamer k, or of its fork (fork 1), into PGP; gives how many points it has, 0 for no fork
fn pg_path k:i64 fork:i64 -> i64
  f = static PGF
  p = static PGP
  w = static PGW
  a = static ASSETS
  tb = pg_part(3)
  o = k * PG_CELLS
  x = f.u64[o]
  y = f.u64[o + 1]
  z = f.u64[o + 2]
  sb = f.u64[o + 13]
  if fork != 0
    if sb > 4096
      ret 0
    end
  end
  ; two directions across it: u = d x (.31, .9, .22), made 16384 long, and v = d x u
  ux = (y * 902 - z * 3686) / 4096
  uy = (z * 1270 - x * 902) / 4096
  uz = (x * 3686 - y * 1270) / 4096
  n = isqrt(ux * ux + uy * uy + uz * uz)
  if n == 0
    n = 1
  end
  ux = ux * 16384 / n
  uy = uy * 16384 / n
  uz = uz * 16384 / n
  vx = (y * uz - z * uy) / 16384
  vy = (z * ux - x * uz) / 16384
  vz = (x * uy - y * ux) / 16384
  p0 = f.u64[o + 6] >> 8
  p1 = f.u64[o + 7] >> 8
  p2 = f.u64[o + 8] >> 8
  p3 = f.u64[o + 9] >> 8
  bw = f.u64[o + 12] * f.u64[o + 11] / 256
  i0 = 0
  if fork != 0
    i0 = sb * PG_SEG / 4096
  end
  cnt = 0
  i1 = PG_SEG + 1
  for i i0 i1
    s = i * 4096 / PG_SEG
    ; how far it wavers to each side here: three waves each way, the finest the quickest
    wu = (655 * lv_sin(32334 * s / 4096 + p0) + 184 * lv_sin(76142 * s / 4096 + p1) + 29 * lv_sin(219038 * s / 4096 + p2 * 3)) / 4096
    wv = (655 * lv_sin(27119 * s / 4096 + p2 + 16384) + 184 * lv_sin(84486 * s / 4096 + p3) + 29 * lv_sin(271190 * s / 4096 + p0 * 5)) / 4096
    s8 = w.u64[i]
    dx = x + (ux * wu + vx * wv) / 4096 * s8 / 4096
    dy = y + (uy * wu + vy * wv) / 4096 * s8 / 4096 + 3277 * s / 4096 * s / 4096
    dz = z + (uz * wu + vz * wv) / 4096 * s8 / 4096
    n = isqrt(dx * dx + dy * dy + dz * dz)
    dx = dx * 16384 / n
    dy = dy * 16384 / n
    dz = dz * 16384 / n
    if fork != 0
      q = imax(s - sb, 0)
      e = q * 5 / 4
      j = 49 * lv_sin(250330 * q / 4096 + p3) / 4096
      dx = dx + (ux * f.u64[o + 14] + vx * f.u64[o + 15]) / 4096 * e / 4096 + vx * j / 4096
      dy = dy + (uy * f.u64[o + 14] + vy * f.u64[o + 15]) / 4096 * e / 4096 + vy * j / 4096
      dz = dz + (uz * f.u64[o + 14] + vz * f.u64[o + 15]) / 4096 * e / 4096 + vz * j / 4096
      n = isqrt(dx * dx + dy * dy + dz * dz)
      dx = dx * 16384 / n
      dy = dy * 16384 / n
      dz = dz * 16384 / n
    end
    r = PG_RE + s * (PG_R2 - PG_RE) / 4096
    ; from the eye at (0, .1, -9.6), looking at (0, -.42, 0)
    ex = dx * r / 16384
    ey = dy * r / 16384 - 410
    ez = dz * r / 16384 + 39322
    hy = (ey * 16360 + ez * 886) / 16384
    hz = (ez * 16360 - ey * 886) / 16384
    sx = 15360 + 29722 * ex / hz
    sy = 8640 - 29722 * hy / hz
    ; behind the electrode, or behind its stem, nothing of it is seen
    see = 1
    rx = (sx - PG_CX * 16) / 16
    ry = (sy - 7341) / 16
    if hz > 39287
      if rx * rx + ry * ry < 4356
        see = 0
      end
      if ry > 0
        if iabs(rx) < 15
          see = 0
        end
      end
    end
    ; where it meets the glass and where it leaves the electrode it is wider and brighter
    foot = pg_smooth(3686, 4096, s)
    root = 4096 - pg_smooth(0, 369, s)
    ends = imax(foot, root)
    sc = 25 * (4096 + foot * foot / 4096 * 7 / 2 + root * 6 / 5) / 4096
    ; violet along its length, red-pink at both ends
    mid = pg_smooth(246, 1638, s) * (4096 - pg_smooth(2253, 3686, s)) / 4096 * 62 / 100
    cr = 4096 + (1475 - 4096) * mid / 4096
    cg = 205 + (532 - 205) * mid / 4096
    cb = 696 + (4096 - 696) * mid / 4096
    cr = cr + (4096 - cr) * ends / 4096
    cg = cg + (1229 - cg) * ends / 4096
    cb = cb + (1065 - cb) * ends / 4096
    ; what the glass lets out here
    rr = clamp(isqrt(rx * rx + ry * ry), 0, 511)
    ; brightness in the middle of the core, as light: 0.75 a streamer of brightness 1, more at the ends
    amp = 196608 * bw / 256 * (4096 + foot * 11 / 5 + root * 6 / 5) / 4096
    at = cnt * 8
    p.u64[at] = sx - PG_X0 * 16
    p.u64[at + 1] = sy - PG_Y0 * 16
    p.u64[at + 2] = imax(sc * 29722 / hz, 10)
    p.u64[at + 3] = amp * cr / 4096 * a[tb + rr * 4] / 255
    p.u64[at + 4] = amp * cg / 4096 * a[tb + rr * 4 + 1] / 255
    p.u64[at + 5] = amp * cb / 4096 * a[tb + rr * 4 + 2] / 255
    p.u64[at + 6] = see
    p.u64[at + 7] = hz
    cnt = cnt + 1
  end
  ret cnt
endfn

; a soft line into the light, from PGV: 0 kind (0 the core, 1 the soft light at a quarter, 2 the core at a quarter, for the glow),
; 1 2 one end in sixteenths of a pixel, 3 4 the other, 5 how wide (sigma, in sixteenths), 6..8 light at the one end, 9..11 at the other,
; 12 which ends are round (1 the one, 2 the other). A pixel beside the line gets the line's light times a bell (kind 0, 2) or times
; (1 + d^2 / a^2) ^ -1.5 (kind 1), which is what a line of 1 / (1 + d^2 / a^2)^2 gives when it is summed along the sight
fn pg_line
  v = static PGV
  kind = v.u64[0]
  buf = static PGL
  lut = static PGG
  n = PG_N
  lim = 1024
  reach = 4
  if kind != 0
    n = PG_Q
    buf = static PGQ
  end
  if kind == 1
    lut = static PGH
    lim = 4096
    reach = 8
  end
  if kind == 2
    buf = static PGB
  end
  ax = v.u64[1]
  ay = v.u64[2]
  bx = v.u64[3]
  by = v.u64[4]
  sg = imax(v.u64[5], 8)
  caps = v.u64[12]
  dx = bx - ax
  dy = by - ay
  den = imax(dx * dx + dy * dy, 1)
  ; two points on the same spot are a dot, not a line: without this the whole box around them lit up
  dot = 0
  if dx == 0
    if dy == 0
      dot = 1
    end
  end
  k64 = (64 << 16) / (sg * sg)
  far = sg * reach
  x0 = clamp((imin(ax, bx) - far) / 16, 0, n)
  x1 = clamp((imax(ax, bx) + far) / 16 + 2, 0, n)
  y0 = clamp((imin(ay, by) - far) / 16, 0, n)
  y1 = clamp((imax(ay, by) + far) / 16 + 2, 0, n)
  for py y0 y1
    ey = py * 16 + 8 - ay
    for px x0 x1
      ex = px * 16 + 8 - ax
      num = ex * dx + ey * dy
      d2 = 0 - 1
      t = 0
      if dot != 0
        num = 0 - 1
      end
      if num < 0
        if (caps & 1) + dot != 0
          d2 = ex * ex + ey * ey
        end
      else
        if num >= den
          if (caps & 2) != 0
            fx = ex - dx
            fy = ey - dy
            d2 = fx * fx + fy * fy
            t = 256
          end
        else
          cr = ex * dy - ey * dx
          d2 = cr * cr / den
          t = num * 256 / den
        end
      end
      if d2 >= 0
        i = d2 * k64 >> 16
        if i < lim
          w = lut.u32[i]
          o = (py * n + px) * 3
          buf.u32[o] = buf.u32[o] + ((v.u64[6] * (256 - t) + v.u64[9] * t) / 256 * w >> 16)
          buf.u32[o + 1] = buf.u32[o + 1] + ((v.u64[7] * (256 - t) + v.u64[10] * t) / 256 * w >> 16)
          buf.u32[o + 2] = buf.u32[o + 2] + ((v.u64[8] * (256 - t) + v.u64[11] * t) / 256 * w >> 16)
        end
      end
    end
  end
endfn

; the n points of PGP as light: the core, the soft light around it, and the core once more for the glow
fn pg_draw_path n:i64
  p = static PGP
  v = static PGV
  last = n - 1
  for i 0 last
    a = i * 8
    b = a + 8
    if p.u64[a + 6] + p.u64[b + 6] == 2
      ; the more a piece points at the eye, the longer the sight runs along it: brighter by its true length over the length seen
      lx = p.u64[b] - p.u64[a]
      ly = p.u64[b + 1] - p.u64[a + 1]
      seen = imax(isqrt(lx * lx + ly * ly), 1)
      ; one piece is 1 / 32 of the way from electrode to glass, 207 units of 4096, wavering left aside
      whole = 207 * 29722 / p.u64[a + 7]
      gain = clamp(whole * 256 / seen, 256, 1024)
      caps = 0
      if i == 0
        caps = 1
      end
      if i == n - 2
        caps = caps | 2
      end
      v.u64[12] = caps
      sg = (p.u64[a + 2] + p.u64[b + 2]) / 2
      v.u64[0] = 0
      v.u64[1] = p.u64[a]
      v.u64[2] = p.u64[a + 1]
      v.u64[3] = p.u64[b]
      v.u64[4] = p.u64[b + 1]
      v.u64[5] = sg
      for c 0 3
        v.u64[6 + c] = p.u64[a + 3 + c] * gain / 256
        v.u64[9 + c] = p.u64[b + 3 + c] * gain / 256
      end
      pg_line()
      ; the same light at a quarter of the size, a pixel wide: what the core gives to the glow. Its sum across is the same
      for j 1 5
        v.u64[j] = v.u64[j] / 4
      end
      for c 0 6
        v.u64[6 + c] = v.u64[6 + c] * sg / 64
      end
      v.u64[0] = 2
      v.u64[5] = 16
      pg_line()
      ; the soft light: 0.04 wide where the core is 0.006, and a tenth as bright in its middle
      for c 0 3
        v.u64[6 + c] = p.u64[a + 3 + c] * gain / 256 * 92 / 1000
        v.u64[9 + c] = p.u64[b + 3 + c] * gain / 256 * 92 / 1000
      end
      v.u64[0] = 1
      v.u64[5] = 164 * 29722 / p.u64[a + 7] / 4
      pg_line()
    end
  end
endfn

; one sheet blurred into the other: every place the mean of the 37 around it along a row (dir 0) or a column
fn pg_blur src:buf dst:buf dir:i64
  step = 3
  if dir != 0
    step = PG_Q * 3
  end
  for line 0 PG_Q
    for c 0 3
      at = line * PG_Q * 3 + c
      if dir != 0
        at = line * 3 + c
      end
      sum = 0
      for i 0 18
        sum = sum + src.u32[at + i * step]
      end
      for i 0 PG_Q
        if i + 18 < PG_Q
          sum = sum + src.u32[at + (i + 18) * step]
        end
        dst.u32[at + i * step] = sum / 37
        if i >= 18
          sum = sum - src.u32[at + (i - 18) * step]
        end
      end
    end
  end
endfn

; all the light of the streamers as they are now
fn pg_light
  l = static PGL
  q = static PGQ
  b = static PGB
  t = static PGT
  f = static PGF
  n = PG_N * PG_N * 3 / 2
  for i 0 n
    l.u64[i] = 0
  end
  n = PG_Q * PG_Q * 3 / 2
  for i 0 n
    q.u64[i] = 0
    b.u64[i] = 0
  end
  for k 0 PG_NF
    if f.u64[k * PG_CELLS + 11] != 0
      pg_draw_path(pg_path(k, 0))
      m = pg_path(k, 1)
      if m > 1
        pg_draw_path(m)
      end
    end
  end
  ; the glow: all the light, spread wide (twice the mean of 37 is near a bell 15 quarter pixels wide), a ninth as strong
  n = PG_Q * PG_Q * 3
  for i 0 n
    b.u32[i] = b.u32[i] + q.u32[i]
  end
  pg_blur(b, t, 0)
  pg_blur(t, b, 1)
  pg_blur(b, t, 0)
  pg_blur(t, b, 1)
  for i 0 n
    q.u32[i] = q.u32[i] + b.u32[i] * 11 / 100
  end
endfn

; light l as the screen shows it
fn pg_show l:i64 tb:i64 -> i64
  a = static ASSETS
  if l < 4096
    ret a[tb + l]
  end
  ret a[tb + 4096 + imin(l >> 8, 4095)]
endfn

; the still picture and the light, into the painting: rows of the square, as far as the light reaches
fn pg_compose
  w = static THW
  s = static PGS
  l = static PGL
  q = static PGQ
  ln = static PGLN
  a = static ASSETS
  tb = pg_part(3)
  back = (tb + 3072) / 4
  show = tb + 4096
  for y 0 PG_N
    dy = y - PG_HALF
    half = 0
    if iabs(dy) < PG_REACH
      half = isqrt(PG_REACH * PG_REACH - dy * dy)
    end
    xa = PG_HALF - half
    xb = PG_HALF + half
    ; the quarter-size light between its two nearest rows
    u = imax(y - 2, 0)
    qa = imin(u / 4, PG_Q - 1)
    qb = imin(u / 4 + 1, PG_Q - 1)
    g = u & 3
    i0 = imax(xa - 2, 0) / 4
    i1 = imin((xb + 2) / 4 + 2, PG_Q)
    j0 = i0 * 3
    j1 = i1 * 3
    for i j0 j1
      ln.u32[i] = (q.u32[qa * PG_Q * 3 + i] * (4 - g) + q.u32[qb * PG_Q * 3 + i] * g) / 4
    end
    row = (y + PG_Y0) * 1920 + PG_X0
    for x xa xb
      u = imax(x - 2, 0)
      i = imin(u / 4, PG_Q - 2) * 3
      g = u & 3
      o = (y * PG_N + x) * 3
      er = (ln.u32[i] * (4 - g) + ln.u32[i + 3] * g) / 4 + l.u32[o]
      eg = (ln.u32[i + 1] * (4 - g) + ln.u32[i + 4] * g) / 4 + l.u32[o + 1]
      eb = (ln.u32[i + 2] * (4 - g) + ln.u32[i + 5] * g) / 4 + l.u32[o + 2]
      p = s.u32[y * PG_N + x]
      if (er | eg | eb) != 0
        er = er + a.u32[back + (p >> 16 & 255)]
        eg = eg + a.u32[back + (p >> 8 & 255)]
        eb = eb + a.u32[back + (p & 255)]
        p = pg_show(er, show) << 16 | pg_show(eg, show) << 8 | pg_show(eb, show)
      end
      w.u32[row + x] = p
    end
  end
endfn

; ---------------------------------------------------------------- once a frame
; the globe as the wallpaper. The painting (THW in theme.p) holds the picture; a new one is made when shell/scene.p says it is due
fn pg_draw fb:buf ms:i64
  c = static PGC
  t = static THS
  gpu = gq_on()
  fresh = 0
  if c.u64[0] == 0
    pg_start()
  end
  if t.u64[0] != 64
    ; the painting was another wallpaper's
    t.u64[0] = 64
    t.u64[5] = 1080
    pg_still()
    fresh = 1
  end
  if gpu != 0
    ; a card that has started, or started again, has nothing of the painting (gpu/exec.p clears 27)
    if gq_get(27) == 0
      gq_set(27, 1)
      fresh = 1
    end
  end
  sc_shape(1)
  due = sc_due(ms)
  sc_mark()
  if due + fresh != 0
    pg_step(ms)
    pg_light()
    pg_compose()
  end
  if gpu != 0
    if fresh != 0
      for k 0 10
        gq_up(GT_PAINT, k * 108 * 7680, k * 108, (1920 << 16) | 108, 7680)
      end
    else
      if due != 0
        gq_up(GT_PAINT, (PG_Y0 * 1920 + PG_X0) * 4, PG_X0 << 16 | PG_Y0, (PG_N << 16) | PG_N, 7680)
      end
    end
    theme_gpu(0, 1080)
    ret
  end
  theme_rows(fb, 1080)
endfn
