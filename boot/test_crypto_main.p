; crypto self test kernel: prints KDF verifier, KEK and the first ChaCha20 keystream words of sector 7 on the debug console
fn hexn x:i64 !hw
  for i 0 2
    s = sub 1 i
    s = shl s 2
    n = shr x s
    n = and n 15
    if lt n 10
      n = add n 48
    else
      n = add n 87
    end
    call putc n
  end
endfn

fn hexbuf b:buf n:i64 !hw
  for i 0 n
    x = ld8 b i
    call hexn x
  end
  call putc 10
endfn

fn main -> i64 !hw
  h = static HDR
  for i 0 16
    j = add 32 i
    st8 h j i
  end
  pw = static PW
  st64 pw 0 0x3736353433323130
  pn = static PWN
  st64 pn 0 8
  call kdf 100
  k = static KEK
  call hexbuf k 32
  v = static VFY
  call hexbuf v 32
  m = static MASTER
  for i 0 32
    st8 m i i
  end
  s = static SEC
  for i 0 128
    st32 s i 0
  end
  call crypt_sector 7
  call hexbuf s 64
  outb 0xf4 0
  ret 0
endfn
