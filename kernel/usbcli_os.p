; USB in the system image, where the driver is a service (svc/usb.p) and kernel/xhci.p, hid.p, usb.p and usbms.p are not built in:
; the names the block layer, NeBoot and the hardware report always called, each a question to the service (kernel/usbcli.p).
fn ublk_probe !hw
  call uc_probe
endfn

; read or write n sectors of the drive in row d of the block table; b holds 512 * n bytes
fn ublk_rw d:i64 wr:i64 lba:i64 n:i64 b:buf -> i64 !hw
  t = static BLKT
  row = call blk_row d
  j = add row 2
  i = ld64 t j
  r = call uc_rw i wr lba n b
  ret r
endfn

fn ublk_flush !hw
  call uc_flush
endfn

; 0 drives there; the rest is the service's to say and is not asked here
fn ublk_stat k:i64 -> i64
  r = 0
  if eq k 0
    r = call uc_stat 0
  end
  ret r
endfn

fn usb_controllers -> i64
  r = call uc_stat 4
  ret r
endfn

fn usb_count -> i64
  r = call uc_stat 5
  ret r
endfn
