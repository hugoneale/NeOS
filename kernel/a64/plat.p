target bare
; NeOS on AArch64: the machine. QEMU's `virt` board, one processor, GICv2. Everything that names an address of this board is here
; or in the device tree reader (fdt.p); docs/ARM64.md says what a Raspberry Pi 5 needs instead.
; The kernel is the x86 kernel's source. The files in this folder take the place of what touches the processor or the PC's own
; chips, function by function (tools/a64cat.py), and the compiler is P-Language's compiler/pca64.py.
mmio UART 0x09000000 4096
mmio GICD 0x08000000 65536
mmio GICC 0x08010000 65536
mmio PL031 0x09010000 4096
const TIMER_INTID 27
; where the image is loaded (pca64's --base) and the board's window of PCI ports
const IMG_BASE 0x40080000
const PIO_BASE 0x3eff0000
; PCI memory given out to devices: the board's 32-bit window
const PCI_MEM_BASE 0x10000000
const PCI_MEM_END 0x3efe0000
; names the shared code uses for the PC's segments and processors
const MAXCPU 8
const SEL_KCODE 8
const SEL_KDATA 16
const SEL_UDATA 0x2b
const SEL_UCODE 0x33
; a system call is one instruction of 4 bytes here (2 on x86): how far back a call that has to wait is sent
const INT_LEN 4
const KIMG_PAGE 0x40080000
; the two PC ports shared code names: writes to them arrive in port_out (hw.p)
const EXITPORT 0xf4
const COM1 0x3f8
