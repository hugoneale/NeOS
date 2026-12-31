; what the block layer names and a service does not have: legacy IDE ports stay with the kernel, and there is no boot drive here
fn ide_init -> i64
  ret 0
endfn

fn ide_rw row:i64 wr:i64 lba:i64 n:i64 -> i64
  ret -1
endfn

fn ide_flush
endfn

fn bdrv_rw wr:i64 lba:i64 n:i64 -> i64
  ret -1
endfn

fn bdrv_flush
endfn

; USB is the kernel's: a service has no USB drives
fn ublk_probe
endfn

fn ublk_rw d:i64 wr:i64 lba:i64 n:i64 b:buf -> i64
  ret -1
endfn

fn ublk_flush
endfn
