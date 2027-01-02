/*
 * A stand-in for the Realtek RTL8125B 2.5 Gbit ethernet chip, for testing the NeOS driver (kernel/rtl8125.p).
 *
 * QEMU has no model of this chip. What this one expects comes from the same place as the driver: OpenBSD's driver for the
 * chip (sys/dev/pci/if_rge.c and if_rgereg.h, Kevin Lo, ISC licence), not from the chip or its documentation. It therefore
 * proves that the driver does what was intended: the right registers in the right order, the descriptor rings, the frames.
 * It cannot prove that the real chip agrees.
 *
 * It is strict on purpose. A frame only goes out or comes in when the driver has done what the real chip is believed to
 * need: left the firmware's management mode, powered the cable side, opened the receive gate, chosen the 32-byte
 * descriptors in both directions, unlocked the configuration registers before writing them, padded short frames. What the
 * driver got wrong is kept as bits and can be read at register 0xfc (this model only).
 *
 * SPDX-License-Identifier: MIT
 */
#include "qemu/osdep.h"
#include "qemu/timer.h"
#include "hw/pci/pci_device.h"
#include "hw/qdev-properties.h"
#include "net/net.h"
#include "net/eth.h"
#include "qemu/module.h"
#include "qom/object.h"

#define TYPE_RTL8125 "rtl8125"
OBJECT_DECLARE_SIMPLE_TYPE(RTL8125State, RTL8125)

#define R_SIZE      0x10000
#define DESC_OWN    0x80000000u
#define DESC_EOR    0x40000000u
#define DESC_FS     0x20000000u
#define DESC_LS     0x10000000u
#define RX_SOF      0x02000000u
#define RX_EOF      0x01000000u

struct RTL8125State {
    PCIDevice dev;
    NICState *nic;
    NICConf conf;
    MemoryRegion mmio;
    MemoryRegion io;
    uint8_t reg[R_SIZE];        /* plain storage for everything without behaviour */
    uint16_t mac_ocp[0x8000];   /* 16-bit registers at even addresses */
    uint16_t phy_ocp[0x8000];
    uint16_t ephy[128];
    uint32_t csi98;
    int64_t phy_reset;          /* when the cable side's reset is over, 0: none under way */
    bool hung, stop_asked;
    uint32_t rx_idx, tx_idx;
    uint32_t faults;            /* what the driver got wrong, as bits */
    uint32_t tx_frames, rx_frames;
};

enum {
    F_CFG_LOCKED   = 1 << 0,    /* a configuration register written while locked */
    F_TX_LAYOUT    = 1 << 1,    /* transmit asked before the 32-byte descriptors were chosen */
    F_TX_SHORT     = 1 << 2,    /* a frame shorter than 60 bytes */
    F_TX_OOB       = 1 << 3,    /* transmit asked while still in the firmware's mode */
    F_TX_DISABLED  = 1 << 4,    /* transmit asked with the sender off */
    F_TX_BAD_DESC  = 1 << 5,
    F_RING_ALIGN   = 1 << 6,    /* a ring not on a 256-byte boundary */
    F_OCP_ODD      = 1 << 7,
    F_DESC_LOCKED  = 1 << 8,    /* ring addresses written with the sender or receiver on */
    F_RX_LAYOUT    = 1 << 9,    /* receiver on without the 32-byte descriptors */
    F_TX_PTP       = 1 << 10,   /* a short UDP message to port 319 or 320: the chip hangs */
    F_HOOKS        = 1 << 11,   /* hooks of the chip's processor switched on with no patch behind them */
    F_EARLY        = 1 << 12,   /* cable side set up before the chip left the firmware's mode */
    F_NO_STOP      = 1 << 13,   /* reset without closing the receive gate and asking the queues to stop */
};

