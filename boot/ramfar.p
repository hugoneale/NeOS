; The part of the RAM drive behind DISK (boot/hw.p), for a start from the disc: a page of memory for every 4 KiB of it, taken when it is
; first written. What was never written reads as zeros.
const RAMF_PAGES 7424       ; 29 MiB
static RAMF 59392
; the desktop and its programs keep this many pages (8 MiB)
const RAMF_LEAVE 2048

; how many sectors the RAM drive has: all of them, or on a PC with little memory what half of the free memory holds behind DISK
fn ram_sectors -> i64 !hw
  d = static DISK
  top = len d
  top = shr top 9
  top = sub top 1
  f = call pmm_free_count
  f = shr f 1
  f = shl f 3
  n = add top f
  if ugt n RAM_SECTORS
    n = RAM_SECTORS
  end
  ret n
endfn

; sector o behind DISK to b, or b to it (wr 1); 0 when there is no such sector or no memory for it
fn ram_far o:i64 b:buf wr:i64 -> i64 !hw
  t = static RAMF
  p = shr o 3
  if uge p RAMF_PAGES
    ret 0
  end
  pa = ld64 t p
  if eq pa 0
    if eq wr 0
      for i 0 64
        st64 b i 0
      end
      ret 1
    end
    f = call pmm_free_count
    if ult f RAMF_LEAVE
      ret 0
    end
    fl = call irq_save
    pa = call pmm_alloc
    call irq_restore fl
    if eq pa 0
      ret 0
    end
    call frame_zero pa
    st64 t p pa
  end
  s = and o 7
  s = shl s 9
  s = add pa s
  m = phys s 512
  if eq wr 0
    for i 0 64
      v = ld64 m i
      st64 b i v
    end
    ret 1
  end
  for i 0 64
    v = ld64 b i
    st64 m i v
  end
  ret 1
endfn
