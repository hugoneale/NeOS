; stand-alone kernel build: there is no NeBoot drive to adopt (boot/os.p defines the real bdrv_rw in the NeOS image)
fn bdrv_rw wr:i64 lba:i64 n:i64 -> i64 !hw
  ret -5
endfn

; ... and no fonts: a text is 10 pixels a letter, an app string 100 plus its key (shell/usrwin.p has the real one)
fn usrv_textw font:i64 s:buf n:i64 key:i64 -> i64
  if ge key 0
    r = add key 100
    ret r
  end
  r = mul n 10
  ret r
endfn
