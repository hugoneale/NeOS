; box/win.p: the Windows side of the sealed box (docs/WINAPPS.md, W.4), in compact P-Type. This is the host: an ordinary NeOS
; program with the right to keep a box (kernel/box.p). It reads a 64-bit Windows program from WBF, lays it out in memory the
; kernel gave for the guest, and runs it there. Wherever the program asks Windows for something, it finds a few bytes put there by
; this file that end its turn; the question comes here, is answered in P-Type with the rights this process has, and the program
; goes on. What is not answered here does not exist for the program: it cannot reach the kernel, a file or the network by itself.
; Nothing from the program is believed: every number of the file and every address the program hands over is checked first.
;
; The file that includes this one brings:  static WBF <bytes>   the program file, and its length in WB word WB_FSIZE
;                                          fn wb_out a n        n bytes at address a (checked, inside the box) are written out
const WB_BASE 0
const WB_TOTAL 1
const WB_IMG 2
const WB_ISIZE 3
const WB_STUBS 4
const WB_NST 5
const WB_FSIZE 6
const WB_ERR 7
const WB_ENTRY 8
const WB_IBASE 9
const WB_HSIZE 10
const WB_NSEC 11
const WB_SEC 12
const WB_DIRS 13
const WB_NDIR 14
const WB_CHAR 15
; how the program ended (WBW_), and what goes with it: the exception and its address, or where the name of the missing function is
const WB_WHY 16
const WB_DETAIL 17
const WB_ADDR 18
; how many questions it asked
const WB_CALLS 19
; the most ticks of the clock the program may run in all (0: no limit; set by the file that includes this one), and those used
const WB_LIMIT 20
const WB_USED 21
const WB_STATUS 22
; the thread block Windows programs find through GS, and behind it the process block
const WB_TEB 23
; the program gets the processor for this many ticks at a time, then the host looks up
const WB_TURN 5
const WBW_EXIT 0
const WBW_FAULT 1
const WBW_MISSING 2
const WBW_LOAD 3
const WBW_TIME 4
; why a program was not started
const WBL_FORM -1
const WBL_DAMAGED -2
const WBL_LARGE -3
const WBL_FIXED -4
const WBL_NOMEM -5
const WBL_NOBOX -6
; the guest's memory: its stack lowest (below it there is nothing, so a stack that runs over ends the program), then the program
; as Windows would lay it out, then the stubs, then the thread block and the process block
const WB_STACK 262144
const WB_STUBSZ 16384
const WB_TEBSZ 8192
const WB_MAXFN 2040
const WB_MAXIMG 16777216
; what Windows gives back for these ends, so that a report reads the same here and there
const WBX_ACCESS 0xC0000005
const WBX_ILLEGAL 0xC000001D
const WBX_DIVIDE 0xC0000094
const WBX_NOFN 0xC0000139
const WBX_FORMAT 0xC000007B
const WBX_TIME 0x102
; the functions answered here, by the FNV-1a hash of their names
const WBF_EXIT 1
const WBF_STDH 2
const WBF_WRITE 3
const WBF_LEN 4
const WBF_UNKNOWN 0x10000
static WB 256
static WBC 192
; for each stub: where in the program the name of its function is
static WBU 16384

fn wb_get i:i64 -> i64
  s = static WB
  ret s.u64[i]
endfn

; ---- the file: any place outside it reads as 0 and marks the file damaged
fn wf8 o:i64 -> i64
  s = static WB
  if o u>= s.u64[WB_FSIZE]
    s.u64[WB_ERR] = 1
    ret 0
  end
  f = static WBF
  ret f[o]
endfn

fn wf16 o:i64 -> i64
  ret wf8(o) | (wf8(o + 1) << 8)
endfn

fn wf32 o:i64 -> i64
  ret wf16(o) | (wf16(o + 2) << 16)
endfn

fn wf64 o:i64 -> i64
  ret wf32(o) | (wf32(o + 4) << 32)
endfn

; ---- the guest's memory, by address: 1 when the n bytes at a are all inside the box
fn wg_ok a:i64 n:i64 -> i64
  s = static WB
  d = a - s.u64[WB_BASE]
  if d u>= s.u64[WB_TOTAL]
    ret 0
  end
  if n u> s.u64[WB_TOTAL] - d
    ret 0
  end
  ret 1
