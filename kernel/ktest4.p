; K4 boot tests: PCI, xHCI, USB enumeration and the HID parser. The parser tests run on synthetic descriptors and
; reports with no hardware, so they also run in a VM without a USB controller.

fn usb_poll_thread arg:i64 !hw
  loop
    call xhci_poll
    call usb_service
    call sched_sleep 1
  end
endfn

; copy the bytes of a sample descriptor into a frame and parse them as device slot 15
fn t4_load which:i64 -> i64 !hw
  pa = call dma_page
  w = phys pa 4096
  n = 0
  if eq which 0
    call hid_sample_mouse w
    n = call hid_sample_mouse_len
  end
  if eq which 1
    call hid_sample_tablet w
    n = call hid_sample_tablet_len
  end
  if eq which 2
    call hid_sample_touchpad w
    n = call hid_sample_touchpad_len
  end
  call hid_parse 15 pa n
  ret pa
endfn

fn t4_drain !hw
  loop
    r = call ptr_read
    if lt r 0
      break
    end
  end
  loop
    r = call kbd_read
    if lt r 0
      break
    end
  end
endfn

fn t4_put pa:i64 i:i64 v:i64 !hw
  a = add pa i
  call mw8 a v
endfn

; touchpad report: id 1, two fingers (tip, id, x, y), count, button
fn t4_pad pa:i64 t0:i64 p0:i64 t1:i64 p1:i64 !hw
  x0 = shr p0 16
  y0 = and p0 0xffff
  x1 = shr p1 16
  y1 = and p1 0xffff
  call t4_put pa 0 1
  call t4_put pa 1 t0
  call t4_put pa 2 0
  xl = and x0 255
  call t4_put pa 3 xl
  xh = shr x0 8
  call t4_put pa 4 xh
  yl = and y0 255
  call t4_put pa 5 yl
  yh = shr y0 8
  call t4_put pa 6 yh
  call t4_put pa 7 t1
  call t4_put pa 8 1
  xl = and x1 255
  call t4_put pa 9 xl
  xh = shr x1 8
  call t4_put pa 10 xh
  yl = and y1 255
  call t4_put pa 11 yl
  yh = shr y1 8
  call t4_put pa 12 yh
  n = add t0 t1
  call t4_put pa 13 n
  call t4_put pa 14 0
endfn

fn t4_hid_tests !hw
  call hid_map_init
  call xd_set 15 0 0
  ; keyboard: 'a' pressed (0x04), released
  call xd_set 15 0 1
  call xd_set 15 16 0
  call t4_drain
  rp = call dma_page
  call t4_put rp 2 4
  call hid_report 15 rp 8
  a = call kbd_read
  call t4_put rp 2 0
  call hid_report 15 rp 8
  b = call kbd_read
  c = call kbd_read
  ok = 0
  if eq a 0x1c
    if eq b 0xf0
      if eq c 0x1c
        ok = 1
      end
    end
  end
  call t_begin ok
  call pr_T_KBDMAP
  call knl
  ; mouse report descriptor: classify, then decode a report with button 1, dx 5, dy -3, wheel 1
  pa = call t4_load 0
  k = call hid_classify 15
  call xd_set 15 0 k
  call xd_set 15 13 0
  call t4_drain
  call t4_put rp 0 1
  call t4_put rp 1 5
  call t4_put rp 2 253
  call t4_put rp 3 1
  call hid_report 15 rp 4
  e = call ptr_read
  ok = 0
  if eq k 2
    bt = shr e 4
    bt = and bt 255
    dx = shr e 16
    dx = and dx 0xffff
    dy = shr e 32
    dy = and dy 0xffff
    wh = shr e 48
    wh = and wh 255
    if eq bt 1
      if eq dx 5
        if eq dy 0xfffd
          if eq wh 1
            ok = 1
          end
        end
      end
    end
  end
  call t_begin ok
  call pr_T_BTNS
  call knl
  ; tablet: x = 0x4000 of 0x7fff, y = 0x7fff, button 2
  pa = call t4_load 1
  k = call hid_classify 15
  call xd_set 15 0 k
  call t4_drain
  call t4_put rp 0 2
  call t4_put rp 1 0
  call t4_put rp 2 0x40
  call t4_put rp 3 0xff
  call t4_put rp 4 0x7f
  call t4_put rp 5 0
  call hid_report 15 rp 6
  e = call ptr_read
  ok = 0
  if eq k 3
    kd = and e 15
    bt = shr e 4
    bt = and bt 255
    x = shr e 16
    x = and x 0xffff
    y = shr e 32
    y = and y 0xffff
    if eq kd 1
      if eq bt 2
        if eq x 16384
          if eq y 32767
            ok = 1
          end
        end
      end
    end
  end
  call t_begin ok
  call pr_T_HIDPARSE
  call knl
  ; touchpad: classify, a swipe moves the pointer, a short touch clicks, two fingers scroll
  pa = call t4_load 2
  k = call hid_classify 15
  call xd_set 15 0 k
  call xd_set 15 19 0
  call t4_drain
  call t4_pad rp 1 6553700 0 0
  call hid_report 15 rp 15
  call t4_pad rp 1 13107350 0 0
  call hid_report 15 rp 15
  e = call ptr_read
  dx = shr e 16
  dx = and dx 0xffff
  dy = shr e 32
  dy = and dy 0xffff
  ok = 0
  if eq k 4
    if eq dx 180
      if eq dy 90
        ok = 1
      end
    end
  end
  call t_begin ok
  call pr_T_SWIPE
  call knl
  ; lift, then tap in the middle
  call t4_pad rp 0 0 0 0
  call hid_report 15 rp 15
  call t4_drain
  call t4_pad rp 1 32768250 0 0
  call hid_report 15 rp 15
  call t4_pad rp 0 0 0 0
  call hid_report 15 rp 15
  e1 = call ptr_read
  e2 = call ptr_read
  b1 = shr e1 4
  b1 = and b1 255
  b2 = shr e2 4
  b2 = and b2 255
  ok = 0
  if eq b1 1
    if eq b2 0
      if ge e2 0
        ok = 1
      end
    end
  end
  call t_begin ok
  call pr_T_TAP
  call knl
  ; two fingers move down by 50 units of 500: wheel +2 (check only the sign and size)
  call t4_drain
  call t4_pad rp 1 19661000 1 26214600
  call hid_report 15 rp 15
  call t4_pad rp 1 19661050 1 26214650
  call hid_report 15 rp 15
  e = call ptr_read
  wh = shr e 48
  wh = and wh 255
  ok = 0
  if eq wh 2
    ok = 1
  end
  call t_begin ok
  call pr_T_SCROLL
  call knl
  call t4_drain
  call xd_set 15 0 0
  call t4_pad rp 0 0 0 0
  call hid_report 15 rp 15
