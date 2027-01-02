/* A small model of the graphics engine in AMD's Renoir and Lucienne processors (GC 9.3), for tests of gpu/amd.p. It reads the same command
 * packets a real one does and runs the same machine code, written from the public descriptions: the register database in Mesa, AMD's Vega
 * ISA document and the encodings LLVM prints. It knows what NeOS uses and says ERR to the log for everything else, for an address outside
 * the chip's memory, for a texture that is read while it is still being drawn and for one drawn into while it is still being read.
 * What it does not model: time, the caches themselves, tiling, and everything about real silicon that no document says. */
#include <math.h>
#include <pthread.h>
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct { uint64_t a, b; } GSpan;
typedef struct GPU {
    uint8_t *vram; uint64_t base, size;            /* the chip's memory as it numbers it */
    uint64_t low, high;                            /* what the engine may reach (the system aperture) */
    uint32_t ctx[0x1000], clear[0x1000], sh[0x1000], uc[0x4000];
    uint32_t instances; FILE *log; int errors; long draws, pixels, settles;
    GSpan wr[256], rd[256]; int nwr, nrd, flushed;
    uint64_t t0;
    int edge;                   /* which of PA_CL_GB_VERT_CLIP_ADJ and the three after it were written since the last draw */
} GPU;
#define CTX(a) (g->ctx[((a) - 0x28000) / 4])
#define SHR(a) (g->sh[((a) - 0xb000) / 4])
#define UC(a) (g->uc[((a) - 0x30000) / 4])

__attribute__((format(gnu_printf, 2, 3))) static void gerr(GPU *g, const char *f, ...)
{
    va_list v; va_start(v, f);
    if (g->errors++ < 200) { fprintf(g->log, "ERR "); vfprintf(g->log, f, v); fputc('\n', g->log); fflush(g->log); }
    va_end(v);
}
static uint8_t nowhere[1 << 16];
static void *gmem(GPU *g, uint64_t a, uint64_t n, const char *what)
{
    if (a < g->base || a + n > g->base + g->size || a < g->low || a + n > g->high) {
        gerr(g, "%s at %llx, %llu bytes: not the chip's memory", what, (unsigned long long)a, (unsigned long long)n);
        memset(nowhere, 0, sizeof nowhere); return n <= sizeof nowhere ? nowhere : NULL;
    }
    return g->vram + (a - g->base);
}
static void span(GPU *g, GSpan *l, int *n, uint64_t a, uint64_t b)
{
    for (int i = 0; i < *n; i++) if (l[i].a == a && l[i].b == b) return;
    if (*n < 256) l[(*n)++] = (GSpan){a, b}; else gerr(g, "too many places between two waits");
}
static int meets(GSpan *l, int n, uint64_t a, uint64_t b) { for (int i = 0; i < n; i++) if (l[i].a < b && a < l[i].b) return 1; return 0; }

