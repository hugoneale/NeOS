; box/win_crt.p: the second part of the Windows side of the box (after box/win.p): the functions around threads and text that
; every program built with a C compiler names, and the C library itself (msvcrt.dll on Windows), answered in P-Type.
; NeOS carries no Microsoft code: a program that asks for msvcrt.dll gets these answers and no file.
; Threads, locks and time are in box/win_thr.p.

; the program's argument k beyond the fourth (k from 0), from its stack
fn wb_sarg k:i64 -> i64 !hw
  c = static WBC
  ret wg64(c.u64[19] + 0x28 + k * 8)
endfn

; the program handed over an address outside the box: it ends as it would on Windows, with a fault there
fn wb_bad a:i64 -> i64
  s = static WB
  s.u64[WB_WHY] = WBW_FAULT
  s.u64[WB_DETAIL] = 14
  s.u64[WB_ADDR] = a
  s.u64[WB_STATUS] = WBX_ACCESS
  ret 2
endfn

fn wb_end status:i64 -> i64
  s = static WB
  s.u64[WB_WHY] = WBW_EXIT
  s.u64[WB_STATUS] = status & 0xffffffff
  ret 2
endfn

; run the program's own function fn with two arguments and come back when it returns: 0, with what it returned in WB_CBRAX,
; or 1 when the program ended meanwhile
fn wb_callg fn:i64 a0:i64 a1:i64 -> i64 !hw !os
  s = static WB
  c = static WBC
  v = static WBSV
  d = s.u64[WB_DEPTH]
  if d u>= 8
    x = wb_bad(fn)
    ret 1
  end
  for i 0 24
    v.u64[d * 24 + i] = c.u64[i]
  end
  sp = ((c.u64[19] - 0x200) & -16) - 8
  if wg_ok(sp, 8) == 0
    x = wb_bad(sp)
    ret 1
  end
  wp64(sp, s.u64[WB_STUBS] + s.u64[WB_NST] * 8 + 16)
  c.u64[16] = fn
  c.u64[19] = sp
  c.u64[13] = a0
  c.u64[12] = a1
  s.u64[WB_DEPTH] = d + 1
  wq_gs(8 + d, wq_g(0))
  e = wb_loop(1)
  s.u64[WB_DEPTH] = d
  if e != 0
    ret 1
  end
  s.u64[WB_CBRAX] = c.u64[13]
  for i 0 24
    c.u64[i] = v.u64[d * 24 + i]
  end
  ret 0
endfn

; n bytes from s to d, whichever way they overlap; 0, or 2 when the program has ended over it
fn wb_move d:i64 src:i64 n:i64 -> i64 !hw
  if n == 0
    ret 0
  end
  if wg_ok(d, n) == 0
    ret wb_bad(d)
  end
  if wg_ok(src, n) == 0
    ret wb_bad(src)
  end
  a = phys d n
  b = phys src n
  if d u<= src
    for i 0 n
      a[i] = b[i]
    end
  else
    i = n
    while i != 0
      i -= 1
      a[i] = b[i]
    end
  end
  ret 0
endfn

; the bytes at a and b compared, at most n, stopping at a zero byte when z is 1: -1, 0 or 1
fn wb_cmp a:i64 b:i64 n:i64 z:i64 -> i64 !hw
  for i 0 n
    x = wg8(a + i)
    y = wg8(b + i)
    if x u< y
      ret -1
    end
    if x u> y
      ret 1
    end
    if z != 0
      if x == 0
        ret 0
      end
    end
  end
  ret 0
endfn

; 1 when f is the program's standard output or its error output (the second and third of the three the C library has)
fn wb_isout f:i64 -> i64
  s = static WB
  d = s.u64[WB_TEB] + 4096 + 0xb00
  if f == d + 48
    ret 1
  end
  if f == d + 96
    ret 1
  end
  ret 0
endfn

fn wb_outn a:i64 n:i64 !hw !os
  o = 0
  while o u< n
    k = n - o
    if k u> 256
      k = 256
    end
    wb_out(a + o, k)
    o += k
  end
endfn

; what the C library keeps for the program in the process block's page, written before the program starts
fn wb_crt_init !hw
  s = static WB
  d = s.u64[WB_TEB] + 4096
  ; no environment, until wb_envinit (box/win_env.p) gives it one
  wp64(d + 0xa18, d + 0xa20)
  ; the numbers a country writes its figures with: a point, and nothing else
  for i 0 18
    wp64(d + 0xc00 + i * 8, d + 0xd08)
  end
  wp64(d + 0xc00, d + 0xd00)
  wp64(d + 0xc50, 0x7f7f7f7f7f7f7f7f)
  wp8(d + 0xd00, 46)
  wp64(d + 0xd10, 0x726f727265)
