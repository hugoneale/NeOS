; stand-alone kernel build: there is no NeBoot drive to adopt (boot/os.p defines the real bdrv_rw in the NeOS image)
fn bdrv_rw wr:i64 lba:i64 n:i64 -> i64 !hw
  ret -5
endfn

; ... no drive to keep a stopped kernel's last words on (kernel/trace.p)
fn panic_keep k:buf !hw
endfn

; ... and no fonts: a text is 10 pixels a letter (shell/usrwin.p has the real one)
fn usrv_textw font:i64 s:buf n:i64 -> i64
  r = mul n 10
  ret r
endfn

fn bdrv_flush
endfn
