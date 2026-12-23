#!/usr/bin/env python3
"""Traces the glass of the lava background: an infinity knot and a long ribbon, once, ahead of time.
   tools/bake_knot.py [OUT_DIR]     -> OUT_DIR/knot.bin (default assets/), and knot_*.png to look at when OUT_DIR is given
Needs numpy, moderngl and Pillow; a software OpenGL is enough (about a minute). The result is in the repository, so only
someone who changes the shape or the light has to run this.
NeOS then only moves the lava: for every pixel the file says how long the way through the lava is and where in the tube that is.
Three pictures of W x H, 4 bytes a pixel, blue first:
  glass   the light the glass adds, and how much of the backdrop it covers (alpha)
  near    place along the tube (16 bits, blue low), place across it (red, 128 is the middle), length of the way through the lava (alpha)
  far     the same for a second piece of glass seen through the first
A row of pixels is packed as runs: u16 empty pixels, u16 pixels that follow, the pixels ... until the row is full."""
import math, os, struct, sys
import numpy as np, moderngl
from PIL import Image

W, H, SS = 960, 540, 4
NX, NY, NZ = 560, 320, 144                      # the distance field: x -1.85..1.85, y -1.05..1.05, z -.48..48
BOX = (1.85, 1.05, 0.48)

def knot(n=1800):
    t = np.arange(n) / n * 2 * np.pi
    x, y, z = .80 * np.cos(t), .45 * np.sin(2 * t), .20 * np.sin(t)
    a = math.radians(24)
    p = np.stack([x * math.cos(a) - y * math.sin(a) + .02, x * math.sin(a) + y * math.cos(a) - .01, z], 1)
    return p, t, .158 + .022 * np.cos(t - .5), np.full(n, .092), 2 * t + .6

def ribbon(n=1800):
    s = np.linspace(-2.1, 2.1, n)
    p = np.stack([s, -.05 + .15 * np.sin(s * 2.5 + 2.7) - .03 * s, -.26 + .04 * np.cos(s * 3)], 1)
    return p, (s + 2.1) / 4.2 * 2 * np.pi, .170 + .03 * np.sin(s * 5), np.full(n, .055), s * 2.7 + .5

def field(curve):
    """signed distance to the tube, place along (cos, sin) and across, on the grid"""
    p, u, r1, r2, tw = curve
    gap = 1.6 * np.linalg.norm(np.diff(p, axis=0), axis=1).max()
    d = np.gradient(np.concatenate([p[-1:], p, p[:1]]), axis=0)[1:-1] if np.linalg.norm(p[0] - p[-1]) < gap else np.gradient(p, axis=0)
    d /= np.linalg.norm(d, axis=1)[:, None]
    up = np.array([0, 0, 1.0]) - d * d[:, 2:3]; up /= np.linalg.norm(up, axis=1)[:, None]
    side = np.cross(d, up)
    A = side * np.cos(tw)[:, None] + up * np.sin(tw)[:, None]; B = np.cross(d, A)
    g = [np.linspace(-b, b, n, dtype=np.float32) for b, n in zip(BOX, (NX, NY, NZ))]
    out = np.zeros((NZ, NY, NX, 4), np.float32); out[..., 0] = .1
    best = np.full((NZ, NY, NX), 1e9, np.float32)
    h = [2 * b / (n - 1) for b, n in zip(BOX, (NX, NY, NZ))]; R = .30
    for i in range(len(p)):
        lo = [max(int((p[i, k] - R + BOX[k]) / h[k]), 0) for k in range(3)]
        hi = [min(int((p[i, k] + R + BOX[k]) / h[k]) + 2, n) for k, n in zip(range(3), (NX, NY, NZ))]
        if any(a >= b for a, b in zip(lo, hi)): continue
        s = tuple(slice(lo[k], hi[k]) for k in (2, 1, 0))
        z, y, x = np.meshgrid(g[2][s[0]] - p[i, 2], g[1][s[1]] - p[i, 1], g[0][s[2]] - p[i, 0], indexing='ij')
        a = x * A[i, 0] + y * A[i, 1] + z * A[i, 2]; b = x * B[i, 0] + y * B[i, 1] + z * B[i, 2]
        k0 = np.sqrt((a / r1[i]) ** 2 + (b / r2[i]) ** 2); k1 = np.sqrt((a / r1[i] ** 2) ** 2 + (b / r2[i] ** 2) ** 2)
        sd = np.where(k1 > 1e-6, k0 * (k0 - 1) / np.maximum(k1, 1e-6), -r2[i])
        m = (np.abs(x * d[i, 0] + y * d[i, 1] + z * d[i, 2]) < gap) & (sd < best[s]) & (a * a + b * b < R * R * .8)      # its own slice of the tube
        o = out[s]; best[s][m] = sd[m]
        for c, v in enumerate((np.minimum(sd, .1), np.full_like(a, math.cos(u[i])), np.full_like(a, math.sin(u[i])), a / r1[i])): o[..., c][m] = v[m]
    return out

