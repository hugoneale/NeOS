; tests/perffake.p: a performance monitor with made-up numbers, for the simulator (PRF=tests/perffake.p tools/build_sim.sh). Compact P-Type.
; Nothing here is measured. Its recorder runs fast: every tick is 20 seconds, so 30 minutes are over after 90 ticks and the hour after 180.
static FKR 64            ; 0 state, 1 the tick it began, 2 readings when it was stopped
static FKW 256
fn fk k:i64 -> i64
  s = static FKR
  ret s.u64[k]
endfn
fn fk_n -> i64
  if fk(0) == 2
    ret fk(2)
  end
  ret imin((tick_real() - fk(1)) * 20, 3600)
endfn
; a number that looks alive: between lo and lo + span, with a peak now and then
fn fk_wave i:i64 lo:i64 span:i64 -> i64
  v = lo + ((i * 7919) ^ (i * 31)) % imax(span / 3, 1)
  if i % 23 < 3
    v += span * 2 / 3
  end
  ret v
endfn
; word n of the record
fn fk_word n:i64 -> i64
  if n < 16
    if n == 0
      ret 0x50524631
    end
    if n == 1
      ret 1
    end
    if n == 2
      ret 127
    end
    if n == 3
      ret fk_n()
    end
    if n == 4
      ret 60
    end
    if n == 5
      ret 8
    end
    if n == 6
      ret 4089446
    end
    if n == 7
      ret 1
    end
    ret 0
  end
  i = (n - 16) / 15
  k = (n - 16) % 15
  if k == 0
    ret 1 | 14 << 8
  end
  if k == 1
    ret i
  end
  if k == 2
    ret fk_wave(i / 10, 90, 400)
  end
  if k == 3
    ret 771000 + i * 10
  end
  if k == 8
    ret 30
  end
  if k == 9
    ret 8100
  end
  if k == 10
    ret 0
  end
  ret fk_wave(i + k, 100, 900)
endfn
fn fk_row r:i64 kw:i64 cpu:i64 kib:i64 o:buf
  for i 0 16
    o.u64[1 + r * 16 + i] = 0
  end
  b = 1 + r * 16
  o.u64[b] = kw >> 32
  o.u64[b + 1] = 20 + r
  o.u64[b + 2] = 1
  o.u64[b + 4] = kw & 0xffffffff
  o.u64[b + 5] = cpu
  o.u64[b + 6] = kib
  o.u64[b + 7] = 30 + r * 3
  o.u64[b + 8] = 200 + r * 20
  o.u64[b + 9] = r * 4096
  o.u64[b + 10] = 10 + r
  o.u64[b + 11] = cpu * 300
  o.u64[b + 13] = 4000 + r * 300
  o.u64[b + 14] = 1
endfn
fn prf_get k:i64 a:i64 o:buf -> i64
  sec = 600 + tick_real() / 30
  if k == 0
    for i 0 32
      o.u64[i] = 0
    end
    o.u64[NW_VER] = 1
    o.u64[NW_SEQ] = sec
    o.u64[NW_SEC] = sec
    if fk(0) == 1
      o.u64[NW_SEC] = 7200 + fk_n()
    end
    o.u64[NW_CORES] = 8
    o.u64[NW_USED] = 8
    o.u64[NW_MHZ] = 2400
    o.u64[NW_BUSY] = 142
    o.u64[NW_SW] = 1840
    o.u64[NW_IRQ] = 960
    o.u64[NW_SYS] = 5200
    o.u64[NW_PF] = 210
    o.u64[NW_MEM] = 4089446
    o.u64[NW_TAKEN] = 771072
    o.u64[NW_KERN] = 99328
    o.u64[NW_DESK] = 151552
    o.u64[NW_PROG] = 458752
    o.u64[NW_CACHE] = 61440
    o.u64[NW_RD] = 1200000
    o.u64[NW_WR] = 300000
    o.u64[NW_DBUSY] = 40
    o.u64[NW_DANS] = 180
    o.u64[NW_DN] = 1100000
    o.u64[NW_UP] = 158000
    o.u64[NW_PICS] = 30
    o.u64[NW_PAVG] = 8100
    o.u64[NW_PDRAW] = 4200
    o.u64[NW_PJOIN] = 2100
    o.u64[NW_PSEND] = 1800
    o.u64[NW_PCHG] = 120
    o.u64[NW_PLATE] = 2
    o.u64[NW_PMAX] = 31000
    ret 256
  end
  if k == 1
    for i 0 8
      o.u64[i] = fk_wave(sec + i * 5, 60, 500)
    end
    ret 64
  end
  if k == 2
    o.u64[0] = 6
    fk_row(0, 2 << 32 | A_BROWSER, 51, 319488, o)
    fk_row(1, 0, 31, 151552, o)
    fk_row(2, 2 << 32 | A_TASK, 11, 64512, o)
    fk_row(3, 2 << 32 | A_CALC, 4, 14336, o)
    fk_row(4, 1, 4, 6144, o)
    fk_row(5, 3, 1, 4096, o)
    ret 8 * 97
  end
  if k == 3
    for i 0 60
      o.u64[i] = fk_wave(sec + i, 80 + (a & 255) * 200, 300 + (a & 7) * 900)
      if a & 255 == PC_MEM
        o.u64[i] = 188
      end
    end
    ret 480
  end
  if k == 4
    o.u64[0] = 64
    for i 0 64
      o.u64[1 + i * 4] = fk_wave(sec + i, 3800, 1800)
      o.u64[2 + i * 4] = 2100
      o.u64[3 + i * 4] = 1800
      o.u64[4 + i * 4] = 0
    end
    ret 8 * 257
  end
  if k == 6
    if fk(0) == 1
      if fk_n() >= 3600
        r = prf_do(2, 0)
      end
    end
    o.u64[0] = fk(0)
    o.u64[1] = fk_n()
    o.u64[2] = fk_n() * 720
    o.u64[3] = 0
    o.u64[4] = fk_n() / 900
    o.u64[5] = 1
    o.u64[6] = 7200
    o.u64[7] = 127
    if fk(0) == 0
      o.u64[1] = 0
    end
    ret 64
  end
  if k == 7
    all = 16 + fk_n() * 15
    n = clamp(all - a / 4, 0, 1008)
    for i 0 n
      o.u32[i] = fk_word(a / 4 + i)
    end
    ret n * 4
  end
  ret 0
endfn
fn prf_do op:i64 a:i64 -> i64
  s = static FKR
  if op == 1
    s.u64[0] = 1
    s.u64[1] = tick_real()
  end
  if op == 2
    s.u64[2] = fk_n()
    s.u64[0] = 2
  end
  if op == 4
    s.u64[0] = 0
  end
  ret 0
endfn
