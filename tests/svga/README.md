# A stand-in for VirtualBox's 3D card

`gpu/svga.p` drives the VMware SVGA3D card that VirtualBox (VMSVGA) and VMware offer. VirtualBox cannot run where the other
tests run, so this folder has a card to test the driver on:

- `patch_qemu.py` adds the missing registers to the `vmware-svga` card of QEMU 8.2.2 and passes command buffers on through a socket.
- `host.py` is the 3D half. It reads the guest's memory, checks every command strictly (sizes, ids, order, formats, what has
  to be bound) and prints `REFUSED` for a bad one, then draws with OpenGL. It turns the driver's shader tokens into GLSL with
  `vkd3d-compiler` and `spirv-cross`, so the shaders are read by a compiler that is not ours.

The checks follow the behaviour of VirtualBox 7.0's device. They cannot prove that VirtualBox accepts everything.

    python3 patch_qemu.py QEMU_SOURCE            then build QEMU (x86_64-softmmu)
    python3 host.py GUEST_MEMORY SOCKET OUT_DIR  first; it writes OUT_DIR/screen.png whenever OUT_DIR/ask appears
    NEOS_SVGA_SOCK=SOCKET qemu-system-x86_64 -vga vmware -machine pc,memory-backend=m \
        -object memory-backend-file,id=m,size=512M,mem-path=GUEST_MEMORY,share=on -m 512 -kernel build/neos-os.bin ...

Needs numpy, moderngl, Pillow, vkd3d-compiler and spirv-cross. GUEST_MEMORY is a file of 512 MiB, best in /dev/shm.
