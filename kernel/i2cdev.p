; Trackpads and touch screens on an I2C bus, as the PC's ACPI tables name them ("HID over I2C", ids PNP0C50 and ACPI0C50). No I2C
; here: the power thread (kernel/acpi.p) calls ih_scan once the tables are loaded, and what it finds is where each device is: the
; registers of the bus controller it hangs on, its address on that bus, and the register its description starts at. The driver is a
; service of its own (svc/touch.p), which is given those registers and nothing else (kernel/udev.p). tests/aml_host.p runs this same
; file on the tables of real laptops. Compact P-Type, lowered by `p op` in the build.
; What is found is kept in the rows of kernel/i2crow.p.

; bytes of buffer h from i on as a number of n bytes
fn ih_num h i n -> i64
  r = 0
  for k 0 n
    r = r | (ob(h, i + k) << (k * 8))
  end
  ret r
endfn

; what child `name` of node p gives, run on its own; 0 when there is none
fn ih_eval p name -> i64 !hw
  c = ns_child(p, name)
  if c == 0
    ret 0
  end
  aml_begin()
  r = aml_eval(c)
  ret r
endfn

; the controller named in buffer h from byte i on, a path that ends with a zero or at byte e; its node, or 0
fn ih_path h i e -> i64
  n = 0
  m = static AMO
  at = (h + 3) * 8 + i
  while i + n u< e
    if ob(h, i + n) == 0 break
    n += 1
  end
  if n == 0
    ret 0
  end
  s = slice m at n
  ret aml_lookup(s, n)
endfn

; the bus connection in the resources of device d: its address, speed and controller into row r. 1 when there is one
fn ih_bus d r -> i64 !hw
  h = ih_eval(d, 0x5352435f)
  if oty(h) != T_BUF
    ret 0
  end
  ln = o(h, 1)
  i = 0
  while i + 1 u< ln
    tag = ob(h, i)
    if (tag & 0x80) == 0
      if (tag & 0x78) == 0x78
        ret 0
      end
      i += 1 + (tag & 7)
    else
      if i + 3 u> ln
        ret 0
      end
      n = ih_num(h, i + 1, 2)
      e = i + 3 + n
      if e u> ln
        ret 0
      end
      if tag == 0x8e
        if n u>= 15
          if ob(h, i + 5) == 1
            td = ih_num(h, i + 10, 2)
            c = ih_path(h, i + 12 + td, e)
            ; an address of ten bits is not something these devices have
            if (ob(h, i + 7) & 1) == 0
              if c != 0
                ih_set(r, IH_SPEED, ih_num(h, i + 12, 4))
                ih_set(r, IH_ADDR, ih_num(h, i + 16, 2) & 0x7f)
                ih_set(r, IH_CTRL, c)
                ret 1
              end
            end
          end
        end
      end
      i = e
    end
  end
  ret 0
endfn

; the register the device's description starts at: its _DSM, asked with the id HID over I2C has for this question; -1 when it does not say
fn ih_reg d -> i64 !hw
  c = ns_child(d, 0x4d53445f)
  if c == 0
    ret -1
  end
  aml_begin()
  u = mk_bytes(T_BUF, 16, 0)
  m = static AMO
  ; 3cdff6f7-4267-4555-ad05-b30a3d8938de
  m.u64[u + 3] = 0x455542673cdff6f7
  m.u64[u + 4] = 0xde38893d0ab305ad
  a = static AARG
  a.u64[0] = u
  aml_arg(1, 1)
  aml_arg(2, 1)
  p = oal(0, 2)
  os(p, 0, T_PKG)
  a.u64[3] = p
  h = aml_eval(c)
  if oty(h) != T_INT
    ret -1
  end
  v = o(h, 1)
  if v u> 0xffff
    ret -1
  end
  ret v
endfn

; a PCI device out of its sleep, and its registers switched on. b0: where its configuration is
fn ih_awake b0 !hw
  p = 0
  if (aml_hw_rd(2, b0 | 6, 2) & 16) != 0
    p = aml_hw_rd(2, b0 | 0x34, 1) & 0xfc
  end
  for i 0 32
    if p == 0 break
    if (aml_hw_rd(2, b0 | p, 1) & 255) == 1
      v = aml_hw_rd(2, b0 | (p + 4), 2) & 0xffff
      if (v & 3) != 0
        aml_hw_wr(2, b0 | (p + 4), 2, v & 0xfffc)
        aml_sleep_ms(10)
      end
      break
    end
    p = aml_hw_rd(2, b0 | (p + 1), 1) & 0xfc
  end
  c = aml_hw_rd(2, b0 | 4, 2) & 0xffff
  if (c & 2) == 0
    aml_hw_wr(2, b0 | 4, 2, c | 2)
  end
endfn

