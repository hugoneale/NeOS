/* One buffer of commands on gcn.h, outside QEMU: for record.py.   cc -O3 -shared -fPIC -o libplay.so play.c -lm -lpthread */
#pragma GCC optimize("O3")
#pragma GCC target("avx2")
#include "gcn.h"
/* mem: the chip's memory from address base on; clear: what a cleared state is, n words of packets. Returns the number of complaints */
int play(uint8_t *mem, uint64_t base, uint64_t size, uint64_t ib, uint32_t words, const uint32_t *clear, uint32_t n, const char *log)
{
    GPU *g = calloc(1, sizeof *g); g->log = fopen(log, "w"); g->vram = mem; g->base = g->low = base; g->size = size; g->high = base + size;
    for (uint32_t i = 0; i < n;) { uint32_t k = (clear[i] >> 16 & 0x3fff) + 1; if ((clear[i] >> 8 & 255) == 0x69) setregs(g, g->clear, clear[i + 1], clear + i + 2, k - 1, 0x1000, "cleared"); i += 1 + k; }
    leftovers(g); packets(g, (uint32_t *)(mem + (ib - base)), words, 0); int e = g->errors; fprintf(g->log, "%ld draws, %ld pixels, %d complaints\n", g->draws, g->pixels, e); fclose(g->log); free(g); return e;
}