FS = """#version 430
uniform sampler3D K, R; uniform vec2 off; uniform int only;
layout(location=0) out vec4 glass; layout(location=1) out vec4 near_; layout(location=2) out vec4 far_;
const vec3 BOX = vec3(1.85, 1.05, .48);
vec4 at(sampler3D s, vec3 p){ vec3 n = vec3(textureSize(s, 0)); return texture(s, ((p / BOX * .5 + .5) * (n - 1.) + .5) / n); }
float d1(int o, vec3 p){ vec3 q = clamp(p, -BOX, BOX); return (o == 0 ? at(K, q).x : at(R, q).x) + length(p - q); }
vec3 nrm(int o, vec3 p){ vec2 e = vec2(.017, 0); return normalize(vec3(d1(o,p+e.xyy)-d1(o,p-e.xyy), d1(o,p+e.yxy)-d1(o,p-e.yxy), d1(o,p+e.yyx)-d1(o,p-e.yyx))); }
vec3 back(vec2 p){                                             // the backdrop, as the shader paints it
    float g = exp(-dot((p - vec2(.05, .02)) * vec2(.62, .95), (p - vec2(.05, .02)) * vec2(.62, .95)) * 1.5);
    return mix(vec3(.085, .020, .050), vec3(.46, .085, .11), g); }
float strip(vec3 r, vec3 c, vec3 a, float w, float l){          // a long lamp seen in direction r
    vec3 b = normalize(cross(c, a)); return smoothstep(w, w * .15, abs(dot(r, b))) * smoothstep(l, l * .6, abs(dot(r, a))) * step(0., dot(r, c)); }
vec3 env(vec3 r){
    vec3 c = mix(vec3(.10, .02, .035), vec3(.42, .11, .12), smoothstep(-.8, .9, r.y));
    c += vec3(1., .95, .94) * 6.5 * strip(r, normalize(vec3(-.35, .75, .65)), normalize(vec3(1, .25, 0)), .24, .95);
    c += vec3(1., .88, .87) * 3.2 * strip(r, normalize(vec3(.8, .25, .5)), normalize(vec3(0, 1, .2)), .14, .9);
    c += vec3(1., .72, .68) * 1.8 * strip(r, normalize(vec3(-.8, -.45, .4)), normalize(vec3(.3, 1, 0)), .12, .7);
    c += vec3(1., .55, .48) * 1.2 * strip(r, normalize(vec3(.1, -.95, .3)), vec3(1, 0, 0), .16, .9);
    return c; }
struct Hit { float t; int o; };
Hit march(vec3 p, vec3 r, float t, int skip){
    for (int i = 0; i < 160 && t < 2.2; i++){ vec3 q = p + r * t; float a = skip == 0 ? 1. : d1(0, q), b = skip == 1 ? 1. : d1(1, q), d = min(a, b);
        if (d < .0012) return Hit(t, a < b ? 0 : 1); t += max(d * .75, .001); }
    return Hit(-1., 0); }
vec4 inside(int o, inout vec3 p, inout vec3 r, vec3 n){        // through the glass: way through the lava, and where
    r = refract(r, n, 1. / 1.22); float t = .012, L = 0.; vec4 m = vec4(0);
    for (int i = 0; i < 260; i++){ vec3 q = p + r * t; vec4 s = o == 0 ? at(K, q) : at(R, q); if (s.x > -.0005) break;
        float w = smoothstep(o == 0 ? -.024 : -.014, o == 0 ? -.052 : -.036, s.x) * .004; L += w; m += vec4(s.yzw, 0) * w; t += .004; }
    p += r * t; vec3 e = -nrm(o, p); vec3 x = refract(r, e, 1.22); if (dot(x, x) < .1) x = reflect(r, e); r = normalize(x);
    return vec4(L > 0. ? m.xyz / L : vec3(1, 0, 0), L); }
vec4 pack(vec4 m){ float u = mod(atan(m.y, m.x) / 6.2831853 + 1., 1.) * 65535.; return vec4(clamp(m.z * .5 + .5, 0., 1.), floor(u / 256.) / 255., mod(floor(u), 256.) / 255., clamp(m.w / .27, 0., 1.)); }
void main(){
    vec2 s = (gl_FragCoord.xy + off) / vec2(960, 540) * 2. - 1.; s.x *= 16. / 9.;
    vec3 r = normalize(vec3(s * .10, -1.)), p = vec3(s * .93, 1.) + r * .3; glass = near_ = far_ = vec4(0);
    Hit h = march(p, r, 0., -1); if (h.t < 0.) return;
    vec3 c = vec3(0), T = vec3(1);
    for (int k = 0; k < 2; k++){
        p += r * h.t; vec3 n = nrm(h.o, p); float f = .10 + .90 * pow(1. - max(dot(-r, n), 0.), 4.);
        c += T * min(f, .75) * env(reflect(r, n)) * 1.5 + T * .05 * pow(max(dot(n, normalize(vec3(-.4, .8, .6))), 0.), 24.);
        T *= 1. - min(f, .75);
        // a grazing look sees no lava
        float face = smoothstep(.02, .34, dot(-r, n)); vec4 m = inside(h.o, p, r, n); m.w *= face; if (k == 0) near_ = pack(m); else far_ = pack(m);
        T *= exp(-m.w * vec3(.4, 2.2, 1.9)); c += T * vec3(.030, .006, .008);
        vec3 e = nrm(h.o, p); c += T * .22 * env(reflect(r, -e));
        h = march(p, r, .02, h.o); if (h.t < 0.) break; }
    c += T * back(p.xy + r.xy * min(.55 / max(-r.z, .25), 1.6)) * 1.25;
    glass = vec4(c, 1); }"""

