; kernel/late.p: the large buffers of the full image that are not part of the image itself.
;
; A static is part of the image: the boot loader has to find room for all of them, in one piece and at the image's own address,
; before a line of NeOS runs. With 370 MiB of statics an installed NeOS did not start on a UEFI PC with 512 MB once the image grew
; by a few MiB more, although the memory was there: the firmware and GRUB hold pieces of it. The buffers named in kernel/LATE are
; therefore taken from the frame allocator right after it is up, each in a piece of its own, and filled with zeros as a static is.
; All RAM is mapped one to one (kernel/vm.p), so where a buffer lies is its address, for the kernel and for a card alike.
;
; tools/latemem.py does the change in the joined source of the full image (build/os-all.p), so the files that own the buffers stay as
; they are, and the simulator, NeBoot alone, the installer and the programs keep plain statics: there
;   static NAME 8294400        goes away,
;   b = static NAME            becomes   b = phys <word k of LATE> 8294400   (and the function, with its callers, is marked !hw),
;   the line `; LATE_LIST` below becomes one `call late_take k bytes` for each buffer.
; LATE: word k is where buffer k begins
const LATE_MAX 64
static LATE 512

; A buffer marked `when asked` in kernel/LATE is not taken at start-up: whoever owns it asks with late_try when it is needed, may be
; told no, and gives it back with late_give (a language model's caches, ai/model.p). tools/latemem.py writes its number and size here:
; LATE_CONSTS

; buffer k of that many bytes: the first frames in a row that are all free. Without them the system cannot run: stop 3, out of memory
fn late_take k:i64 bytes:i64 !hw
  ok = call late_try k bytes
  if eq ok 0
    call kpanic 3
  end
endfn

; the same, for a buffer the system can run without: 1 when it has its memory now, 0 when there is no such piece
fn late_try k:i64 bytes:i64 -> i64 !hw
  l = static LATE
  have = ld64 l k
  if ne have 0
    ret 1
  end
  fr = add bytes 4095
  fr = shr fr 12
  top = call pmm_top
  f = dataend
  f = shr f 12
  start = f
  run = 0
  while ult f top
    u = call pmm_used f
    if ne u 0
      run = 0
      start = add f 1
    else
      run = add run 1
      if uge run fr
        f = top
      end
    end
    f = add f 1
  end
  if ult run fr
    ret 0
  end
  e = add start fr
  call pmm_reserve start e
  a = shl start 12
  n = shl fr 12
  w = phys a n
  n = shr n 3
  for i 0 n
    st64 w i 0
  end
  st64 l k a
  ret 1
endfn

; buffer k goes back to the frame allocator. Nothing may use it from here on
fn late_give k:i64 bytes:i64 !hw
  l = static LATE
  a = ld64 l k
  if eq a 0
    ret
  end
  st64 l k 0
  fr = add bytes 4095
  fr = shr fr 12
  for i 0 fr
    pa = shl i 12
    pa = add pa a
    call pmm_free pa
  end
endfn

fn late_init !hw
  ; LATE_LIST
endfn