endfn

fn wg8 a:i64 -> i64 !hw
  s = static WB
  b = s.u64[WB_BASE]
  t = s.u64[WB_TOTAL]
  d = a - b
  if d u>= t
    s.u64[WB_ERR] = 1
    ret 0
  end
  g = phys b t
  ret g[d]
endfn

fn wp8 a:i64 v:i64 !hw
  s = static WB
  b = s.u64[WB_BASE]
  t = s.u64[WB_TOTAL]
  d = a - b
  if d u>= t
    s.u64[WB_ERR] = 1
    ret
  end
  g = phys b t
  g[d] = v
endfn

fn wg16 a:i64 -> i64 !hw
  ret wg8(a) | (wg8(a + 1) << 8)
endfn

fn wg32 a:i64 -> i64 !hw
  ret wg16(a) | (wg16(a + 2) << 16)
endfn

fn wg64 a:i64 -> i64 !hw
  ret wg32(a) | (wg32(a + 4) << 32)
endfn

fn wp32 a:i64 v:i64 !hw
  for i 0 4
    wp8(a + i, (v >> (i * 8)) & 255)
  end
endfn

fn wp64 a:i64 v:i64 !hw
  for i 0 8
    wp8(a + i, (v >> (i * 8)) & 255)
  end
endfn

; the address of the n bytes at r of the program as loaded, or 0 with the mark when they are not all inside it
fn wi r:i64 n:i64 -> i64
  s = static WB
  z = s.u64[WB_ISIZE]
  if r u>= z
    s.u64[WB_ERR] = 1
    ret 0
  end
  if n u> z - r
    s.u64[WB_ERR] = 1
    ret 0
  end
  ret s.u64[WB_IMG] + r
endfn

; ---- loading
; the headers: is it a 64-bit Windows program for this kind of processor, and do its numbers hold together?
fn wb_head -> i64
  s = static WB
  s.u64[WB_ERR] = 0
  if wf16(0) != 0x5a4d
    ret WBL_FORM
  end
  pe = wf32(0x3c)
  if wf32(pe) != 0x4550
    ret WBL_FORM
  end
  if wf16(pe + 4) != 0x8664
    ret WBL_FORM
  end
  ch = wf16(pe + 22)
  if (ch & 0x2000) != 0
    ret WBL_FORM
  end
  opt = pe + 24
  if wf16(opt) != 0x20b
    ret WBL_FORM
  end
  nsec = wf16(pe + 6)
  z = (wf32(opt + 56) + 4095) & -4096
  hs = wf32(opt + 60)
  e = wf32(opt + 16)
  nd = wf32(opt + 108)
  if s.u64[WB_ERR] != 0
    ret WBL_DAMAGED
  end
  if z == 0
    ret WBL_DAMAGED
  end
  if z u> WB_MAXIMG
    ret WBL_LARGE
  end
  if nsec u> 96
    ret WBL_DAMAGED
  end
  if nd u> 16
    ret WBL_DAMAGED
  end
  if hs u> z
    ret WBL_DAMAGED
  end
  if hs u> s.u64[WB_FSIZE]
    ret WBL_DAMAGED
  end
  if e == 0
    ret WBL_DAMAGED
  end
  if e u>= z
    ret WBL_DAMAGED
  end
  s.u64[WB_CHAR] = ch
  s.u64[WB_NSEC] = nsec
  s.u64[WB_SEC] = opt + wf16(pe + 20)
  s.u64[WB_ISIZE] = z
  s.u64[WB_HSIZE] = hs
  s.u64[WB_ENTRY] = e
  s.u64[WB_IBASE] = wf64(opt + 24)
  s.u64[WB_NDIR] = nd
  s.u64[WB_DIRS] = opt + 112
  ret 0
endfn