endfn

; its command line: program.exe and what the person gave it (wh_argn letters), as bytes at WB_CMD and as 16-bit letters 512 further,
; and cut into arguments as Microsoft's start-up code does it (the letters at 1024, the list of addresses at 1536). 1 when there is no room
const WB_ARGMAX 240
fn wb_args -> i64 !hw !os
  s = static WB
  b = wb_alloc(2560, 16)
  if b == 0
    ret 1
  end
  wb_zero(b, 2560)
  s.u64[WB_CMD] = b
  wp64(b, 0x2e6d6172676f7270)
  wp64(b + 8, 0x657865)
  n = 11
  m = wh_argn()
  if m > WB_ARGMAX
    m = WB_ARGMAX
  end
  if m > 0
    wp8(b + n, 32)
    n += 1
    for i 0 m
      wp8(b + n, wh_arg(i))
      n += 1
    end
  end
  for i 0 n
    wp8(b + 512 + i * 2, wg8(b + i))
  end
  ; blanks part them, but not between two \". Backslashes count only before a \": two are one, and one makes the \" a letter
  o = b + 1024
  k = 0
  i = 0
  loop
    while i < n
      x = wg8(b + i)
      if x != 32
        if x != 9 break
      end
      i += 1
    end
    if i >= n break
    wp64(b + 1536 + k * 8, o)
    k += 1
    in = 0
    while i < n
      x = wg8(b + i)
      if in == 0
        if x == 32 break
        if x == 9 break
      end
      z = 0
      while x == 92
        z += 1
        i += 1
        x = 0
        if i < n
          x = wg8(b + i)
        end
      end
      lit = 1
      if x == 34
        lit = z & 1
        z = z / 2
      end
      for j 0 z
        wp8(o, 92)
        o += 1
      end
      if x == 34
        i += 1
        if lit != 0
          wp8(o, 34)
          o += 1
        else
          in = 1 - in
        end
      else
        if z == 0
          wp8(o, x)
          o += 1
          i += 1
        end
      end
    end
    o += 1
  end
  s.u64[WB_ARGC] = k
  ret 0
endfn

; text between bytes and 16-bit letters, for the letters both have (others become ?). n is 0xffffffff for "up to the zero"
fn wb_widen src:i64 n:i64 dst:i64 dn:i64 -> i64 !hw
  n = n & 0xffffffff
  dn = dn & 0xffffffff
  if n == 0xffffffff
    n = wb_strlen(src) + 1
  end
  if dn == 0
    ret n
  end
  if dn u< n
    ret 0
  end
  if wg_ok(src, n) == 0
    ret 0
  end
  if wg_ok(dst, n * 2) == 0
    ret 0
  end
  for i 0 n
    wp8(dst + i * 2, wg8(src + i))
    wp8(dst + i * 2 + 1, 0)
  end
  ret n
endfn

fn wb_wcslen a:i64 -> i64 !hw
  n = 0
  loop
    if wg_ok(a + n * 2, 2) == 0
      ret 0
    end
    if wg16(a + n * 2) == 0 break
    n += 1
  end
  ret n
endfn

fn wb_narrow src:i64 n:i64 dst:i64 dn:i64 -> i64 !hw
  n = n & 0xffffffff
  dn = dn & 0xffffffff
  if n == 0xffffffff
    n = wb_wcslen(src) + 1
  end
  if dn == 0
    ret n
  end
  if dn u< n
    ret 0
  end
  if wg_ok(src, n * 2) == 0
    ret 0
  end
  if wg_ok(dst, n) == 0
    ret 0
  end
  for i 0 n
    x = wg16(src + i * 2)
    if x u> 255
      x = 63
    end
    wp8(dst + i, x)
  end
  ret n
endfn

