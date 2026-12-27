; USB mass storage, Bulk-Only Transport with the SCSI transparent command set (INQUIRY is not needed):
; TEST UNIT READY, READ CAPACITY (10), READ (10), WRITE (10). 512 byte blocks up to 8 per command (one 4 KiB frame).

fn bulk_xfer slot:i64 dci:i64 pa:i64 len:i64 -> i64 !hw
  x = call ring_push slot dci pa len 0 0x420
  cc = call xhci_wait slot dci
  ret cc
endfn

; one BOT command. cb0..cb1 hold the first 16 command bytes as two words. dirin = 1 reads from the device.
; data lives at physical address dpa (len bytes). returns 0 on success
fn ms_cmd slot:i64 cb0:i64 cb1:i64 dpa:i64 len:i64 dirin:i64 -> i64 !hw
  buf = call xd_get slot 6
  tag = call ug_get 2
  tag = add tag 1
  call ug_set 2 tag
  call mw32 buf 0x43425355
  b4 = add buf 4
  call mw32 b4 tag
  b8 = add buf 8
  call mw32 b8 len
  fl = 0
  if ne dirin 0
    fl = 0x80
  end
  b12 = add buf 12
  call mw32 b12 fl
  ; command block length goes in byte 14; the block itself starts at byte 15
  b14 = add buf 14
  call mw8 b14 12
  w = phys buf 64
  st8 w 15 0
  for i 0 16
    ci = add 15 i
    v = cb0
    ii = i
    if uge i 8
      v = cb1
      ii = sub i 8
    end
    sh = mul ii 8
    v = shr v sh
    v = and v 255
    st8 w ci v
  end
  dout = call xd_get slot 9
  din = call xd_get slot 8
  cc = call bulk_xfer slot dout buf 31
  if ne cc 1
    ret 1
  end
  if ne len 0
    if ne dirin 0
      cc = call bulk_xfer slot din dpa len
    else
      cc = call bulk_xfer slot dout dpa len
    end
    if ne cc 1
      if ne cc 13
        ret 2
      end
    end
  end
  csw = add buf 512
  cc = call bulk_xfer slot din csw 13
  if ne cc 1
    ret 3
  end
  sg = call m32 csw
  if ne sg 0x53425355
    ret 4
  end
  c12 = add csw 12
  st = call m8 c12
  if ne st 0
    ret 5
  end
  ret 0
endfn

fn usbms_init slot:i64 !hw
  dp = call dma_page
  call xd_set slot 28 dp
  ; TEST UNIT READY until it says yes (media may need a moment)
  ok = 1
  for t 0 20
    ok = call ms_cmd slot 0 0 0 0 0
    if eq ok 0
      break
    end
  end
  ; READ CAPACITY (10): returns last LBA and block length, big endian
  r = call ms_cmd slot 0x25 0 dp 8 1
  if ne r 0
    ret
  end
  last = call m32 dp
  d4 = add dp 4
  bs = call m32 d4
  ; byte swap both
  l0 = shr last 24
  l1 = shr last 8
  l1 = and l1 0xff00
  l2 = shl last 8
  l2 = and l2 0xff0000
  l3 = shl last 24
  l3 = and l3 0xff000000
  last = or l0 l1
  last = or last l2
  last = or last l3
  b0 = shr bs 24
  b1 = shr bs 8
  b1 = and b1 0xff00
  b2 = shl bs 8
  b2 = and b2 0xff0000
  b3 = shl bs 24
  b3 = and b3 0xff000000
  bs = or b0 b1
  bs = or bs b2
  bs = or bs b3
  last = add last 1
  call xd_set slot 14 last
  call xd_set slot 15 bs
  first = call ug_get 1
  if eq first 0
    call ug_set 1 slot
  end
endfn

; READ (10) or WRITE (10) of n blocks (1..8) at lba, data in the frame at dpa (caller's buffer, physical address)
fn usbms_rw slot:i64 wr:i64 lba:i64 n:i64 pa:i64 -> i64 !hw
  bs = call xd_get slot 15
  if eq bs 0
    ret 9
  end
  len = mul n bs
  if ugt len 4096
    ret 9
  end
  dp = call xd_get slot 28
  op = 0x28
  if ne wr 0
    op = 0x2a
    ; copy caller's data into the transfer frame
    src = phys pa len
    dst = phys dp len
    for i 0 len
      c = ld8 src i
      st8 dst i c
    end
  end
  ; cb: op, flags 0, lba (4 bytes BE), group 0, count (2 bytes BE), control 0
  cb0 = op
  l3 = shr lba 24
  l3 = and l3 255
  l2 = shr lba 16
  l2 = and l2 255
  l1 = shr lba 8
  l1 = and l1 255
  l0 = and lba 255
  t = shl l3 16
  cb0 = or cb0 t
  t = shl l2 24
  cb0 = or cb0 t
  t = shl l1 32
  cb0 = or cb0 t
  t = shl l0 40
  cb0 = or cb0 t
  n1 = shr n 8
  n1 = and n1 255
  n0 = and n 255
  t = shl n1 56
  cb0 = or cb0 t
  cb1 = n0
  din = 1
  if ne wr 0
    din = 0
  end
  r = call ms_cmd slot cb0 cb1 dp len din
  if ne r 0
    ret r
  end
  if eq wr 0
    src = phys dp len
    dst = phys pa len
    for i 0 len
      c = ld8 src i
      st8 dst i c
    end
  end
  ret 0
endfn

; the first attached mass storage device: sector count, and block reads and writes at physical addresses
fn usb_blk_sectors -> i64 !hw
  s = call ug_get 1
  if eq s 0
    ret 0
  end
  r = call xd_get s 14
  ret r
endfn

fn usb_blk_read lba:i64 n:i64 pa:i64 -> i64 !hw
  s = call ug_get 1
  if eq s 0
    ret 9
  end
  call usb_lock
  r = call usbms_rw s 0 lba n pa
  call usb_unlock
  ret r
endfn

fn usb_blk_write lba:i64 n:i64 pa:i64 -> i64 !hw
  s = call ug_get 1
  if eq s 0
    ret 9
  end
  call usb_lock
  r = call usbms_rw s 1 lba n pa
  call usb_unlock
  ret r
endfn

; blocks are served one request at a time
fn usb_lock !hw
  loop
    f = call irq_save
    l = call ug_get 3
    if eq l 0
      call ug_set 3 1
      call irq_restore f
      break
    end
    call irq_restore f
    call sched_yield
  end
endfn

fn usb_unlock !hw
  call ug_set 3 0
endfn
