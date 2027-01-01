; box/win.p: the Windows side of the sealed box (docs/WINAPPS.md, W.4), in compact P-Type. This is the host: an ordinary NeOS
; program with the right to keep a box (kernel/box.p). It reads a 64-bit Windows program from WBF, lays it out in memory the
; kernel gave for the guest, and runs it there. Wherever the program asks Windows for something, it finds a few bytes put there by
; this file that end its turn; the question comes here, is answered in P-Type with the rights this process has, and the program
; goes on. What is not answered here does not exist for the program: it cannot reach the kernel, a file or the network by itself.
; Nothing from the program is believed: every number of the file and every address the program hands over is checked first.
;
; The file that includes this one brings:  static WBF <bytes>   the program file, and its length in WB word WB_FSIZE
;                                          fn wb_out a n        n bytes at address a (checked, inside the box) are written out
;                                          fn wb_idle -> i64    called often between two turns; 1 ends the program
;                                          fn wb_file f -> i64  answers question f when it is about files (box/win_file.p), 0 when not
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
; the program's heap: where it starts (0: none yet), how many bytes of it are mapped, how many blocks it is cut into
const WB_HEAP 24
const WB_HEAPSZ 25
const WB_HN 26
; how deep the host is in running the program's own functions for it (box/win_crt.p), and what the last of them returned
const WB_DEPTH 27
const WB_CBRAX 28
; the thread block of the thread that runs (box/win_thr.p); WB_TEB is the first thread's, with the process block behind it
const WB_CTEB 29
; where its command line and its arguments stand (box/win_crt.p, wb_args), and how many there are
const WB_CMD 30
const WB_ARGC 31
; the strings of its environment (box/win_env.p), 0: none
const WB_ENV 32
const WBF_CBRET 0xfffe
const WB_HEAPMAX 16777216
const WB_HBLOCKS 4096
; the program gets the processor for this many ticks at a time, then the host looks up
const WB_TURN 5
const WBW_EXIT 0
const WBW_FAULT 1
const WBW_MISSING 2
const WBW_LOAD 3
const WBW_TIME 4
const WBW_STOP 5
; why a program was not started
const WBL_FORM -1
const WBL_DAMAGED -2
const WBL_LARGE -3
const WBL_FIXED -4
const WBL_NOMEM -5
const WBL_NOBOX -6
; the guest's memory: its stack lowest (below it there is nothing, so a stack that runs over ends the program), then the program
; as Windows would lay it out, then the stubs, then the mathematics (box/win_math.s), then the thread block and the process block
const WB_STACK 262144
const WB_STUBSZ 16384
const WB_MATHSZ 4096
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
const WBX_STOP 0xC000013A
; the functions answered here have the numbers 1 to WBF_COUNT (box/win_api.txt, tools/genwin.py); any other the program names gets
; a number from here on, by which the host can say which one it was
const WBF_UNKNOWN 0x10000
static WB 512
static WBC 192
; for each stub: where in the program the name of its function is
static WBU 16384
; the program's registers, kept while one of its own functions runs for the host: 24 words for each depth
static WBSV 1536
; the heap's blocks in the order of their addresses, three words each: where it starts, its size (bit 0: in use), the size asked for
static WBH 98304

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

; the same where the answer is a number with a point, which Windows gives back in xmm0: mov eax, num / int 0x80 / movq xmm0, rax / ret.
; It takes the room of two
fn wb_stubf i:i64 num:i64 -> i64 !hw
  a = wb_stub(i, num)
  wp32(a + 7, 0x6e0f4866)
  wp8(a + 11, 0xc0)
  wp8(a + 12, 0xc3)
  ret a
endfn