endfn

fn t4_pci_usb !hw
  n = call pci_count
  ok = 0
  if ugt n 0
    ok = 1
  end
  call t_begin ok
  call pr_T_PCI
  call knl
endfn

fn k4_tests !hw
  call t4_hid_tests
  ; `usbmod`: the controllers are the USB module's in that run (kernel/ktest11.p)
  p = 0x646f6d627375
  x = call cmd_has p 6
  if ne x 0
    ret
  end
  have = call xhci_init
  call t4_pci_usb
  if eq have 0
    call pr_T_NOUSB
    call knl
    ret
  end
  call t_begin 1
  call pr_T_XHCI
  call knl
  call usb_enumerate
  n = call usb_count
  call t_begin 1
  call pr_T_USBENUM
  call knl
  e = fnaddr usb_poll_thread
  t = call thread_create e 0 1
  call pr_USBPOLL
  call knl
  ms = call usb_ms_unit
  if ne ms 0
    call usb_ms_tests
    call usb_blk_tests
  end
endfn

; the first USB drive in the block table, or -1
fn usb_blk_row -> i64 !hw
  n = call blk_count
  for d 0 n
    k = call blk_kind d
    if eq k 7
      ret d
    end
  end
  ret -1
endfn

; the same drive as a row of the block table, which is how NeBoot, the sealed volume and the installer reach it
fn usb_blk_tests !hw
  n = call blk_probe
  d = call usb_blk_row
  ok = 0
  if ge d 0
    ok = 1
  end
  call t_begin ok
  call pr_T_USBROW
  s = call blk_sectors d
  call kdec s
  call knl
  if lt d 0
    ret
  end
  ; 24 sectors at an odd place: three commands, and nothing next to them touched
  a = call blk_selftest d 101 24 77
  b = call blk_selftest d 99 2 5
  c = call blk_selftest d 125 3 9
  ok = 0
  if ne a 0
    if ne b 0
      if ne c 0
        ok = 1
      end
    end
  end
  x = static BT2
  rc = call blk_rw d 0 101 24 x
  y = ld64 x 0
  if ne y 77
    ok = 0
  end
  call t_begin ok
  call pr_T_USBBLK
  call knl
  ; past the end, and a flush
  e = sub s 1
  rc = call blk_rw d 0 e 2 x
  ok = 0
  if ne rc 0
    ok = 1
  end
  call blk_flush
  r2 = call blk_rw d 0 e 1 x
  if ne r2 0
    ok = 0
  end
  call t_begin ok
  call pr_T_USBEND
  call knl
endfn