static uint32_t rd32(RTL8125State *s, unsigned a) { return ldl_le_p(s->reg + a); }
static void wr32(RTL8125State *s, unsigned a, uint32_t v) { stl_le_p(s->reg + a, v); }
static uint16_t rd16(RTL8125State *s, unsigned a) { return lduw_le_p(s->reg + a); }

static void rtl8125_chip_reset(RTL8125State *s)
{
    s->reg[0x37] = 0;                       /* sender and receiver off */
    wr32(s, 0x38, 0);
    wr32(s, 0x3c, 0);
    wr32(s, 0x20, 0); wr32(s, 0x24, 0);
    wr32(s, 0xe4, 0); wr32(s, 0xe8, 0);
    s->rx_idx = s->tx_idx = 0;
}

static void rtl8125_power_on(RTL8125State *s)
{
    memset(s->reg, 0, sizeof(s->reg));
    memset(s->mac_ocp, 0, sizeof(s->mac_ocp));
    memset(s->phy_ocp, 0, sizeof(s->phy_ocp));
    memset(s->ephy, 0, sizeof(s->ephy));
    memcpy(s->reg, s->conf.macaddr.a, 6);
    memcpy(s->reg + 0x19e0, s->conf.macaddr.a, 6);
    wr32(s, 0x40, 0x641u << 20);            /* an RTL8125B */
    wr32(s, 0x44, 0x0000000f);              /* as a firmware that used the card may leave it */
    s->reg[0xd3] = 0x80 | 0x30 | 0x02;      /* firmware's mode, queues empty, list ready */
    wr32(s, 0xf0, 1u << 19);                /* receive gate closed */
    s->reg[0x52] = 0x10; s->reg[0x53] = 0x80; s->reg[0x54] = 0x02; s->reg[0x56] = 0x01;
    stw_le_p(s->reg + 0xe2, 0x0103);
    s->mac_ocp[0xfc26 >> 1] = 0x8000;       /* a patch another system left behind, hooks on */
    s->mac_ocp[0xfc28 >> 1] = 0x13e6; s->mac_ocp[0xfc48 >> 1] = 0x0001;
    s->csi98 = 0x00001234;
    s->phy_reset = 0;
    s->hung = false;
    s->phy_ocp[0xa400 >> 1] = 0x1800;       /* negotiating, but powered down */
    s->phy_ocp[0xa402 >> 1] = 0x7949;
    s->phy_ocp[0xa404 >> 1] = 0x001c;
    s->phy_ocp[0xa406 >> 1] = 0xc840;
    s->faults = 0;
    rtl8125_chip_reset(s);
}

/* a reset of the cable side takes a few milliseconds; its bit reads as one until then */
static bool phy_resetting(RTL8125State *s)
{
    if (s->phy_reset && qemu_clock_get_ms(QEMU_CLOCK_VIRTUAL) >= s->phy_reset) s->phy_reset = 0;
    return s->phy_reset != 0;
}

static bool phy_link(RTL8125State *s)
{
    uint16_t bmcr = s->phy_ocp[0xa400 >> 1];
    /* powered up, negotiation on, something offered, and a peer on the other side */
    if (phy_resetting(s) || (bmcr & 0x0800)) return false;
    if ((s->reg[0x6f] & 0xc0) != 0xc0) return false;
    if (!(bmcr & 0x1000)) return false;
    if (!(s->phy_ocp[0xa408 >> 1] & 0x01e0) && !(s->phy_ocp[0xa412 >> 1] & 0x0200) &&
        !(s->phy_ocp[0xa5d4 >> 1] & 0x0080)) return false;
    return !s->hung && !qemu_get_queue(s->nic)->link_down;
}

static bool rx_open(RTL8125State *s)
{
    return (s->reg[0x37] & 0x08) && !(rd32(s, 0xf0) & (1u << 19)) && !(s->reg[0xd3] & 0x80) &&
           (rd32(s, 0x44) & (1u << 24)) && (rd32(s, 0xe4) != 0) && phy_link(s);
}

