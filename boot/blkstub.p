; The standalone NeBoot (tools/build-boot.sh) has no kernel under it: no block layer, only ATA PIO.
fn dsk_blk_ok -> i64 !hw
  ret 0
endfn

fn dsk_blk_rw wr:i64 lba:i64 n:i64 b:buf -> i64 !hw
  ret -1
endfn
