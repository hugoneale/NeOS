; T5: a small random generator for key exchange: a SHA-256 hash chain seeded from the time-stamp counter sampled
; around many short waits (timing jitter), the processor's random source (kernel/hwrng.p) where it has one, the adapter's MAC
; address and the tick counters. Without that source, under a virtual machine, this is weak entropy.
static RNGS 256
static RNGO 32

fn rng_seed !hw
  s = static RNGS
  sa = addr s
  ctx = add sa 64
  call sha_init ctx
  for i 0 512
    t = rdtsc
    r = call hw_random
    t = xor t r
    st64 s 0 t
    call sha_update ctx sa 8
    for j 0 40
      pause
    end
  end
  m = call nic_get 2
  st64 s 0 m
  tk = call kst_get 2
  st64 s 1 tk
  call sha_update ctx sa 16
  call sha_final ctx sa
  st64 s 4 0
endfn

fn rng_bytes out:i64 n:i64 !hw
  s = static RNGS
  sa = addr s
  seeded = ld64 s 6
  if eq seeded 0
    call rng_seed
    st64 s 6 1
  end
  ob = static RNGO
  oa = addr ob
  pos = 0
  while ult pos n
    ctr = ld64 s 4
    ctr = add ctr 1
    st64 s 4 ctr
    st64 s 5 0
    call hash256 sa 48 oa
    left = sub n pos
    if ugt left 32
      left = 32
    end
    d = add out pos
    call mem_copy d oa left
    st64 s 5 1
    call hash256 sa 48 sa
    pos = add pos 32
  end
endfn
