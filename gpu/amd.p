; gpu/amd.p: driver for the graphics inside AMD's Ryzen 4000 and 5000 processors with a Vega part: Renoir and Lucienne (PCI 1002:1636, 1002:164c).
; NEVER RUN ON A REAL CHIP YET: only on the stand-in of tests/amd. What is said to the chip, and why, is in docs/GPU-AMD.md.
; The commands for a draw and the compiled shaders are made ahead of time (gpu/amd/recipe.c, pick.py); they, the lists of registers
; (start.py) and AMD's firmware come in the asset pack (gpu/amd/pack.py, P_AMD). This file finds the chip, has its security processor check
; and load the firmware, starts the front end and the graphics engine, and writes the command buffer of each picture. Names of registers
; and the order of things follow Linux's amdgpu driver (MIT licence). Polled, no interrupts. Compact P-Type (lowered by `p op`).
;
; The chip only ever reaches the part of memory the firmware set aside for it: no page tables of ours, so nothing it does can touch NeOS's own
; memory. That part is ordinary memory to the processor, seen through AM_CPU.
static AMS 1024
; 0: on a real chip this driver stays switched off. Only the stand-in of tests/amd, which says what it is in its subsystem number, gets it
const AM_ON 0
const AM_STANDIN 0x11001af4
; AMS cells: 0 registers, 1 PCI place, 2 words in the command buffer, 3 bytes used for tables, 4 place in the ring (words), 5 number of the
; last picture sent, 6 number of the last wait inside one, 7 our part as the chip sees it, 8 texture drawn to, 9 pixel format drawn to,
; 10 shader in use, 11 quads on the last picture's list, 12 commands PSP has been given, 14 1: tables to be sent before the next draw, 15 textures drawn into
; since they were last made readable (a bit each), 16 textures read since then, 17 screen's width, 18 height, 19 bytes from line to line,
; 20 what has been started (1 PSP's ring, 2 its memory, 4 the engine), 21 the firmware's picture (the chip's address), 22 the second one or 0,
; 23 which is shown, 24 width of the finished picture on the screen, 25 height, 26 left, 27 top, 28 what the last step was, 29 table's place,
; 30 pages mapped, 31 why it stopped, 32 the part of the display that reads the screen, 33 where the memory starts for the chip, 34 for the
; processor, 35 its size, 36 bytes of our part, 64+t place of texture t (the chip's address)
;
; where things lie in our part
const AM_CPU 0x7500000000
const AMG_PSP 0
const AMG_CMD 0x1000
const AMG_FENCE 0x2000
const AMG_ZERO 0x3000
const AMG_SPARE 0x4000
const AMG_MARK 0x5000
const AMG_CLEAR 0x6000
const AMG_RING 0x10000
const AMG_CODE 0x20000
const AMG_VERT 0x30000
const AMG_TABLES 0x40000
const AMG_QUADS 0x80000
const AMG_IB 0x180000
const AMG_FW 0x280000
const AMG_TMR 0x400000
const AMG_TEX 0x800000
const AM_RINGW 16384
const AM_IBW 262144
const AM_TABN 262144
; numbers of textures past those of gpu/draw.p: what the screen shows
const AMT_SCR 28

fn amg k:i64 -> i64
  s = static AMS
  ret s.u64[k]
endfn
fn ams k:i64 v:i64
  s = static AMS
  s.u64[k] = v
endfn
fn am_r reg:i64 -> i64 !hw
  ad = amg(0) + reg
  m = phys ad 4
  ret m.u32[0]
endfn
fn am_w reg:i64 v:i64 !hw
  ad = amg(0) + reg
  m = phys ad 4
  m.u32[0] = v
endfn
; keep the bits of `keep`, set those of v
fn am_rw reg:i64 keep:i64 v:i64 !hw
  x = am_r(reg)
  am_w(reg, (x & keep) | v)
endfn
fn am_now -> i64
  ret kst_get(0) + kst_get(2)
endfn
; at least n hundredths of a second
fn am_rest n:i64
  t = am_now()
  while am_now() - t <= n
    pause
  end
endfn
; until (register & mask) == v; 0 when it does not come to that within n hundredths
fn am_until reg:i64 mask:i64 v:i64 n:i64 -> i64 !hw
  t = am_now()
  loop
    if (am_r(reg) & mask) == v
      ret 1
    end
    if am_now() - t > n
      ret 0
    end
    pause
  end
  ret 0
endfn
; word i of the table in the asset pack
fn am_d i:i64 -> i64
  a = static ASSETS
  ret a.u32[P_AMD / 4 + i]
endfn
; n words of the table from word a on, to place g of our part
fn am_put a:i64 n:i64 g:i64 !hw
  d = static ASSETS
  ad = AM_CPU + g
  nby = n * 4
  m = phys ad nby
  for i 0 n
    m.u32[i] = d.u32[P_AMD / 4 + a + i]
  end
endfn
; place g of our part, one word
fn am_poke g:i64 v:i64 !hw
  ad = AM_CPU + g
  m = phys ad 4
  m.u32[0] = v
endfn
fn am_peek g:i64 -> i64 !hw
  ad = AM_CPU + g
  m = phys ad 4
  ret m.u32[0]
endfn

; ---------------------------------------------------------------- textures
fn am_bpp t:i64 -> i64
  f = gt_fmt(t)
  if f == 1
    ret 1
  end
  if f == 0
    ret 4
  end
  ret 8
endfn
; lines start every 256 bytes, which the chip asks for
fn am_pitch t:i64 -> i64
  ret (gt_w(t) * am_bpp(t) + 255) & (0 - 256)
endfn
; 1: this texture is used. What the old lamp kept is not
fn am_has t:i64 -> i64
  if t >= GT_GUESS
    if t < GT_STRIP
      ret 0
    end
  end
  ret 1
endfn
; give every texture its place; the bytes of our part up to the end of the last
fn am_places -> i64
  g = AMG_TEX
  for t 0 GT_N
    if am_has(t) != 0
      ams(64 + t, amg(7) + g)
      g = (g + am_pitch(t) * gt_h(t) + 65535) & (0 - 65536)
    end
  end
  ret g
endfn

; ---------------------------------------------------------------- the screen: the firmware's picture, kept as it is
fn am_hub reg:i64 -> i64
  ret reg + amg(32) * RA_HUBP_STEP
endfn
; look at the screen the firmware started. 1 when it is one this driver can draw on
fn am_screen -> i64 !hw
  p = 4
  for i 0 4
    if p == 4
      c = am_r(RA_HUBP0_DCHUBP_CNTL + i * RA_HUBP_STEP)
      ; the lower half is 0 when the picture lies at the very start of the chip's memory
      a = am_r(RA_HUBPREQ0_PRIMARY_SURFACE_ADDRESS + i * RA_HUBP_STEP) | am_r(RA_HUBPREQ0_PRIMARY_SURFACE_ADDRESS_HIGH + i * RA_HUBP_STEP)
      if c != 0xffffffff
        ; not blanked, not switched off
        if c & 5 == 0
          if a != 0
            p = i
          end
        end
      end
    end
  end
  if p == 4
    ams(31, 2)
    ret 0
  end
  ams(32, p)
  c = am_r(am_hub(RA_HUBP0_SURFACE_CONFIG))
  ; four bytes a pixel, blue first, upright, in plain lines
  if c & 0x77f != 8
    ams(31, 3)
    ret 0
  end
  if am_r(am_hub(RA_HUBP0_TILING_CONFIG)) & 31 != 0
    ams(31, 3)
    ret 0
  end
  z = am_r(am_hub(RA_HUBP0_PRI_VIEWPORT_DIMENSION))
  w = z & 0x3fff
  h = (z >> 16) & 0x3fff
  st = ((am_r(am_hub(RA_HUBPREQ0_SURFACE_PITCH)) & 0x3fff) + 1) * 4
  a = am_r(am_hub(RA_HUBPREQ0_PRIMARY_SURFACE_ADDRESS)) | ((am_r(am_hub(RA_HUBPREQ0_PRIMARY_SURFACE_ADDRESS_HIGH)) & 0xffff) << 32)
  ams(17, w)
  ams(18, h)
  ams(19, st)
  ams(21, a)
  ams(22, 0)
  ams(23, 0)
  ok = 1
  if w < 640
    ok = 0
  end
  if h < 400
    ok = 0
  end
  if st < w * 4
    ok = 0
  end
  if (st | a) & 255 != 0
    ok = 0
  end
  if a < amg(33)
    ok = 0
  end
  if a + st * h > amg(33) + amg(35)
    ok = 0
  end
  if ok == 0
    ams(31, 3)
  end
  ret ok
endfn
; how the picture NeOS draws lies on the screen: as large as fits, in the middle
fn am_fit
  W = amg(17)
  H = amg(18)
  w = gget(G_W)
  h = gget(G_H)
  dw = W
  dh = h * W / w
  if dh > H
    dh = H
    dw = w * H / h
  end
  ams(24, dw)
  ams(25, dh)
  ams(26, (W - dw) / 2)
  ams(27, (H - dh) / 2)
endfn
; show the picture at chip address a from the next screenful on
fn am_flip a:i64 !hw
  am_w(am_hub(RA_HUBPREQ0_PRIMARY_SURFACE_ADDRESS_HIGH), a >> 32)
  am_w(am_hub(RA_HUBPREQ0_PRIMARY_SURFACE_ADDRESS), a & 0xffffffff)
endfn
fn am_flipped !hw
  ok = am_until(am_hub(RA_HUBPREQ0_FLIP_CONTROL), 0x100, 0, 5)
endfn

; ---------------------------------------------------------------- memory
; the chip's memory: where it starts for the chip and for the processor, and how large it is
fn am_memory -> i64 !hw
  size = am_r(RA_RCC_CONFIG_MEMSIZE)
  b = (am_r(RA_MM_MC_VM_FB_LOCATION_BASE) & 0xffffff) << 24
  pa = (am_r(RA_GC_MC_VM_FB_OFFSET) & 0xffffff) << 24
  ams(33, b)
  ams(34, pa)
  ams(35, size << 20)
  if size == 0
    ret 0
  end
  if size > 16384
    ret 0
  end
  if b == 0
    ret 0
  end
  if pa == 0
    ret 0
  end
  ret 1
endfn
; choose our part: behind the firmware's picture, and 48 MiB short of the end, where the firmware keeps things of its own
fn am_part -> i64 !hw
  a = amg(21) - amg(33) + amg(19) * amg(18) + 0x800000
  if a < 0x2000000
    a = 0x2000000
  end
  a = (a + 0x3fffff) & (0 - 0x400000)
  ams(7, amg(33) + a)
  n = am_places()
  two = (amg(19) * amg(18) + 65535) & (0 - 65536)
  if a + n + two + 0x3000000 <= amg(35)
    ams(22, amg(7) + n)
    n = n + two
  end
  if a + n + 0x3000000 > amg(35)
    ams(31, 5)
    ret 0
  end
  ; bits 32 on are the same for all of it: the shaders and tables only say the lower half
  if (amg(7) >> 32) != ((amg(7) + n) >> 32)
    ams(31, 5)
    ret 0
  end
  ; the chip draws into and reads from 40 bits of address
  if amg(7) >> 40 != 0
    ams(31, 5)
    ret 0
  end
  ams(36, n)
  pages = n >> 12
  pa = amg(34) + a
  if pages > amg(30)
    for i amg(30) pages
      ; written line by line without going through the cache, which the chip does not look into (page attribute 1: kernel/vm.p fw_map)
      vm_map(AM_CPU + i * 4096, pa + i * 4096, PTE_NX | 0xa)
    end
    ams(30, pages)
  end
  for i 0 4
    am_wipe(i * 0x100000, 0x100000)
  end
  ret 1
endfn
fn am_wipe g:i64 n:i64 !hw
  ad = AM_CPU + g
  m = phys ad n
  n8 = n / 8
  for i 0 n8
    m.u64[i] = 0
  end
endfn

; the two places where addresses are looked at, one for the engine and one for everything else: d is 0 for the engine, else how much
; further the registers of the other lie. Our part and all of the chip's memory are reached as they are; anything else goes nowhere
fn am_hub_start d:i64 l3:i64 l4:i64 !hw
  b = amg(33)
  e = b + amg(35) - 1
  am_w(RA_GC_MC_VM_AGP_BASE + d, 0)
  am_w(RA_GC_MC_VM_AGP_BOT + d, 0xffffff)
  am_w(RA_GC_MC_VM_AGP_TOP + d, 0)
  am_w(RA_GC_MC_VM_SYSTEM_APERTURE_LOW_ADDR + d, b >> 18)
  ; one more than there is: these chips stumble over the last piece otherwise (gfxhub_v1_0_init_system_aperture_regs)
  am_w(RA_GC_MC_VM_SYSTEM_APERTURE_HIGH_ADDR + d, (e >> 18) + 1)
  spare = amg(7) + AMG_SPARE - b + amg(34)
  am_w(RA_GC_MC_VM_SYSTEM_APERTURE_DEFAULT_ADDR_LSB + d, (spare >> 12) & 0xffffffff)
  am_w(RA_GC_MC_VM_SYSTEM_APERTURE_DEFAULT_ADDR_MSB + d, spare >> 44)
  am_w(RA_GC_VM_L2_PROTECTION_FAULT_DEFAULT_ADDR_LO32 + d, (spare >> 12) & 0xffffffff)
  am_w(RA_GC_VM_L2_PROTECTION_FAULT_DEFAULT_ADDR_HI32 + d, spare >> 44)
  ; an empty table for the first 2 MiB: what the chip finds there is nothing
  zero = amg(7) + AMG_ZERO - b + amg(34)
  am_w(RA_GC_VM_CONTEXT0_PAGE_TABLE_BASE_ADDR_LO32 + d, (zero & 0xffffffff) | 1)
  am_w(RA_GC_VM_CONTEXT0_PAGE_TABLE_BASE_ADDR_HI32 + d, zero >> 32)
  am_w(RA_GC_VM_CONTEXT0_PAGE_TABLE_START_ADDR_LO32 + d, 0)
  am_w(RA_GC_VM_CONTEXT0_PAGE_TABLE_START_ADDR_HI32 + d, 0)
  am_w(RA_GC_VM_CONTEXT0_PAGE_TABLE_END_ADDR_LO32 + d, 511)
  am_w(RA_GC_VM_CONTEXT0_PAGE_TABLE_END_ADDR_HI32 + d, 0)
  ; MC_VM_MX_L1_TLB_CNTL: on, addresses inside the chip's memory as they are, advanced driver model, not cached, ATC
  am_rw(RA_GC_MC_VM_MX_L1_TLB_CNTL + d, 0xffffc786, 0x2059 | 0x1800)
  ; VM_L2_CNTL: on, with fragments; CONTEXT1_IDENTITY_ACCESS_MODE 1
  am_rw(RA_GC_VM_L2_CNTL + d, 0xfc03fefc, 0x80003)
  am_rw(RA_GC_VM_L2_CNTL2 + d, 0xffffffff, 3)
  am_w(RA_GC_VM_L2_CNTL3 + d, (l3 & 0xfff07fc0) | 9 | (6 << 15))
  am_w(RA_GC_VM_L2_CNTL4 + d, l4 & 0xffffff3f)
  am_rw(RA_GC_VM_CONTEXT0_CNTL + d, 0xffffff01 & 0xffffff79, 1)
  am_w(RA_GC_VM_INVALIDATE_ENG17_ADDR_RANGE_LO32 + d, 0xffffffff)
  am_w(RA_GC_VM_INVALIDATE_ENG17_ADDR_RANGE_HI32 + d, 0x1f)
  ; forget old translations
  am_w(RA_GC_VM_INVALIDATE_ENG17_REQ + d, 0x7c0001)
  ok = am_until(RA_GC_VM_INVALIDATE_ENG17_ACK + d, 1, 1, 10)
endfn

; ---------------------------------------------------------------- the security processor: it checks the firmware and puts it in place
fn am_psp_ring -> i64 !hw
  if am_r(RA_C2PMSG_81) == 0
    ; its own system does not run: the PC's firmware starts it on these chips
    ret 0
  end
  a = amg(7) + AMG_PSP
  am_w(RA_C2PMSG_69, a & 0xffffffff)
  am_w(RA_C2PMSG_70, a >> 32)
  am_w(RA_C2PMSG_71, 4096)
  am_w(RA_C2PMSG_64, 2 << 16)
  am_rest(2)
  ok = am_until(RA_C2PMSG_64, 0x8000ffff, 0x80000000, 200)
  if ok != 0
    ams(20, amg(20) | 1)
  end
  ret ok
endfn
fn am_cmd k:i64 v:i64 !hw
  am_poke(AMG_CMD + k * 4, v)
endfn
; hand over the command that lies in AMG_CMD; 1 when it was done and went well
fn am_psp_do -> i64 !hw
  n = amg(12) + 1
  ams(12, n)
  w = am_r(RA_C2PMSG_67) & 1023
  f = AMG_PSP + w * 4
  for i 0 16
    am_poke(f + i * 4, 0)
  end
  c = amg(7) + AMG_CMD
  e = amg(7) + AMG_FENCE
  am_poke(f, c & 0xffffffff)
  am_poke(f + 4, c >> 32)
  am_poke(f + 12, e & 0xffffffff)
  am_poke(f + 16, e >> 32)
  am_poke(f + 20, n)
  fence
  am_w(RA_C2PMSG_67, (w + 16) & 1023)
  t = am_now()
  loop
    fence
    if am_peek(AMG_FENCE) == n
      break
    end
    if am_now() - t > 300
      ret 0
    end
    pause
  end
  if am_peek(AMG_CMD + 864) & 0xffff != 0
    ret 0
  end
  ret 1
endfn
fn am_cmd_new id:i64 !hw
  for i 0 256
    am_cmd(i, 0)
  end
  am_cmd(2, id)
endfn
; 4 MiB for what it loads, which only it may touch from then on
fn am_psp_memory -> i64 !hw
  a = amg(7) + AMG_TMR
  pa = a - amg(33) + amg(34)
  am_cmd_new(5)
  am_cmd(7, a & 0xffffffff)
  am_cmd(8, a >> 32)
  am_cmd(9, 0x400000)
  am_cmd(10, 2)
  am_cmd(11, pa & 0xffffffff)
  am_cmd(12, pa >> 32)
  ok = am_psp_do()
  if ok != 0
    ams(20, amg(20) | 2)
  end
  ret ok
endfn
fn am_firmware -> i64 !hw
  g = AMG_FW
  for k 0 AMD_FW_COUNT
    i = AMD_FW + k * 3
    n = am_d(i + 2)
    am_put(am_d(i + 1), (n + 3) / 4, g)
    a = amg(7) + g
    am_cmd_new(6)
    am_cmd(7, a & 0xffffffff)
    am_cmd(8, a >> 32)
    am_cmd(9, n)
    am_cmd(10, am_d(i))
    if am_psp_do() == 0
      ret 0
    end
    g = (g + n + 4095) & (0 - 4096)
  end
  ret 1
endfn
fn am_psp_stop !hw
  if amg(20) & 2 != 0
    am_cmd_new(7)
    ok = am_psp_do()
  end
  if amg(20) & 1 != 0
    am_w(RA_C2PMSG_64, 3 << 16)
    am_rest(2)
    ok = am_until(RA_C2PMSG_64, 0x80000000, 0x80000000, 200)
  end
  ams(20, 0)
  ams(12, 0)
  am_poke(AMG_FENCE, 0)
endfn

; ---------------------------------------------------------------- the engine
fn am_engine !hw
  n = AMD_GOLD_N / 3
  for i 0 n
    r = am_d(AMD_GOLD + i * 3)
    keep = am_d(AMD_GOLD + i * 3 + 1)
    v = am_d(AMD_GOLD + i * 3 + 2)
    if keep == 0
      am_w(r, v)
    else
      am_rw(r, keep, v)
    end
  end
  am_rw(RA_GRBM_CNTL, 0xffffff00, 0xff)
  am_w(RA_GRBM_GFX_INDEX, 0xe0000000)
  am_w(RA_GRBM_GFX_CNTL, 0)
  ; SH_MEM_CONFIG: reads at any address
  am_w(RA_SH_MEM_CONFIG, 3 << 3)
  am_w(RA_SH_MEM_BASES, 0)
  ; the part that runs clocks and power: stop it, tell it what a cleared state is, start it
  am_rw(RA_RLC_CNTL, 0xfffffffe, 0)
  am_rw(RA_CP_INT_CNTL_RING0, 0xffc3ffff, 0)
  ok = am_until(RA_RLC_SERDES_CU_MASTER_BUSY, 0xffffffff, 0, 10)
  ok = am_until(RA_RLC_SERDES_NONCU_MASTER_BUSY, 0xd0001, 0, 10)
  am_w(RA_RLC_CGCG_CGLS_CTRL, 0)
  am_put(AMD_CLEAR, AMD_CLEAR_N - 4, AMG_CLEAR)
  a = amg(7) + AMG_CLEAR
  am_w(RA_RLC_CSIB_ADDR_HI, a >> 32)
  am_w(RA_RLC_CSIB_ADDR_LO, a & 0xfffffffc)
  am_w(RA_RLC_CSIB_LENGTH, AMD_CLEAR_N - 4)
  am_rw(RA_RLC_SRM_CNTL, 0xfffffffe, 1)
  am_rw(RA_RLC_SPM_MC_CNTL, 0xfffffff0, 15)
  am_rw(RA_RLC_CNTL, 0xfffffffe, 1)
  am_rest(1)
endfn

; the ring, in words
fn am_ring v:i64 !hw
  n = amg(4)
  am_poke(AMG_RING + n * 4, v)
  ams(4, (n + 1) & (AM_RINGW - 1))
endfn
fn am_ring_go !hw
  fence
  am_w(RA_CP_RB0_WPTR, amg(4))
endfn
fn am_front -> i64 !hw
  ; the compute side stays still, the drawing side is started below
  am_w(RA_CP_MEC_CNTL, 0x50000000)
  am_w(RA_CP_RB_WPTR_DELAY, 0)
  am_w(RA_CP_RB_VMID, 0)
  ; 65536 bytes: 2 to the 13th pieces of eight
  c = 13 | (11 << 8)
  am_w(RA_CP_RB0_CNTL, c)
  ams(4, 0)
  am_w(RA_CP_RB0_WPTR, 0)
  am_w(RA_CP_RB0_WPTR_HI, 0)
  a = amg(7) + AMG_MARK + 64
  am_w(RA_CP_RB0_RPTR_ADDR, a & 0xffffffff)
  am_w(RA_CP_RB0_RPTR_ADDR_HI, (a >> 32) & 0xffff)
  a = a + 64
  am_w(RA_CP_RB_WPTR_POLL_ADDR_LO, a & 0xffffffff)
  am_w(RA_CP_RB_WPTR_POLL_ADDR_HI, a >> 32)
  am_rest(1)
  am_w(RA_CP_RB0_CNTL, c)
  a = (amg(7) + AMG_RING) >> 8
  am_w(RA_CP_RB0_BASE, a & 0xffffffff)
  am_w(RA_CP_RB0_BASE_HI, a >> 32)
  am_rw(RA_CP_RB_DOORBELL_CONTROL, 0xbfffffff, 0)
  am_w(RA_CP_MAX_CONTEXT, 7)
  am_w(RA_CP_DEVICE_ID, 1)
  am_rw(RA_CP_ME_CNTL, 0xeaffffff, 0)
  ams(20, amg(20) | 4)
  am_rest(1)
  for i 0 AMD_CLEAR_N
    am_ring(am_d(AMD_CLEAR + i))
  end
  ; does it read the ring? It is asked to write a number into a register
  am_w(RA_SCRATCH_REG0, 0xcafedead)
  am_ring(0xc0017900)
  am_ring((RA_SCRATCH_REG0 - 0x30000) / 4)
  am_ring(0xdeadbeef)
  am_ring_go()
  ret am_until(RA_SCRATCH_REG0, 0xffffffff, 0xdeadbeef, 100)
endfn

; ---------------------------------------------------------------- the command buffer
fn am_p v:i64 !hw
  k = amg(2)
  if k >= AM_IBW - 64
    ; full: what follows is left out
    ams(31, 8)
    ret
  end
  am_poke(AMG_IB + k * 4, v)
  ams(2, k + 1)
endfn
fn am_add a:i64 n:i64 !hw
  for i 0 n
    am_p(am_d(a + i))
  end
endfn
; one register of the state, by its address as Mesa and amdgpu count them
fn am_cx reg:i64 v:i64 !hw
  am_p(0xc0016900)
  am_p((reg - 0x28000) / 4)
  am_p(v)
endfn
; n registers in a row: their values follow
fn am_cxs reg:i64 n:i64 !hw
  am_p(0xc0006900 | (n << 16))
  am_p((reg - 0x28000) / 4)
endfn
fn am_sh reg:i64 v:i64 !hw
  am_p(0xc0017600)
  am_p((reg - 0xb000) / 4)
  am_p(v)
endfn
; what was drawn is finished before anything after this reads or draws
fn am_settle !hw
  n = (amg(6) + 1) & 0x7fffffff
  ams(6, n)
  a = (amg(7) + AMG_MARK + 8) & 0xffffffff
  hi = amg(7) >> 32
  for i 0 AMD_SETTLE_N
    v = am_d(AMD_SETTLE + i)
    if i == AS_EOP
      v = a + 24
    end
    if i == AS_EOP + 1
      v = hi
    end
    if i == AS_FENCE
      v = a
    end
    if i == AS_FENCE + 1
      v = hi
    end
    if i == AS_WAIT
      v = a
    end
    if i == AS_WAIT + 1
      v = hi
    end
    if i == AS_VALUE
      v = n
    end
    if i == AS_WVALUE
      v = n
    end
    am_p(v)
  end
  ams(15, 0)
  ams(16, 0)
endfn

fn am_begin !hw
  ams(2, 0)
  ams(3, 0)
  ams(15, 0)
  ams(16, 0)
  ams(8, 0 - 1)
  ams(10, 0 - 1)
  ; nothing the chip kept of our memory is still true: ACQUIRE_MEM of the shaders', constants' and textures' caches
  am_p(0xc0055800)
  am_p(0x28c40000)
  am_p(0xffffffff)
  am_p(0xffffff)
  am_p(0)
  am_p(0)
  am_p(10)
  am_add(AMD_PRE, AMD_PRE_N)
  am_add(AMD_STATE, AMD_STATE_N)
endfn

; draw into picture t at chip address a from now on, W x H pixels with pitch pixels from line to line; only w x h of it from ox oy on.
; wh, at: pairs, the first number in the upper half
fn am_to t:i64 f:i64 a:i64 size:i64 pitch:i64 !hw
  if (amg(16) >> t) & 1 != 0
    ; what was drawn before may still be reading it
    am_settle()
  end
  ams(8, t)
  ams(9, f)
  W = size >> 16
  H = size & 0xffff
  info = CB_INFO_0
  att = CB_ATTRIB_0
  if f == 2
    info = CB_INFO_2
    att = CB_ATTRIB_2
  end
  b = a >> 8
  am_cx(0x28c60, b)
  am_cx(0x28c68, (H - 1) | ((W - 1) << 14))
  am_cxs(0x28c70, 2)
  am_p(info)
  am_p(att)
  am_cx(0x28c7c, b)
  am_cx(0x28c84, b)
  am_cx(0x287a0, pitch - 1)
  am_cx(0x28034, (H << 16) | W)
  am_cx(0x28208, (H << 16) | W)
  ; DFSM, as Mesa does when the picture changes
  am_p(0xc0004600)
  am_p(14)
  ams(14, 1)
endfn
; the part of it that is drawn on: w x h from ox oy on
fn am_view ox:i64 oy:i64 w:i64 h:i64 !hw
  am_cxs(0x2843c, 6)
  am_p(fl32(w, 1))
  am_p(fl32(ox * 2 + w, 1))
  am_p(fl32(h, 1))
  am_p(fl32(oy * 2 + h, 1))
  am_p(0x3f800000)
  am_p(0)
  am_cxs(0x28250, 2)
  am_p(0x80000000 | (oy << 16) | ox)
  am_p(((oy + h) << 16) | (ox + w))
  ; how far past the edge a triangle may reach before it is cut: PA_CL_GB_VERT_CLIP_ADJ and HORZ, each with its
  ; DISC_ADJ. All four at once: when only some are written, a real chip at random draws nothing until all have been (docs/GPU-AMD.md)
  am_cxs(0x28be8, 4)
  am_p(fl32(((65534 - oy * 2 - h) << 16) / h, 16))
  am_p(0x3f800000)
  am_p(fl32(((65534 - ox * 2 - w) << 16) / w, 16))
  am_p(0x3f800000)
  ; the vertex shader's two pairs: a pixel in the picture's own measure, and its corner
  am_p(0xc0047600)
  am_p((0xb144 - 0xb000) / 4)
  am_p(fl32((2 << 36) / w, 36))
  am_p(fl32((2 << 36) / h, 36))
  am_p(0xbf800000)
  am_p(0xbf800000)
endfn
fn am_target t:i64 !hw
  if am_has(t) == 0
    ; it has no memory here: nothing may be drawn
    ams(8, 0 - 1)
    ret
  end
  am_to(t, gt_fmt(t), amg(64 + t), (gt_w(t) << 16) | gt_h(t), am_pitch(t) / am_bpp(t))
  am_view(0, 0, gt_w(t), gt_h(t))
endfn

; description of texture t at word k of the tables
fn am_tex t:i64 place:i64 lin:i64 !hw
  f = gt_fmt(t)
  a = amg(64 + t)
  d = AMD_TEX_0 + f * 8
  p = am_pitch(t) / am_bpp(t)
  am_poke(place, a >> 8)
  am_poke(place + 4, am_d(d + 1) | (a >> 40))
  am_poke(place + 8, (am_d(d + 2) & 0xf0000000) | (gt_w(t) - 1) | ((gt_h(t) - 1) << 14))
  am_poke(place + 12, am_d(d + 3))
  am_poke(place + 16, (am_d(d + 4) & 0xe0001fff) | ((p - 1) << 13))
  am_poke(place + 20, am_d(d + 5))
  am_poke(place + 24, am_d(d + 6))
  am_poke(place + 28, am_d(d + 7))
  s = AMD_SAMP_0
  if lin != 0
    s = AMD_SAMP_1
  end
  for i 0 4
    am_poke(place + 80 + i * 4, am_d(s + i))
  end
endfn

; n textures, listed in GXA, for the shader in use; lin: a bit for each that is read between its pixels
fn am_reads n:i64 lin:i64 !hw
  g = static GXA
  at = amg(3)
  if at + 768 > AM_TABN
    at = 0
    ams(31, 8)
  end
  ams(3, at + n * 96)
  for i 0 n
    t = g.u64[i]
    am_tex(t, AMG_TABLES + at + i * 96, (lin >> i) & 1)
    if (amg(15) >> t) & 1 != 0
      am_settle()
    end
  end
  for i 0 n
    t = g.u64[i]
    ams(16, amg(16) | (1 << t))
  end
  ams(29, (amg(7) + AMG_TABLES + at) & 0xffffffff)
  ams(14, 1)
endfn

fn am_shader sh:i64 blend:i64 -> i64 !hw
  f = 0
  if amg(9) == 2
    f = 1
  end
  i = AMD_PIPES + (sh * 4 + blend * 2 + f) * 2
  a = am_d(i)
  n = am_d(i + 1)
  ams(10, sh)
  ams(14, 1)
  if n == 0
    ; no such pair was made ahead of time: nothing is drawn
    ams(10, 0 - 1)
    ams(31, 9)
    ret 0
  end
  c = (amg(7) + AMG_CODE) >> 8
  am_sh(0xb120, c + am_d(a))
  am_sh(0xb020, c + am_d(a + 1))
  am_add(a + 2, n - 2)
  am_p(0xc0004600)
  am_p(14)
  ret 1
endfn
fn am_use sh:i64 blend:i64 !hw
  a = static GXA
  n = gx_reads(sh)
  lin = 0
  for i 0 n
    if vg_state(i, a.u64[i]) == VGH_LIN
      lin = lin | (1 << i)
    end
  end
  if am_shader(sh, blend) != 0
    am_reads(n, lin)
  end
endfn
; the constants stay in GPC until they are needed
fn am_const n:i64
  ams(14, 1)
endfn
fn am_draw first:i64 n:i64 !hw
  if n <= 0
    ret
  end
  sh = amg(10)
  if sh < 0
    ret
  end
  if amg(8) < 0
    ret
  end
  if amg(14) != 0
    am_sh(0xb138, (amg(7) + AMG_VERT) & 0xffffffff)
    am_sh(0xb038, amg(29))
    g = static GPC
    i = AMD_USERS + sh * 2
    a = am_d(i)
    k = am_d(i + 1)
    if k != 0
      am_p(0xc0007600 | (k << 16))
      am_p((0xb03c - 0xb000) / 4)
      for j 0 k
        am_p(g.u32[am_d(a + j) ])
      end
    end
    ams(14, 0)
  end
  am_p(am_d(AMD_DRAW))
  am_p(n)
  am_p(0xc0027600)
  am_p((0xb13c - 0xb000) / 4)
  am_p(0)
  am_p(first)
  am_add(AMD_DRAW + 2, 3)
  if first + n > amg(11)
    ams(11, first + n)
  end
  ams(15, amg(15) | (1 << amg(8)))
endfn

; picture s into the place drawn to, one quad at xy of size wh; the whole of s is as large as size there. Pairs are packed
fn am_lay s:i64 xy:i64 wh:i64 size:i64 lin:i64 !hw
  x = xy >> 16
  y = xy & 0xffff
  w = wh >> 16
  h = wh & 0xffff
  sw = size >> 16
  sh = size & 0xffff
  k = gq_quad(x, y, w, h, 0)
  gq_set(4, gq_get(1))
  a = static GXA
  a.u64[0] = s
  if am_shader(SH_COPY, 0) != 0
    am_reads(1, lin)
    c = static GPC
    c4 = c.u32[4]
    c5 = c.u32[5]
    c.u32[4] = fl32((1 << 36) / sw, 36)
    c.u32[5] = fl32((1 << 36) / sh, 36)
    am_draw(k / 16, 1)
    c.u32[4] = c4
    c.u32[5] = c5
    ams(14, 1)
  end
endfn
fn am_copy d:i64 s:i64 x:i64 y:i64 w:i64 h:i64 !hw
  t = amg(8)
  am_target(d)
  am_lay(s, (x << 16) | y, (w << 16) | h, (gt_w(s) << 16) | gt_h(s), 0)
  if t >= 0
    am_target(t)
  end
endfn

; the processor puts it there itself. Nothing is being drawn at this time (gpu_frame has waited)
fn am_upload t:i64 ofs:i64 xy:i64 wh:i64 stride:i64 !hw
  from = gt_mem(t)
  if am_has(t) == 0
    ret
  end
  if from == 0
    ret
  end
  b = am_bpp(t)
  p = am_pitch(t)
  x = xy >> 16
  y = xy & 0xffff
  w = imin(wh >> 16, gt_w(t) - x)
  h = imin(wh & 0xffff, gt_h(t) - y)
  n = w * b
  if n <= 0
    ret
  end
  words = n / 8
  rest = n - words * 8
  for j 0 h
    sa = from + ofs + j * stride
    da = AM_CPU + amg(64 + t) - amg(7) + (y + j) * p + x * b
    s = phys sa n
    d = phys da n
    for i 0 words
      d.u64[i] = s.u64[i]
    end
    for i 0 rest
      d[words * 8 + i] = s[words * 8 + i]
    end
  end
endfn

; send the commands and a note to be written when they are done
fn am_submit !hw
  ; the quads they draw
  q = static GQI
  ad = AM_CPU + AMG_QUADS
  m = phys ad 1048576
  n = imin(amg(11) * 8, 131072)
  for i 0 n
    m.u64[i] = q.u64[i]
  end
  ams(11, 0)
  ; the front end reads commands by eights
  while amg(2) & 7 != 0
    am_p(0xffff1000)
  end
  ams(5, (amg(5) + 1) & 0x7fffffff)
  a = amg(7) + AMG_IB
  am_ring(0xc0023f00)
  am_ring(a & 0xffffffff)
  am_ring(a >> 32)
  am_ring(amg(2))
  ; RELEASE_MEM: everything drawn is in memory, then the number
  a = amg(7) + AMG_MARK
  am_ring(0xc0064900)
  am_ring(0x238514)
  am_ring(0x20000000)
  am_ring(a & 0xffffffff)
  am_ring(a >> 32)
  am_ring(amg(5))
  am_ring(0)
  am_ring(0)
  am_ring_go()
endfn
; until the chip has drawn what it was given; 0 when it is silent for three seconds
fn am_wait -> i64 !hw
  t = am_now()
  loop
    fence
    if am_peek(AMG_MARK) == amg(5)
      ret 1
    end
    if am_now() - t > 300
      am_why()
      ret 0
    end
    pause
  end
  ret 0
endfn

; the finished picture onto the screen: into the one that is not shown, then the display is told
fn am_show !hw
  k = 0
  a = amg(21)
  if amg(22) != 0
    k = 1 - amg(23)
    if k == 1
      a = amg(22)
    end
    ; the display changes at the end of a screenful: until then the other one is still being read
    am_flipped()
  end
  W = amg(17)
  H = amg(18)
  dw = amg(24)
  dh = amg(25)
  am_to(AMT_SCR + k, 0, a, (W << 16) | H, amg(19) / 4)
  if dw * dh != W * H
    ; what the picture leaves free is black
    am_view(0, 0, W, H)
    q = gq_quad(0, 0, W, H, GK_FILL)
    gq_put(q + 5, 256)
    gq_put(q + 10, W)
    gq_put(q + 11, H)
    gq_set(4, gq_get(1))
    g = static GXA
    g.u64[0] = GT_GLYPH
    g.u64[1] = GT_IMAGE
    am_use(SH_QUAD, 0)
    am_draw(q / 16, 1)
  end
  lin = 1
  if dw == gget(G_W)
    lin = 0
  end
  am_view(amg(26), amg(27), dw, dh)
  am_lay(GT_OUT, 0, (dw << 16) | dh, (dw << 16) | dh, lin)
  am_submit()
  if am_wait() == 0
    ret
  end
  if amg(22) != 0
    am_flip(a)
    ams(23, k)
  end
  am_begin()
endfn

; ---------------------------------------------------------------- start and stop
fn am_say c:i64 v:i64
  putc(c)
  for i 0 8
    k = (v >> (28 - i * 4)) & 15
    if k > 9
      k = k + 39
    end
    putc(k + 48)
  end
endfn
; where it stopped, for the log: step, then GRBM_STATUS, CP_STAT, and the last address that went nowhere
fn am_why !hw
  if amg(31) == 0
    ams(31, 7)
  end
  am_say(115, amg(28))
  am_say(103, am_r(RA_GRBM_STATUS))
  am_say(99, am_r(RA_CP_STAT))
  am_say(102, am_r(RA_GC_VM_L2_PROTECTION_FAULT_STATUS))
  am_say(97, am_r(RA_GC_VM_L2_PROTECTION_FAULT_ADDR_LO32))
endfn

fn am_find -> i64 !hw
  a = pci_find_id(0x164c1002, 0)
  if a < 0
    a = pci_find_id(0x16361002, 0)
  end
  ret a
endfn

fn am_start -> i64 !hw
  ams(28, 1)
  am_hub_start(0, RD_GC_VM_L2_CNTL3, RD_GC_VM_L2_CNTL4)
  am_hub_start(RA_MM_MC_VM_FB_LOCATION_BASE - RA_GC_MC_VM_FB_LOCATION_BASE, RD_MM_VM_L2_CNTL3, RD_MM_VM_L2_CNTL4)
  ams(28, 2)
  if am_psp_ring() == 0
    ret 0
  end
  ams(28, 3)
  if am_psp_memory() == 0
    ret 0
  end
  ams(28, 4)
  if am_firmware() == 0
    ret 0
  end
  ams(28, 5)
  am_engine()
  ams(28, 6)
  if am_front() == 0
    ret 0
  end
  ; the shaders, with the upper half of every address filled in; the quads' description
  ams(28, 7)
  am_put(AMD_CODE, AMD_CODE_N, AMG_CODE)
  for i 0 AMD_HI_N
    at = am_d(AMD_HI + i)
    am_poke(AMG_CODE + at * 4, (am_d(AMD_CODE + at) & 0xffff0000) | (amg(7) >> 32))
  end
  am_put(AMD_VERT, AMD_VERT_N, AMG_VERT)
  hi = amg(7) >> 32
  a = (amg(7) + AMG_VERT + 64) & 0xffffffff
  am_poke(AMG_VERT, a)
  am_poke(AMG_VERT + 4, (am_d(AMD_VERT + 1) & 0xffff0000) | hi)
  a = (amg(7) + AMG_QUADS) & 0xffffffff
  am_poke(AMG_VERT + 16, a)
  am_poke(AMG_VERT + 20, (am_d(AMD_VERT + 5) & 0xffff0000) | hi)
  ; the four corners: 0 0, 1 0, 0 1, 1 1
  am_poke(AMG_VERT + 72, 1)
  am_poke(AMG_VERT + 84, 1)
  am_poke(AMG_VERT + 88, 1)
  am_poke(AMG_VERT + 92, 1)
  ; does it run a command buffer? Commands that draw nothing
  am_begin()
  am_submit()
  if am_wait() == 0
    ret 0
  end
  am_begin()
  ams(28, 8)
  ret 1
endfn

fn am_begin_all -> i64 !hw
  if amg(31) != 0
    ; it failed before
    ret 0
  end
  if amg(0) == 0
    bdf = am_find()
    if bdf < 0
      ret 0
    end
    if AM_ON == 0
      sub = pci_r32(bdf, 0x2c)
      if sub != AM_STANDIN
        ret 0
      end
    end
    ams(1, bdf)
    pci_enable(bdf)
    ams(0, pci_bar(bdf, 5))
  end
  if amg(0) == 0
    ams(31, 1)
    ret 0
  end
  if am_memory() == 0
    ams(31, 4)
    ret 0
  end
  if am_screen() == 0
    ret 0
  end
  am_fit()
  if am_part() == 0
    ret 0
  end
  if am_start() == 0
    ams(31, 6)
    am_why()
    am_stop(1)
    ret 0
  end
  ret 1
endfn
fn am_init -> i64 !hw
  ok = am_begin_all()
  if ok == 0
    if amg(1) != 0
      ; for the log: why not
      am_say(120, amg(31))
    end
  end
  ret ok
endfn

; the last frame back into FB, and the screen back to the firmware's picture, where the processor draws from now on
fn am_stop failed:i64 !hw
  if failed == 0
    ok = am_wait()
    fb = static FB
    W = gget(G_W)
    H = gget(G_H)
    p = am_pitch(GT_SCENE)
    for j 0 H
      sa = AM_CPU + amg(64 + GT_SCENE) - amg(7) + j * p
      nby = W * 4
      s = phys sa nby
      for i 0 W
        fb.u32[j * W + i] = s.u32[i]
      end
    end
  end
  if amg(22) != 0
    am_flip(amg(21))
    am_flipped()
  end
  if amg(20) & 4 != 0
    am_rw(RA_CP_ME_CNTL, 0xffffffff, 0x15000000)
    am_rest(1)
    am_rw(RA_RLC_CNTL, 0xfffffffe, 0)
  end
  am_psp_stop()
endfn

; ---------------------------------------------------------------- only looking: what the start-up log says about a real chip (boot/os.p)
fn am_look_r reg:i64 !hw
  putc(32)
  khex(am_r(reg), 8)
endfn
; read what the driver relies on and say it. Nothing is written, neither to the chip nor to its place on the bus, and the driver knows
; nothing of it afterwards. Each line begins before its numbers are read: if the PC stops here, the last line says at what. The engine, which may
; be without power, comes last
fn am_look bdf:i64 id:i64 !hw
  if id != 0x164c1002
    if id != 0x16361002
      ret
    end
  end
  if amg(0) != 0
    ret
  end
  bar = pci_r32(bdf, 0x24)
  on = pci_r32(bdf, 4) & 2
  pr_HW_AM()
  khex(pci_r32(bdf, 8) & 255, 2)
  putc(32)
  khex(pci_r32(bdf, 0x2c), 8)
  putc(32)
  khex(bar, 8)
  knl()
  ; its registers must be in the lower 4 GiB and switched on already
  if bar & 15 != 0
    ret
  end
  if bar == 0
    ret
  end
  if on == 0
    ret
  end
  ams(0, bar)
  pr_HW_AMMEM()
  am_look_r(RA_RCC_CONFIG_MEMSIZE)
  am_look_r(RA_MM_MC_VM_FB_LOCATION_BASE)
  am_look_r(RA_MM_MC_VM_FB_LOCATION_TOP)
  am_look_r(RA_MM_MC_VM_FB_OFFSET)
  knl()
  for i 0 4
    o = i * RA_HUBP_STEP
    pr_HW_AMSCR()
    am_look_r(RA_HUBP0_DCHUBP_CNTL + o)
    am_look_r(RA_HUBP0_SURFACE_CONFIG + o)
    am_look_r(RA_HUBP0_TILING_CONFIG + o)
    am_look_r(RA_HUBP0_PRI_VIEWPORT_DIMENSION + o)
    am_look_r(RA_HUBPREQ0_SURFACE_PITCH + o)
    am_look_r(RA_HUBPREQ0_PRIMARY_SURFACE_ADDRESS_HIGH + o)
    am_look_r(RA_HUBPREQ0_PRIMARY_SURFACE_ADDRESS + o)
    knl()
  end
  pr_HW_AMSEC()
  am_look_r(RA_C2PMSG_81)
  am_look_r(RA_C2PMSG_58)
  am_look_r(RA_C2PMSG_64)
  am_look_r(RA_C2PMSG_35)
  knl()
  pr_HW_AMENG()
  am_look_r(RA_GB_ADDR_CONFIG)
  am_look_r(RA_GRBM_STATUS)
  am_look_r(RA_CP_ME_CNTL)
  am_look_r(RA_RLC_CNTL)
  am_look_r(RA_GC_MC_VM_FB_LOCATION_BASE)
  am_look_r(RA_GC_MC_VM_FB_OFFSET)
  knl()
  ; what the driver would say to that
  ok = am_memory()
  if ok == 0
    ams(31, 4)
  else
    ok = am_screen()
  end
  if ok != 0
    pr_HW_AMYES()
    kdec(amg(17))
    putc(120)
    kdec(amg(18))
  else
    pr_HW_AMNO()
    kdec(amg(31))
  end
  knl()
  for i 0 64
    ams(i, 0)
  end
endfn
