/* The graphics inside AMD's Ryzen 5000 processors called Lucienne (PCI 1002:164c), as far as gpu/amd.p talks to it: a stand-in for tests, not a
 * model of the whole chip. The security processor takes its ring and the firmware, the clock part and the front end must be started in order,
 * and gcn.h draws. Its memory is a file (shared with the test, which looks at the pictures) that lies at 8 GiB in the PC's memory, its
 * registers are a second file.
 *   -device neos-lucienne,vram=FILE,regs=FILE,log=FILE[,width=1920,height=1080,real=on,dead=on]
 * real=on gives it the numbers of a real laptop, which the driver must leave alone as long as AM_ON is 0.
 * dead=on: the front end never answers, and NeOS must go on without it. */
#include "qemu/osdep.h"
#include "hw/pci/pci_device.h"
#include "hw/qdev-properties.h"
#include "exec/address-spaces.h"
#include "qapi/error.h"
#include <sys/mman.h>
#pragma GCC diagnostic ignored "-Wdeclaration-after-statement"
#pragma GCC diagnostic ignored "-Wshadow"
#pragma GCC diagnostic ignored "-Wpsabi"
#pragma GCC optimize ("O3")
#pragma GCC target ("avx2")
#include "lucienne_gcn.h"
#include "lucienne_regs.h"

#define SIZE (512ull << 20)
#define PHYS (8ull << 30)
#define BASE 0xf400000000ull
typedef struct { PCIDevice parent; MemoryRegion mmio, vram; char *vfile, *rfile, *lfile; uint32_t width, height; bool real, dead; uint32_t *reg; long writes; GPU g; uint32_t rptr, pspw; uint64_t pspring; int tmr, loaded; } Luc;
DECLARE_INSTANCE_CHECKER(Luc, LUC, "neos-lucienne")
#define R(a) (s->reg[(a) / 4])