; is the library whose name stands at place r of the program ws2_32.dll or wsock32.dll? Capitals make no difference
fn wb_iswinsock r:i64 -> i64 !hw
  a = wi(r, 8)
  if a == 0
    ret 0
  end
  v = wg64(a) | 0x2020202020202020
  if v == 0x642e32337f327377
    ret 1
  end
  if v == 0x2e32336b636f7377
    ret 1
  end
  ret 0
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
        else
          ; by number only: Winsock is imported so by many programs, and its numbers never change
          if wb_iswinsock(wg32(d + 12)) != 0
            f = wb_ord(t & 0xffff)
            if f != 0
              num = f
            end
          end
        end
        st = wb_stub(nst, num)
        ; a name that is a place and not a function: the program reads there, in the process block's page
        if num u< WBF_UNKNOWN
          dp = wb_data(num)
          if dp != 0
            st = s.u64[WB_TEB] + 4096 + dp
          end
          ; mathematics: the program calls the code itself, which asks nothing
          mp = wb_mathat(num)
          if mp >= 0
            st = s.u64[WB_STUBS] + WB_STUBSZ + mp
          end
        end
        if num u< WBF_UNKNOWN
          if wb_real(num) != 0
            if nst + 1 u>= WB_MAXFN
              ret WBL_LARGE
            end
            st = wb_stubf(nst, num)
            nst += 1
            u.u64[nst] = 0
          end
        end
        wp64(fa, st)
        nst += 1
      end
    end
  end
  ; after the stubs: where the program's first function returns to, if it returns at all. What it returned is its exit status:
  ; mov ecx, eax / mov eax, WBF_EXIT_PROCESS / int 0x80
  a = s.u64[WB_STUBS] + nst * 8
  wp8(a, 0x89)
  wp8(a + 1, 0xc1)
  wp8(a + 2, 0xb8)
  wp32(a + 3, WBF_EXIT_PROCESS)
  wp8(a + 7, 0xcd)
  wp8(a + 8, 0x80)
  ; and where one of the program's own functions returns to when the host ran it: mov rcx, rax (what it returned) /
  ; mov eax, WBF_CBRET / int 0x80
  a = s.u64[WB_STUBS] + nst * 8 + 16
  wp8(a, 0x48)
  wp8(a + 1, 0x89)
  wp8(a + 2, 0xc1)
  wp8(a + 3, 0xb8)
  wp32(a + 4, WBF_CBRET)
  wp8(a + 8, 0xcd)
  wp8(a + 9, 0x80)
  ; where a thread's first function returns to: mov ecx, eax / mov eax, WBF_EXIT_THREAD / int 0x80
  a = s.u64[WB_STUBS] + nst * 8 + 32
  wp8(a, 0x89)
  wp8(a + 1, 0xc1)
  wp8(a + 2, 0xb8)
  wp32(a + 3, WBF_EXIT_THREAD)
  wp8(a + 7, 0xcd)
  wp8(a + 8, 0x80)
  ; one thread's floating point registers for another's: fxsave64 [rax] / fxrstor64 [rdx] / mov eax, WBF_FPRET / int 0x80
  a = s.u64[WB_STUBS] + nst * 8 + 48
  wp32(a, 0x00ae0f48)
  wp32(a + 4, 0x0aae0f48)
  wp8(a + 8, 0xb8)
  wp32(a + 9, WBF_FPRET)
  wp8(a + 13, 0xcd)
  wp8(a + 14, 0x80)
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
  total = WB_STACK + s.u64[WB_ISIZE] + WB_STUBSZ + WB_MATHSZ + WB_TEBSZ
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
  s.u64[WB_TEB] = base + WB_STACK + s.u64[WB_ISIZE] + WB_STUBSZ + WB_MATHSZ
  wb_mathput(s.u64[WB_STUBS] + WB_STUBSZ)
  s.u64[WB_HEAP] = 0
  s.u64[WB_HEAPSZ] = 0
  s.u64[WB_HN] = 0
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

; ---- the heap. The program's memory beyond what it was loaded with comes from here: more pages of the box, asked of the kernel
; a megabyte at a time and cut into blocks. The list of blocks is the host's, so a program that writes past a block spoils its
; own data and not the list
fn wb_hset i:i64 a:i64 z:i64 asked:i64
  h = static WBH
  h.u64[i * 3] = a
  h.u64[i * 3 + 1] = z
  h.u64[i * 3 + 2] = asked
endfn