/* ------------------------------------------------------------------ the shader processor: 64 at once */
#define L 64
typedef float vf __attribute__((vector_size(256), aligned(32)));
typedef uint32_t vu __attribute__((vector_size(256), aligned(32)));
typedef int32_t vi __attribute__((vector_size(256), aligned(32)));
typedef union { vu u; vi i; vf f; uint32_t w[L]; float e[L]; } V;
typedef struct {
    V v[256]; uint32_t s[132]; int scc;
    V pos[4], par[32][4]; uint32_t parset;         /* what a vertex shader exports */
    V col[4]; int compr, done; uint64_t lit;       /* what a pixel shader exports */
    const float (*attr)[3][4]; uint32_t ninterp; uint32_t mask0;
} Wave;
static inline uint64_t s64(Wave *w, int r) { return w->s[r] | (uint64_t)w->s[r + 1] << 32; }
static inline void w64(Wave *w, int r, uint64_t x) { w->s[r] = x; w->s[r + 1] = x >> 32; }
static uint32_t scalar(GPU *g, Wave *w, int c, uint32_t lit)
{
    static const float fl[8] = {.5f, -.5f, 1, -1, 2, -2, 4, -4}; union { float f; uint32_t u; } x;
    if (c < 128) return w->s[c];
    if (c <= 192) return c - 128;
    if (c <= 208) return 192 - c;
    if (c >= 240 && c < 248) { x.f = fl[c - 240]; return x.u; }
    if (c == 248) return 0x3e22f983;
    if (c == 255) return lit;
    if (c == 253) return w->scc;
    gerr(g, "shader: operand %d", c); return 0;
}
static uint64_t scalar64(GPU *g, Wave *w, int c, uint32_t lit) { return c < 128 ? s64(w, c) : (uint64_t)(int64_t)(int32_t)scalar(g, w, c, lit); }
static inline V operand(GPU *g, Wave *w, int c, uint32_t lit)
{
    V r; if (c >= 256) return w->v[c - 256];
    r.u = (vu){} + scalar(g, w, c, lit); return r;
}
static inline void put(Wave *w, int d, vu x)
{
    vu m; uint64_t e = s64(w, 126);
    if (e == ~0ull) { w->v[d].u = x; return; }
    for (int i = 0; i < L; i++) m[i] = -(uint32_t)(e >> i & 1);
    w->v[d].u = (x & m) | (w->v[d].u & ~m);
}
static inline uint64_t bits(vi c) { uint64_t r = 0; for (int i = 0; i < L; i++) r |= (uint64_t)(c[i] & 1) << i; return r; }
static inline vf vsel(vi c, vf a, vf b) { return (vf)(((vu)a & (vu)c) | ((vu)b & ~(vu)c)); }
static uint16_t half0(float f)                     /* 32 to 16 bits, towards zero */
{
    union { float f; uint32_t u; } x = {f}; uint32_t s = x.u >> 16 & 0x8000, m = x.u & 0x7fffff; int e = (x.u >> 23 & 255) - 112;
    if ((x.u >> 23 & 255) == 255) return s | 0x7c00 | (m ? 0x200 : 0);
    if (e >= 31) return s | 0x7bff;
    if (e <= 0) return e < -10 ? s : s | (m | 0x800000) >> (14 - e);
    return s | e << 10 | m >> 13;
}
static float unhalf(uint32_t h)
{
    union { uint32_t u; float f; } x; uint32_t s = (h & 0x8000) << 16, e = h >> 10 & 31, m = h & 1023;
    if (!e) return (s ? -1 : 1) * (float)m * 0x1p-24f;
    x.u = s | (e == 31 ? 255u << 23 : (e + 112) << 23) | m << 13; return x.f;
}
static void texture(GPU *g, Wave *w, uint32_t a, uint32_t b)
{
    int dmask = a >> 8 & 15, va = b & 255, vd = b >> 8 & 255; uint32_t *t = w->s + (b >> 16 & 31) * 4, *s = w->s + (b >> 21 & 31) * 4; uint64_t ex = s64(w, 126);
    uint64_t at = (uint64_t)t[0] << 8 | (uint64_t)(t[1] & 255) << 40; int df = t[1] >> 20 & 63, nf = t[1] >> 26 & 15;
    int W = (t[2] & 0x3fff) + 1, H = (t[2] >> 14 & 0x3fff) + 1, pitch = (t[4] >> 13 & 0xffff) + 1, bpp = df == 1 ? 1 : df == 10 ? 4 : 8;
    if (a & 0x0003f000 || b >> 31) gerr(g, "texture: instruction %x", a);
    if ((t[3] >> 28) != 9 || (t[3] >> 20 & 31) || (t[3] >> 12 & 255) || pitch < W || (pitch * bpp) % 256) gerr(g, "texture: description %08x %08x %08x %08x %08x", t[0], t[1], t[2], t[3], t[4]);
    if (!((df == 1 && nf == 0) || (df == 10 && nf == 0) || (df == 11 && nf == 7) || (df == 12 && nf == 7))) { gerr(g, "texture: format %d %d", df, nf); return; }
    if ((s[0] & 63) != 18 || s[0] >> 15 & 1) gerr(g, "sampler %08x", s[0]);
    int lin = s[2] >> 20 & 3; if (lin != (s[2] >> 22 & 3) || lin > 1) gerr(g, "sampler filter %08x", s[2]);
    const uint8_t *m = gmem(g, at, (uint64_t)pitch * bpp * (H - 1) + (uint64_t)W * bpp, "texture"); if (!m || m == nowhere) return;
    for (int i = 0; i < L; i++) if (ex >> i & 1) {
        float x = w->v[va].e[i] * W, y = w->v[va + 1].e[i] * H, fx = 0, fy = 0, c[4] = {0};
        if (!(x > -1e6f && x < 1e6f)) x = 0;
        if (!(y > -1e6f && y < 1e6f)) y = 0;
        if (lin) { x -= .5f; y -= .5f; }
        int X = floorf(x), Y = floorf(y); if (lin) { fx = floorf((x - X) * 256) / 256; fy = floorf((y - Y) * 256) / 256; }
        for (int k = 0; k < (lin ? 4 : 1); k++) {
            int px = X + (k & 1), py = Y + (k >> 1); float q = lin ? (k & 1 ? fx : 1 - fx) * (k >> 1 ? fy : 1 - fy) : 1;
            px = px < 0 ? 0 : px >= W ? W - 1 : px; py = py < 0 ? 0 : py >= H ? H - 1 : py;
            const uint8_t *p = m + ((size_t)py * pitch + px) * bpp;
            if (df == 1) c[0] += q * p[0] / 255; else if (df == 10) for (int j = 0; j < 4; j++) c[j] += q * p[j] / 255;
            else if (df == 11) for (int j = 0; j < 2; j++) { float z; memcpy(&z, p + j * 4, 4); c[j] += q * z; }
            else for (int j = 0; j < 4; j++) { uint16_t z; memcpy(&z, p + j * 2, 2); c[j] += q * unhalf(z); }
        }
        int d = vd;
        for (int j = 0; j < 4; j++) if (dmask >> j & 1) { int q = t[3] >> j * 3 & 7; w->v[d++].e[i] = q == 0 ? 0 : q == 1 ? 1 : q >= 4 ? c[q - 4] : 0; }
    }
}
/* one program from address pc to its end */
static void wave(GPU *g, Wave *w, uint64_t pc)
{
    const uint32_t *code = gmem(g, pc, 16384, "program"), *p = code; if (code == (void *)nowhere) return;
    for (int steps = 0; steps < 20000; steps++) {
        uint32_t a = *p++, b = 0;
        if (a >> 30 == 2) {                                          /* scalar */
            int d = a >> 16 & 127, c0 = a & 255, c1 = a >> 8 & 255;
            if (a >> 23 == 0x17d) {
                if (c0 == 255) b = *p++;
                switch (a >> 8 & 255) {
                case 0: w->s[d] = scalar(g, w, c0, b); break;
                case 1: w64(w, d, scalar64(g, w, c0, b)); break;
                case 8: { uint32_t x = scalar(g, w, c0, b), r = 0; for (int i = 0; i < 32; i++) r |= (x >> i & 1) << (31 - i); w->s[d] = r; break; }
                case 0x20: { uint64_t x = scalar64(g, w, c0, b), e = s64(w, 126); w64(w, d, e); w64(w, 126, x & e); w->scc = (x & e) != 0; break; }
                default: gerr(g, "shader: scalar %08x", a); return;
                }
            } else if (a >> 23 == 0x17f) {
                switch (a >> 16 & 127) {
                case 0: case 12: case 15: break;
                case 1: return;
                case 8: if (!s64(w, 126)) p += (int16_t)a; break;
                default: gerr(g, "shader: control %08x", a); return;
                }
                if (p < code || p >= code + 4096) { gerr(g, "shader: jump to nowhere"); return; }
            } else if (a >> 28 == 11) { if ((a >> 23 & 31) != 0) { gerr(g, "shader: %08x", a); return; } w->s[d] = (int32_t)(int16_t)a; }
            else {
                if (c0 == 255 || c1 == 255) b = *p++;
                switch (a >> 23 & 127) {
                case 1: { uint32_t x = scalar(g, w, c0, b), y = scalar(g, w, c1, b); w->scc = y > x; w->s[d] = x - y; break; }
                case 13: { uint64_t r = scalar64(g, w, c0, b) & scalar64(g, w, c1, b); w64(w, d, r); w->scc = r != 0; break; }
                case 15: { uint64_t r = scalar64(g, w, c0, b) | scalar64(g, w, c1, b); w64(w, d, r); w->scc = r != 0; break; }
                case 19: { uint64_t r = scalar64(g, w, c0, b) & ~scalar64(g, w, c1, b); w64(w, d, r); w->scc = r != 0; break; }
                case 34: w->s[d] = ((1u << (scalar(g, w, c0, b) & 31)) - 1) << (scalar(g, w, c1, b) & 31); break;
                default: gerr(g, "shader: scalar %08x", a); return;
                }
            }
            continue;
        }
        int op, d, c0, c1, c2 = 0, neg = 0, abs = 0, omod = 0, clamp = 0; V x, y, z; vu r; uint32_t lit = 0;
        if (a >> 31 == 0) {
            c0 = a & 511; d = a >> 17 & 255; c1 = (a >> 9 & 255) + 256;
            if (a >> 25 == 0x3f) { op = 0x140 + (a >> 9 & 255); c1 = 128; }
            else if (a >> 25 == 0x3e) { op = a >> 17 & 255; d = 106; }
            else op = 0x100 + (a >> 25 & 63);
            if (c0 == 249 || c0 == 250) { gerr(g, "shader: %08x", a); return; }
            if (c0 == 255 || op == 0x117 || op == 0x118) lit = *p++;
            c2 = 106;
        } else {
            if (a >> 26 != 0x35) b = *p++;                            /* all but the interpolation are two words */
            switch (a >> 26) {
            case 0x34:
                op = a >> 16 & 1023; d = a & 255; c0 = b & 511; c1 = b >> 9 & 511; c2 = b >> 18 & 511; neg = b >> 29; omod = b >> 27 & 3; abs = a >> 8 & 7; clamp = a >> 15 & 1; break;
            case 0x35: {
                int at = a >> 10 & 63, ch = a >> 8 & 3, k = a >> 16 & 3; d = a >> 18 & 255; if (!w->attr || (uint32_t)at >= w->ninterp) { gerr(g, "shader: attribute %d", at); return; }
                if (w->s[124] != w->mask0) gerr(g, "shader: m0 is not what the attributes need");
                const float *P0 = w->attr[at][0], *P1 = w->attr[at][1], *P2 = w->attr[at][2]; V f; V i = w->v[a & 255];
                if (k == 0) f.f = (P1[ch] - P0[ch]) * i.f + P0[ch]; else if (k == 1) f.f = (P2[ch] - P0[ch]) * i.f + w->v[d].f;
                else { if ((a & 255) != 2) gerr(g, "shader: interp_mov %x", a); f.f = (vf){} + P0[ch]; }
                put(w, d, f.u); continue; }
            case 0x30: {
                int n = 1 << (a >> 18 & 255); uint64_t at; if (n > 16 || !(a >> 17 & 1) || a >> 14 & 1) { gerr(g, "shader: load %08x", a); return; }
                at = (s64(w, (a & 63) * 2) & 0xfffffffffffcull) + (b & 0x1fffff); memcpy(w->s + (a >> 6 & 127), gmem(g, at, n * 4, "constant"), n * 4); continue; }
            case 0x38: {
                int o = a >> 18 & 127, n = o == 20 ? 1 : o == 21 ? 2 : o == 23 ? 4 : 0; uint32_t *q = w->s + (b >> 16 & 31) * 4; uint64_t ba = q[0] | (uint64_t)(q[1] & 0xffff) << 32, e = s64(w, 126);
                if (!n || (a & 0x13000) != 0x2000 || b >> 24 != 128) { gerr(g, "shader: buffer %08x %08x", a, b); return; }
                for (int i = 0; i < L; i++) if (e >> i & 1) {
                    uint32_t k = w->v[b & 255].w[i]; if (k >= q[2]) gerr(g, "shader: element %u of %u", k, q[2]);
                    uint32_t *m = gmem(g, ba + (uint64_t)(q[1] >> 16 & 0x3fff) * k + (a & 4095), n * 4, "element"); for (int j = 0; j < n; j++) w->v[(b >> 8 & 255) + j].w[i] = m[j];
                }
                continue; }
            case 0x3c: if ((a >> 18 & 127) != 0x27) { gerr(g, "shader: image %08x", a); return; } texture(g, w, a, b); continue;
            case 0x31: {
                int t = a >> 4 & 63, en = a & 15, cm = a >> 10 & 1;
                for (int j = 0; j < 4; j++) if (en >> j & 1) {
                    V q = w->v[b >> (cm ? j / 2 : j) * 8 & 255]; if (cm) for (int i = 0; i < L; i++) q.e[i] = unhalf(q.w[i] >> (j & 1) * 16 & 0xffff);
                    if (t == 0) w->col[j] = q; else if (t == 12) w->pos[j] = q; else if (t >= 32) { w->par[t - 32][j] = q; w->parset |= 1u << (t - 32); } else { gerr(g, "shader: export %d", t); return; }
                }
                if (t == 0) { w->compr = cm; w->lit = s64(w, 126); w->done = a >> 11 & 1; }
                continue; }
            default: gerr(g, "shader: %08x", a); return;
            }
        }

        x = operand(g, w, c0, lit); y = operand(g, w, c1, lit); z.u = (vu){}; if (op >= 0x1c0) z = operand(g, w, c2, lit);
        if (abs | neg) {
            if (abs & 1) x.u &= 0x7fffffff;
            if (abs & 2) y.u &= 0x7fffffff;
            if (abs & 4) z.u &= 0x7fffffff;
            if (neg & 1) x.u ^= 0x80000000;
            if (neg & 2) y.u ^= 0x80000000;
            if (neg & 4) z.u ^= 0x80000000;
        }
        if (op < 0x100) {
            vi c; switch (op & ~16) { case 0x41: c = x.f < y.f; break; case 0x43: c = x.f <= y.f; break; case 0x44: c = x.f > y.f; break; case 0x46: c = x.f >= y.f; break; default: gerr(g, "shader: compare %x", op); return; }
            uint64_t m = bits(c) & s64(w, 126); w64(w, d, m); if (op & 16) w64(w, 126, m); continue;
        }
        V o; int isf = 1;
        switch (op) {
        case 0x100: { uint64_t m = s64(w, c2); for (int i = 0; i < L; i++) o.w[i] = m >> i & 1 ? y.w[i] : x.w[i]; isf = 0; break; }
        case 0x101: o.f = x.f + y.f; break;
        case 0x102: o.f = x.f - y.f; break;
        case 0x103: o.f = y.f - x.f; break;
        case 0x105: o.f = x.f * y.f; break;
        case 0x10a: o.f = vsel(x.f < y.f, x.f, y.f); break;
        case 0x10b: o.f = vsel(x.f > y.f, x.f, y.f); break;
        case 0x116: o.f = x.f * y.f; o.f = o.f + w->v[d].f; break;
        case 0x117: z.u = (vu){} + lit; o.f = x.f * z.f; o.f = o.f + y.f; break;
        case 0x118: z.u = (vu){} + lit; o.f = x.f * y.f; o.f = o.f + z.f; break;
        case 0x134: o.u = x.u + y.u; isf = 0; break;
        case 0x141: o = x; isf = 0; break;
        case 0x145: o.f = __builtin_convertvector(x.i, vf); break;
        case 0x151: case 0x152: case 0x153: o.f = __builtin_convertvector((vi)(x.u >> (op - 0x151) * 8 & 255), vf); break;
        case 0x15b: for (int i = 0; i < L; i++) o.e[i] = x.e[i] - floorf(x.e[i]); break;
        case 0x15f: for (int i = 0; i < L; i++) o.e[i] = floorf(x.e[i]); break;
        case 0x162: o.f = 1.0f / x.f; break;
        case 0x167: for (int i = 0; i < L; i++) o.e[i] = sqrtf(x.e[i]); break;
        case 0x169: for (int i = 0; i < L; i++) o.e[i] = sinf(x.e[i] * 6.2831853f); break;
        case 0x16c: for (int i = 0; i < L; i++) { uint32_t q = x.w[i], k = 0; for (int j = 0; j < 32; j++) k |= (q >> j & 1) << (31 - j); o.w[i] = k; } isf = 0; break;
        case 0x191: { V t = w->v[d]; put(w, d, x.u); put(w, c0 - 256, t.u); continue; }
        case 0x1c1: o.f = x.f * y.f; o.f = o.f + z.f; break;
        case 0x1d0: o.f = vsel(x.f < y.f, x.f, y.f); o.f = vsel(o.f < z.f, o.f, z.f); break;
        case 0x1d3: o.f = vsel(x.f > y.f, x.f, y.f); o.f = vsel(o.f > z.f, o.f, z.f); break;
        case 0x1d6: { vf lo = vsel(x.f < y.f, x.f, y.f), hi = vsel(x.f > y.f, x.f, y.f); o.f = vsel(hi < z.f, hi, z.f); o.f = vsel(o.f > lo, o.f, lo); break; }
        case 0x296: for (int i = 0; i < L; i++) o.w[i] = half0(x.e[i]) | (uint32_t)half0(y.e[i]) << 16; isf = 0; break;
        default: gerr(g, "shader: operation %x (%08x)", op, a); return;
        }
        if (isf && omod) o.f = o.f * (omod == 1 ? 2.0f : omod == 2 ? 4.0f : .5f);
        if (isf && clamp) { o.f = vsel(o.f > 0.0f, o.f, (vf){}); o.f = vsel(o.f < 1.0f, o.f, (vf){} + 1.0f); }
        r = o.u; put(w, d, r);
    }
    gerr(g, "shader: no end");
}