static void luc_reset(Luc *s)
{
    memset(s->reg, 0, 0x80000); R(RA_RCC_CONFIG_MEMSIZE) = SIZE >> 20;
    for (int i = 0; i < 2; i++) { uint32_t d = i ? RA_MM_MC_VM_FB_LOCATION_BASE - RA_GC_MC_VM_FB_LOCATION_BASE : 0;
        R(RA_GC_MC_VM_FB_LOCATION_BASE + d) = BASE >> 24; R(RA_GC_MC_VM_FB_LOCATION_TOP + d) = (BASE + SIZE - 1) >> 24; R(RA_GC_MC_VM_FB_OFFSET + d) = PHYS >> 24; }
    R(RA_C2PMSG_81) = 0x1234; R(RA_CP_ME_CNTL) = 0x15000000; R(RA_CP_MEC_CNTL) = 0x50000000;
    for (int i = 0; i < 4; i++) R(RA_HUBP0_DCHUBP_CNTL + i * RA_HUBP_STEP) = i == 1 ? 0x80000002 : 1;      /* the second of four reads the screen */
    uint32_t d = RA_HUBP_STEP, pitch = (s->width + 63) & ~63u;
    R(RA_HUBP0_SURFACE_CONFIG + d) = 8; R(RA_HUBP0_PRI_VIEWPORT_DIMENSION + d) = s->height << 16 | s->width; R(RA_HUBPREQ0_SURFACE_PITCH + d) = pitch - 1;
    R(RA_HUBPREQ0_PRIMARY_SURFACE_ADDRESS + d) = (uint32_t)BASE; R(RA_HUBPREQ0_PRIMARY_SURFACE_ADDRESS_HIGH + d) = BASE >> 32;
    s->rptr = s->pspw = s->loaded = s->tmr = 0;
}
static uint32_t *at(Luc *s, uint64_t a, uint64_t n, const char *w) { s->g.low = BASE; s->g.high = BASE + SIZE; return gmem(&s->g, a, n, w); }
/* one frame of the security processor's ring */
static void psp_frame(Luc *s)
{
    uint32_t *f = at(s, s->pspring + s->pspw * 4, 64, "psp frame"), *c = at(s, f[0] | (uint64_t)f[1] << 32, 1024, "psp command"), bad = 0; uint64_t a = c[7] | (uint64_t)c[8] << 32;
    fprintf(s->g.log, "psp %u:", c[2]);
    if (c[2] == 5) { s->tmr = 1; bad = a % (4 << 20) || c[9] != 4 << 20 || (c[11] | (uint64_t)c[12] << 32) != a - BASE + PHYS; at(s, a, c[9], "psp memory"); fprintf(s->g.log, " memory"); }
    else if (c[2] == 6) {
        uint64_t h = 0xcbf29ce484222325ull; uint8_t *d = (uint8_t *)at(s, a, c[9], "firmware"); for (uint32_t i = 0; i < c[9]; i++) h = (h ^ d[i]) * 0x100000001b3ull;
        bad = !s->tmr || a % 4096; if (c[10] < 32) s->loaded |= 1 << c[10]; fprintf(s->g.log, " firmware %u %u %016llx", c[10], c[9], (unsigned long long)h);
    } else if (c[2] == 7) { s->tmr = 0; fprintf(s->g.log, " memory back"); }
    else bad = 1;
    if (bad) gerr(&s->g, "psp command %u", c[2]);
    fprintf(s->g.log, "\n"); fflush(s->g.log); c[216] = bad; *at(s, f[3] | (uint64_t)f[4] << 32, 4, "psp fence") = f[5]; s->pspw = (s->pspw + 16) & 1023;
}
static void ring(Luc *s)
{
    GPU *g = &s->g; uint32_t n = 2u << (R(RA_CP_RB0_CNTL) & 63), want = 1 << 1 | 1 << 2 | 1 << 3 | 1 << 8;
    if (R(RA_CP_ME_CNTL) & 0x15000000 || s->dead) return;
    if ((s->loaded & want) != want || !(R(RA_RLC_CNTL) & 1)) { gerr(g, "the front end is started without its firmware (%x)", s->loaded); return; }
    g->low = (uint64_t)(R(RA_GC_MC_VM_SYSTEM_APERTURE_LOW_ADDR)) << 18; g->high = (uint64_t)R(RA_GC_MC_VM_SYSTEM_APERTURE_HIGH_ADDR) << 18;
    if (!(R(RA_GC_MC_VM_MX_L1_TLB_CNTL) & 1) || (R(RA_GC_MC_VM_MX_L1_TLB_CNTL) >> 3 & 3) != 3) gerr(g, "the engine's way to memory is not set up");
    /* what a cleared state is */
    uint64_t cs = (uint64_t)R(RA_RLC_CSIB_ADDR_HI) << 32 | R(RA_RLC_CSIB_ADDR_LO); uint32_t cn = R(RA_RLC_CSIB_LENGTH), *c = gmem(g, cs, cn * 4, "cleared state"); memset(g->clear, 0, sizeof g->clear);
    for (uint32_t i = 0; i < cn;) { uint32_t k = (c[i] >> 16 & 0x3fff) + 1; if (c[i] >> 30 != 3) { gerr(g, "cleared state: %08x", c[i]); break; }
        if ((c[i] >> 8 & 255) == 0x69) setregs(g, g->clear, c[i + 1], c + i + 2, k - 1, 0x1000, "cleared");
        i += 1 + k; }
    uint32_t *r = gmem(g, ((uint64_t)R(RA_CP_RB0_BASE_HI) << 32 | R(RA_CP_RB0_BASE)) << 8, n * 4, "ring"), w = R(RA_CP_RB0_WPTR) & (n - 1), k = 0; static uint32_t q[1 << 16];
    int64_t t = g_get_monotonic_time(); long d0 = g->draws, p0 = g->pixels;
    for (; s->rptr != w; s->rptr = (s->rptr + 1) & (n - 1)) q[k++] = r[s->rptr];
    packets(g, q, k, 1);
    R(RA_SCRATCH_REG0) = UC(RA_SCRATCH_REG0); R(RA_CP_RB0_RPTR) = w; *(uint32_t *)gmem(g, (uint64_t)R(RA_CP_RB0_RPTR_ADDR_HI) << 32 | R(RA_CP_RB0_RPTR_ADDR), 4, "ring place") = w;
    fprintf(g->log, "ring %ld draws %ld pixels %ld ms, %ld waits\n", g->draws - d0, g->pixels - p0, (long)(g_get_monotonic_time() - t) / 1000, g->settles); fflush(g->log);
}
static uint64_t luc_read(void *o, hwaddr a, unsigned n) { Luc *s = o; return a + 4 <= 0x80000 ? R(a & ~3ull) : 0xffffffff; }
static void luc_write(void *o, hwaddr a, uint64_t v, unsigned n)
{
    Luc *s = o; if (n != 4 || a & 3) { gerr(&s->g, "a register written in %u bytes", n); return; }
    if (a >= 0x80000) return;
    if (!s->writes++) { fprintf(s->g.log, "first write\n"); fflush(s->g.log); }
    R(a) = v;
    switch (a) {
    case RA_GC_VM_INVALIDATE_ENG17_REQ: R(RA_GC_VM_INVALIDATE_ENG17_ACK) = v & 0xffff; break;
    case RA_MM_VM_INVALIDATE_ENG17_REQ: R(RA_MM_VM_INVALIDATE_ENG17_ACK) = v & 0xffff; break;
    case RA_C2PMSG_64:
        if (v == 2 << 16) { s->pspring = R(RA_C2PMSG_69) | (uint64_t)R(RA_C2PMSG_70) << 32; s->pspw = 0; R(RA_C2PMSG_67) = 0; R(a) = 0x80000000; fprintf(s->g.log, "psp ring\n"); }
        else if (v == 3 << 16) { s->pspring = 0; R(a) = 0x80000000; fprintf(s->g.log, "psp ring gone\n"); }
        else gerr(&s->g, "psp mailbox %llx", (unsigned long long)v);
        fflush(s->g.log); break;
    case RA_C2PMSG_67: if (!s->pspring) gerr(&s->g, "psp: no ring"); else while (s->pspw != (v & 1023)) psp_frame(s); break;
    case RA_CP_RB0_WPTR: ring(s); break;
    case RA_CP_RB0_BASE: s->rptr = 0; break;
    case RA_HUBPREQ0_PRIMARY_SURFACE_ADDRESS + RA_HUBP_STEP: fprintf(s->g.log, "flip %llx\n", (unsigned long long)v); fflush(s->g.log); break;
    }
}
static const MemoryRegionOps luc_ops = {.read = luc_read, .write = luc_write, .endianness = DEVICE_LITTLE_ENDIAN, .impl = {.min_access_size = 1, .max_access_size = 4}};
static void luc_realize(PCIDevice *d, Error **errp)
{
    Luc *s = LUC(d); int f = open(s->rfile ?: "", O_RDWR | O_CREAT, 0600), v = open(s->vfile ?: "", O_RDWR | O_CREAT, 0600); s->g.log = fopen(s->lfile ?: "/dev/null", "w");
    if (f < 0 || v < 0 || !s->g.log || ftruncate(f, 0x80000) || ftruncate(v, SIZE)) { error_setg(errp, "neos-lucienne needs vram=, regs= and log= files"); return; }
    s->reg = mmap(NULL, 0x80000, PROT_READ | PROT_WRITE, MAP_SHARED, f, 0); s->g.vram = mmap(NULL, SIZE, PROT_READ | PROT_WRITE, MAP_SHARED, v, 0); s->g.base = BASE; s->g.size = SIZE;
    if (s->reg == MAP_FAILED || s->g.vram == MAP_FAILED) { error_setg(errp, "neos-lucienne: no memory"); return; }
    memory_region_init_ram_ptr(&s->vram, OBJECT(s), "lucienne-memory", SIZE, s->g.vram); memory_region_add_subregion(get_system_memory(), PHYS, &s->vram);
    memory_region_init_io(&s->mmio, OBJECT(s), &luc_ops, s, "lucienne-registers", 0x80000); pci_register_bar(d, 5, PCI_BASE_ADDRESS_SPACE_MEMORY, &s->mmio);
    if (s->real) { pci_set_word(d->config + PCI_SUBSYSTEM_VENDOR_ID, 0x103c); pci_set_word(d->config + PCI_SUBSYSTEM_ID, 0x88d0); }
    luc_reset(s);
}
static void luc_qdev_reset(DeviceState *d) { luc_reset(LUC(d)); }
static Property luc_properties[] = {DEFINE_PROP_STRING("vram", Luc, vfile), DEFINE_PROP_STRING("regs", Luc, rfile), DEFINE_PROP_STRING("log", Luc, lfile), DEFINE_PROP_UINT32("width", Luc, width, 1920),
    DEFINE_PROP_UINT32("height", Luc, height, 1080), DEFINE_PROP_BOOL("real", Luc, real, false), DEFINE_PROP_BOOL("dead", Luc, dead, false), DEFINE_PROP_END_OF_LIST()};
static void luc_class(ObjectClass *c, void *x)
{
    DeviceClass *dc = DEVICE_CLASS(c); PCIDeviceClass *k = PCI_DEVICE_CLASS(c);
    k->realize = luc_realize; k->vendor_id = 0x1002; k->device_id = 0x164c; k->revision = 0xc2; k->class_id = PCI_CLASS_DISPLAY_OTHER; dc->reset = luc_qdev_reset;
    dc->desc = "AMD Lucienne graphics stand-in (NeOS test model)"; device_class_set_props(dc, luc_properties); set_bit(DEVICE_CATEGORY_DISPLAY, dc->categories);
}
static const TypeInfo luc_info = {.name = "neos-lucienne", .parent = TYPE_PCI_DEVICE, .instance_size = sizeof(Luc), .class_init = luc_class, .interfaces = (InterfaceInfo[]){{INTERFACE_CONVENTIONAL_PCI_DEVICE}, {}}};
static void luc_types(void) { type_register_static(&luc_info); }
type_init(luc_types)
