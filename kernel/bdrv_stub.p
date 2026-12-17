; stand-alone kernel build: there is no NeBoot drive to adopt (boot/os.p defines the real bdrv_rw in the NeOS image)
fn bdrv_rw wr:i64 lba:i64 n:i64 -> i64 !hw
  ret -5
endfn
