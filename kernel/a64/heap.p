; K2: kernel heap. Lives at virtual 0x40_0000_0000 (not an identity address), backed page by page by the frame
; allocator. Small blocks come from per-class free lists (32 to 2048 bytes including a 16-byte header, carved
; from 4 KiB pages); larger blocks take whole pages and give them back on free. Headers carry a class and a magic
; so a freed-twice or corrupted block ends in a panic bundle instead of silent damage.
const HEAP_BASE 0x4000000000
const HEAP_END 0x4040000000
const H_ALLOC 0xa11c0000
const H_FREE 0xfee50000
const H_LARGE 0x1a26e000
static HPS 128
; HPS words: 0 next virtual page, 1-7 free list per class, 12 live blocks, 13 pages mapped, 14 allocations, 15 frees

fn heap_init !hw
  h = static HPS
  st64 h 0 HEAP_BASE
endfn

; map n fresh pages at the next free virtual addresses; returns the first
fn heap_pages n:i64 -> i64 !hw
  h = static HPS
  va = ld64 h 0
  e = shl n 12
  e = add e va
  if ugt e HEAP_END
    call kpanic 3
  end
  st64 h 0 e
  for i 0 n
    pa = call pmm_alloc
    if eq pa 0
      call kpanic 3
    end
    a = shl i 12
    a = add a va
    call vm_map a pa 0x8000000000000002
  end
  c = ld64 h 13
  c = add c n
  st64 h 13 c
  ret va
endfn

fn heap_class need:i64 -> i64
  c = 0
  sz = 32
  while ult sz need
    sz = shl sz 1
    c = add c 1
  end
  ret c
endfn

fn poke a:i64 v:i64 !hw
  w = phys a 8
  st64 w 0 v
endfn

fn heap_hdr va:i64 w0:i64 w1:i64 !hw
  w = phys va 16
  st64 w 0 w0
  st64 w 1 w1
endfn

; pop the head block of class c's free list: returns its payload address
fn heap_take b:i64 c:i64 -> i64 !hw
  h = static HPS
  hd = add c 1
  w = phys b 24
  m = ld64 w 0
  exp = or H_FREE c
  if ne m exp
    call kpanic 1
  end
  nxt = ld64 w 2
  st64 h hd nxt
  al = or H_ALLOC c
  st64 w 0 al
  r = add b 16
  ret r
endfn

fn kmalloc n:i64 -> i64 !hw
  h = static HPS
  f = call irq_save
  need = add n 16
  r = 0
  if ugt need 2048
    pg = add need 4095
    pg = shr pg 12
    va = call heap_pages pg
    call heap_hdr va H_LARGE pg
    r = add va 16
  else
    c = call heap_class need
    sz = shl 32 c
    hd = add c 1
    head = ld64 h hd
    if eq head 0
      pgva = call heap_pages 1
      off = 0
      while ule off 4096
        nx = add off sz
        if ugt nx 4096
          break
        end
        b = add pgva off
        fr = or H_FREE c
        call heap_hdr b fr 0
        link = add b 16
        call poke link head
        head = b
        off = nx
      end
      st64 h hd head
    end
    r = call heap_take head c
  end
  lv = ld64 h 12
  lv = add lv 1
  st64 h 12 lv
  k = ld64 h 14
  k = add k 1
  st64 h 14 k
  call irq_restore f
  ret r
endfn

fn kfree p:i64 !hw
  h = static HPS
  f = call irq_save
  va = sub p 16
  tr = call vm_translate va
  if eq tr 0
    call kpanic 1
  end
  w = phys va 24
  m = ld64 w 0
  cls = and m 0xffff0000
  c = and m 0xffff
  if eq m H_LARGE
    pg = ld64 w 1
    st64 w 0 0
    for i 0 pg
      a = shl i 12
      a = add a va
      pa = call vm_unmap a
      if ne pa 0
        call pmm_free pa
      end
    end
    cn = ld64 h 13
    cn = sub cn pg
    st64 h 13 cn
  else
    if ne cls H_ALLOC
      call kpanic 1
    end
    if uge c 7
      call kpanic 1
    end
    fr = or H_FREE c
    st64 w 0 fr
    hd = add c 1
    head = ld64 h hd
    st64 w 2 head
    st64 h hd va
  end
  lv = ld64 h 12
  lv = sub lv 1
  st64 h 12 lv
  k = ld64 h 15
  k = add k 1
  st64 h 15 k
  call irq_restore f
endfn

fn heap_live -> i64
  h = static HPS
  r = ld64 h 12
  ret r
endfn