; the controller's registers and its clock counts into row r; 1 when this is a controller the driver knows
fn ih_controller c r -> i64 !hw
  ; switched on first: its registers read as ones while it sleeps
  ih_power(c)
  ih_set(r, IH_BASE, 0)
  if ih_known(c) != 0
    h = ih_eval(c, 0x5352435f)
    if oty(h) != T_BUF
      ret 0
    end
    ln = o(h, 1)
    i = 0
    while i + 1 u< ln
      tag = ob(h, i)
      if (tag & 0x80) == 0
        if (tag & 0x78) == 0x78 break
        i += 1 + (tag & 7)
      else
        if i + 3 u> ln break
        n = ih_num(h, i + 1, 2)
        if i + 3 + n u> ln break
        if tag == 0x86
          if n u>= 9
            ih_set(r, IH_BASE, ih_num(h, i + 4, 4))
            ih_set(r, IH_SIZE, ih_num(h, i + 8, 4))
            ih_set(r, IH_KIND, 1)
            break
          end
        end
        i += 3 + n
      end
    end
  else
    ; Intel's are PCI devices: the tables only say where on the bus
    if ns_child(c, 0x5244415f) == 0
      ret 0
    end
    aml_begin()
    b = pci_dev(c)
    b0 = b << 16
    id = aml_hw_rd(2, b0, 4) & 0xffffffff
    cl = aml_hw_rd(2, b0 | 8, 4) & 0xffffffff
    if (id & 0xffff) != 0x8086
      ret 0
    end
    ; class 0c80: a serial bus of another kind, which is how Intel's I2C controllers say it. Older ones say 1180
    if (cl >> 16) != 0x0c80
      if (cl >> 16) != 0x1180
        ret 0
      end
    end
    lo = aml_hw_rd(2, b0 | 0x10, 4) & 0xffffffff
    if (lo & 1) != 0
      ret 0
    end
    base = lo & 0xfffffff0
    ih_awake(b0)
    if (lo & 6) == 4
      hi = aml_hw_rd(2, b0 | 0x14, 4) & 0xffffffff
      base = base | (hi << 32)
    end
    ih_set(r, IH_BASE, base)
    ih_set(r, IH_SIZE, 4096)
    ih_set(r, IH_KIND, 2)
    ih_set(r, IH_BDF, b)
  end
  if ih_get(r, IH_BASE) == 0
    ret 0
  end
  if (ih_get(r, IH_BASE) & 0xfff) != 0
    ret 0
  end
  if ih_get(r, IH_SIZE) u< 256
    ret 0
  end
  ; the counts for 400 kHz (FMCN) or 100 kHz (SSCN), when the maker gives them
  name = 0x4e434d46
  if ih_get(r, IH_SPEED) u< 400000
    name = 0x4e435353
  end
  h = ih_eval(c, name)
  if oty(h) == T_PKG
    if o(h, 1) u>= 3
      for k 0 3
        v = o(h, 2 + k)
        if oty(v) == T_INT
          ih_set(r, IH_HCNT + k, o(v, 1) & 0xffff)
        end
      end
    end
  end
  ret 1
endfn

; 1 when the controller's id is one whose registers are named in the tables: AMD's AMDI0010, AMDI0510, AMDI0019 and AMD0010, Intel's
; INT33C2, INT33C3, INT3432, INT3433, 80860F41 and 808622C1
fn ih_known c -> i64 !hw
  h = ih_eval(c, 0x4449485f)
  t = oty(h)
  if t == T_INT
    ; the same ids as compressed numbers
    for k 0 2
      e = 0xc233d425
      if k == 1
        e = 0xc333d425
      end
      if o(h, 1) == e
        ret 1
      end
    end
    ret 0
  end
  if t != T_STR
    ret 0
  end
  if o(h, 1) u< 7
    ret 0
  end
  n = o(h, 1)
  if n u> 8
    n = 8
  end
  v = ih_num(h, 0, n)
  if v == 0x3031303049444d41
    ret 1
  end
  if v == 0x3031353049444d41
    ret 1
  end
  if v == 0x3931303049444d41
    ret 1
  end
  if v == 0x30313030444d41
    ret 1
  end
  if v == 0x32433333544e49
    ret 1
  end
  if v == 0x33433333544e49
    ret 1
  end
  if v == 0x32333433544e49
    ret 1
  end
  if v == 0x33333433544e49
    ret 1
  end
  if v == 0x3134463036383038
    ret 1
  end
  if v == 0x3143323236383038
    ret 1
  end
  ret 0
endfn

; switch device d on: the power it says it needs, then the device itself
fn ih_power d !hw
  p = ns_child(d, 0x3052505f)
  if p != 0
    aml_begin()
    h = aml_eval(p)
    if oty(h) == T_PKG
      n = o(h, 1)
      if n u> 4
        n = 4
      end
      ; their places first: the next run takes the memory this answer is in
      t = static IHD
      for i 0 n
        e = o(h, 2 + i)
        t.u64[96 + i] = 0
        if oty(e) == T_REF
          if o(e, 1) == R_NODE
            t.u64[96 + i] = o(e, 2)
          end
        end
      end
      for i 0 n
        if t.u64[96 + i] != 0
          x = ih_eval(t.u64[96 + i], 0x5f4e4f5f)
        end
      end
    end
  end
  x = ih_eval(d, 0x3053505f)
endfn

; look through the tables; how many there are. A device counts when it says it is there, when its bus, address and register are known
; and when the bus is one the driver can work
fn ih_scan -> i64 !hw
  d = static IHD
  for i 0 128
    d.u64[i] = 0
  end
  n = 0
  for w 0 2
    at = 0
    loop
      if n u>= IH_MAX break
      if w == 0
        at = aml_find(at, 0x500cd041, 0x30354330504e50)
      else
        at = aml_find(at, 0, 0x3035433049504341)
      end
      if at == 0 break
      for k 0 16
        ih_set(n, k, 0)
      end
      sta = aml_int(at, 0x4154535f, 15)
      if (sta & 1) != 0
        if ih_bus(at, n) != 0
          ; switched on before it is asked anything
          ih_power(at)
          rg = ih_reg(at)
          if rg >= 0
            ih_set(n, IH_REG, rg)
            ih_set(n, IH_NODE, at)
            if ih_controller(ih_get(n, IH_CTRL), n) != 0
              n += 1
            end
          end
        end
      end
    end
  end
  d.u64[0] = n
  ret n
endfn
