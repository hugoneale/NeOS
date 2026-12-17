; NeOS entry: the kernel core brings up interrupts, memory, the scheduler and USB, then the NeBoot and desktop chain
; (boot/main.p neboot_main) runs as the boot thread on top of it and reads input through kbd_read, mouse_read, ptr_read.
fn usb_poll_thread arg:i64 !hw
  loop
    call xhci_poll
    call sched_sleep 1
  end
endfn

fn os_kernel_init !hw
  call ser_init
  call pr_BANNER
  call knl
  call mb_init
  call gdt_init
  call idt_init
  call pic_init
  call pit_init 100
  call pic_mask 0 1
  sti
  p = call lapic_present
  if ne p 0
    call lapic_init
    per = call lapic_calibrate
    call lapic_start 100
    call pic_mask 0 0
  end
  call kin_tables
  call ps2_init
  call pic_mask 1 1
  call pic_mask 12 1
  call pmm_init
  call vm_init
  call heap_init
  call sched_init
  call hid_map_init
  have = call xhci_init
  if ne have 0
    call usb_enumerate
    e = fnaddr usb_poll_thread
    t = call thread_create e 0 1
  end
  k = static KIN
  st64 k 0 1
endfn

fn main -> i64 !hw
  call os_kernel_init
  r = call neboot_main
  ret r
endfn
