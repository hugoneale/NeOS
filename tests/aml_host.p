; The ACPI interpreter (kernel/aml.p) as a Linux program, for tests/test_aml.py. No hardware: memory, ports, the embedded
; controller and CMOS are tables in this program that remember what the AML wrote.
; stdin: "AMLH", number of tables (4 bytes), then for each its length and revision (4 bytes each) and its AML;
; then lines of commands:
;   I            tell every device it is there (_STA, _INI) and every embedded controller that it can be used (_REG), as the
;                kernel does after loading
;   F path       a field: its bit offset, its bits, and its region's space and start
;   E path       evaluate, print the result
;   A n          argument for the next E (up to 7, in order); cleared by E
;   C addr val   a byte of the embedded controller      P port val   a port      M addr val   a byte of memory (all hex)
;   Q addr val   a byte of PCI configuration: bus, device and function times 65536, plus the register
;   B            the battery as the kernel would see it: devices, then present, percent, state, rate, remaining, full, design,
;                voltage, unit, mains, minutes, lid, and how many errors it took
;   T            the trackpads and touch screens on I2C (kernel/i2cdev.p): how many, then the first nine words of each
;   N q          event q (hex) of the embedded controller (kernel/hotkey.p): 1 darker, 2 brighter, 4 something else
;   S            what the interpreter holds: names, words kept, errors so far
;   V            from now on every error is a line of its own
static IN 4194304
static OUT 65536
static OUTN 8
; made-up hardware: 4096 remembered bytes of memory and of ports each as address, value pairs; 256 of EC and CMOS
static HMEM 65536
static HIO 65536
static HN 16
static HEC 512
static HARGS 64

fn flush !os
  o = static OUT
  n = static OUTN
  k = n.u64[0]
  if k != 0
    s = slice o 0 k
    r = syscall 1 1 s
  end
  n.u64[0] = 0
endfn

fn aml_putc c !os
  o = static OUT
  n = static OUTN
  k = n.u64[0]
  o[k] = c
  k += 1
  n.u64[0] = k
  if k u>= 65000
    flush()
  end
endfn

fn say4 v !os
  for i 0 4
    aml_putc((v >> (i * 8)) & 0xff)
  end
endfn

; one remembered byte: which 0 memory, 1 ports
fn hw_byte which a wr v -> i64
  t = static HMEM
  if which == 1
    t = static HIO
  end
  hn = static HN
  n = hn.u64[which]
  for i 0 n
    if t.u64[i * 2] == a
      if wr != 0
        t.u64[i * 2 + 1] = v
      end
      ret t.u64[i * 2 + 1]
    end
  end
  if wr != 0
    if n u< 4096
      t.u64[n * 2] = a
      t.u64[n * 2 + 1] = v
      hn.u64[which] = n + 1
    end
  end
  ret 0
endfn

fn aml_hw_rd sp a w -> i64 !os
  r = 0
  if sp u<= 1
    for i 0 w
      r = r | (hw_byte(sp, a + i, 0, 0) << (i * 8))
    end
    ret r
  end
  if sp == 2
    ; a PCI device answers when the test gave it a vendor; otherwise all ones, as on a real bus
    c = (1 << 40) + a
    d = (1 << 40) + (a & ~0xffff)
    if hw_byte(0, d, 0, 0) == 0
      ret -1
    end
    for i 0 w
      r = r | (hw_byte(0, c + i, 0, 0) << (i * 8))
    end
    ret r
  end
  e = static HEC
  if sp == 3
    ret e[a & 255]
  end
  if sp == 5
    ret e[256 + (a & 255)]
  end
  aerr(7)
  ret 0
endfn

fn aml_hw_wr sp a w v !os
  if sp u<= 1
    for i 0 w
      x = hw_byte(sp, a + i, 1, (v >> (i * 8)) & 0xff)
    end
    ret
  end
  e = static HEC
  if sp == 3
    e[a & 255] = v
    ret
  end
  if sp == 5
    e[256 + (a & 255)] = v
    ret
  end
  if sp != 2
    aerr(7)
  end
endfn

fn aml_sleep_ms n !os
  hn = static HN
endfn

fn aml_stall_us n !os
  hn = static HN
endfn

; a clock that moves a millisecond every time it is read
static HCLK 8
fn aml_timer -> i64 !os
  c = static HCLK
  c.u64[0] = c.u64[0] + 10000
  ret c.u64[0]
endfn

fn rd32 b:buf p -> i64
  ret b[p] | (b[p + 1] << 8) | (b[p + 2] << 16) | (b[p + 3] << 24)
endfn

; a hex number at p; the place after it is left in HARGS word 7
fn hexnum b:buf p0 n -> i64
  p = p0
  while p u< n
    if b[p] != 32 break
    p += 1
  end
  r = 0
  while p u< n
    d = hexval(b[p])
    if d < 0 break
    r = r * 16 + d
    p += 1
  end
  a = static HARGS
  a.u64[7] = p
  ret r
endfn

fn say_err !os
  aml_putc(33)
  aml_put_dec(ax(X_ERR))
  aml_putc(64)
  aml_put_hex(ax(X_ERRPC))
  aml_putc(58)
  aml_put_hex(cb(ax(X_ERRPC)))
  aml_putc(32)
  aml_put_hex(cb(ax(X_ERRPC) + 1))
endfn

