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

; buffer k of that many bytes: the first frames in a row that are all free. Without them the system cannot run: stop 3, out of memory
fn late_take k:i64 bytes:i64 !hw
  l = static LATE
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
    call kpanic 3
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
endfn

fn late_init !hw
  ; LATE_LIST
endfn