def rle(img):
    out = bytearray(); px = img.reshape(H, W, 4)
    for row in px:
        on = np.flatnonzero(np.diff(np.concatenate([[0], (row.any(1)).astype(int), [0]]))).reshape(-1, 2); x = 0
        runs = []
        for a, b in on:                         # gaps of a pixel or two are not worth a new run
            if runs and a - runs[-1][1] < 2: runs[-1][1] = b
            else: runs.append([a, b])
        for a, b in runs: out += struct.pack('<2H', a - x, b - a) + row[a:b].tobytes(); x = b
        if x < W: out += struct.pack('<2H', W - x, 0)
    return bytes(out)

def opened(a, n=2):
    """the way through the lava without its hairs: at the rim a look can run along the inside of the glass for a pixel or two"""
    near = lambda x, f: f(np.stack([np.roll(x, (i, j), (0, 1)) for i in range(-n, n + 1) for j in range(-n, n + 1)]), 0)
    return np.minimum(a, near(near(a, np.min), np.max))

def main():
    look = sys.argv[1] if len(sys.argv) > 1 else None
    gl = moderngl.create_standalone_context(backend='egl')
    tex = []
    for i, c in enumerate((knot(), ribbon())):
        t = gl.texture3d((NX, NY, NZ), 4, field(c).tobytes(), dtype='f4'); t.repeat_x = t.repeat_y = t.repeat_z = False
        t.filter = moderngl.LINEAR, moderngl.LINEAR; t.use(i); tex.append(t)
    pr = gl.program(vertex_shader='#version 430\nvoid main(){ gl_Position = vec4(vec2(gl_VertexID & 1, gl_VertexID >> 1) * 4. - 1., 0, 1); }', fragment_shader=FS)
    pr['K'] = 0; pr['R'] = 1
    outs = [gl.texture((W, H), 4, dtype='f4') for _ in range(3)]; fb = gl.framebuffer(outs); fb.use(); va = gl.vertex_array(pr, [])
    grab = lambda i: np.frombuffer(outs[i].read(), np.float32).reshape(H, W, 4)[::-1]
    pr['off'] = (0, 0); va.render(vertices=3); maps = [grab(1).copy(), grab(2).copy()]
    acc = np.zeros((H, W, 4)); long = [np.zeros((H, W)), np.zeros((H, W))]
    for i in range(SS):
        for j in range(SS):
            pr['off'] = ((i + .5) / SS - .5, (j + .5) / SS - .5); va.render(vertices=3); gl.finish()
            g = grab(0).copy(); g[..., :3] = 1 - np.exp(-g[..., :3] * 1.15); acc += g / SS ** 2     # lamps roll off softly
            for k in (0, 1): long[k] += grab(1 + k)[..., 3] / SS ** 2
    rng = np.random.default_rng(1); q = lambda a, n=0: np.clip(np.floor(a * 255 + .5 + n), 0, 255).astype(np.uint8)
    noise = (rng.random((H, W, 1)) - .5) * .9
    glass = q(acc, noise * (acc[..., 3:] > .99)); m = [q(a) for a in maps]
    for a, l in zip(m, long): a[..., 3] = np.where(a[..., 3] > 0, q(l), 0); a[a[..., 3] == 0] = 0       # soft edges
    for a in m: a[..., 3] = opened(a[..., 3]); a[a[..., 3] == 0] = 0
    pics = [a[..., [2, 1, 0, 3]] for a in (glass, *m)]
    parts = [rle(a) for a in pics]
    data = struct.pack('<4I', *np.cumsum([16] + [len(p) for p in parts])) + b''.join(parts)
    dst = look or os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'assets')
    open(os.path.join(dst, 'knot.bin'), 'wb').write(data); print('knot.bin', len(data), [len(p) for p in parts])
    if look:
        for n, a in zip(('glass', 'near', 'far'), (glass, *m)): Image.fromarray(a).save(os.path.join(look, 'knot_%s.png' % n))
        np.save(os.path.join(look, 'knot.npy'), np.stack(pics))
if __name__ == '__main__': main()