/* ------------------------------------------------------------------ drawing */
typedef struct { float attr[32][3][4]; int x0, y0, x1, y1; float i0, ix, iy, j0, jx, jy; } Quad;
typedef struct {
    GPU *g; Quad *q; int n, part, parts; uint64_t pc; uint8_t *out; int pitch, bpp, fmt, blend, mask, nin, nsh, user, usern; long pixels;
} GJob;
static void shade(GJob *j, Quad *q, Wave *w, int *X, int *Y, int n)
{
    GPU *g = j->g; memset(w->s, 0, sizeof w->s);
    memcpy(w->s, &SHR(0xb030), j->usern * 4); w->s[j->usern] = w->mask0 = 0x4e650000 | n; w->s[124] = 0xdeadbeef; w->attr = (const float (*)[3][4])q->attr; w->ninterp = j->nin;
    w64(w, 126, n == 64 ? ~0ull : (1ull << n) - 1); w->done = 0; w->lit = 0;
    for (int i = 0; i < n; i++) { float x = X[i] + .5f, y = Y[i] + .5f; w->v[0].e[i] = q->i0 + q->ix * x + q->iy * y; w->v[1].e[i] = q->j0 + q->jx * x + q->jy * y; }
    wave(g, w, j->pc); if (!w->done) { gerr(g, "a pixel shader gave no colour"); return; }
    j->pixels += n;
    for (int i = 0; i < n; i++) if (w->lit >> i & 1) {
        uint8_t *p = j->out + ((size_t)Y[i] * j->pitch + X[i]) * j->bpp;
        if (j->fmt == 11) { float c[2] = {w->col[0].e[i], w->col[1].e[i]}; memcpy(p, c, 8); continue; }
        float a = w->col[3].e[i]; a = a > 0 ? a < 1 ? a : 1 : 0;
        for (int k = 0; k < 4; k++) if (j->mask >> k & 1) {
            float c = w->col[k].e[i]; int at = k == 3 ? 3 : 2 - k; c = c > 0 ? c < 1 ? c : 1 : 0;
            if (j->blend) c += p[at] / 255.0f * (1 - a);
            p[at] = (c < 1 ? c : 1) * 255 + .5f;
        }
    }
}
static void *part(void *v)
{
    GJob *j = v; Wave *w; int X[64], Y[64], n = 0; if (posix_memalign((void **)&w, 64, sizeof *w)) abort(); memset(w, 0, sizeof *w);
    for (int k = 0; k < j->n; k++) {
        Quad *q = j->q + k;
        for (int y = q->y0; y < q->y1; y++) if (y / 16 % j->parts == j->part)
            for (int x = q->x0; x < q->x1; x++) { X[n] = x; Y[n++] = y; if (n == 64) { shade(j, q, w, X, Y, n); n = 0; } }
        if (n) { shade(j, q, w, X, Y, n); n = 0; }
    }
    free(w); return NULL;
}
static float fl(uint32_t u) { union { uint32_t u; float f; } x = {u}; return x.f; }
static void box(int *r, uint32_t tl, uint32_t br)
{
    int x0 = tl & 0x7fff, y0 = tl >> 16 & 0x7fff, x1 = br & 0x7fff, y1 = br >> 16 & 0x7fff;
    if (x0 > r[0]) r[0] = x0;
    if (y0 > r[1]) r[1] = y0;
    if (x1 < r[2]) r[2] = x1;
    if (y1 < r[3]) r[3] = y1;
}
static void must(GPU *g, uint32_t is, uint32_t want, const char *n) { if (is != want) gerr(g, "%s is %08x, not %08x", n, is, want); }
static void draw(GPU *g, uint32_t count)
{
    /* how far past the edge a triangle may reach: four registers that belong together. After only some of them the laptop's chip lost whole draws, at random */
    int edge = g->edge; g->edge = 0; if (edge && edge != 15) { gerr(g, "PA_CL_GB_*: only %x of the four were written; a real chip may draw nothing", edge); return; }
    /* the compute units shaders may run on: with none of the chip's seven a real one waits for ever */
    if (!(SHR(0xb01c) & 0x7f) || !(SHR(0xb118) & 0x7f) || !(SHR(0xb01c) >> 16 & 63) || !(SHR(0xb118) >> 16 & 63)) gerr(g, "no compute unit for the shaders: %x %x", SHR(0xb01c), SHR(0xb118));
    must(g, count, 4, "corners"); must(g, UC(0x30908) & 63, 6, "VGT_PRIMITIVE_TYPE"); must(g, CTX(0x28aa0), 1, "VGT_INSTANCE_STEP_RATE_0");
    uint32_t info = CTX(0x28c70), att = CTX(0x28c74), a2 = CTX(0x28c68); int fmt = info >> 2 & 31, W = (a2 >> 14 & 0x3fff) + 1, H = (a2 & 0x3fff) + 1;
    int bpp = fmt == 10 ? 4 : 8, pitch = (CTX(0x287a0) & 0xffff) + 1; uint64_t at = (uint64_t)CTX(0x28c60) << 8 | (uint64_t)(CTX(0x28c64) & 255) << 40;
    if (!((fmt == 10 && (info >> 8 & 7) == 0 && (info >> 11 & 3) == 1) || (fmt == 11 && (info >> 8 & 7) == 7 && !(info >> 11 & 3)))) { gerr(g, "target format %08x", info); return; }
    must(g, att >> 18 & 31, 0, "target tiling"); must(g, info & (1u << 28 | 1u << 14 | 1u << 13), 0, "target compression");
    if (pitch < W || (pitch * bpp) % 256) gerr(g, "target pitch %d for %d", pitch, W);
    must(g, CTX(0x28808), 0xcc0010, "CB_COLOR_CONTROL"); must(g, CTX(0x28800) & 0xff, 0, "DB_DEPTH_CONTROL"); must(g, CTX(0x28234), 0, "PA_SU_HARDWARE_SCREEN_OFFSET");
    must(g, CTX(0x28714), fmt == 10 ? 4 : 2, "SPI_SHADER_COL_FORMAT"); must(g, CTX(0x286cc) & 0xffff, 2, "SPI_PS_INPUT_ENA");
    uint8_t *out = gmem(g, at, (uint64_t)pitch * bpp * (H - 1) + (uint64_t)W * bpp, "target"); if (!out || out == nowhere) return;
    uint64_t end = at + (uint64_t)pitch * bpp * H;
    if (meets(g->rd, g->nrd, at, end)) gerr(g, "drawing into %llx, which may still be read", (unsigned long long)at);
    span(g, g->wr, &g->nwr, at, end);
    uint32_t bl = CTX(0x28780); int blend = bl >> 30 & 1; if (blend) must(g, bl & 0x1fff, 1 | 5 << 8, "CB_BLEND0_CONTROL");
    int r[4] = {0, 0, W, H}; box(r, CTX(0x28030), CTX(0x28034)); box(r, CTX(0x28204), CTX(0x28208)); box(r, CTX(0x28240), CTX(0x28244)); box(r, CTX(0x28250), CTX(0x28254));
    int parset = (CTX(0x286c4) >> 1 & 31) + 1, nin = CTX(0x286d8) & 63; float xs = fl(CTX(0x2843c)), xo = fl(CTX(0x28440)), ys = fl(CTX(0x28444)), yo = fl(CTX(0x28448));
    int vun = SHR(0xb12c) >> 1 & 31, pun = SHR(0xb02c) >> 1 & 31; Wave *w; if (posix_memalign((void **)&w, 64, sizeof *w)) abort();
    Quad *q = calloc(g->instances, sizeof *q); long area = 0; int nq = 0; must(g, SHR(0xb128) >> 24 & 3, 1, "VS inputs");
    for (uint32_t i = 0; i < g->instances; i++) {
        memset(w, 0, sizeof *w); memcpy(w->s, &SHR(0xb130), vun * 4); w64(w, 126, 15); for (int k = 0; k < 4; k++) { w->v[0].w[k] = k; w->v[1].w[k] = i; }
        wave(g, w, (uint64_t)SHR(0xb120) << 8 | (uint64_t)(SHR(0xb124) & 255) << 40);
        float x[4], y[4]; for (int k = 0; k < 4; k++) { float W1 = w->pos[3].e[k]; if (!(W1 == 1)) { gerr(g, "a corner's w is %f", W1); goto out; } x[k] = w->pos[0].e[k] * xs + xo; y[k] = w->pos[1].e[k] * ys + yo; }
        if (fabsf(x[0] - x[2]) > .01f || fabsf(x[1] - x[3]) > .01f || fabsf(y[0] - y[1]) > .01f || fabsf(y[2] - y[3]) > .01f) { gerr(g, "not an upright rectangle: %f %f  %f %f  %f %f  %f %f", x[0], y[0], x[1], y[1], x[2], y[2], x[3], y[3]); goto out; }
        float gb = 32768; for (int k = 0; k < 4; k += 3) if (fabsf(x[k]) > gb || fabsf(y[k]) > gb) gerr(g, "a corner at %f %f", x[k], y[k]);
        Quad *o = q + nq; o->x0 = ceilf(roundf(x[0] * 256) / 256 - .5f); o->x1 = ceilf(roundf(x[1] * 256) / 256 - .5f); o->y0 = ceilf(roundf(y[0] * 256) / 256 - .5f); o->y1 = ceilf(roundf(y[2] * 256) / 256 - .5f);
        if (o->x0 < r[0]) o->x0 = r[0];
        if (o->y0 < r[1]) o->y0 = r[1];
        if (o->x1 > r[2]) o->x1 = r[2];
        if (o->y1 > r[3]) o->y1 = r[3];
        if (o->x0 >= o->x1 || o->y0 >= o->y1) continue;
        /* corners 0, 1 and 2 carry the values: i runs along x, j along y */
        o->ix = 1 / (x[1] - x[0]); o->i0 = -x[0] * o->ix; o->jy = 1 / (y[2] - y[0]); o->j0 = -y[0] * o->jy;
        for (int n = 0; n < nin; n++) { uint32_t c = CTX(0x28644 + n * 4); int pa = c & 31; if (pa >= parset || !(w->parset >> pa & 1)) { gerr(g, "attribute %d is not exported", n); continue; }
            for (int k = 0; k < 3; k++) for (int e = 0; e < 4; e++) o->attr[n][k][e] = w->par[pa][e].e[c >> 10 & 1 ? 0 : k]; }
        area += (long)(o->x1 - o->x0) * (o->y1 - o->y0); nq++;
    }
    int T = area > 20000 ? 4 : 1; GJob j[4]; pthread_t t[4];
    /* which textures the draw reads: the ones its table lists, looked at once for the whole draw */
    for (int k = 0; k < T; k++) {
        j[k] = (GJob){.g = g, .q = q, .n = nq, .part = k, .parts = T, .pc = (uint64_t)SHR(0xb020) << 8 | (uint64_t)(SHR(0xb024) & 255) << 40, .out = out, .pitch = pitch, .bpp = bpp, .fmt = fmt,
                     .blend = blend, .mask = CTX(0x28238) & CTX(0x2823c) & 15, .nin = nin, .usern = pun};
        if (k) pthread_create(t + k, NULL, part, j + k);
    }
    part(j); for (int k = 1; k < T; k++) pthread_join(t[k], NULL);
    for (int k = 0; k < T; k++) g->pixels += j[k].pixels;
    g->draws++;
out:
    free(q); free(w);
}
/* the tables a draw points at, as its shader will load them: used for the order of drawing and reading */
static void reads(GPU *g)
{
    const uint32_t *c = gmem(g, (uint64_t)SHR(0xb020) << 8, 16384, "program"); uint64_t tab = SHR(0xb038) | (g->base >> 32) << 32;
    for (int i = 0; i < 4095; i++) {
        if (c[i] == 0xbf810000) break;
        if (c[i] >> 26 == 0x30 && (c[i] >> 18 & 255) == 3 && c[i] >> 17 & 1) {
            uint32_t o = c[i + 1] & 0x1fffff; if (o % 96) { gerr(g, "a texture's place %x", o); continue; }
            const uint32_t *t = gmem(g, tab + o, 32, "table"); uint64_t a = (uint64_t)t[0] << 8 | (uint64_t)(t[1] & 255) << 40; int df = t[1] >> 20 & 63;
            uint64_t n = (uint64_t)((t[4] >> 13 & 0xffff) + 1) * (df == 1 ? 1 : df == 10 ? 4 : 8) * ((t[2] >> 14 & 0x3fff) + 1);
            if (meets(g->wr, g->nwr, a, a + n)) gerr(g, "reading %llx, which may still be drawn", (unsigned long long)a);
            span(g, g->rd, &g->nrd, a, a + n); i++;
        }
    }
}