; n bytes of the file at fo go to the program's address r
fn wb_copy fo:i64 r:i64 n:i64 -> i64 !hw
  s = static WB
  a = wi(r, n)
  if a == 0
    ret WBL_DAMAGED
  end
  fz = s.u64[WB_FSIZE]
  if fo u>= fz
    ret WBL_DAMAGED
  end
  if n u> fz - fo
    ret WBL_DAMAGED
  end
  b = s.u64[WB_BASE]
  t = s.u64[WB_TOTAL]
  g = phys b t
  f = static WBF
  d = a - b
  for i 0 n
    g[d + i] = f[fo + i]
  end
  ret 0
endfn

fn wb_sections -> i64 !hw
  s = static WB
  hs = s.u64[WB_HSIZE]
  if hs != 0
    r = wb_copy(0, 0, hs)
    if r < 0
      ret r
    end
  end
  n = s.u64[WB_NSEC]
  for i 0 n
    h = s.u64[WB_SEC] + i * 40
    vs = wf32(h + 8)
    va = wf32(h + 12)
    rs = wf32(h + 16)
    ro = wf32(h + 20)
    k = rs
    if vs != 0
      if vs u< k
        k = vs
      end
    end
    if k != 0
      r = wb_copy(ro, va, k)
      if r < 0
        ret r
      end
    end
  end
  if s.u64[WB_ERR] != 0
    ret WBL_DAMAGED
  end
  ret 0
endfn

; address and size of directory i of the program (1 imports, 5 relocations), as off | size << 32; 0 when it has none
fn wb_dir i:i64 -> i64
  s = static WB
  if i u>= s.u64[WB_NDIR]
    ret 0
  end
  d = s.u64[WB_DIRS] + i * 8
  ret wf32(d) | (wf32(d + 4) << 32)
endfn

; the program was built for one address and stands at another: every address written into it is moved by the difference
fn wb_relocs -> i64 !hw
  s = static WB
  dd = wb_dir(5)
  rr = dd & 0xffffffff
  rn = dd >> 32
  if rn == 0
    if (s.u64[WB_CHAR] & 1) != 0
      ret WBL_FIXED
    end
    ret 0
  end
  if wi(rr, rn) == 0
    ret WBL_DAMAGED
  end
  delta = s.u64[WB_IMG] - s.u64[WB_IBASE]
  img = s.u64[WB_IMG]
  o = 0
  while o + 8 u<= rn
    pr = wg32(img + rr + o)
    bs = wg32(img + rr + o + 4)
    if bs u< 8
      ret WBL_DAMAGED
    end
    if bs u> rn - o
      ret WBL_DAMAGED
    end
    k = (bs - 8) >> 1
    for j 0 k
      e = wg16(img + rr + o + 8 + j * 2)
      t = e >> 12
      if t == 10
        a = wi(pr + (e & 0xfff), 8)
        if a == 0
          ret WBL_DAMAGED
        end
        wp64(a, wg64(a) + delta)
      else
        if t != 0
          ret WBL_FIXED
        end
      end
    end
    o += bs
  end
  ret 0
endfn

; which of the functions answered here has the name at address a? 0: none
fn wb_known a:i64 -> i64 !hw
  h = 0xcbf29ce484222325
  for i 0 128
    c = wg8(a + i)
    if c == 0 break
    h = (h ^ c) * 0x100000001b3
  end
  if h == 0xd607154085ca83da
    ret WBF_EXIT
  end
  if h == 0x68a841fb77b7b54a
    ret WBF_STDH
  end
  if h == 0x2fa16c1d95e4306a
    ret WBF_WRITE
  end
  if h == 0x3338ad32c8e8cbe8
    ret WBF_LEN
  end
  ret 0
endfn

; stub i: mov eax, num / int 0x80 / ret. The program's call ends there, and the question is num
fn wb_stub i:i64 num:i64 -> i64 !hw
  s = static WB
  a = s.u64[WB_STUBS] + i * 8
  wp8(a, 0xb8)
  wp32(a + 1, num)
  wp8(a + 5, 0xcd)
  wp8(a + 6, 0x80)
  wp8(a + 7, 0xc3)
  ret a
endfn