; the functions of Windows itself that a C program's start-up names: 1 answered, 0 not one of them
fn wb_sys f:i64 -> i64 !hw
  s = static WB
  c = static WBC
  a0 = c.u64[13]
  a1 = c.u64[12]
  a2 = c.u64[7]
  a3 = c.u64[6]
  z = 0
  if f == WBF_IS_DBCSLEAD_BYTE_EX
    z = 1
  end
  if f == WBF_SET_UNHANDLED_EXCEPTION_FILTER
    z = 1
  end
  if z != 0
    c.u64[14] = 0
    ret 1
  end
  if f == WBF_VIRTUAL_PROTECT
    ; every page of the box can be read, written and run, and stays so (docs/WINAPPS.md): the program is told what it had
    if a3 != 0
      if wg_ok(a3, 4) != 0
        wp32(a3, 0x40)
      end
    end
    c.u64[14] = wg_ok(a0, 1)
    ret 1
  end
  if f == WBF_VIRTUAL_QUERY
    r = 0
    pg = a0 & -4096
    if a2 u>= 48
      if wg_ok(a1, 48) != 0
        if wg_ok(pg, 1) != 0
          wp64(a1, pg)
          wp64(a1 + 8, s.u64[WB_BASE])
          wp64(a1 + 16, 0x40)
          wp64(a1 + 24, s.u64[WB_BASE] + s.u64[WB_TOTAL] - pg)
          wp32(a1 + 32, 0x1000)
          wp32(a1 + 36, 0x40)
          wp64(a1 + 40, 0x20000)
          r = 48
        end
      end
    end
    c.u64[14] = r
    ret 1
  end
  if f == WBF_MULTI_BYTE_TO_WIDE_CHAR
    c.u64[14] = wb_widen(a2, a3, wb_sarg(0), wb_sarg(1))
    ret 1
  end
  if f == WBF_WIDE_CHAR_TO_MULTI_BYTE
    c.u64[14] = wb_narrow(a2, a3, wb_sarg(0), wb_sarg(1))
    ret 1
  end
  ret 0
endfn

; memory and text of the C library: 1 answered, 2 the program has ended, 0 not one of these
fn wb_cmem f:i64 -> i64 !hw !os
  c = static WBC
  a0 = c.u64[13]
  a1 = c.u64[12]
  a2 = c.u64[7]
  if f == WBF_MALLOC
    c.u64[14] = wb_alloc(a0, 16)
    ret 1
  end
  if f == WBF_CALLOC
    r = 0
    n = 0
    if a1 != 0
      if a0 u<= udiv(WB_HEAPMAX, a1)
        n = a0 * a1
        r = wb_alloc(n, 16)
      end
    else
      r = wb_alloc(0, 16)
    end
    if r != 0
      wb_zero(r, n)
    end
    c.u64[14] = r
    ret 1
  end
  if f == WBF_REALLOC
    if a0 == 0
      c.u64[14] = wb_alloc(a1, 16)
    else
      c.u64[14] = wb_realloc(0, a0, a1)
    end
    ret 1
  end
  if f == WBF_FREE
    if a0 != 0
      x = wb_free(a0)
    end
    ret 1
  end
  m = 0
  if f == WBF_MEMCPY
    m = 1
  end
  if f == WBF_MEMMOVE
    m = 1
  end
  if m != 0
    r = wb_move(a0, a1, a2)
    if r != 0
      ret 2
    end
    c.u64[14] = a0
    ret 1
  end
  if f == WBF_MEMSET
    if a2 != 0
      if wg_ok(a0, a2) == 0
        ret wb_bad(a0)
      end
      g = phys a0 a2
      v = a1 & 255
      for i 0 a2
        g[i] = v
      end
    end
    c.u64[14] = a0
    ret 1
  end
  if f == WBF_MEMCMP
    c.u64[14] = wb_cmp(a0, a1, a2, 0) & 0xffffffff
    ret 1
  end
  if f == WBF_STRLEN
    c.u64[14] = wb_strlen(a0)
    ret 1
  end
  if f == WBF_STRCMP
    c.u64[14] = wb_cmp(a0, a1, WB_HEAPMAX, 1) & 0xffffffff
    ret 1
  end
  if f == WBF_STRNCMP
    c.u64[14] = wb_cmp(a0, a1, a2, 1) & 0xffffffff
    ret 1
  end
  if f == WBF_WCSLEN
    c.u64[14] = wb_wcslen(a0)
    ret 1
  end
  ret 0
endfn