/* ------------------------------------------------------------------ the front end: packets */
static void packets(GPU *g, const uint32_t *w, uint32_t n, int ring);
static void setregs(GPU *g, uint32_t *to, uint32_t at, const uint32_t *b, uint32_t n, uint32_t most, const char *w)
{
    for (uint32_t i = 0; i < n; i++) if (to == g->ctx && at + i - 0x2fa < 4) g->edge |= 1 << (at + i - 0x2fa);
    for (uint32_t i = 0; i < n; i++) if (at + i < most) to[at + i] = b[i]; else gerr(g, "%s register %x", w, at + i);
}
static void leftovers(GPU *g);
static void packet(GPU *g, int op, const uint32_t *b, uint32_t n, int ring)
{
    uint64_t a; uint32_t *m;
    switch (op) {
    case 0x10: case 0x28: case 0x42: case 0x4a: case 0x11: break;
    case 0x12: memcpy(g->ctx, g->clear, sizeof g->ctx); break;
    case 0x69: setregs(g, g->ctx, b[0] & 0xffff, b + 1, n - 1, 0x1000, "context"); break;
    case 0x76: setregs(g, g->sh, b[0] & 0xffff, b + 1, n - 1, 0x1000, "shader"); break;
    case 0x79: if (b[0] >> 16) gerr(g, "SET_UCONFIG_REG with an index: %x", b[0]);        /* firmware from ME 26 on takes one only in 0x7a; a real chip stopped here */
        setregs(g, g->uc, b[0], b + 1, n - 1, 0x4000, "user"); break;
    case 0x7a: if (b[0] != 0x10000242 && b[0] != 0x40000258) gerr(g, "SET_UCONFIG_REG_INDEX %x", b[0]);
        setregs(g, g->uc, b[0] & 0xffff, b + 1, n - 1, 0x4000, "user"); break;
    case 0x2f: g->instances = b[0]; break;
    case 0x2d: must(g, b[1], 2, "DRAW_INDEX_AUTO"); reads(g); draw(g, b[0]); break;
    case 0x46: if ((b[0] & 63) == 0x2e) g->flushed |= 1; break;
    case 0x49:
        a = b[2] | (uint64_t)b[3] << 32; m = gmem(g, a, 4, "note"); if ((b[0] & 63) != 0x14 || b[1] >> 29 != 1) gerr(g, "RELEASE_MEM %08x %08x", b[0], b[1]);
        *m = b[4]; g->flushed |= 2; if (ring) { g->nwr = g->nrd = 0; } break;
    case 0x3c:
        a = b[1] | (uint64_t)b[2] << 32; m = gmem(g, a, 4, "wait"); if ((b[0] & 0x17) != 0x13 || (*m & b[4]) != (b[3] & b[4])) gerr(g, "a wait that never ends: %x is %x, not %x", b[0], *m, b[3]);
        if (g->flushed & 2) { g->nwr = g->nrd = 0; g->settles++; } g->flushed = 0; break;
    case 0x58: break;
    case 0x37: a = b[1] | (uint64_t)b[2] << 32; m = gmem(g, a, 4, "a word written"); if (n != 4 || b[0] != 0x100500) gerr(g, "WRITE_DATA %08x", b[0]); *m = b[3]; break;
    case 0x3f:
        a = b[0] | (uint64_t)b[1] << 32; if (!ring) { gerr(g, "a buffer inside a buffer"); break; }
        m = gmem(g, a, (uint64_t)(b[2] & 0xfffff) * 4, "commands"); if (b[2] & 7) gerr(g, "a buffer of %u words", b[2]);
        if (m && m != (void *)nowhere) leftovers(g), packets(g, m, b[2] & 0xfffff, 0);
        break;
    default: gerr(g, "packet %02x", op);
    }
}
static void leftovers(GPU *g)        /* what another program set before: these two kinds of registers keep their values, and no command clears them */
{
    for (uint32_t i = 0; i < 0x1000; i++) g->sh[i] = (0x5a000000 ^ i * 0x01000193) | 0x80;
    for (uint32_t i = 0; i < 0x4000; i++) g->uc[i] = (0x5a000000 ^ i * 0x01000193) | 0x80;
}
static void packets(GPU *g, const uint32_t *w, uint32_t n, int ring)
{
    for (uint32_t i = 0; i < n;) {
        uint32_t h = w[i], k = (h >> 16 & 0x3fff) + 1;
        if (h == 0xffff1000) { i++; continue; }
        if (h >> 30 != 3 || i + 1 + k > n) { gerr(g, "no packet: %08x at word %u of %u", h, i, n); return; }
        packet(g, h >> 8 & 255, w + i + 1, k, ring); i += 1 + k;
    }
}
