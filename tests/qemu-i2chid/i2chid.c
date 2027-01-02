/*
 * A stand-in for the trackpad and touch screen of a laptop: an I2C bus controller of the kind AMD and Intel use (the registers
 * of Synopsys's DesignWare block that a driver needs) with up to two HID-over-I2C devices on it, at addresses 0x2c and 0x10.
 * For tests of NeOS (tests/test_laptop.py); MIT licence, as the rest of NeOS.
 *
 *   -device neos-i2chid,chardev=ID,pad=FILE,screen=FILE[,fixed=ADDR]
 * pad, screen  files with a HID report description; a device without one is not there
 * fixed        the registers are also at this address, where AMD's are found through the ACPI tables
 * chardev      reports to hand over: which (0 pad, 1 screen), length, the report. Every setting written comes back as
 *              which, length, bytes
 * The one with a fixed address is an embedded controller too, at ports 62 and 66: to "which" 2 goes the number of an event it raises.
 * As a PCI device it is what Intel's controllers are: 8086:a0e9, class 0c80, held in reset until register 0x204 is 3.
 */
#include "qemu/osdep.h"
#include "qapi/error.h"
#include "hw/pci/pci_device.h"
#include "hw/qdev-properties.h"
#include "hw/qdev-properties-system.h"
#include "chardev/char-fe.h"
#include "exec/address-spaces.h"
#include "qemu/module.h"
#include "qom/object.h"

#define TYPE_I2CHID "neos-i2chid"
OBJECT_DECLARE_SIMPLE_TYPE(I2cHid, I2CHID)

typedef struct {
    uint8_t *desc; gsize len;
    uint8_t q[64][130]; unsigned head, tail;
    bool reset_told, there;
} Dev;

struct I2cHid {
    PCIDevice pci;
    MemoryRegion mmio, alias;
    CharBackend chr;
    char *file[2];
    uint64_t fixed;
    Dev dev[2];
    uint32_t reg[64], on, rst, abrt;
    uint8_t fifo[256]; unsigned fh, ft;
    bool busy; int cur, what, nw; unsigned at; uint8_t w[512];
    uint8_t in[256]; unsigned nin;
    MemoryRegion ecp[2]; uint8_t ev[16], eout, ecmd; unsigned eh, et, efull;
};

static uint8_t answer(I2cHid *s, unsigned k)
{
    Dev *d = &s->dev[s->cur];
    uint8_t h[30] = { 30, 0, 0, 1, d->len, d->len >> 8, 0x21, 0, 0x24, 0, 128, 0, 0, 0, 0, 0, 0x22, 0, 0x23, 0,
                      s->cur ? 0xf3 : 0xcb, s->cur ? 4 : 6, s->cur ? 0x3f : 0x17, s->cur ? 0x2c : 0xce };
    if (s->what == 1) return k < 30 ? h[k] : 0;
    if (s->what == 2) return k < d->len ? d->desc[k] : 0;
    if (s->what || !d->reset_told || d->head == d->tail) return 0;
    uint8_t *r = d->q[d->head & 63];
    return k == 0 ? r[0] + 2 : k == 1 ? 0 : k < r[0] + 2 ? r[k - 1] : 0;
}

static void taken(I2cHid *s)
{
    Dev *d = &s->dev[s->cur];
    unsigned reg = s->w[0] | s->w[1] << 8;
    s->what = reg == (s->cur ? 1 : 0x20) ? 1 : reg == 0x21 ? 2 : 3;
    if (reg == 0x22 && s->nw >= 4) {
        if (s->w[3] == 1) { d->reset_told = false; d->head = d->tail; }
        if (s->w[3] == 3 && s->nw < 200) {
            uint8_t o[2] = { s->cur, s->nw };
            qemu_chr_fe_write(&s->chr, o, 2); qemu_chr_fe_write(&s->chr, s->w, s->nw);
        }
    }
    s->nw = 0;
}

static void data(I2cHid *s, uint32_t v)
{
    if (!s->on || s->abrt) return;
    if (!s->busy) {
        s->cur = s->reg[1] == 0x2c ? 0 : s->reg[1] == 0x10 ? 1 : -1;
        if (s->cur < 0 || !s->dev[s->cur].there) { s->abrt = 1; return; }
        s->busy = true; s->nw = 0; s->at = 0; s->what = 0;
    }
    if (v & 0x100) {
        if (s->nw) taken(s);
        s->fifo[s->ft++ & 255] = answer(s, s->at++);
    } else if (s->nw < 512) s->w[s->nw++] = v;
    if (v & 0x200) {
        Dev *d = &s->dev[s->cur];
        if (s->nw) taken(s);
        else if (!s->what && s->at >= 2) {
            if (!d->reset_told) d->reset_told = true;
            else if (d->head != d->tail) d->head++;
        }
        s->busy = false;
    }
}

static uint64_t rd(void *o, hwaddr a, unsigned n)
{
    I2cHid *s = o;
    if (a == 0x204) return s->rst;
    if (!s->fixed && s->rst != 3) return 0xffffffff;
    switch (a) {
    case 0x10: return s->fh != s->ft ? s->fifo[s->fh++ & 255] : 0;
    case 0x34: return s->abrt << 6;
    case 0x54: s->abrt = 0; return 0;
    case 0x6c: case 0x9c: return s->on;
    case 0x70: return 6 | (s->fh != s->ft) << 3 | s->busy << 5;
    case 0x80: return 1;
    case 0xf4: return 0x3f3f00;
    case 0xfc: return 0x44570140;
    }
    return a < 0x100 ? s->reg[a >> 2] : 0;
}

