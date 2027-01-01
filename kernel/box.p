; kernel/box.p: the kernel's part of the sealed box for another system's programs (docs/WINAPPS.md, W.4).
; A box is an ordinary process with one more right (UR_BOX). Its own code, the host, is P-Type like every NeOS program. The foreign
; program is loaded by the host into the same process and runs there as a guest: the same ring 3, the same page tables, the same
; rights and no others. The kernel does three things for it and knows nothing about Windows:
;   40 xmap(pages)   pages the process may write and run, for the guest's code (at most BOX_PAGES)
;   41 enter(ctx)    hand the processor to the guest with the registers in ctx (the trap frame's 21 words: r15 .. r8, rdi, rsi, rbp,
;                    rbx, rdx, rcx, rax, gs, rip, -, flags, rsp, -). The host's own registers are kept here meanwhile. Word 21 is
;                    how many ticks of the clock the turn may last (0: as long as the guest likes). gs (word 15) is the base
;                    of the guest's GS segment, 0 or an address in the process; the host sets it before every turn
;   back             the guest's next `int 0x80`, whatever its number, and any fault of the guest end its turn: its registers go to
;                    ctx, with word 21 = why (BOX_CALL, BOX_FAULT, or BOX_TIME when the turn's ticks are used up), 22 the exception,
;                    23 the address of a page fault, and the host returns from its enter with why. So a guest cannot make a system call at all, and its fault is the host's to report.
; What a guest can do is therefore what its host does for it, and the host can do what the process was given. A guest that overwrites
; its host has gained nothing: the host had no more rights than the guest's own process.
const UR_BOX 16384
const SYS_XMAP 40
const SYS_ENTER 41
const BOX_PAGES 8192
const BOX_CALL 1
const BOX_FAULT 2
const BOX_TIME 3
const P_BOX 14
const P_CTX 15
; for each process: the host's frame (21 words), then word 21 the pages it has from xmap, 22 the tick at which the guest's turn ends
static BXH 8192
static BXC 192

fn box_may pid:i64 -> i64
  m = call uv_get pid UV_MAY
  m = and m UR_BOX
  ret m
endfn

fn box_xmap pid:i64 npages:i64 -> i64 !hw
  if eq npages 0
    ret E_INVAL
  end
  if ugt npages BOX_PAGES
    ret E_NOMEM
  end
  h = static BXH
  o = shl pid 5
  o = add o 21
  have = ld64 h o
  tot = add have npages
  if ugt tot BOX_PAGES
    ret E_NOMEM
  end
  root = call pget pid P_PML4
  va = call pget pid P_MMAP
  r = va
  for i 0 npages
    a = shl i 12
    a = add a va
    ; present, writable, user, and not marked no-execute
    g = call proc_page root a 6 0 0
    if eq g 0
      r = E_NOMEM
    end
  end
  nv = shl npages 12
  nv = add nv va
  call pset pid P_MMAP nv
  st64 h o tot
  ret r
endfn

; the host hands over: 0 when the guest runs now (the frame is the guest's), or an error for the host
fn box_enter pid:i64 ctx:i64 f:buf -> i64 !hw
  c = static BXC
  r = call ucopy_in pid ctx c 192
  if lt r 0
    ret r
  end
  rip = ld64 c F_RIP
  ok = call urange rip 1
  if eq ok 0
    ret E_INVAL
  end
  gs = ld64 c F_ERR
  if ne gs 0
    ok = call urange gs 1
    if eq ok 0
      ret E_INVAL
    end
  end
  h = static BXH
  o = shl pid 5
  for i 0 21
    j = add o i
    v = ld64 f i
    st64 h j v
  end
  t = call cur_tid
  call tset t T_GSB gs
  wrmsr 0xc0000101 gs
  for i 0 15
    v = ld64 c i
    st64 f i v
  end
  st64 f F_RIP rip
  v = ld64 c F_RSP
  st64 f F_RSP v
  ; the guest chooses its arithmetic flags and the direction flag, nothing else: interrupts stay on
  v = ld64 c F_RFL
  v = and v 0xcd5
  v = or v 0x202
  st64 f F_RFL v
  v = ld64 c 21
  if ne v 0
    if ugt v 100000
      v = 100000
    end
    now = call ticks_now
    v = add v now
  end
  j = add o 22
  st64 h j v
  call pset pid P_CTX ctx
  call pset pid P_BOX 1
  ret 0
endfn

; every tick of the clock (kernel/apic.p): a guest whose turn is used up goes back to its host, wherever it is. Without this a
; guest that never asks anything would hold its host for ever
fn box_tick fa:i64 !hw
  f = phys fa 168
  cs = ld64 f F_CS
  cs = and cs 3
  if ne cs 3
    ret
  end
  t = call cur_tid
  pid = call tget t T_PROC
  if le pid 0
    ret
  end
  g = call pget pid P_BOX
  if eq g 0
    ret
  end
  h = static BXH
  o = shl pid 5
  o = add o 22
  dl = ld64 h o
  if eq dl 0
    ret
  end
  now = call ticks_now
  if ult now dl
    ret
  end
  ok = call box_back pid BOX_TIME 0 0 f
  if eq ok 0
    call proc_end pid -14 fa
  end
endfn

; the guest's turn is over: 1 when the frame is the host's again; 0 when the host's ctx is gone, and the process has to end
fn box_back pid:i64 why:i64 vec:i64 addr:i64 f:buf -> i64 !hw
  c = static BXC
  for i 0 21
    v = ld64 f i
    st64 c i v
  end
  st64 c 21 why
  st64 c 22 vec
  st64 c 23 addr
  call pset pid P_BOX 0
  ; the host has no GS segment
  t = call cur_tid
  call tset t T_GSB 0
  wrmsr 0xc0000101 0
  ctx = call pget pid P_CTX
  r = call ucopy_out pid ctx c 192
  if lt r 0
    ret 0
  end
  h = static BXH
  o = shl pid 5
  for i 0 21
    j = add o i
    v = ld64 h j
    st64 f i v
  end
  st64 f 14 why
  ret 1
endfn

; a process slot is used again: nothing of the last box is left
fn box_reset pid:i64
  h = static BXH
  o = shl pid 5
  for i 0 32
    j = add o i
    st64 h j 0
  end
endfn