; a free block of z bytes at a is put in at place i
fn wb_hins i:i64 a:i64 z:i64
  s = static WB
  h = static WBH
  n = s.u64[WB_HN]
  k = n
  while k > i
    wb_hset(k, h.u64[k * 3 - 3], h.u64[k * 3 - 2], h.u64[k * 3 - 1])
    k -= 1
  end
  wb_hset(i, a, z, 0)
  s.u64[WB_HN] = n + 1
endfn

fn wb_hdel i:i64
  s = static WB
  h = static WBH
  n = s.u64[WB_HN] - 1
  for k i n
    wb_hset(k, h.u64[k * 3 + 3], h.u64[k * 3 + 4], h.u64[k * 3 + 5])
  end
  s.u64[WB_HN] = n
endfn

; at least need more bytes for the heap; 1 when they are there
fn wb_hgrow need:i64 -> i64 !hw !os
  s = static WB
  h = static WBH
  z = (need + 1048575) & -1048576
  if s.u64[WB_HEAPSZ] + z u> WB_HEAPMAX
    ret 0
  end
  n = s.u64[WB_HN]
  if n u>= WB_HBLOCKS
    ret 0
  end
  pages = z >> 12
  a = syscall 40 pages
  ; the box is one stretch of memory: what does not join it is of no use
  if a != s.u64[WB_BASE] + s.u64[WB_TOTAL]
    ret 0
  end
  s.u64[WB_TOTAL] = s.u64[WB_TOTAL] + z
  if s.u64[WB_HEAP] == 0
    s.u64[WB_HEAP] = a
  end
  s.u64[WB_HEAPSZ] = s.u64[WB_HEAPSZ] + z
  if n != 0
    if (h.u64[n * 3 - 2] & 1) == 0
      h.u64[n * 3 - 2] = h.u64[n * 3 - 2] + z
      ret 1
    end
  end
  wb_hins(n, a, z)
  ret 1
endfn

; asked bytes at an address that is a multiple of al (16 or 4096); 0 when there is no room
fn wb_alloc asked:i64 al:i64 -> i64 !hw !os
  s = static WB
  h = static WBH
  if asked u> WB_HEAPMAX
    ret 0
  end
  z = (asked + 15) & -16
  if z == 0
    z = 16
  end
  for round 0 2
    n = s.u64[WB_HN]
    for i 0 n
      bz = h.u64[i * 3 + 1]
      if (bz & 1) == 0
        b = h.u64[i * 3]
        a = (b + al - 1) & (0 - al)
        pad = a - b
        if pad + z u<= bz
          if n + 2 u<= WB_HBLOCKS
            k = i
            if pad != 0
              h.u64[i * 3 + 1] = pad
              wb_hins(i + 1, a, bz - pad)
              k = i + 1
              bz = bz - pad
            end
            if bz - z u>= 16
              wb_hins(k + 1, a + z, bz - z)
              bz = z
            end
            wb_hset(k, a, bz | 1, asked)
            ret a
          end
        end
      end
    end
    if wb_hgrow(z + al) == 0
      ret 0
    end
  end
  ret 0
endfn

; the block in use that starts at a, or -1
fn wb_hfind a:i64 -> i64
  s = static WB
  h = static WBH
  n = s.u64[WB_HN]
  for i 0 n
    if h.u64[i * 3] == a
      if (h.u64[i * 3 + 1] & 1) != 0
        ret i
      end
    end
  end
  ret -1
endfn

fn wb_free a:i64 -> i64
  s = static WB
  h = static WBH
  i = wb_hfind(a)
  if i < 0
    ret 0
  end
  z = h.u64[i * 3 + 1] & -2
  h.u64[i * 3 + 1] = z
  if i + 1 u< s.u64[WB_HN]
    nz = h.u64[i * 3 + 4]
    if (nz & 1) == 0
      h.u64[i * 3 + 1] = z + nz
      wb_hdel(i + 1)
    end
  end
  if i != 0
    pz = h.u64[i * 3 - 2]
    if (pz & 1) == 0
      h.u64[i * 3 - 2] = pz + h.u64[i * 3 + 1]
      wb_hdel(i)
    end
  end
  ret 1
endfn

fn wb_zero a:i64 n:i64 !hw
  if n == 0
    ret
  end
  if wg_ok(a, n) == 0
    ret
  end
  g = phys a n
  for i 0 n
    g[i] = 0
  end