; the rest of the C library: 1 answered, 2 the program has ended, 0 not one of these
fn wb_crt f:i64 -> i64 !hw !os
  s = static WB
  c = static WBC
  a0 = c.u64[13]
  a1 = c.u64[12]
  a2 = c.u64[7]
  a3 = c.u64[6]
  d = s.u64[WB_TEB] + 4096
  r = wb_sys(f)
  if r != 0
    ret r
  end
  r = wb_cmem(f)
  if r != 0
    ret r
  end
  r = wb_net(f)
  if r != 0
    ret r
  end
  r = wb_env(f)
  if r != 0
    ret r
  end
  r = wb_text(f)
  if r != 0
    ret r
  end
  r = wb_in(f)
  if r != 0
    ret r
  end
  r = wb_file(f)
  if r != 0
    ret r
  end
  if f == WBF_UU_GETMAINARGS
    if wg_ok(a0, 4) == 0
      ret wb_bad(a0)
    end
    if wg_ok(a1, 8) == 0
      ret wb_bad(a1)
    end
    if wg_ok(a2, 8) == 0
      ret wb_bad(a2)
    end
    wp32(a0, s.u64[WB_ARGC])
    wp64(a1, s.u64[WB_CMD] + 1536)
    z = s.u64[WB_ENV]
    if z == 0
      z = d + 0xa20
    end
    wp64(a2, z)
    c.u64[14] = 0
    ret 1
  end
  if f == WBF_UU_IOB_FUNC
    c.u64[14] = d + 0xb00
    ret 1
  end
  if f == WBF_U_ERRNO
    c.u64[14] = s.u64[WB_CTEB] + 4096 + 0xa00
    ret 1
  end
  if f == WBF_LOCALECONV
    c.u64[14] = d + 0xc00
    ret 1
  end
  if f == WBF_STRERROR
    c.u64[14] = d + 0xd10
    ret 1
  end
  if f == WBF_UUU_MB_CUR_MAX_FUNC
    c.u64[14] = 1
    ret 1
  end
  if f == WBF_U_ONEXIT
    c.u64[14] = a0
    ret 1
  end
  z = 0
  if f == WBF_UU_SET_APP_TYPE
    z = 1
  end
  if f == WBF_UU_SETUSERMATHERR
    z = 1
  end
  if f == WBF_UUU_LC_CODEPAGE_FUNC
    z = 1
  end
  if f == WBF_U_CEXIT
    z = 1
  end
  if f == WBF_U_LOCK
    z = 1
  end
  if f == WBF_U_UNLOCK
    z = 1
  end
  if f == WBF_ATEXIT
    z = 1
  end
  if f == WBF_SIGNAL
    z = 1
  end
  if f == WBF_FFLUSH
    z = 1
  end
  if z != 0
    c.u64[14] = 0
    ret 1
  end
  if f == WBF_U_AMSG_EXIT
    ret wb_end(255)
  end
  if f == WBF_ABORT
    ret wb_end(3)
  end
  if f == WBF_EXIT
    ret wb_end(a0)
  end
  if f == WBF_U_EXIT
    ret wb_end(a0)
  end
  if f == WBF_U_INITTERM
    ; the functions a program wants run before its main: each is the program's own code, run in the box like the rest
    n = (a1 - a0) >> 3
    if a1 u< a0
      n = 0
    end
    if n u> 4096
      n = 4096
    end
    for i 0 n
      if wg_ok(a0 + i * 8, 8) == 0
        ret wb_bad(a0)
      end
      fp = wg64(a0 + i * 8)
      if fp != 0
        if wb_callg(fp, 0, 0) != 0
          ret 2
        end
      end
    end
    c.u64[14] = 0
    ret 1
  end
  if f == WBF_FPUTC
    r = 0xffffffff
    if wb_isout(a1) != 0
      wp8(d + 0xd20, a0)
      wb_out(d + 0xd20, 1)
      r = a0 & 255
    end
    c.u64[14] = r
    ret 1
  end
  if f == WBF_PUTCHAR
    wp8(d + 0xd20, a0)
    wb_out(d + 0xd20, 1)
    c.u64[14] = a0 & 255
    ret 1
  end
  if f == WBF_FWRITE
    r = 0
    if wb_isout(a3) != 0
      if a1 != 0
        if a2 u<= udiv(WB_HEAPMAX, a1)
          n = a1 * a2
          if wg_ok(a0, n) != 0
            wb_outn(a0, n)
            r = a2
          end
        end
      end
    end
    c.u64[14] = r
    ret 1
  end
  if f == WBF_PUTS
    n = wb_strlen(a0)
    wb_outn(a0, n)
    wp8(d + 0xd20, 10)
    wb_out(d + 0xd20, 1)
    c.u64[14] = 0
    ret 1
  end
  ret 0
endfn
