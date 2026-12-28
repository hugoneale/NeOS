// Soda in the glass strip: a real 3D fluid. FLIP (Zhu and Bridson 2005) on a staggered grid, pressure by conjugate gradients,
// bubbles as bodies of gas with their own volume that rise by the lift of the soda, drag it along, join and burst.
// cc -O3 -fopenmp soda.c -lm -o soda ;  ./soda FRAMES OUTDIR
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <stdint.h>
#define T0 (-2.32f)
#define T1 (2.32f)
#define CORE .68f
static int nx, ny, nz, nc; static float H, OX, OY, OZ;
static float *phs, *tg, *u, *v, *w, *u0, *v0, *w0, *wu, *wv, *ww, *F, *mk, *gas, *fld;
static uint8_t *solid, *val, *val2; static int *pidx, *cnt;
#define ID(i, j, k) (((k) * ny + (j)) * nx + (i))
typedef struct { float x[3], v[3]; } P;
static P *ps; static int np;
typedef struct { float x[3], v[3], r, age, top, ph; int live, site; } Bub;
#define NB 400
static Bub bs[NB];
#define NS 64
static float site_t[NS], site_o[NS], site_next[NS], site_r[NS];
static float G = 3.0f, KC = .80f, PUMP = .13f, DRAG = .9f, FLIPR = .96f;
static uint32_t rs = 12345; static float rnd(void) { rs = rs * 1664525u + 1013904223u; return (rs >> 8) / 16777216.0f; }

