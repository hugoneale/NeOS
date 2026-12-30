; The processor's own random number source (RDRAND), when it has one.
; `pc` has no form for the instruction, so it lives in a small stub on a page of its own: written first, then mapped read-only and
; executable, and entered through an interrupt gate that only ring 0 may use. The stub tries 16 times, as Intel advises, and
; stores the value, or 0 when the source gave nothing.
;   51 50              push rcx, rax          FF C9  75 F6   dec ecx, try again
;   B9 10 00 00 00     mov ecx, 16            31 C0          xor eax, eax
;   48 0F C7 F0        rdrand rax             48 A3 imm64    mov [HWR word 1], rax
;   72 06              jc store               58 59 48 CF    pop rax, rcx, iretq
const HWR_VEC 0x82
static HWR 32
; HWR words: 0 state (0 not looked, 1 present, 2 absent), 1 the value on its way from the stub to the caller

; does the processor say it has one
fn hw_rng_has -> i64 !hw
  f = cpuid 1 2
  f = shr f 30
  f = and f 1
  ret f
endfn

fn hwr_init !hw
  h = static HWR
  st64 h 0 2
  f = call hw_rng_has
  if eq f 0
    ret
  end
  ; pages, and with them the stub, need the kernel's memory manager
  s = static VMS
  up = ld64 s 1
  if eq up 0
    st64 h 0 0
    ret
  end
  pg = call pmm_alloc_low
  if eq pg 0
    ret
  end
  call vm_map pg pg 0x8000000000000002
  c = phys pg 4096
  st64 c 0 0x4800000010b95051
  st64 c 1 0x75c9ff0672f0c70f
  st32 c 4 0x48c031f6
  st8 c 20 0xa3
  a = addr h
  a = add a 8
  for i 0 8
    k = shl i 3
    v = shr a k
    v = and v 255
    j = add i 21
    st8 c j v
  end
  st8 c 29 0x58
  st8 c 30 0x59
  st8 c 31 0x48
  st8 c 32 0xcf
  call vm_map pg pg 0
  call idt_gate HWR_VEC pg
  st64 h 0 1
endfn

; 64 random bits from the processor, or 0 when it has no source or the source failed
fn hw_random -> i64 !hw
  h = static HWR
  s = ld64 h 0
  if eq s 0
    call hwr_init
    s = ld64 h 0
  end
  if ne s 1
    ret 0
  end
  ; the stub has one result cell. Taking the value out leaves 0, so when two CPUs meet here only one gets it and the other asks again
  r = 0
  for i 0 8
    int 0x82
    r = axchg h 1 0
    ; all ones is what a known faulty processor returns after it slept
    if eq r -1
      r = 0
    end
    if ne r 0
      break
    end
  end
  ret r
endfn
