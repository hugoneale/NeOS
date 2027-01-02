; shell/lines.p: which line of which source file an address in the kernel, a service or a program comes from, for the reports
; (shell/report.p, docs/REPORTS.md). Compact P-Type.
; P-Type notes it while it builds NeOS, tools/mklines.py packs it (that file says how) and tools/addprogs.py puts it behind the packed
; programs in the system file. So it is in memory after every start, an installed or updated NeOS has the one of its own build, and
; nothing is unpacked before there is a report to write. Then one table at a time is, into the room the programs are unpacked in.
; Whatever stands in it: every byte is read through ln_byte or ln_u8, which know where it ends.
; 0 where the whole lies, 1 how many bytes there may be, 2 the size of the open table or 0, 3 where the next number is read,
; 4 and 5 the function's name (place, length), 6 and 7 the file's, 8 the line, 9 what build the record of a stop is from
static LNG 128

; the pack of programs ends at byte a of the memory, with n more up to the statics: here it begins, when it is there (shell/usrwin.p)
fn ln_behind a:i64 n:i64 !hw
  g = static LNG
  a = (a + 7) & -8
  if n < 24
    ret
  end
  h = phys a 8
  if h.u64[0] == 0x454e494c534f454e
    g.u64[0] = a
    g.u64[1] = n - 8
  end
endfn

; word i of an entry, or of the head
fn ln_word at:i64 -> i64 !hw
  g = static LNG
  if at + 8 u> g.u64[1]
    ret 0
  end
  a = g.u64[0] + at
  h = phys a 8
  ret h.u64[0]
endfn

fn ln_close !hw
  g = static LNG
  if g.u64[2] != 0
    g.u64[2] = 0
    late_give(LATE_UPK, LATE_UPK_BYTES)
  end
endfn

; unpack the table of a kind (a letter: k, s, p, or n for the kernel's function list) and a name of up to 16 letters. 1 when it is open
fn ln_open kind:i64 w0:i64 w1:i64 -> i64 !hw
  g = static LNG
  ln_close()
  if g.u64[0] == 0
    ret 0
  end
  e = 0
  n = ln_word(8)
  if n u> 1024
    ret 0
  end
  i = 0
  while i < n
    e = 16 + i * 40
    if ln_word(e) == kind
      if ln_word(e + 8) == w0
        if ln_word(e + 16) == w1 break
      end
    end
    i += 1
  end
  if i >= n
    ret 0
  end
  at = ln_word(e + 24)
  full = ln_word(e + 32)
  size = at >> 32
  at = at & 0xffffffff
  if at + size u> g.u64[1]
    ret 0
  end
  if full u> LATE_UPK_BYTES
    ret 0
  end
  if late_try(LATE_UPK, LATE_UPK_BYTES) == 0
    ret 0
  end
  w = static UPW
  w.u64[0] = g.u64[0] + at
  w.u64[1] = size
  ok = unlz(size, full)
  w.u64[1] = 0
  g.u64[2] = full
  if ok == 0
    ln_close()
  end
  ret ok
endfn

; byte i of the open table, 0 behind its end
fn ln_u8 i:i64 -> i64 !hw
  g = static LNG
  if i u>= g.u64[2]
    ret 0
  end
  o = static UPK
  ret o[i]
endfn

; the number that stands next
fn ln_num -> i64 !hw
  g = static LNG
  p = g.u64[3]
  v = 0
  sh = 0
  while sh < 63
    c = ln_u8(p)
    p += 1
    v = v | ((c & 127) << sh)
    if c < 128 break
    sh += 7
  end
  g.u64[3] = p
  ret v
endfn

; look an address up in the open table. 2: the function and its line are known (ln_say_fn, ln_say_line), 1: the function alone, 0: neither
fn ln_find addr:i64 -> i64 !hw
  g = static LNG
  full = g.u64[2]
  g.u64[8] = 0
  g.u64[3] = 0
  if full == 0
    ret 0
  end
  nf = ln_num()
  files = g.u64[3]
  for i 0 nf
    if g.u64[3] u>= full
      ret 0
    end
    g.u64[3] = g.u64[3] + 1 + ln_u8(g.u64[3])
  end
  k = ln_num()
  at = 0
  body = 0
  stop = 0
  a = 0
  for i 0 k
    at = at + ln_num()
    if at u> addr break
    p = g.u64[3]
    if p u>= full break
    a = at
    g.u64[4] = p + 1
    g.u64[5] = ln_u8(p)
    g.u64[3] = p + 1 + g.u64[5]
    n = ln_num()
    body = g.u64[3]
    stop = body + n
    g.u64[3] = stop
  end
  if body == 0
    ret 0
  end
  ; an address this far past the start of the last function is in none
  if addr - a u> 1048576
    ret 0
  end
  ; the places of that function, up to the address
  g.u64[3] = body
  line = 0
  file = 0
  have = 0
  from = 0
  while g.u64[3] u< stop
    a = a + ln_num()
    v = ln_num()
    d = v >> 2
    if v & 2 != 0
      d = 0 - d
    end
    line = line + d
    if v & 1 != 0
      file = ln_num()
    end
    if a u> addr break
    have = line
    from = file
  end
  if have <= 0
    ret 1
  end
  g.u64[3] = files
  for i 0 from
    g.u64[3] = g.u64[3] + 1 + ln_u8(g.u64[3])
  end
  p = g.u64[3]
  g.u64[6] = p + 1
  g.u64[7] = ln_u8(p)
  g.u64[8] = have
  ret 2
endfn

; n letters of the table into the report
fn ln_say p:i64 n:i64 !hw
  for i 0 n
    c = ln_u8(p + i)
    if c > 32
      rp_c(c)
    end
  end
endfn

; "shell/report.p:145"
fn ln_say_line !hw
  g = static LNG
  ln_say(g.u64[6], g.u64[7])
  rp_c(58)
  rp_dec(g.u64[8])
endfn

; the lines "function:" and "line:" of a report, for an address in the open table. names 0: only the line, the name is there already
fn ln_report addr:i64 names:i64 !hw
  g = static LNG
  r = ln_find(addr)
  if r == 0
    ret
  end
  if names != 0
    rp_k(AT_RP_K_FN)
    ln_say(g.u64[4], g.u64[5])
  end
  if r == 2
    rp_k(AT_RP_LINE)
    ln_say_line()
  end
endfn

; the kernel's function list, as the drive has it (shell/ksym.p), from here: 1 when it is in KSYM
fn ln_ksyms -> i64 !hw
  if ln_open(110, 0x736d79736b, 0) == 0
    ret 0
  end
  g = static LNG
  k = static KSYM
  n = g.u64[2]
  if n u> len(k)
    n = 0
  end
  for i 0 n
    k[i] = ln_u8(i)
  end
  ln_close()
  if n == 0
    ret 0
  end
  ret 1
endfn

; which build this is: its number, and where one function of it lies, for the record a stopped kernel leaves (boot/os.p panic_keep).
; A record of another build is not read with the names and lines of this one
fn ln_build -> i64 !hw
  a = fnaddr ksym_anchor
  ret (UPD_VERSION << 40) | a
endfn