; kernel command line `usbdrive`: every USB drive in the block table is written and read back, again and again, and each round
; says how it went, so the test can pull drives out and put them back in the middle (tests/test_usbdrive.py)
;   D<row> ok <round> back <drives that came back>      D<row> rc <what blk_rw said>      drives <how many USB rows>
fn usb_drive_test !hw
  p = 0x6576697264627375
  x = call cmd_has p 8
  if eq x 0
    ret
  end
  ; the block tests before this one filled the table their own way, without the USB drives
  n = call blk_probe
  call pr_USBDRV
  call knl
  round = 0
  shown = -1
  loop
    n = call blk_count
    nu = 0
    for d 0 n
      k = call blk_kind d
      if eq k 7
        nu = add nu 1
      end
    end
    if ne nu shown
      shown = nu
      call pr_USBDRVN
      call kdec nu
      call knl
    end
    for d 0 n
      k = call blk_kind d
      if eq k 7
        lba = urem round 16
        lba = shl lba 3
        lba = add lba 256
        sd = add round d
        ok = call blk_selftest d lba 8 sd
        call putc 68
        call kdec d
        if ne ok 0
          call pr_USBDRVOK
          call kdec round
          call pr_USBDRVBK
          bk = call ublk_stat 5
          call kdec bk
        else
          call pr_USBDRVRC
          a = static BT1
          ; what the write said, or the read when the write was taken (0: both went through and the sectors differ)
          rc = call blk_rw d 1 lba 1 a
          if eq rc 0
            rc = call blk_rw d 0 lba 1 a
          end
          rc = sub 0 rc
          call kdec rc
        end
        call knl
      end
    end
    round = add round 1
    call sched_sleep 10
  end
endfn

fn usb_ms_tests !hw
  pa = call dma_page
  rc = call usb_blk_read 0 1 pa
  ok = 0
  if eq rc 0
    ok = 1
  end
  call t_begin ok
  call pr_T_USBMS
  call knl
  call pr_USBSEC0
  w = phys pa 8
  for i 0 8
    c = ld8 w i
    call khex c 2
  end
  call knl
  ; write a pattern to sector 3 and read it back
  pw = call dma_page
  ww = phys pw 512
  for i 0 512
    v = mul i 7
    v = add v 13
    v = and v 255
    st8 ww i v
  end
  r1 = call usb_blk_write 3 1 pw
  pr = call dma_page
  r2 = call usb_blk_read 3 1 pr
  wr = phys pr 512
  same = 1
  for i 0 512
    a = ld8 ww i
    b = ld8 wr i
    if ne a b
      same = 0
    end
  end
  ok = 0
  if eq r1 0
    if eq r2 0
      ok = same
    end
  end
  call t_begin ok
  call pr_T_USBMSW
  call knl
endfn

; kernel command line `usbtest`: print every key byte (K) and pointer event (P) the USB drivers produce.
; With `usblong` too it goes on for more reports than a transfer ring has places (255), so the ring has to wrap
fn usb_input_test !hw
  p = 0x74736574627375
  x = call cmd_has p 7
  if eq x 0
    ret
  end
  have = call usb_controllers
  if eq have 0
    ret
  end
  nn = 4
  mm = 6
  p = 0x676e6f6c627375
  x = call cmd_has p 7
  if ne x 0
    nn = 420
    mm = 600
  end
  call pr_USBTEST
  call knl
  n = 0
  m = 0
  loop
    k = call kbd_read
    if ge k 0
      call putc 75
      call khex k 2
      call knl
      n = add n 1
    end
    q = call ptr_read
    if ge q 0
      call pr_USBPTR
      call khex q 16
      call knl
      m = add m 1
    end
    if uge n nn
      if uge m mm
        break
      end
    end
    sti
    hlt
  end
endfn

static PADSEEN 64
; kernel command line `padtest`: print what the game controllers say. G, the place and what it is when one comes or goes;
; J, the place and its state whenever that changes. It ends when back and start are held together on any controller
fn pad_input_test !hw
  p = 0x74736574646170
  x = call cmd_has p 7
  if eq x 0
    ret
  end
  have = call usb_controllers
  if eq have 0
    ret
  end
  call pr_PADTEST
  call knl
  ; what was printed last: for each place what it is and how often its state had changed
  seen = static PADSEEN
  for i 0 8
    st64 seen i 0
  end
  done = 0
  loop
    for i 0 4
      w = call pad_get i 0
      n = call pad_get i 2
      i4 = add i 4
      ow = ld64 seen i
      on = ld64 seen i4
      if ne w ow
        st64 seen i w
        call putc 71
        call khex i 1
        call putc 32
        call khex w 16
        call knl
      end
      if ne n on
        st64 seen i4 n
        v = call pad_get i 1
        if ne w 0
          call putc 74
          call khex i 1
          call putc 32
          call khex v 16
          call knl
          b = and v 0xc0
          if eq b 0xc0
            done = 1
          end
        end
      end
    end
    if ne done 0
      break
    end
    sti
    hlt
  end
endfn