/* IPv4 only: UDP to port 319 or 320 with fewer than 47 bytes after the IP header */
static bool short_ptp(const uint8_t *f, unsigned len)
{
    unsigned h = 14 + (f[14] & 15) * 4, port;
    if (f[12] != 8 || f[13] != 0 || f[23] != 17 || h + 4 > len) return false;
    port = f[h + 2] << 8 | f[h + 3];
    return (port == 319 || port == 320) && len - h < 47;
}

static void rtl8125_tx(RTL8125State *s)
{
    PCIDevice *d = PCI_DEVICE(s);
    uint64_t ring = rd32(s, 0x20) | ((uint64_t)rd32(s, 0x24) << 32);
    uint8_t frame[16384];
    unsigned len = 0;
    int guard;

    if (!(s->reg[0x37] & 0x04)) { s->faults |= F_TX_DISABLED; return; }
    if (s->reg[0xd3] & 0x80) { s->faults |= F_TX_OOB; return; }
    if (!(s->mac_ocp[0xeb58 >> 1] & 1)) { s->faults |= F_TX_LAYOUT; return; }
    if (!ring) { s->faults |= F_TX_BAD_DESC; return; }
    if (!phy_link(s)) return;

    for (guard = 0; guard < 1024; guard++) {
        uint32_t desc[4];
        uint64_t da = ring + 32 * s->tx_idx;
        uint32_t o1, n;
        uint64_t buf;

        pci_dma_read(d, da, desc, 16);
        o1 = le32_to_cpu(desc[0]);
        if (!(o1 & DESC_OWN)) break;
        n = o1 & 0xffff;
        buf = le32_to_cpu(desc[2]) | ((uint64_t)le32_to_cpu(desc[3]) << 32);
        if (o1 & DESC_FS) len = 0;
        if (n == 0 || len + n > sizeof(frame) || !buf) {
            s->faults |= F_TX_BAD_DESC;
            len = 0;
        } else {
            pci_dma_read(d, buf, frame + len, n);
            len += n;
        }
        if (o1 & DESC_LS) {
            if (len && len < 60) s->faults |= F_TX_SHORT;
            else if (len && short_ptp(frame, len)) { s->faults |= F_TX_PTP; s->hung = true; return; }
            else if (len) { qemu_send_packet(qemu_get_queue(s->nic), frame, len); s->tx_frames++; }
            len = 0;
        }
        desc[0] = cpu_to_le32(o1 & ~(DESC_OWN | DESC_FS | DESC_LS));
        pci_dma_write(d, da, desc, 4);
        s->tx_idx = (o1 & DESC_EOR) ? 0 : s->tx_idx + 1;
    }
    wr32(s, 0x3c, rd32(s, 0x3c) | 0x04);    /* TxOK */
}

static bool rtl8125_can_receive(NetClientState *nc)
{
    RTL8125State *s = qemu_get_nic_opaque(nc);
    return rx_open(s);
}

