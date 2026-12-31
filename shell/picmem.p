; shell/picmem.p: the memory of the sheet of pictures (VIMG, apps/pic.p) in the NeOS image. 8 MB that only matter once a picture is
; shown are not part of the image's own memory: with them the installed system did not start on a UEFI computer with 512 MB, where the
; firmware and GRUB need the room. The frames are taken when the sheet is first wanted and lie at a fixed address of their own, so
; tools/picmem.py only has to say in the image's source where VIMG is. In the simulator and in programs VIMG stays a static.
; A card reads the sheet by itself, by physical address and in one piece: on a computer with one gpu/exec.p takes it at start-up,
; when memory still is in one piece. Taken later, without a card, the frames may lie anywhere.
; PXM: 0 not asked yet, 1 there, 2 the memory could not be had (asked again at the next picture); 1 where it begins when it is one
; piece, else 0
const PIC_VA 0x4200000000
const PIC_FR 2048
static PXM 16

; PIC_FR free frames in a row, taken: the first one's address, or 0
fn pic_run -> i64 !hw
  top = pmm_top()
  n = 0
  a = 256
  for f 256 top
    if pmm_used(f) != 0
      n = 0
      a = f + 1
    else
      n += 1
      if n >= PIC_FR
        break
      end
    end
  end
  if n < PIC_FR
    ret 0
  end
  e = a + PIC_FR
  pmm_reserve(a, e)
  ret a << 12
endfn

; 1 when the sheet is there, taking its memory if need be
fn pic_mem -> i64 !hw
  s = static PXM
  if s.u64[0] == 1
    ret 1
  end
  s.u64[0] = 2
  s.u64[1] = 0
  ; the rest of the system keeps some room to work in
  if pmm_free_count() < PIC_FR + 1024
    ret 0
  end
  base = pic_run()
  for i 0 PIC_FR
    pa = base + i * 4096
    if base == 0
      pa = pmm_alloc()
      if pa == 0
        ; given back as they were taken
        for k 0 i
          q = vm_unmap(PIC_VA + k * 4096)
          if q != 0
            pmm_free(q)
          end
        end
        ret 0
      end
    end
    va = PIC_VA + i * 4096
    vm_map(va, pa, 0x8000000000000002)
    w = phys va 4096
    for k 0 512
      w.u64[k] = 0
    end
  end
  s.u64[0] = 1
  s.u64[1] = base
  ret 1
endfn

; for a card: where the sheet lies in one piece, 0 when it does not
fn pic_phys -> i64 !hw
  if pic_mem() == 0
    ret 0
  end
  s = static PXM
  ret s.u64[1]
endfn
