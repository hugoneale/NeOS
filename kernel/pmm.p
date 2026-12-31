; K2: physical page allocator. One bit per 4 KiB frame (1 = in use) for up to 64 GiB, filled from the multiboot
; memory map. The first MiB, the kernel image with its statics, and the multiboot data stay reserved.
const PMM_MAXFR 16777216
static PMB 2097152
static PMS 128
; PMS words: 0 free frames, 1 hint (word index), 2 usable top frame (exclusive), 3 usable frames in total

fn pmm_set fr:i64 used:i64 !hw
  b = static PMB
  wi = shr fr 6
  bit = and fr 63
  m = shl 1 bit
  w = ld64 b wi
  if ne used 0
    w = or w m
  else
    nm = xor m -1
    w = and w nm
  end
  st64 b wi w
endfn

fn pmm_used fr:i64 -> i64 !hw
  b = static PMB
  wi = shr fr 6
  bit = and fr 63
  w = ld64 b wi
  w = shr w bit
  r = and w 1
  ret r
endfn

fn pmm_free_count -> i64
  s = static PMS
  r = ld64 s 0
  ret r
endfn

fn pmm_top -> i64
  s = static PMS
  r = ld64 s 2
  ret r
endfn

fn pmm_total -> i64
  s = static PMS
  r = ld64 s 3
  ret r
endfn

; make [fr0, fr1) free (only frames that are currently marked used)
fn pmm_add_range fr0:i64 fr1:i64 !hw
  s = static PMS
  if ugt fr1 PMM_MAXFR
    fr1 = PMM_MAXFR
  end
  fr = fr0
  while ult fr fr1
    u = call pmm_used fr
    if ne u 0
      call pmm_set fr 0
      n = ld64 s 0
      n = add n 1
      st64 s 0 n
      t = ld64 s 3
      t = add t 1
      st64 s 3 t
    end
    fr = add fr 1
  end
  top = ld64 s 2
  if ugt fr1 top
    st64 s 2 fr1
  end
endfn

; keep [fr0, fr1) out of the allocator
fn pmm_reserve fr0:i64 fr1:i64 !hw
  s = static PMS
  fr = fr0
  while ult fr fr1
    if ult fr PMM_MAXFR
      u = call pmm_used fr
      if eq u 0
        call pmm_set fr 1
        n = ld64 s 0
        n = sub n 1
        st64 s 0 n
      end
    end
    fr = add fr 1
  end
endfn

fn pmm_init !hw
  b = static PMB
  for i 0 262144
    st64 b i -1
  end
  m = static MBS
  ma = ld64 m 3
  ml = ld64 m 4
  off = 0
  while ult off ml
    e = add ma off
    w = phys e 24
    size = ld32 w 0
    blo = ld32 w 1
    bhi = ld32 w 2
    llo = ld32 w 3
    lhi = ld32 w 4
    ty = ld32 w 5
    base = shl bhi 32
    base = or base blo
    len = shl lhi 32
    len = or len llo
    if eq ty 1
      f0 = add base 4095
      f0 = shr f0 12
      end_ = add base len
      f1 = shr end_ 12
      if ult f0 f1
        call pmm_add_range f0 f1
      end
    end
    off = add off size
    off = add off 4
  end
  ; reserved: first MiB, the kernel image and everything it declared (statics, stack, boot page tables)
  de = dataend
  de = add de 4095
  de = shr de 12
  call pmm_reserve 0 de
  ; multiboot information, command line and memory map
  mb = ld64 m 0
  f = shr mb 12
  fa = add f 1
  call pmm_reserve f fa
  cp = ld64 m 5
  f = shr cp 12
  fa = add f 2
  call pmm_reserve f fa
  f = shr ma 12
  fe = add ma ml
  fe = add fe 4095
  fe = shr fe 12
  call pmm_reserve f fe
  ; modules the boot loader put in memory (the installer's payload)
  mc = call mod_count
  for i 0 mc
    a = call mod_start i
    e = call mod_end i
    f = shr a 12
    fe = add e 4095
    fe = shr fe 12
    call pmm_reserve f fe
  end
  ; who may have how much of it (kernel/budget.p)
  call bud_init
endfn

; first free frame at or above frame fmin, below frame fmax; returns the physical address or 0
fn pmm_alloc_range fmin:i64 fmax:i64 -> i64 !hw
  s = static PMS
  b = static PMB
  top = ld64 s 2
  if ult top fmax
    fmax = top
  end
  fr = fmin
  r = 0
  while ult fr fmax
    wi = shr fr 6
    w = ld64 b wi
    if eq w -1
      fr = add wi 1
      fr = shl fr 6
      cont
    end
    bit = and fr 63
    u = shr w bit
    u = and u 1
    if eq u 0
      call pmm_set fr 1
      n = ld64 s 0
      n = sub n 1
      st64 s 0 n
      r = shl fr 12
      break
    end
    fr = add fr 1
  end
  ret r
endfn

fn pmm_alloc -> i64 !hw
  s = static PMS
  h = ld64 s 1
  r = call pmm_alloc_range h PMM_MAXFR
  if eq r 0
    r = call pmm_alloc_range 0 h
  end
  if ne r 0
    f = shr r 12
    st64 s 1 f
  end
  ret r
endfn

; below 4 GiB, for page tables built before every frame is mapped
fn pmm_alloc_low -> i64 !hw
  r = call pmm_alloc_range 256 1048576
  ret r
endfn

; at or above 4 GiB
fn pmm_alloc_high -> i64 !hw
  r = call pmm_alloc_range 1048576 PMM_MAXFR
  ret r
endfn

fn pmm_free pa:i64 !hw
  fr = shr pa 12
  s = static PMS
  u = call pmm_used fr
  if eq u 0
    call kpanic 2
  end
  call pmm_set fr 0
  n = ld64 s 0
  n = add n 1
  st64 s 0 n
endfn