static ssize_t rtl8125_receive(NetClientState *nc, const uint8_t *buf, size_t size)
{
    RTL8125State *s = qemu_get_nic_opaque(nc);
    PCIDevice *d = PCI_DEVICE(s);
    uint64_t ring = rd32(s, 0xe4) | ((uint64_t)rd32(s, 0xe8) << 32);
    uint32_t rxcfg = rd32(s, 0x44);
    uint8_t frame[2048];
    uint32_t desc[8], o1, st;
    uint64_t da, ba;
    size_t n = size;

    if (!rx_open(s)) return -1;
    if (n > 1518) return size;
    memcpy(frame, buf, n);
    if (n < 60) { memset(frame + n, 0, 60 - n); n = 60; }
    memset(frame + n, 0, 4);                /* where the checksum of the frame would be */

    st = 0;
    if (is_broadcast_ether_addr(frame)) {
        if (!(rxcfg & 0x08)) return size;
    } else if (frame[0] & 1) {
        if (!(rxcfg & 0x04)) return size;
        if (rd32(s, 0x08) == 0 && rd32(s, 0x0c) == 0) return size;
    } else if (!memcmp(frame, s->reg, 6)) {
        if (!(rxcfg & 0x02)) return size;
    } else if (!(rxcfg & 0x01)) {
        return size;
    }
    if (n + 4 > rd16(s, 0xda)) return size; /* longer than RxMaxSize */

    da = ring + 32 * s->rx_idx;
    pci_dma_read(d, da, desc, 32);
    o1 = le32_to_cpu(desc[7]);
    if (!(o1 & DESC_OWN)) {
        wr32(s, 0x3c, rd32(s, 0x3c) | 0x10);    /* no descriptor free */
        return size;
    }
    if ((o1 & 0x3fff) < n + 4) return size;     /* the model does not split frames */
    ba = le32_to_cpu(desc[4]) | ((uint64_t)le32_to_cpu(desc[5]) << 32);
    pci_dma_write(d, ba, frame, n + 4);
    /* the chip writes over the whole descriptor, the buffer's address too; the command goes last */
    memset(desc, 0xa5, sizeof(desc));
    desc[6] = 0;
    pci_dma_write(d, da, desc, 28);
    desc[7] = cpu_to_le32((o1 & DESC_EOR) | RX_SOF | RX_EOF | st | (uint32_t)(n + 4));
    pci_dma_write(d, da + 28, &desc[7], 4);
    s->rx_idx = (o1 & DESC_EOR) ? 0 : s->rx_idx + 1;
    s->rx_frames++;
    wr32(s, 0x3c, rd32(s, 0x3c) | 0x01);        /* RxOK */
    return size;
}

static uint64_t rtl8125_read(void *opaque, hwaddr addr, unsigned size)
{
    RTL8125State *s = opaque;
    uint64_t v = 0;

    /* link and full duplex in the low byte, 2.5 Gbit in bit 10 */
    if (addr == 0x6c && rx_open(s)) qemu_flush_queued_packets(qemu_get_queue(s->nic));
    if (addr == 0x6c) return (phy_link(s) ? 0x0403 : 0) & (size == 1 ? 0xff : ~0u);
    if (addr == 0xfc && size == 4) return s->faults;
    if (addr == 0xf8 && size == 4) return (s->tx_frames & 0xffff) | (s->rx_frames << 16);
    memcpy(&v, s->reg + addr, size);
    return le64_to_cpu(v);
}