; every function the program names gets a stub, known or not: a program may name far more than it ever calls
fn wb_imports -> i64 !hw
  s = static WB
  u = static WBU
  img = s.u64[WB_IMG]
  nst = 0
  dd = wb_dir(1)
  ir = dd & 0xffffffff
  if (dd >> 32) != 0
    for j 0 256
      d = wi(ir + j * 20, 20)
      if d == 0
        ret WBL_DAMAGED
      end
      ft = wg32(d + 16)
      if wg32(d + 12) == 0 break
      if ft == 0 break
      oft = wg32(d)
      if oft == 0
        oft = ft
      end
      for k 0 WB_MAXFN
        ta = wi(oft + k * 8, 8)
        fa = wi(ft + k * 8, 8)
        if ta == 0
          ret WBL_DAMAGED
        end
        if fa == 0
          ret WBL_DAMAGED
        end
        t = wg64(ta)
        if t == 0 break
        if nst u>= WB_MAXFN
          ret WBL_LARGE
        end
        num = WBF_UNKNOWN + nst
        u.u64[nst] = 0
        if (t >> 63) == 0
          na = wi((t & 0x7fffffff) + 2, 1)
          if na == 0
            ret WBL_DAMAGED
          end
          u.u64[nst] = na
          f = wb_known(na)
          if f != 0
            num = f
          end
        end
        wp64(fa, wb_stub(nst, num))
        nst += 1
      end
    end
  end
  ; after the stubs: where the program's first function returns to, if it returns at all. What it returned is its exit status:
  ; mov ecx, eax / mov eax, WBF_EXIT / int 0x80
  a = s.u64[WB_STUBS] + nst * 8
  wp8(a, 0x89)
  wp8(a + 1, 0xc1)
  wp8(a + 2, 0xb8)
  wp32(a + 3, WBF_EXIT)
  wp8(a + 7, 0xcd)
  wp8(a + 8, 0x80)
  s.u64[WB_NST] = nst
  if s.u64[WB_ERR] != 0
    ret WBL_DAMAGED
  end
  ret 0
endfn

; lay the program in WBF out in a new box; 0, or why not (WBL_)
fn wb_load -> i64 !hw !os
  s = static WB
  r = wb_head()
  if r < 0
    ret r
  end
  total = WB_STACK + s.u64[WB_ISIZE] + WB_STUBSZ + WB_TEBSZ
  pages = total >> 12
  base = syscall 40 pages
  if base == -38
    ret WBL_NOBOX
  end
  if base < 0
    ret WBL_NOMEM
  end
  s.u64[WB_BASE] = base
  s.u64[WB_TOTAL] = total
  s.u64[WB_IMG] = base + WB_STACK
  s.u64[WB_STUBS] = base + WB_STACK + s.u64[WB_ISIZE]
  s.u64[WB_TEB] = base + WB_STACK + s.u64[WB_ISIZE] + WB_STUBSZ
  r = wb_sections()
  if r < 0
    ret r
  end
  r = wb_relocs()
  if r < 0
    ret r
  end
  ret wb_imports()
endfn

; ---- the answers. Each gets the registers the program called with (c) and gives what goes back in rax
fn wb_stdh n:i64 -> i64
  n = n & 0xffffffff
  if n == 0xfffffff6
    ret 0x11
  end
  if n == 0xfffffff5
    ret 0x12
  end
  if n == 0xfffffff4
    ret 0x13
  end
  ret -1
endfn

fn wb_write h:i64 a:i64 n:i64 pw:i64 -> i64 !hw !os
  n = n & 0xffffffff
  if h != 0x12
    if h != 0x13
      ret 0
    end
  end
  if wg_ok(a, n) == 0
    ret 0
  end
  if pw != 0
    if wg_ok(pw, 4) == 0
      ret 0
    end
  end
  o = 0
  while o u< n
    k = n - o
    if k u> 256
      k = 256
    end
    wb_out(a + o, k)
    o += k
  end
  if pw != 0
    wp32(pw, n)
  end
  ret 1
endfn

fn wb_strlen a:i64 -> i64 !hw
  n = 0
  loop
    if wg_ok(a + n, 1) == 0
      ret 0
    end
    if wg8(a + n) == 0 break
    n += 1
  end
  ret n
endfn

