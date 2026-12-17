; NeOS AArch64 kernel (P-Type) for QEMU's virt machine. Built by tools/build_a64.sh with P-Type's AArch64 bare-metal
; target (`p build --target aarch64-bare`): no C, no assembler, no linker. Boot stub, exception vectors and image
; header come from the compiler; everything else is in these files.
target bare
const PAGE 4096
const RAM_BASE_DEFAULT 0x40000000
; QEMU virt devices
mmio UART 0x09000000 4096
mmio GICD 0x08000000 65536
mmio GICC 0x08010000 65536
const TIMER_INTID 27
