#!/usr/bin/env python3
"""Give QEMU's old "vmware" display card (hw/display/vmware_vga.c, 2D only) the registers of the newer one: capabilities with
guest-backed objects and DirectX 10, device capabilities, and command buffers. A command buffer's address goes over a socket to
tests/svga/host.py, which reads the commands from the guest's memory (a shared file) and draws them. For tests only.
Run: patch_qemu.py QEMU_SOURCE, then build qemu-system-x86_64 (tests/svga/README.md)."""
import sys
p = sys.argv[1] + '/hw/display/vmware_vga.c'
t = open(p).read()
if 'NEOS_SVGA_SOCK' in t: sys.exit('already patched')
def sub(a, b):
    global t
    assert t.count(a) == 1, (t.count(a), a)
    t = t.replace(a, b)
sub('static uint32_t vmsvga_value_read(void *opaque, uint32_t address)\n{', r'''#include <sys/socket.h>
#include <sys/un.h>
static uint32_t neos_devcap, neos_high;
/* one command buffer: its address goes out, one byte comes back once it was taken */
static void neos_submit(uint32_t low)
{
    static int fd = -1;
    uint32_t m[2] = { low, neos_high };
    char c;
    if (fd < 0) {
        const char *path = getenv("NEOS_SVGA_SOCK");
        struct sockaddr_un a = { .sun_family = AF_UNIX };
        if (!path) {
            return;
        }
        fd = socket(AF_UNIX, SOCK_STREAM, 0);
        g_strlcpy(a.sun_path, path, sizeof(a.sun_path));
        if (connect(fd, (struct sockaddr *)&a, sizeof(a)) < 0) {
            perror("NEOS_SVGA_SOCK");
            exit(1);
        }
    }
    if (write(fd, m, 8) != 8 || read(fd, &c, 1) != 1) {
        fprintf(stderr, "svga host is gone\n");
        exit(1);
    }
}

static uint32_t vmsvga_value_read(void *opaque, uint32_t address)
{''')
sub('    case SVGA_REG_ID:\n        ret = s->svgaid;', '''    case 52:
        ret = getenv("NEOS_SVGA_SOCK") && neos_devcap == 95;
        break;

    case SVGA_REG_ID:
        ret = s->svgaid;''')
sub('        ret = caps;\n', '        ret = caps | (getenv("NEOS_SVGA_SOCK") ? 0x19000000 : 0);\n')
i = t.index('static void vmsvga_value_write'); j = t.index('    switch (s->index) {\n', i) + len('    switch (s->index) {\n')
t = t[:j] + '''    case 52:
        neos_devcap = value;
        break;

    case 49:
        neos_high = value;
        break;

    case 48:
        neos_submit(value);
        break;

''' + t[j:]
open(p, 'w').write(t)