; every error as a line: what was being evaluated, the error, where, and the 16 bytes there
static HVERB 8
fn aml_said_err !os
  v = static HVERB
  if v.u64[0] == 0
    ret
  end
  aml_putc(35)
  aml_putc(32)
  aml_put_path(ax(X_BLKEND))
  aml_putc(32)
  say_err()
  aml_putc(32)
  aml_putc(91)
  for i 0 16
    c = cb(ax(X_ERRPC) + i)
    if c u< 32
      c = 46
    end
    if c u> 126
      c = 46
    end
    aml_putc(c)
  end
  aml_putc(93)
  aml_putc(10)
  axs(X_ERR, ax(X_LASTERR))
endfn

fn main -> i64 !os
  b = static IN
  n = 0
  loop
    room = 4194304 - n
    s = slice b n room
    r = syscall 0 0 s
    if r <= 0 break
    n += r
  end
  aml_reset()
  if b[3] == 86
    hv0 = static HVERB
    hv0.u64[0] = 1
  end
  nt = rd32(b, 4)
  p = 8
  at = 0
  c = static AMC
  for k 0 nt
    l = rd32(b, p)
    rev = rd32(b, p + 4)
    p += 8
    for i 0 l
      c[at + i] = b[p + i]
    end
    e = aml_load(at, l, rev)
    if e != 0
      aml_putc(76)
      aml_put_dec(k)
      aml_putc(32)
      say_err()
      aml_putc(10)
    end
    at += l
    p += l
  end
  ar = static HARGS
  na = 0
  while p u< n
    ; one line
    q = p
    while q u< n
      if b[q] == 10 break
      q += 1
    end
    op = b[p]
    if op == 73
      acpi_bringup()
    end
    if op == 70
      fl = q - p - 2
      fs = p + 2
      fa = slice b fs fl
      fn0 = aml_lookup(fa, fl)
      fh = 0
      if fn0 != 0
        fh = nobj(fn0, T_FIELD)
      end
      for i 0 fl
        aml_putc(fa[i])
      end
      aml_putc(32)
      if fh == 0
        aml_putc(78)
        aml_putc(79)
      else
        aml_put_dec(o(fh, 4))
        aml_putc(32)
        aml_put_dec(o(fh, 5))
        aml_putc(32)
        rn = o(fh, 2)
        if o(fh, 1) == 0
          if rn != 0
            rh = nobj(rn, T_REGION)
            if rh != 0
              aml_put_dec(o(rh, 1))
              aml_putc(32)
              aml_put_hex(o(rh, 2))
            end
          end
        end
      end
      aml_putc(10)
    end
    if op == 66
      nb = bat_scan()
      pr = bat_poll()
      aml_putc(66)
      aml_putc(32)
      aml_put_dec(nb)
      for i 0 12
        aml_putc(32)
        x = bat_get(i)
        if x < 0
          aml_putc(45)
          x = 0 - x
        end
        aml_put_dec(x)
      end
      aml_putc(32)
      aml_put_dec(bat_get(BV_ERRS))
      aml_putc(10)
    end
    if op == 86
      hv = static HVERB
      hv.u64[0] = 1
    end
    if op == 83
      aml_putc(83)
      aml_putc(32)
      aml_put_dec(ax(X_NN))
      aml_putc(32)
      aml_put_dec(ax(X_PP))
      aml_putc(32)
      aml_put_dec(ax(X_ERRS))
      aml_putc(10)
    end
    if op == 84
      ni = ih_scan()
      aml_putc(84)
      aml_putc(32)
      aml_put_dec(ni)
      for i 0 ni
        aml_putc(32)
        aml_putc(124)
        for k 0 9
          aml_putc(32)
          aml_put_hex(ih_get(i, k))
        end
      end
      aml_putc(10)
    end
    if op == 65
      ar.u64[na] = hexnum(b, p + 1, q)
      na += 1
    end
    if op == 67
      a = hexnum(b, p + 1, q)
      v = hexnum(b, ar.u64[7], q)
      aml_hw_wr(3, a, 1, v)
    end
    if op == 80
      a = hexnum(b, p + 1, q)
      v = hexnum(b, ar.u64[7], q)
      aml_hw_wr(1, a, 1, v)
    end
    if op == 78
      ; N q: event q of the embedded controller
      q0 = hexnum(b, p + 1, q)
      ec = aml_find(0, 0x090cd041, 0x39304330504e50)
      aml_putc(78)
      aml_putc(32)
      aml_put_dec(hk_query(ec, q0))
      aml_putc(10)
    end
    if op == 81
      a = hexnum(b, p + 1, q)
      v = hexnum(b, ar.u64[7], q)
      x = hw_byte(0, (1 << 40) + a, 1, v)
    end
    if op == 77
      a = hexnum(b, p + 1, q)
      v = hexnum(b, ar.u64[7], q)
      aml_hw_wr(0, a, 1, v)
    end
    if op == 69
      pl = q - p - 2
      ps = p + 2
      pa = slice b ps pl
      nd0 = aml_lookup(pa, pl)
      for i 0 pl
        aml_putc(pa[i])
      end
      aml_putc(32)
      if nd0 == 0
        aml_putc(78)
        aml_putc(79)
      else
        aml_begin()
        for i 0 na
          aml_arg(i, ar.u64[i])
        end
        h = aml_eval(nd0)
        if ax(X_ERR) != 0
          say_err()
        else
          aml_dump(h, 0)
        end
      end
      aml_putc(10)
      na = 0
    end
    p = q + 1
  end
  flush()
  ret 0
endfn
