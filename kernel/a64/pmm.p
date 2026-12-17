; K2: physical page allocator. One bit per 4 KiB frame (1 = in use) for physical addresses below 8 GiB, filled from
; the device tree's memory node. Everything from the start of RAM to the end of the kernel image, its statics and
; the boot stack stays reserved, and so does the device tree itself.
const PMM_MAXFR 2097152
static PMB 262144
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
  for i 0 32768
    st64 b i -1
  end
  rb = call fdt_get 1
  rs = call fdt_get 2
  if eq rs 0
    rb = RAM_BASE_DEFAULT
    rs = 0x8000000
  end
  re = add rb rs
  f0 = shr rb 12
  f1 = shr re 12
  call pmm_add_range f0 f1
  ; the kernel image with its statics and the boot stack
  de = dataend
  de = add de 4095
  de = shr de 12
  call pmm_reserve f0 de
  ; the device tree
  dt = call fdt_get 0
  dz = call fdt_get 5
  if ne dt 0
    d0 = shr dt 12
    d1 = add dt dz
    d1 = add d1 4095
    d1 = shr d1 12
    call pmm_reserve d0 d1
  end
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

; a zeroed frame
fn pmm_alloc_zero -> i64 !hw
  pa = call pmm_alloc
  if eq pa 0
    call kpanic 3
  end
  w = phys pa 4096
  for i 0 512
    st64 w i 0
  end
  ret pa
endfn
