; NeOS kernel entry.
static TS 16
; TS words: 0 failures, 1 tests run

fn t_begin ok:i64 !hw
  t = static TS
  n = ld64 t 1
  n = add n 1
  st64 t 1 n
  if ne ok 0
    call pr_KOK
  else
    f = ld64 t 0
    f = add f 1
    st64 t 0 f
    call pr_KFAIL
  end
endfn

fn wait_ticks n:i64 !hw
  t0 = call kst_get 0
  lim = add t0 n
  loop
    now = call kst_get 0
    if uge now lim
      break
    end
    call mix_poll
    sti
    hlt
  end
endfn

fn wait_lticks n:i64 !hw
  t0 = call kst_get 2
  lim = add t0 n
  loop
    now = call kst_get 2
    if uge now lim
      break
    end
    call mix_poll
    sti
    hlt
  end
endfn

fn k1_tests !hw
  call pr_IDT
  call pr_IDTN
  call knl
  ; breakpoint: int3 enters the handler, which returns here
  b0 = call kst_get 1
  int3
  b1 = call kst_get 1
  d = sub b1 b0
  ok = 0
  if eq d 1
    ok = 1
  end
  call t_begin ok
  call pr_T_BP
  call knl
  ; PIT ticks arrive
  call wait_ticks 5
  t = call kst_get 0
  ok = 0
  if uge t 5
    ok = 1
  end
  call t_begin ok
  call pr_T_PIT
  call knl
  ; LAPIC: enable, calibrate against the PIT, tick at 100 Hz
  p = call lapic_present
  ok = 0
  if ne p 0
    call lapic_init
    per = call lapic_calibrate
    call pr_APICCAL
    call kdec per
    call knl
    call lapic_start 100
    call pic_mask 0 0
    call wait_lticks 5
    lt = call kst_get 2
    if uge lt 5
      ok = 1
    end
  end
  call t_begin ok
  call pr_T_APIC
  call knl
  call ps2_init
  call pic_mask 1 1
  call pic_mask 12 1
  call t_begin 1
  call pr_T_PS2
  call knl
endfn

; kernel command line switches used by the boot tests
fn forced_panic !hw
  p = 0x64753d63696e6170
  x = call cmd_has p 8
  if ne x 0
    trap
  end
  p = 0x70673d63696e6170
  x = call cmd_has p 8
  if ne x 0
    v = shl 1 62
    w = phys v 8
    y = ld64 w 0
  end
  p = 0x66703d63696e6170
  x = call cmd_has p 8
  if ne x 0
    w = phys 0x300000000 8
    y = ld64 w 0
  end
endfn

fn input_test !hw
  p = 0x74736574626b
  x = call cmd_has p 6
  if eq x 0
    ret
  end
  n = 0
  m = 0
  call putc 82
  call knl
  loop
    k = call kbd_read
    if ge k 0
      call putc 75
      call khex k 2
      call knl
      n = add n 1
    end
    q = call mouse_read
    if ge q 0
      call putc 77
      call khex q 6
      call knl
      m = add m 1
    end
    if uge n 4
      if uge m 2
        break
      end
    end
    sti
    hlt
  end
endfn

fn main -> i64 !hw
  call ser_init
  call pr_BANNER
  call knl
  call pr_BOOTMODE
  call knl
  call mb_init
  call gdt_init
  call idt_init
  call pic_init
  call pit_init 100
  call pic_mask 0 1
  sti
  call k1_tests
  call audio_boot
  call k2_tests
  call k3_tests
  call smp_tests
  call acpi_tests
  call u_tests
  call box_tests
  call k4_tests
  call kblk_tests
  call k5_tests
  call input_test
  call net_tests
  call svc_tests
  call smart_tests
  call mod_tests
  call snd_tests
  call usbmod_tests
  call hv_tests
  call hv_linux_test
  call hv_file_test
  call crypto_tests
  call wifi_tests
  call audio_tests
  call usb_drive_test
  call usb_input_test
  call pad_input_test
  call forced_panic
  call k2_forced
  call k3_forced
  t = static TS
  f = ld64 t 0
  if eq f 0
    call pr_ALLOK
    call knl
    call kexit 0
  end
  call pr_SOMEFAIL
  call knl
  call kexit 1
  ret 0
endfn