static void wr(void *o, hwaddr a, uint64_t v, unsigned n)
{
    I2cHid *s = o;
    if (a == 0x204) s->rst = v;
    else if (a == 0x10) data(s, v);
    else if (a == 0x6c) { if (v & 2) s->busy = false; s->on = v & 1; s->fh = s->ft = 0; s->abrt = 0; }
    else if (a < 0x100 && !s->on) s->reg[a >> 2] = v;
}

static const MemoryRegionOps ops = { .read = rd, .write = wr, .endianness = DEVICE_LITTLE_ENDIAN,
                                     .valid = { .min_access_size = 4, .max_access_size = 4 } };

/* the embedded controller: port 66 its state and commands (80 read, 84 which event), port 62 the bytes */
static uint64_t ecrd(void *o, hwaddr a, unsigned n) { I2cHid *s = o; s->efull = 0; return s->eout; }
static void ecwr(void *o, hwaddr a, uint64_t v, unsigned n)
{
    I2cHid *s = o;
    if (s->ecmd == 0x80) { s->eout = 0; s->efull = 1; }
    s->ecmd = 0;
}
static uint64_t ecst(void *o, hwaddr a, unsigned n) { I2cHid *s = o; return s->efull | (s->eh != s->et) << 5; }
static void eccmd(void *o, hwaddr a, uint64_t v, unsigned n)
{
    I2cHid *s = o;
    s->ecmd = v;
    if (v == 0x84) { s->eout = s->eh != s->et ? s->ev[s->eh++ & 15] : 0; s->efull = 1; }
}
static const MemoryRegionOps ecops[2] = {
    { .read = ecrd, .write = ecwr, .valid = { .min_access_size = 1, .max_access_size = 1 } },
    { .read = ecst, .write = eccmd, .valid = { .min_access_size = 1, .max_access_size = 1 } } };

static int can(void *o) { I2cHid *s = o; return sizeof(s->in) - s->nin; }
static void got(void *o, const uint8_t *b, int n)
{
    I2cHid *s = o;
    memcpy(s->in + s->nin, b, n); s->nin += n;
    while (s->nin >= 2 && s->nin >= 2 + s->in[1]) {
        unsigned l = s->in[1]; Dev *d = &s->dev[s->in[0] & 1];
        if (s->in[0] == 2) { if (l) s->ev[s->et++ & 15] = s->in[2]; }
        else if (l < 128) memcpy(d->q[d->tail++ & 63], s->in + 1, l + 1);
        s->nin -= 2 + l; memmove(s->in, s->in + 2 + l, s->nin);
    }
}

static void realize(PCIDevice *p, Error **e)
{
    I2cHid *s = I2CHID(p);
    for (int i = 0; i < 2; i++) {
        if (!s->file[i]) continue;
        if (!g_file_get_contents(s->file[i], (char **)&s->dev[i].desc, &s->dev[i].len, NULL)) {
            error_setg(e, "cannot read %s", s->file[i]); return;
        }
        s->dev[i].there = true;
    }
    memory_region_init_io(&s->mmio, OBJECT(s), &ops, s, TYPE_I2CHID, 4096);
    pci_register_bar(p, 0, PCI_BASE_ADDRESS_SPACE_MEMORY | PCI_BASE_ADDRESS_MEM_TYPE_64, &s->mmio);
    if (s->fixed) {
        memory_region_init_io(&s->alias, OBJECT(s), &ops, s, "neos-i2chid-fixed", 4096);
        memory_region_add_subregion_overlap(get_system_memory(), s->fixed, &s->alias, 10);
        for (int i = 0; i < 2; i++) {
            memory_region_init_io(&s->ecp[i], OBJECT(s), &ecops[i], s, "neos-ec", 1);
            memory_region_add_subregion_overlap(get_system_io(), 0x62 + 4 * i, &s->ecp[i], 10);
        }
    }
    qemu_chr_fe_set_handlers(&s->chr, can, got, NULL, NULL, s, NULL, true);
}

static Property props[] = {
    DEFINE_PROP_CHR("chardev", I2cHid, chr),
    DEFINE_PROP_STRING("pad", I2cHid, file[0]),
    DEFINE_PROP_STRING("screen", I2cHid, file[1]),
    DEFINE_PROP_UINT64("fixed", I2cHid, fixed, 0),
    DEFINE_PROP_END_OF_LIST(),
};

static void cls(ObjectClass *c, void *d)
{
    PCIDeviceClass *k = PCI_DEVICE_CLASS(c);
    k->realize = realize; k->vendor_id = 0x8086; k->device_id = 0xa0e9; k->class_id = 0x0c80;
    device_class_set_props(DEVICE_CLASS(c), props);
}

static const TypeInfo info = {
    .name = TYPE_I2CHID, .parent = TYPE_PCI_DEVICE, .instance_size = sizeof(I2cHid), .class_init = cls,
    .interfaces = (InterfaceInfo[]) { { INTERFACE_CONVENTIONAL_PCI_DEVICE }, { } },
};
static void reg(void) { type_register_static(&info); }
type_init(reg)
