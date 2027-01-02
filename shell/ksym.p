; The kernel's functions by address, so that the place a stop happened at can be given by name (roadmap 5.3).
; P-Type writes the list when it builds the kernel (`map`), tools/mkksyms.py packs it, and it comes with the system file behind its
; code (shell/lines.p). A drive made by tools/mkdisk.py has it outside the file system too, 256 sectors from KSYM_LBA. It is not part of the kernel image, is not secret and is not trusted: every index is
; tested before it is used, a table of another build is not used (the address of ksym_anchor has to be this kernel's), and a
; wrong name in a report is the worst a changed table can do. Without a table a stop is reported by address, as before.
const KSYM_LBA 32512
const KSYM_MAGIC 0x4d59534b534f454e
static KSYM 131072
; 0 state (0 not looked yet, 1 there, 2 none), 1 entries, 2 bytes
static KSG 32

fn ksym_anchor -> i64
  ret 7
endfn

; four bytes of the table at byte p, as a number
fn ksym_u32 p:i64 -> i64
  k = static KSYM
  v = 0
  for i 0 4
    j = add p i
    c = ld8 k j
    sh = shl i 3
    c = shl c sh
    v = or v c
  end
  ret v
endfn

; read the table from the drive, once. 1 when there is one for this kernel
fn ksym_load -> i64 !hw
  g = static KSG
  st = ld64 g 0
  if eq st 1
    ret 1
  end
  if eq st 2
    ret 0
  end
  st64 g 0 2
  k = static KSYM
  ; the system file brings its own list (shell/lines.p); the drive's is for one that was built without
  mine = call ln_ksyms
  if eq mine 0
    h = slice k 0 512
    r = call ata_read KSYM_LBA h
    if eq r 0
      ret 0
    end
  end
  m = ld64 k 0
  if ne m KSYM_MAGIC
    ret 0
  end
  n = ld64 k 1
  b = ld64 k 2
  a = ld64 k 3
  me = fnaddr ksym_anchor
  if ne a me
    ret 0
  end
  if ult b 64
    ret 0
  end
  if ugt b 131072
    ret 0
  end
  secs = add b 511
  secs = shr secs 9
  if ne mine 0
    secs = 1
  end
  for i 1 secs
    off = shl i 9
    h = slice k off 512
    lba = add KSYM_LBA i
    r = call ata_read lba h
    if eq r 0
      ret 0
    end
  end
  st64 g 1 n
  st64 g 2 b
  st64 g 0 1
  ret 1
endfn

; the entry of the function that holds addr: where it starts in the table, or -1. The function is the one with the highest
; start at or below addr; an address more than 1 MiB past it belongs to nothing here
fn ksym_find addr:i64 -> i64
  g = static KSG
  st = ld64 g 0
  if ne st 1
    ret -1
  end
  k = static KSYM
  b = ld64 g 2
  best = -1
  p = 64
  loop
    q = add p 5
    if ugt q b
      break
    end
    a = call ksym_u32 p
    q = add p 4
    l = ld8 k q
    e = add p 5
    e = add e l
    if ugt e b
      break
    end
    if ugt a addr
      break
    end
    best = p
    p = e
  end
  if lt best 0
    ret -1
  end
  a = call ksym_u32 best
  d = sub addr a
  if ugt d 1048576
    ret -1
  end
  ret best
endfn

; where the function of entry p starts, and where the next one does (0 for the last)
fn ksym_lo p:i64 -> i64
  k = static KSYM
  a = call ksym_u32 p
  ret a
endfn

fn ksym_hi p:i64 -> i64
  g = static KSG
  k = static KSYM
  b = ld64 g 2
  q = add p 4
  l = ld8 k q
  e = add p 5
  e = add e l
  q = add e 5
  if ugt q b
    ret 0
  end
  a = call ksym_u32 e
  ret a
endfn

; the name of entry p: byte i of it, 0 past its end
fn ksym_ch p:i64 i:i64 -> i64
  k = static KSYM
  q = add p 4
  l = ld8 k q
  if uge i l
    ret 0
  end
  q = add p 5
  q = add q i
  c = ld8 k q
  ret c
endfn

; the first 16 letters of the name packed into two words (which 0 and 1), as the agents keep names
fn ksym_word p:i64 which:i64 -> i64
  w = 0
  for i 0 8
    j = shl which 3
    j = add j i
    c = call ksym_ch p j
    s = shl i 3
    c = shl c s
    w = or w c
  end
  ret w
endfn