endfn

fn wb_realloc fl:i64 p:i64 n:i64 -> i64 !hw !os
  h = static WBH
  i = wb_hfind(p)
  if i < 0
    ret 0
  end
  old = h.u64[i * 3 + 2]
  q = wb_alloc(n, 16)
  if q == 0
    ret 0
  end
  k = old
  if n u< k
    k = n
  end
  if k != 0
    src = phys p k
    dst = phys q k
    for j 0 k
      dst[j] = src[j]
    end
  end
  if (fl & 8) != 0
    if n u> k
      wb_zero(q + k, n - k)
    end
  end
  x = wb_free(p)
  ret q
endfn

; the functions beyond the first four: 1 when f was one of them (its answer is in the program's rax), 2 when the program has
; ended over it
fn wb_more f:i64 -> i64 !hw !os
  s = static WB
  c = static WBC
  h = static WBH
  a0 = c.u64[13]
  a1 = c.u64[12]
  a2 = c.u64[7]
  teb = s.u64[WB_TEB]
  r = 0
  if f == WBF_GET_PROCESS_HEAP
    c.u64[14] = 0x20
    ret 1
  end
  if f == WBF_HEAP_ALLOC
    r = wb_alloc(a2, 16)
    if r != 0
      if (a1 & 8) != 0
        wb_zero(r, a2)
      end
    end
    c.u64[14] = r
    ret 1
  end
  if f == WBF_HEAP_FREE
    r = 1
    if a2 != 0
      r = wb_free(a2)
    end
    c.u64[14] = r
    ret 1
  end
  if f == WBF_HEAP_RE_ALLOC
    c.u64[14] = wb_realloc(a1, a2, c.u64[6])
    ret 1
  end
  if f == WBF_HEAP_SIZE
    i = wb_hfind(a2)
    r = -1
    if i >= 0
      r = h.u64[i * 3 + 2]
    end
    c.u64[14] = r
    ret 1
  end
  if f == WBF_VIRTUAL_ALLOC
    ; memory at an address of the program's choosing is not given; one it already has stays its own
    if a0 != 0
      if wb_hfind(a0) < 0
        a0 = 0
      end
      c.u64[14] = a0
      ret 1
    end
    z = (a1 + 4095) & -4096
    r = wb_alloc(z, 4096)
    if r != 0
      wb_zero(r, z)
    end
    c.u64[14] = r
    ret 1
  end
  if f == WBF_VIRTUAL_FREE
    c.u64[14] = wb_free(a0)
    ret 1
  end
  if f == WBF_GET_LAST_ERROR
    c.u64[14] = wg32(s.u64[WB_CTEB] + 0x68)
    ret 1
  end
  if f == WBF_SET_LAST_ERROR
    wp32(s.u64[WB_CTEB] + 0x68, a0)
    ret 1
  end
  if f == WBF_GET_COMMAND_LINE_A
    c.u64[14] = s.u64[WB_CMD]
    ret 1
  end
  if f == WBF_GET_COMMAND_LINE_W
    c.u64[14] = s.u64[WB_CMD] + 512
    ret 1
  end
  m = 0
  if f == WBF_GET_MODULE_HANDLE_A
    m = 1
  end
  if f == WBF_GET_MODULE_HANDLE_W
    m = 1
  end
  if m != 0
    ; the program itself; other modules are not there (error 126, as Windows says it)
    r = s.u64[WB_IMG]
    if a0 != 0
      r = 0
      wp32(s.u64[WB_CTEB] + 0x68, 126)
    end
    c.u64[14] = r
    ret 1
  end
  if f == WBF_GET_CURRENT_PROCESS
    c.u64[14] = -1
    ret 1
  end
  if f == WBF_GET_CURRENT_PROCESS_ID
    c.u64[14] = 4
    ret 1
  end
  ; threads, locks and time
  r = wq_all(f)
  if r != 0
    ret r
  end
  ret wb_crt(f)
endfn

; one question of the program, its registers in WBC: 1 when the program has ended with it (its status is in WB_STATUS)
fn wb_call -> i64 !hw !os
  s = static WB
  c = static WBC
  u = static WBU
  s.u64[WB_CALLS] = s.u64[WB_CALLS] + 1
  f = c.u64[14] & 0xffffffff
  a0 = c.u64[13]
  if f == WBF_EXIT_PROCESS
    s.u64[WB_WHY] = WBW_EXIT
    s.u64[WB_STATUS] = a0 & 0xffffffff
    ret 1
  end
  if f == WBF_GET_STD_HANDLE
    c.u64[14] = wb_stdh(a0)
    ret 0
  end
  if f == WBF_WRITE_FILE
    ; the three the program starts with are 0x11 to 0x13; the others are files (box/win_file.p)
    if a0 - 0x11 u< 3
      c.u64[14] = wb_write(a0, c.u64[12], c.u64[7], c.u64[6])
      ret 0
    end
  end
  if f == WBF_LSTRLEN_A
    c.u64[14] = wb_strlen(a0)
    ret 0
  end
  m = wb_more(f)
  if m == 2
    ret 1
  end
  if m != 0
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

; the program has the processor until it ends (1; how is in WB_WHY, its status in WB_STATUS) or, when cb is 1, until the function
; the host is running for itself returns (0)
fn wb_loop cb:i64 -> i64 !hw !os
  s = static WB
  c = static WBC
  ca = addr c
  loop
    ; the host looks up: somebody may want the program to end
    if wb_idle() != 0
      s.u64[WB_WHY] = WBW_STOP
      s.u64[WB_STATUS] = WBX_STOP
      ret 1
    end
    c.u64[21] = WB_TURN
    c.u64[15] = s.u64[WB_CTEB]
    why = syscall 41 ca
    if why == 1
      x = 0
      if (c.u64[14] & 0xffffffff) == WBF_CBRET
        x = wq_cbret()
        if x == 1
          if cb != 0
            ret 0
          end
          x = 0
        end
      end
      if x == 0
        if wb_call() != 0
          ret 1
        end
      end
    else
      if why == 3
        ; its turn is over and it goes on where it was, unless it has had all the time it may have
        s.u64[WB_USED] = s.u64[WB_USED] + WB_TURN
        if s.u64[WB_LIMIT] != 0
          if s.u64[WB_USED] u>= s.u64[WB_LIMIT]
            s.u64[WB_WHY] = WBW_TIME
            s.u64[WB_STATUS] = WBX_TIME
            ret 1
          end
        end
      else
        s.u64[WB_WHY] = WBW_FAULT
        s.u64[WB_DETAIL] = 14
        s.u64[WB_ADDR] = c.u64[16]
        s.u64[WB_STATUS] = WBX_ACCESS
        if why == 2
          s.u64[WB_DETAIL] = c.u64[22]
          s.u64[WB_ADDR] = c.u64[23]
          if c.u64[22] == 6
            s.u64[WB_STATUS] = WBX_ILLEGAL
          end
          if c.u64[22] == 0
            s.u64[WB_STATUS] = WBX_DIVIDE
          end
        end
        ret 1
      end
    end
    if wq_turn() != 0
      ret 1
    end
  end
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
  wp64(teb + 4096 + 0x10, s.u64[WB_IMG])
  c.u64[13] = teb + 4096
  wb_crt_init()
  s.u64[WB_CALLS] = 0
  s.u64[WB_USED] = 0
  s.u64[WB_DEPTH] = 0
  if wq_init() != 0
    s.u64[WB_WHY] = WBW_LOAD
    s.u64[WB_DETAIL] = WBL_DAMAGED
    ret WBX_FORMAT
  end
  if wb_args() != 0
    s.u64[WB_WHY] = WBW_LOAD
    s.u64[WB_DETAIL] = WBL_NOMEM
    ret WBX_FORMAT
  end
  s.u64[WB_ENV] = 0
  if wb_envinit() != 0
    s.u64[WB_WHY] = WBW_LOAD
    s.u64[WB_DETAIL] = WBL_NOMEM
    ret WBX_FORMAT
  end
  e = wb_loop(0)
  ret s.u64[WB_STATUS]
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