static void rtl8125_write(void *opaque, hwaddr addr, uint64_t val, unsigned size)
{
    RTL8125State *s = opaque;
    bool unlocked = (s->reg[0x50] & 0xc0) == 0xc0;
    uint64_t le = cpu_to_le64(val);

    switch (addr) {
    case 0x00 ... 0x07:                     /* the address: only while unlocked */
        if (!unlocked) { s->faults |= F_CFG_LOCKED; return; }
        break;
    case 0x52 ... 0x56:
        if (!unlocked) { s->faults |= F_CFG_LOCKED; return; }
        break;
    case 0x20: case 0x24: case 0xe4: case 0xe8:
        if (size != 4) return;
        if (s->reg[0x37] & 0x0c) s->faults |= F_DESC_LOCKED;
        if ((addr == 0x20 || addr == 0xe4) && (val & 0xff)) s->faults |= F_RING_ALIGN;
        break;
    case 0x37:
        if (size != 1) return;
        if (val & 0x10) {
            if (!(s->reg[0xf2] & 0x08) || !s->stop_asked) s->faults |= F_NO_STOP;
            s->stop_asked = false;
            rtl8125_chip_reset(s);
            return;
        }
        if (val & 0x80) s->stop_asked = true;
        if ((val & 0x08) && !(rd32(s, 0x44) & (1u << 24))) s->faults |= F_RX_LAYOUT;
        s->reg[0x37] = val & 0x8c;
        if (rx_open(s)) qemu_flush_queued_packets(qemu_get_queue(s->nic));
        return;
    case 0x3c:                              /* interrupt status: a written one clears */
        wr32(s, 0x3c, rd32(s, 0x3c) & ~(uint32_t)val);
        return;
    case 0x40:                              /* the chip version bits cannot be written */
        wr32(s, 0x40, (0x641u << 20) | (val & 0x000fffff) | (val & 0x03000000));
        return;
    case 0x6c: case 0xf8: case 0xfc:
        return;
    case 0x68:                              /* the chip's own view of its configuration space */
        if (val & 0x80000000u) { s->csi98 = rd32(s, 0x64); wr32(s, 0x68, val & 0x7fffffff); }
        else { wr32(s, 0x64, s->csi98); wr32(s, 0x68, val | 0x80000000u); }
        return;
    case 0x80: {                            /* the PCI Express side's registers */
        unsigned r = (val >> 16) & 0x7f;
        if (val & 0x80000000u) { s->ephy[r] = val & 0xffff; wr32(s, 0x80, val & 0x7fffffff); }
        else wr32(s, 0x80, 0x80000000u | (r << 16) | s->ephy[r]);
        return;
    }
    case 0x90:
        if (size == 2 && (val & 1)) rtl8125_tx(s);
        return;
    case 0xb0: {                            /* the chip's inner registers */
        /* the value's top bit shares a bit with the number's lowest: numbers are even */
        unsigned r = (val >> 15) & 0xfffe;
        if (val & 0x80000000u) {
            s->mac_ocp[r >> 1] = val & 0xffff;
            if (r == 0xfc26 && (val & 0x8000)) s->faults |= F_HOOKS;
            wr32(s, 0xb0, val);
        } else {
            wr32(s, 0xb0, (val & 0x7fff8000u) | s->mac_ocp[r >> 1]);
        }
        return;
    }
    case 0xb8: {                            /* the cable side's registers */
        unsigned r = (val >> 15) & 0xfffe;
        if (!(val & 0x80000000u) && (val & 0x8000)) { s->faults |= F_OCP_ODD; return; }
        if (val & 0x80000000u) {
            uint16_t v = val & 0xffff;
            if (s->reg[0xd3] & 0x80) s->faults |= F_EARLY;
            if (r == 0xa400) {              /* a restart of the talks ends at once */
                if (v & 0x8000) s->phy_reset = qemu_clock_get_ms(QEMU_CLOCK_VIRTUAL) + 5;
                v &= ~0x8200;
            }
            if (r >= 0xa402 && r <= 0xa406) return;
            s->phy_ocp[r >> 1] = v;
            wr32(s, 0xb8, val & 0x7fffffff);
            if (rx_open(s)) qemu_flush_queued_packets(qemu_get_queue(s->nic));
        } else {
            uint16_t v = s->phy_ocp[r >> 1];
            if (r == 0xa402) v = phy_link(s) ? 0x796d : 0x7949;
            if (r == 0xa420) v = (s->phy_ocp[0xa400 >> 1] & 0x0800) ? 2 : 3;
            if (r == 0xa400 && phy_resetting(s)) v |= 0x8000;
            wr32(s, 0xb8, 0x80000000u | (val & 0x7fff8000u) | v);
        }
        return;
    }
    case 0xd3:
        if (size != 1) return;
        s->reg[0xd3] = (val & 0x80) | 0x32;
        return;
    case 0xe2:
        return;                             /* reads as "queues empty" */
    }
    if (addr + size <= R_SIZE) memcpy(s->reg + addr, &le, size);
    if (addr == 0xf0 || addr == 0x44) {
        if (rx_open(s)) qemu_flush_queued_packets(qemu_get_queue(s->nic));
    }
}

static const MemoryRegionOps rtl8125_ops = {
    .read = rtl8125_read,
    .write = rtl8125_write,
    .endianness = DEVICE_LITTLE_ENDIAN,
    .valid = { .min_access_size = 1, .max_access_size = 4 },
    .impl = { .min_access_size = 1, .max_access_size = 4 },
};