static void frame(float t, float *c, float *D, float *A, float *B, float *ra, float *rb) {
    c[0] = t + .26f * sinf(3 * t); c[1] = .34f * sinf(2.1f * t + .6f) + .09f * sinf(4.3f * t + 1); c[2] = .20f * cosf(2.6f * t);
    float d[3] = {1 + .78f * cosf(3 * t), .714f * cosf(2.1f * t + .6f) + .387f * cosf(4.3f * t + 1), -.52f * sinf(2.6f * t)};
    float l = sqrtf(d[0] * d[0] + d[1] * d[1] + d[2] * d[2]); for (int i = 0; i < 3; i++) D[i] = d[i] / l;
    float up[3] = {-D[0] * D[2], -D[1] * D[2], 1 - D[2] * D[2]}; l = sqrtf(up[0] * up[0] + up[1] * up[1] + up[2] * up[2]); for (int i = 0; i < 3; i++) up[i] /= l;
    float side[3] = {D[1] * up[2] - D[2] * up[1], D[2] * up[0] - D[0] * up[2], D[0] * up[1] - D[1] * up[0]};
    float tw = t * 2.7f + .5f, cs = cosf(tw), sn = sinf(tw);
    for (int i = 0; i < 3; i++) A[i] = side[i] * cs + up[i] * sn;
    B[0] = D[1] * A[2] - D[2] * A[1]; B[1] = D[2] * A[0] - D[0] * A[2]; B[2] = D[0] * A[1] - D[1] * A[0];
    *ra = (.25f + .02f * sinf(5 * t)) * CORE; *rb = .105f * CORE;
}
// a value of a field kept at the middles of the cells, at a place in grid measure
static inline float samp(const float *f, float gx, float gy, float gz) {
    gx -= .5f; gy -= .5f; gz -= .5f;
    if (gx < 0) gx = 0; if (gy < 0) gy = 0; if (gz < 0) gz = 0; if (gx > nx - 1.001f) gx = nx - 1.001f; if (gy > ny - 1.001f) gy = ny - 1.001f; if (gz > nz - 1.001f) gz = nz - 1.001f;
    int i = (int)gx, j = (int)gy, k = (int)gz; float a = gx - i, b = gy - j, c = gz - k; const float *q = f + ID(i, j, k); int sy = nx, sz = nx * ny;
    return ((q[0] * (1 - a) + q[1] * a) * (1 - b) + (q[sy] * (1 - a) + q[sy + 1] * a) * b) * (1 - c) + ((q[sz] * (1 - a) + q[sz + 1] * a) * (1 - b) + (q[sz + sy] * (1 - a) + q[sz + sy + 1] * a) * b) * c;
}
static inline void vel(const float *U, const float *V, const float *W, const float *g, float *o) {
    o[0] = samp(U, g[0] + .5f, g[1], g[2]); o[1] = samp(V, g[0], g[1] + .5f, g[2]); o[2] = samp(W, g[0], g[1], g[2] + .5f);
}
static inline void togrid(const float *x, float *g) { g[0] = (x[0] - OX) / H; g[1] = (x[1] - OY) / H; g[2] = (x[2] - OZ) / H; }
static void grad(const float *f, const float *g, float *o) {
    o[0] = samp(f, g[0] + .5f, g[1], g[2]) - samp(f, g[0] - .5f, g[1], g[2]); o[1] = samp(f, g[0], g[1] + .5f, g[2]) - samp(f, g[0], g[1] - .5f, g[2]);
    o[2] = samp(f, g[0], g[1], g[2] + .5f) - samp(f, g[0], g[1], g[2] - .5f);
    float l = sqrtf(o[0] * o[0] + o[1] * o[1] + o[2] * o[2]) + 1e-9f; o[0] /= l; o[1] /= l; o[2] /= l;
}
// keeps a ball of radius r (world) inside the glass; takes the speed into the wall away
static void inside(float *x, float *vv, float r) {
    float g[3], n[3]; togrid(x, g); float d = samp(phs, g[0], g[1], g[2]) + r;
    if (d > 0) { grad(phs, g, n); for (int i = 0; i < 3; i++) x[i] -= n[i] * d; float vn = vv[0] * n[0] + vv[1] * n[1] + vv[2] * n[2]; if (vn > 0) for (int i = 0; i < 3; i++) vv[i] -= n[i] * vn; }
}
static void splat(float *f, float *wt, float gx, float gy, float gz, float val) {
    gx -= .5f; gy -= .5f; gz -= .5f; int i = (int)floorf(gx), j = (int)floorf(gy), k = (int)floorf(gz);
    if (i < 0 || j < 0 || k < 0 || i > nx - 2 || j > ny - 2 || k > nz - 2) return;
    float a = gx - i, b = gy - j, c = gz - k;
    for (int q = 0; q < 8; q++) { float wq = ((q & 1) ? a : 1 - a) * ((q & 2) ? b : 1 - b) * ((q & 4) ? c : 1 - c); int id = ID(i + (q & 1), j + ((q >> 1) & 1), k + (q >> 2)); f[id] += wq * val; wt[id] += wq; }
}
static float *r_, *z_, *s_, *p_, *as_; static int *cells; static int nf;
static void applyA(const float *x, float *y) {
    #pragma omp parallel for
    for (int n = 0; n < nf; n++) {
        int c = cells[n]; const int nb[6] = {c - 1, c + 1, c - nx, c + nx, c - nx * ny, c + nx * ny}; float d = 0, o = 0;
        for (int q = 0; q < 6; q++) if (!solid[nb[q]]) { d += 1; if (pidx[nb[q]] >= 0) o += x[pidx[nb[q]]]; }
        y[n] = d * x[n] - o;
    }
}
static void step(float dt) {
    float hs = dt / H;                                                          // speeds are kept in world units; a step moves hs cells per unit
    // 1 the soda moves
    #pragma omp parallel for
    for (int n = 0; n < np; n++) {
        P *p = ps + n; float g[3], a[3], b[3], m[3]; togrid(p->x, g); vel(u, v, w, g, a);
        for (int i = 0; i < 3; i++) m[i] = g[i] + a[i] * hs * .5f; vel(u, v, w, m, b);
        for (int i = 0; i < 3; i++) p->x[i] += b[i] * dt;
        inside(p->x, p->v, .3f * H);
    }
    // what leaves at the right end comes in again at the left, in the same place of the cut
    for (int n = 0; n < np; n++) {
        P *p = ps + n; float g[3]; togrid(p->x, g); float t = samp(tg, g[0], g[1], g[2]);
        if (t > T1 - .10f) {
            float c[3], D[3], A[3], B[3], ra, rb; frame(t, c, D, A, B, &ra, &rb);
            float o[3] = {p->x[0] - c[0], p->x[1] - c[1], p->x[2] - c[2]};
            float a = (o[0] * A[0] + o[1] * A[1] + o[2] * A[2]) / ra, b = (o[0] * B[0] + o[1] * B[1] + o[2] * B[2]) / rb;
            float vd = p->v[0] * D[0] + p->v[1] * D[1] + p->v[2] * D[2], va = p->v[0] * A[0] + p->v[1] * A[1] + p->v[2] * A[2], vb = p->v[0] * B[0] + p->v[1] * B[1] + p->v[2] * B[2];
            float t2 = T0 + .07f + (t - (T1 - .10f)) + rnd() * .03f; frame(t2, c, D, A, B, &ra, &rb);
            for (int i = 0; i < 3; i++) { p->x[i] = c[i] + A[i] * a * ra * .9f + B[i] * b * rb * .9f; p->v[i] = D[i] * vd + A[i] * va + B[i] * vb; }
            inside(p->x, p->v, .3f * H);
        }
    }
    // 2 their speeds onto the grid
    memset(u, 0, nc * 4); memset(v, 0, nc * 4); memset(w, 0, nc * 4); memset(wu, 0, nc * 4); memset(wv, 0, nc * 4); memset(ww, 0, nc * 4); memset(cnt, 0, nc * 4);
    for (int n = 0; n < np; n++) {
        P *p = ps + n; float g[3]; togrid(p->x, g);
        splat(u, wu, g[0] + .5f, g[1], g[2], p->v[0]); splat(v, wv, g[0], g[1] + .5f, g[2], p->v[1]); splat(w, ww, g[0], g[1], g[2] + .5f, p->v[2]);
        int i = (int)g[0], j = (int)g[1], k = (int)g[2]; if (i > 0 && j > 0 && k > 0 && i < nx - 1 && j < ny - 1 && k < nz - 1) cnt[ID(i, j, k)]++;
    }
    nf = 0;
    for (int c = 0; c < nc; c++) {
        u[c] = wu[c] > 1e-6f ? u[c] / wu[c] : 0; v[c] = wv[c] > 1e-6f ? v[c] / wv[c] : 0; w[c] = ww[c] > 1e-6f ? w[c] / ww[c] : 0;
        pidx[c] = -1; if (cnt[c] > 0 && !solid[c]) { pidx[c] = nf; cells[nf++] = c; }
        mk[c] = pidx[c] >= 0 ? 1.0f : 0.0f;
    }
    memcpy(u0, u, nc * 4); memcpy(v0, v, nc * 4); memcpy(w0, w, nc * 4);
    // 3 weight, the pump, rubbing on the glass; soda with gas in it is lighter
    #pragma omp parallel for
    for (int k = 1; k < nz - 1; k++) for (int j = 1; j < ny - 1; j++) for (int i = 1; i < nx - 1; i++) {
        int c = ID(i, j, k), cu = c - 1, cv = c - nx, cw = c - nx * ny;
        float lu = 1 - .5f * (gas[c] + gas[cu]), lv = 1 - .5f * (gas[c] + gas[cv]), lw = 1 - .5f * (gas[c] + gas[cw]);
        float near = phs[c] > -3 * H ? DRAG : DRAG * .25f, k_ = 1 / (1 + near * dt);
        u[c] = (u[c] + .5f * (F[c * 3] + F[cu * 3]) * dt * (lu < .2f ? .2f : lu)) * k_;
        v[c] = (v[c] + .5f * (F[c * 3 + 1] + F[cv * 3 + 1]) * dt * (lv < .2f ? .2f : lv) + G * dt * (1 - (lv < .2f ? .2f : lv))) * k_;
        w[c] = (w[c] + .5f * (F[c * 3 + 2] + F[cw * 3 + 2]) * dt * (lw < .2f ? .2f : lw)) * k_;
        if (solid[c] || solid[cu]) u[c] = 0; if (solid[c] || solid[cv]) v[c] = 0; if (solid[c] || solid[cw]) w[c] = 0;
    }
    // 4 pressure: no soda is made or lost in any cell
    #pragma omp parallel for
    for (int n = 0; n < nf; n++) {
        int c = cells[n]; float fl = (u[c + 1] - u[c] + v[c + nx] - v[c] + w[c + nx * ny] - w[c]) * hs;
        float crowd = cnt[c] > 12 ? (cnt[c] - 12) * .02f : 0; if (crowd > .3f) crowd = .3f;
        r_[n] = -fl + crowd; p_[n] = 0;
    }
    {   // conjugate gradients, the diagonal as the first guess of the inverse
        float *x = p_; double rz = 0;
        #pragma omp parallel for reduction(+:rz)
        for (int n = 0; n < nf; n++) { int c = cells[n]; const int nb[6] = {c - 1, c + 1, c - nx, c + nx, c - nx * ny, c + nx * ny}; float d = 0; for (int q = 0; q < 6; q++) d += !solid[nb[q]]; if (d < 1) d = 1; as_[n] = 1 / d; z_[n] = r_[n] * as_[n]; s_[n] = z_[n]; rz += (double)r_[n] * z_[n]; }
        double r0 = rz; float *y = wu;                                         // wu is free now
        for (int it = 0; it < 300 && rz > 1e-9 * r0 + 1e-12; it++) {
            applyA(s_, y); double sy = 0;
            #pragma omp parallel for reduction(+:sy)
            for (int n = 0; n < nf; n++) sy += (double)s_[n] * y[n];
            float al = (float)(rz / (sy + 1e-30)); double rz2 = 0;
            #pragma omp parallel for reduction(+:rz2)
            for (int n = 0; n < nf; n++) { x[n] += al * s_[n]; r_[n] -= al * y[n]; z_[n] = r_[n] * as_[n]; rz2 += (double)r_[n] * z_[n]; }
            float be = (float)(rz2 / (rz + 1e-30)); rz = rz2;
            #pragma omp parallel for
            for (int n = 0; n < nf; n++) s_[n] = z_[n] + be * s_[n];
        }
    }
    memset(val, 0, nc);
    #pragma omp parallel for
    for (int k = 1; k < nz - 1; k++) for (int j = 1; j < ny - 1; j++) for (int i = 1; i < nx - 1; i++) {
        int c = ID(i, j, k), nb[3] = {c - 1, c - nx, c - nx * ny}; float pc = pidx[c] >= 0 ? p_[pidx[c]] : 0; float *f[3] = {u, v, w}; uint8_t ok = 0;
        for (int q = 0; q < 3; q++) { int o = nb[q]; if (solid[c] || solid[o]) continue; if (pidx[c] < 0 && pidx[o] < 0) continue;
            float po = pidx[o] >= 0 ? p_[pidx[o]] : 0; f[q][c] -= (pc - po) / hs; ok |= 1 << q; }
        val[c] = ok;
    }
    // 5 the speeds are carried a few cells out into the air, so that the surface moves with what is under it
    for (int sweep = 0; sweep < 3; sweep++) {
        memcpy(val2, val, nc);
        #pragma omp parallel for
        for (int k = 2; k < nz - 2; k++) for (int j = 2; j < ny - 2; j++) for (int i = 2; i < nx - 2; i++) {
            int c = ID(i, j, k); if (phs[c] > 2 * H) continue; float *f[3] = {u, v, w}; const int nb[6] = {c - 1, c + 1, c - nx, c + nx, c - nx * ny, c + nx * ny};
            for (int q = 0; q < 3; q++) if (!(val[c] & (1 << q))) { float sm = 0; int n = 0; for (int e = 0; e < 6; e++) if (val[nb[e]] & (1 << q)) { sm += f[q][nb[e]]; n++; } if (n) { f[q][c] = sm / n; val2[c] |= 1 << q; } }
        }
        memcpy(val, val2, nc);
    }
    // 6 back to the soda: mostly the change of speed (FLIP), a little the speed itself (PIC), which stands for its thickness
    #pragma omp parallel for
    for (int n = 0; n < np; n++) {
        P *p = ps + n; float g[3], a[3], b[3]; togrid(p->x, g); vel(u, v, w, g, a); vel(u0, v0, w0, g, b);
        for (int i = 0; i < 3; i++) p->v[i] = FLIPR * (p->v[i] + a[i] - b[i]) + (1 - FLIPR) * a[i];
    }
    // 7 the gas
    memset(gas, 0, nc * 4);
    for (int n = 0; n < NS; n++) {
        site_next[n] -= dt; if (site_next[n] > 0) continue;
        float c[3], D[3], A[3], B[3], ra, rb; frame(site_t[n], c, D, A, B, &ra, &rb);
        float a = -A[1] * ra, b = -B[1] * rb, l = sqrtf(a * a + b * b) + 1e-6f, an = atan2f(b / l, a / l) + site_o[n], r = site_r[n] * (.8f + .4f * rnd());
        float x[3]; for (int i = 0; i < 3; i++) x[i] = c[i] + A[i] * cosf(an) * (ra - r * 1.2f) + B[i] * sinf(an) * (rb - r * 1.2f);
        float g[3]; togrid(x, g); site_next[n] = .15f + rnd() * .35f + site_r[n] * 12;
        if (samp(mk, g[0], g[1], g[2]) < .9f) continue;                         // the place is dry now
        for (int q = 0; q < NB; q++) if (!bs[q].live) { Bub *e = bs + q; memset(e, 0, sizeof *e); memcpy(e->x, x, 12); e->r = r; e->live = 1; e->ph = rnd() * 6.28f; e->site = n; break; }
    }
    for (int n = 0; n < NB; n++) {
        Bub *e = bs + n; if (!e->live) continue; float g[3], ul[3]; togrid(e->x, g); vel(u, v, w, g, ul);
        float wet = samp(mk, g[0], g[1], g[2]); e->age += dt;
        // the lift is against the push that the soda itself feels; a bubble comes quickly to the speed where drag holds the lift: slow and
        // by the square of its size when small (Stokes), by the root when large (Davies and Taylor 1950)
        float f[3] = {samp(F, 0, 0, 0), 0, 0}; int c = ID((int)g[0], (int)g[1], (int)g[2]); f[0] = F[c * 3]; f[1] = F[c * 3 + 1]; f[2] = F[c * 3 + 2];
        float fl = sqrtf(f[0] * f[0] + f[1] * f[1] + f[2] * f[2]) + 1e-6f, vt = fminf(450 * e->r * e->r * fl, .71f * sqrtf(fl * e->r));
        // middling bubbles do not rise straight: they sway from side to side (the wake sheds to alternate sides)
        float sway = e->r > .008f ? .35f * vt * sinf(e->ph + e->age * (2.2f + .02f / e->r)) : 0;
        float D[3], cc[3], A[3], B[3], ra, rb; frame(samp(tg, g[0], g[1], g[2]), cc, D, A, B, &ra, &rb);
        float tgt[3]; for (int i = 0; i < 3; i++) tgt[i] = ul[i] - f[i] / fl * vt + D[i] * sway;
        if (wet < .55f) {                                                       // at the surface: it rests under the skin, then the skin breaks
            e->top += dt; for (int i = 0; i < 3; i++) tgt[i] = ul[i];
            if (e->top > .25f + 14 * e->r + .5f * (n % 7) / 7.f) { e->live = 0;
                // the burst: the hollow closes, the soda round it falls in
                for (int q = 0; q < np; q += 1) { P *p = ps + q; float dx = p->x[0] - e->x[0], dy = p->x[1] - e->x[1], dz = p->x[2] - e->x[2], d2 = dx * dx + dy * dy + dz * dz, R = e->r * 2.5f; if (d2 < R * R) { float d = sqrtf(d2) + 1e-6f, s = -.25f * (1 - d / R); p->v[0] += dx / d * s; p->v[1] += dy / d * s - .1f * (1 - d / R); p->v[2] += dz / d * s; } }
                continue; }
        } else e->top = 0;
        float k = 1 - expf(-dt / .03f); for (int i = 0; i < 3; i++) { e->v[i] += (tgt[i] - e->v[i]) * k; e->x[i] += e->v[i] * dt; }
        inside(e->x, e->v, e->r * 1.05f);
        togrid(e->x, g); float tt = samp(tg, g[0], g[1], g[2]); if (tt > T1 - .14f || tt < T0 + .05f || e->age > 60) { e->live = 0; continue; }
        // its room in the soda: the cells round it hold that much less soda
        float vol = 4.19f * e->r * e->r * e->r / (H * H * H); int R = (int)(e->r / H) + 1; float tot = 0;
        for (int pass = 0; pass < 2; pass++) for (int dz = -R; dz <= R; dz++) for (int dy = -R; dy <= R; dy++) for (int dx = -R; dx <= R; dx++) {
            float d2 = dx * dx + dy * dy + dz * dz; if (d2 > R * R + .5f) continue; int c2 = ID((int)g[0] + dx, (int)g[1] + dy, (int)g[2] + dz); if (c2 < 0 || c2 >= nc) continue;
            if (pass == 0) tot += 1; else gas[c2] += vol / tot * 1.0f; }
    }
    for (int a = 0; a < NB; a++) if (bs[a].live) for (int b = a + 1; b < NB; b++) if (bs[b].live) {   // two that touch become one of both volumes
        float dx = bs[a].x[0] - bs[b].x[0], dy = bs[a].x[1] - bs[b].x[1], dz = bs[a].x[2] - bs[b].x[2], rr = (bs[a].r + bs[b].r) * .85f;
        if (dx * dx + dy * dy + dz * dz < rr * rr) { float va = bs[a].r * bs[a].r * bs[a].r, vb = bs[b].r * bs[b].r * bs[b].r, s = va + vb;
            for (int i = 0; i < 3; i++) { bs[a].x[i] = (bs[a].x[i] * va + bs[b].x[i] * vb) / s; bs[a].v[i] = (bs[a].v[i] * va + bs[b].v[i] * vb) / s; }
            bs[a].r = cbrtf(s); if (bs[a].r > .03f) bs[a].r = .03f; bs[b].live = 0; }
    }
    for (int c = 0; c < nc; c++) if (gas[c] > .8f) gas[c] = .8f;
}
int main(int argc, char **argv) {
    int frames = atoi(argv[1]); const char *out = argv[2]; int warm = argc > 3 ? atoi(argv[3]) : 60; float fill = argc > 4 ? atof(argv[4]) : .52f;
    FILE *f = fopen("/tmp/bl/geo.bin", "rb"); int n3[3]; float h4[4]; fread(n3, 4, 3, f); fread(h4, 4, 4, f);
    nx = n3[0]; ny = n3[1]; nz = n3[2]; nc = nx * ny * nz; H = h4[0]; OX = h4[1]; OY = h4[2]; OZ = h4[3];
    float **all[] = {&phs, &tg, &u, &v, &w, &u0, &v0, &w0, &wu, &wv, &ww, &mk, &gas, &fld}; for (int i = 0; i < 14; i++) *all[i] = calloc(nc, 4);
    F = calloc(nc * 3, 4); solid = calloc(nc, 1); val = calloc(nc, 1); val2 = calloc(nc, 1); pidx = malloc(nc * 4); cnt = calloc(nc, 4);
    fread(phs, 4, nc, f); fread(tg, 4, nc, f); fclose(f);
    int inside_n = 0; for (int c = 0; c < nc; c++) { solid[c] = phs[c] >= 0; inside_n += !solid[c]; }
    for (int k = 0; k < nz; k++) for (int j = 0; j < ny; j++) for (int i = 0; i < nx; i++) if (!i || !j || !k || i == nx - 1 || j == ny - 1 || k == nz - 1) solid[ID(i, j, k)] = 1;
    cells = malloc(inside_n * 4); r_ = malloc(inside_n * 4); z_ = malloc(inside_n * 4); s_ = malloc(inside_n * 4); p_ = malloc(inside_n * 4); as_ = malloc(inside_n * 4);
    ps = malloc(sizeof(P) * inside_n * 9); np = 0;
    for (int k = 0; k < nz; k++) for (int j = 0; j < ny; j++) for (int i = 0; i < nx; i++) {
        int c = ID(i, j, k); if (phs[c] > 3 * H) continue; float cc[3], D[3], A[3], B[3], ra, rb, t = tg[c]; frame(t, cc, D, A, B, &ra, &rb);
        // the soda feels its weight, less most of the part that would pull it along the strip, and the pump that drives it along
        F[c * 3] = KC * G * D[1] * D[0] + PUMP * D[0]; F[c * 3 + 1] = -G + KC * G * D[1] * D[1] + PUMP * D[1]; F[c * 3 + 2] = KC * G * D[1] * D[2] + PUMP * D[2];
        if (solid[c] || t < T0 + .05f || t > T1 - .12f) continue;
        float e = sqrtf(A[1] * A[1] * ra * ra + B[1] * B[1] * rb * rb), lev = cc[1] - e + 2 * e * fill;
        for (int q = 0; q < 8; q++) { float x[3] = {OX + (i + (q & 1) * .5f + rnd() * .5f) * H, OY + (j + ((q >> 1) & 1) * .5f + rnd() * .5f) * H, OZ + (k + (q >> 2) * .5f + rnd() * .5f) * H};
            if (x[1] < lev) { P *p = ps + np++; memcpy(p->x, x, 12); for (int a = 0; a < 3; a++) p->v[a] = D[a] * .12f; } }
    }
    for (int n = 0; n < NS; n++) { site_t[n] = -1.95f + 3.9f * (n + rnd()) / NS; site_o[n] = (rnd() - .5f) * 1.6f; site_next[n] = rnd() * 2; site_r[n] = .008f + .020f * rnd() * rnd(); }
    fprintf(stderr, "%d cells inside, %d parts of soda\n", inside_n, np);
    for (int fr = -warm; fr < frames; fr++) {
        for (int s = 0; s < 2; s++) step(1 / 60.f);
        if (fr < 0) continue;
        // the soda as a smooth field for the surface: each part is a soft ball
        memset(fld, 0, nc * 4);
        for (int n = 0; n < np; n++) { float g[3]; togrid(ps[n].x, g); int i = (int)(g[0] - .5f), j = (int)(g[1] - .5f), k = (int)(g[2] - .5f); if (i < 2 || j < 2 || k < 2 || i > nx - 4 || j > ny - 4 || k > nz - 4) continue;
            for (int dz = -1; dz <= 2; dz++) for (int dy = -1; dy <= 2; dy++) for (int dx = -1; dx <= 2; dx++) { float ax = i + dx + .5f - g[0], ay = j + dy + .5f - g[1], az = k + dz + .5f - g[2], d2 = (ax * ax + ay * ay + az * az) / 4.0f; if (d2 < 1) { float q = 1 - d2; fld[ID(i + dx, j + dy, k + dz)] += q * q * q; } } }
        char nm[256]; sprintf(nm, "%s/f%04d.bin", out, fr); f = fopen(nm, "wb"); uint8_t *row = malloc(nc);
        for (int c = 0; c < nc; c++) { float q = fld[c] * 40; row[c] = q > 255 ? 255 : (uint8_t)q; } fwrite(row, 1, nc, f); fclose(f); free(row);
        sprintf(nm, "%s/b%04d.txt", out, fr); f = fopen(nm, "w"); int live = 0;
        for (int n = 0; n < NB; n++) if (bs[n].live) { Bub *e = bs + n; fprintf(f, "%d %f %f %f %f %f %f %f %f\n", n, e->x[0], e->x[1], e->x[2], e->r, e->v[0], e->v[1], e->v[2], e->top); live++; } fclose(f);
        double ke = 0, mx = 0; for (int n = 0; n < np; n++) { double s = ps[n].v[0] * ps[n].v[0] + ps[n].v[1] * ps[n].v[1] + ps[n].v[2] * ps[n].v[2]; ke += s; if (s > mx) mx = s; }
        if (fr % 10 == 0) fprintf(stderr, "frame %d: %d cells of soda, rms speed %.3f, top %.2f, %d bubbles\n", fr, nf, sqrt(ke / np), sqrt(mx), live);
    }
    return 0;
}
