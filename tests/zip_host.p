; Zip's packing and unpacking (pkg/zip/a_unpack.p, b_pack.p) as a Linux program, for tests/test_zip.py. Standard input: a byte, 'd' to
; pack or 'i' to unpack, four bytes with the length that is to come out ('i'), then the data. Standard output: a byte, 1 when all went
; well, 0 when the data is damaged, four bytes of check sum of the unpacked data, then what came out. It must end whatever it is given.
static HIN 33554432
static HOUT 67108864
static HW 32
fn imin a:i64 b:i64 -> i64
  if a < b
    ret a
  end
  ret b
endfn
fn afs_size f:i64 -> i64
  w = static HW
  ret w.u64[0]
endfn
; file 1 is the input behind its five bytes, file 2 the output
fn afs_read f:i64 off:i64 d:buf n:i64 -> i64
  w = static HW
  s = static HIN
  m = imin(n, w.u64[0] - off)
  if m <= 0
    ret 0
  end
  for i 0 m
    d[i] = s[5 + off + i]
  end
  ret m
endfn
fn afs_write f:i64 off:i64 s:buf n:i64 -> i64
  w = static HW
  d = static HOUT
  if off + n > 67108000
    ret 0
  end
  for i 0 n
    d[8 + off + i] = s[i]
  end
  w.u64[1] = off + n
  ret n
endfn

fn main -> i64 !os
  s = static HIN
  w = static HW
  d = static HOUT
  got = 0
  loop
    room = 33554432 - got
    if room == 0
      break
    end
    t = slice s got room
    r = syscall 0 0 t
    if r <= 0
      break
    end
    got += r
  end
  w.u64[0] = got - 5
  zip_crc_init()
  zip_lg_init()
  ok = 1
  crc = 0
  if s[0] == 100
    zip_out_open(2)
    b = static ZIP_W
    size = got - 5
    off = 0
    loop
      n = imin(size - off, 65536)
      u = slice b 32768 n
      r = afs_read(1, off, u, n)
      crc = zip_crc(crc, b, 32768, n)
      off += n
      last = 0
      if off == size
        last = 1
      end
      zip_block(n, last)
      zip_out_flush(65536)
      if last != 0
        break
      end
    end
    zip_block_end()
    zip_out_flush(1)
  else
    want = s[1] | (s[2] << 8) | (s[3] << 16) | (s[4] << 24)
    m = 0
    zip_in_open(1, 0, got - 5, want, 2)
    loop
      m = zip_in_step()
      if m >= 4
        break
      end
    end
    crc = zip_z(ZIP_Z_CRC)
    if m != 4
      ok = 0
    end
    if zip_z(ZIP_Z_OUT) != want
      ok = 0
    end
  end
  d[3] = ok
  for i 0 4
    d[4 + i] = (crc >> (i * 8)) & 255
  end
  n = w.u64[1] + 5
  at = 3
  while n > 0
    t = slice d at n
    r = syscall 1 1 t
    if r <= 0
      break
    end
    at += r
    n -= r
  end
  ret 0
endfn