static uint64_t rtl8125_io_read(void *opaque, hwaddr addr, unsigned size) { return ~0ull; }
static void rtl8125_io_write(void *opaque, hwaddr addr, uint64_t val, unsigned size) { }
static const MemoryRegionOps rtl8125_io_ops = {
    .read = rtl8125_io_read, .write = rtl8125_io_write, .endianness = DEVICE_LITTLE_ENDIAN,
};

static void rtl8125_link(NetClientState *nc) { }

static NetClientInfo rtl8125_net_info = {
    .type = NET_CLIENT_DRIVER_NIC,
    .size = sizeof(NICState),
    .can_receive = rtl8125_can_receive,
    .receive = rtl8125_receive,
    .link_status_changed = rtl8125_link,
};

static void rtl8125_realize(PCIDevice *d, Error **errp)
{
    RTL8125State *s = RTL8125(d);

    d->config[PCI_INTERRUPT_PIN] = 1;
    /* like the chip: I/O ports at BAR 0, the registers as 64-bit memory at BAR 2 */
    memory_region_init_io(&s->io, OBJECT(s), &rtl8125_io_ops, s, "rtl8125-io", 0x100);
    memory_region_init_io(&s->mmio, OBJECT(s), &rtl8125_ops, s, "rtl8125-mmio", R_SIZE);
    pci_register_bar(d, 0, PCI_BASE_ADDRESS_SPACE_IO, &s->io);
    pci_register_bar(d, 2, PCI_BASE_ADDRESS_SPACE_MEMORY | PCI_BASE_ADDRESS_MEM_TYPE_64, &s->mmio);
    qemu_macaddr_default_if_unset(&s->conf.macaddr);
    s->nic = qemu_new_nic(&rtl8125_net_info, &s->conf, object_get_typename(OBJECT(d)), DEVICE(d)->id,
                          &DEVICE(d)->mem_reentrancy_guard, s);
    qemu_format_nic_info_str(qemu_get_queue(s->nic), s->conf.macaddr.a);
    rtl8125_power_on(s);
}

static void rtl8125_exit(PCIDevice *d)
{
    RTL8125State *s = RTL8125(d);
    qemu_del_nic(s->nic);
}

static void rtl8125_qdev_reset(DeviceState *dev)
{
    rtl8125_power_on(RTL8125(dev));
}

static Property rtl8125_properties[] = {
    DEFINE_NIC_PROPERTIES(RTL8125State, conf),
    DEFINE_PROP_END_OF_LIST(),
};

static void rtl8125_class_init(ObjectClass *klass, void *data)
{
    DeviceClass *dc = DEVICE_CLASS(klass);
    PCIDeviceClass *k = PCI_DEVICE_CLASS(klass);

    k->realize = rtl8125_realize;
    k->exit = rtl8125_exit;
    k->vendor_id = 0x10ec;
    k->device_id = 0x8125;
    k->revision = 0x05;
    k->class_id = PCI_CLASS_NETWORK_ETHERNET;
    dc->reset = rtl8125_qdev_reset;
    dc->desc = "Realtek RTL8125B stand-in (NeOS test model)";
    device_class_set_props(dc, rtl8125_properties);
    set_bit(DEVICE_CATEGORY_NETWORK, dc->categories);
}

static const TypeInfo rtl8125_info = {
    .name = TYPE_RTL8125,
    .parent = TYPE_PCI_DEVICE,
    .instance_size = sizeof(RTL8125State),
    .class_init = rtl8125_class_init,
    .interfaces = (InterfaceInfo[]) { { INTERFACE_CONVENTIONAL_PCI_DEVICE }, { } },
};

static void rtl8125_register_types(void)
{
    type_register_static(&rtl8125_info);
}

type_init(rtl8125_register_types)