; one question of the program, its registers in WBC: 1 when the program has ended with it (its status is in WB_STATUS)
fn wb_call -> i64 !hw !os
  s = static WB
  c = static WBC
  u = static WBU
  s.u64[WB_CALLS] = s.u64[WB_CALLS] + 1
  f = c.u64[14] & 0xffffffff
  a0 = c.u64[13]
  if f == WBF_EXIT
    s.u64[WB_WHY] = WBW_EXIT
    s.u64[WB_STATUS] = a0 & 0xffffffff
    ret 1
  end
  if f == WBF_STDH
    c.u64[14] = wb_stdh(a0)
    ret 0
  end
  if f == WBF_WRITE
    c.u64[14] = wb_write(a0, c.u64[12], c.u64[7], c.u64[6])
    ret 0
  end
  if f == WBF_LEN
    c.u64[14] = wb_strlen(a0)
    ret 0
  end
  ; a function the box does not have, or a question the program made up. No answer is guessed: the program is closed
  s.u64[WB_WHY] = WBW_MISSING
  s.u64[WB_DETAIL] = 0
  k = f - WBF_UNKNOWN
  if k u< s.u64[WB_NST]
    s.u64[WB_DETAIL] = u.u64[k]
  end
  s.u64[WB_STATUS] = WBX_NOFN
  ret 1
endfn

; ---- running: start the loaded program and answer it until it ends. Returns its exit status; WB_WHY says how it ended
fn wb_go -> i64 !hw !os
  s = static WB
  c = static WBC
  for i 0 24
    c.u64[i] = 0
  end
  ; as Windows starts a program: the stack 8 short of a multiple of 16, room above for the first function's four arguments,
  ; and an address to return to
  sp = s.u64[WB_BASE] + WB_STACK - 0x48
  wp64(sp, s.u64[WB_STUBS] + s.u64[WB_NST] * 8)
  c.u64[16] = s.u64[WB_IMG] + s.u64[WB_ENTRY]
  c.u64[19] = sp
  ; what a program reads through GS without asking: its stack's ends, the block itself, its numbers, and the process block
  ; with the address the program stands at. The first function also gets the process block in rcx
  teb = s.u64[WB_TEB]
  wp64(teb + 0x08, s.u64[WB_BASE] + WB_STACK)
  wp64(teb + 0x10, s.u64[WB_BASE])
  wp64(teb + 0x30, teb)
  wp64(teb + 0x40, 4)
  wp64(teb + 0x48, 8)
  wp64(teb + 0x60, teb + 4096)
  wp64(teb + 4096 + 0x10, s.u64[WB_IMG])
  c.u64[13] = teb + 4096
  ca = addr c
  s.u64[WB_CALLS] = 0
  s.u64[WB_USED] = 0
  loop
    c.u64[21] = WB_TURN
    c.u64[15] = s.u64[WB_TEB]
    why = syscall 41 ca
    if why == 1
      if wb_call() != 0
        ret s.u64[WB_STATUS]
      end
    else
      if why == 3
        ; its turn is over and it goes on where it was, unless it has had all the time it may have
        s.u64[WB_USED] = s.u64[WB_USED] + WB_TURN
        if s.u64[WB_LIMIT] != 0
          if s.u64[WB_USED] u>= s.u64[WB_LIMIT]
            s.u64[WB_WHY] = WBW_TIME
            ret WBX_TIME
          end
        end
      else
        s.u64[WB_WHY] = WBW_FAULT
        s.u64[WB_DETAIL] = 14
        s.u64[WB_ADDR] = c.u64[16]
        if why == 2
          s.u64[WB_DETAIL] = c.u64[22]
          s.u64[WB_ADDR] = c.u64[23]
          if c.u64[22] == 6
            ret WBX_ILLEGAL
          end
          if c.u64[22] == 0
            ret WBX_DIVIDE
          end
        end
        ret WBX_ACCESS
      end
    end
  end
  ret 0
endfn

fn wb_run -> i64 !hw !os
  s = static WB
  r = wb_load()
  if r < 0
    s.u64[WB_WHY] = WBW_LOAD
    s.u64[WB_DETAIL] = r
    ret WBX_FORMAT
  end
  ret wb_go()
endfn
