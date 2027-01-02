; AML: the byte code in a PC's ACPI tables (DSDT and SSDTs), read and run. A laptop's battery, its lid, its sleep states and
; much else are only described there, as methods that reach the hardware through "fields" of "operation regions".
; This file is the language alone and touches no hardware itself. What it needs from the machine it asks of five functions that
; the kernel (kernel/acpi.p) and the Linux test bench (tests/aml_host.p) each define:
;   aml_hw_rd space addr width -> value    aml_hw_wr space addr width value     space: 0 memory, 1 ports, 2 PCI configuration
;   aml_sleep_ms n    aml_stall_us n    aml_timer -> 100 ns units               (addr = bus/dev/fn << 16 | offset), 3 embedded
;                                                                               controller, 5 CMOS
; Written in compact P-Type (lowered by `p op`), one interpreter, one caller at a time (the kernel's power thread).
;
; Memory. Three areas in AMO, counted in 8-byte words, and an object is the number of its first word:
;   kept     what the tables define and methods store into named objects: lives as long as the system
;   method   what a running method owns (its locals, its own named objects): given back when the method ends
;   scratch  what one statement works with: given back when the statement ends
; Objects: word 0 is the type. Integer: 1 value. String and Buffer: 1 length, 2 room, bytes from word 3. Package: 1 count, then
; an object each. Field: 1 kind (0 region, 1 index, 2 bank), 2 region node or index field node, 3 data or bank field node,
; 4 bit offset, 5 bits, 6 flags, 7 bank value, 8 and 9 the region's name and scope while it is not found yet. Region: 1 space,
; 2 start, 3 length, 4 its node. Buffer field: 1 buffer, 2 bit offset, 3 bits, 4 made by CreateField. Reference: 1 kind, 2 and 3 what to.
const T_INT 1
const T_STR 2
const T_BUF 3
const T_PKG 4
const T_FIELD 5
const T_REGION 8
const T_BFIELD 10
const T_REF 11
const R_LOCAL 1
const R_PKG 2
const R_BYTE 3
const R_NODE 4
; the name space: 8 words a node
const N_NAME 0
const N_PAR 1
const N_CHILD 2
const N_NEXT 3
const N_TY 4
const N_VAL 5
const N_AUX 6
const N_TMP 7
const NT_SCOPE 1
const NT_DEVICE 2
const NT_PROC 3
const NT_TZ 4
const NT_PWR 5
const NT_METHOD 6
const NT_OBJ 7
const NT_MUTEX 8
const NT_EVENT 9
const NT_ALIAS 10
const NT_NATIVE 11
const AML_NODES 32768
; the state
const X_PC 0
const X_ERR 1
const X_FR 2
const X_SP 3
const X_PP 4
const X_FP 5
const X_NN 6
const X_DEPTH 7
const X_CLEN 8
const X_SCOPE 9
const X_RET 10
const X_ERRPC 11
const X_STEPS 12
const X_MASK 13
const X_PERMN 14
const X_MNODE 15
const X_SLEPT 16
const X_F0 17
const X_F1 18
const X_F2 19
const X_F3 20
const X_F4 21
const X_EVALS 22
const X_ERRS 23
const X_LASTERR 24
const X_LASTPC 25
const X_BLKEND 26
; the areas of AMO in words
const O_KEPT0 16
const O_KEPT1 524288
const O_METH1 655360
const O_END 917504
const AML_CODE 2097152
static AMX 512
static AMC 2097152
static AMO 7340032
static ANS 2097152
static AMF 8192
; arguments for a call from outside
static AARG 64

fn ax i -> i64
  s = static AMX
  ret s.u64[i]
endfn

fn axs i v
  s = static AMX
  s.u64[i] = v
endfn

; what went wrong: 1 an operation this interpreter does not know, 2 a name that is not there, 3 out of room, 4 nested too
; deep, 5 ran too long, 6 a value of the wrong kind, 7 a kind of region it cannot reach, 8 the code ends too early, 9 too many
; names, 10 too many calls inside each other, 11 an index outside its object, 12 division by zero, 13 the tables say Fatal
fn aerr c
  if ax(X_ERR) == 0
    axs(X_ERR, c)
    axs(X_ERRPC, ax(X_PC))
  end
endfn

fn u_min a b -> i64
  if a u< b
    ret a
  end
  ret b
endfn

fn u_max a b -> i64
  if a u> b
    ret a
  end
  ret b
endfn

fn cb p -> i64
  if p u>= ax(X_CLEN)
    aerr(8)
    ret 0
  end
  c = static AMC
  ret c[p]
endfn

; n bytes at the place being read, lowest first
fn rdn n -> i64
  p = ax(X_PC)
  r = 0
  for i 0 n
    r = r | (cb(p + i) << (i * 8))
  end
  axs(X_PC, p + n)
  ret r
endfn

; ---------------------------------------------------------------- objects
fn o h i -> i64
  m = static AMO
  ret m.u64[h + i]
endfn

fn os h i v
  m = static AMO
  m.u64[h + i] = v
endfn

fn ob h i -> i64
  m = static AMO
  ret m[(h + 3) * 8 + i]
endfn

fn obs h i v
  m = static AMO
  m[(h + 3) * 8 + i] = v
endfn

; the area an object is in: 2 kept, 1 method, 0 scratch
fn orgn h -> i64
  if h u< O_KEPT1
    ret 2
  end
  if h u< O_METH1
    ret 1
  end
  ret 0
endfn

; n zeroed words in area rg
fn oal rg n -> i64
  k = X_SP
  lim = O_END
  if rg == 1
    k = X_FP
    lim = O_METH1
  end
  if rg == 2
    k = X_PP
    lim = O_KEPT1
  end
  h = ax(k)
  if n u> lim - h
    aerr(3)
    h = ax(X_SP)
    if n u> O_END - h
      ; nothing fits any more: hand out the last words of the scratch area, the error stops the run
      ret O_END - 16
    end
    ret h
  end
  axs(k, h + n)
  m = static AMO
  for i 0 n
    m.u64[h + i] = 0
  end
  ret h
endfn

fn oty h -> i64
  if h == 0
    ret 0
  end
  ret o(h, 0)
endfn

fn mk_int v -> i64
  h = oal(0, 2)
  os(h, 0, T_INT)
  os(h, 1, v & ax(X_MASK))
  ret h
endfn

; a string or a buffer of n bytes in area rg
fn mk_bytes ty n rg -> i64
  if n u> 1048576
    aerr(3)
    n = 0
  end
  h = oal(rg, 3 + (n + 7) / 8)
  os(h, 0, ty)
  os(h, 1, n)
  os(h, 2, n)
  ret h
endfn

fn mk_ref k a b -> i64
  h = oal(0, 4)
  os(h, 0, T_REF)
  os(h, 1, k)
  os(h, 2, a)
  os(h, 3, b)
  ret h
endfn

; how many words an object takes, without what a package points at
fn osize h -> i64
  t = oty(h)
  r = 2
  if t == T_STR
    r = 3 + (o(h, 2) + 7) / 8
  end
  if t == T_BUF
    r = 3 + (o(h, 2) + 7) / 8
  end
  if t == T_PKG
    r = 2 + o(h, 1)
  end
  if t == T_FIELD
    r = 10
  end
  if t == T_REGION
    r = 5
  end
  if t == T_BFIELD
    r = 5
  end
  if t == T_REF
    r = 4
  end
  ret r
endfn

; a copy of the object in area rg, with everything a package holds
fn ocopy h rg -> i64
  if h == 0
    ret 0
  end
  if ax(X_ERR) != 0
    ret h
  end
  n = osize(h)
  t = o(h, 0)
  r = oal(rg, n)
  if t == T_PKG
    os(r, 0, T_PKG)
    c = o(h, 1)
    os(r, 1, c)
    for i 0 c
      e = ocopy(o(h, 2 + i), rg)
      os(r, 2 + i, e)
    end
    ret r
  end
  for i 0 n
    os(r, i, o(h, i))
  end
  ret r
endfn

; what the firmware told of (its Notify): word 0 how many, then the last eight as a node and a value. Who runs a method that may tell
; something empties it first
static AMNOTE 136

fn amn_clear
  t = static AMNOTE
  t.u64[0] = 0
endfn

fn amn_count -> i64
  t = static AMNOTE
  ret t.u64[0]
endfn

fn amn_get i k -> i64
  t = static AMNOTE
  ret t.u64[1 + (i & 7) * 2 + k]
endfn

fn amn_add n v
  t = static AMNOTE
  c = t.u64[0]
  t.u64[1 + (c & 7) * 2] = n
  t.u64[2 + (c & 7) * 2] = v
  t.u64[0] = c + 1
endfn

; ---------------------------------------------------------------- the name space
fn nd n i -> i64
  s = static ANS
  ret s.u64[n * 8 + i]
endfn

fn nds n i v
  s = static ANS
  s.u64[n * 8 + i] = v
endfn

fn ns_child p name -> i64
  c = nd(p, N_CHILD)
  while c != 0
    if nd(c, N_NAME) == name
      ret c
    end
    c = nd(c, N_NEXT)
  end
  ret 0
endfn

; the node an alias stands for
fn ns_real n -> i64
  r = n
  for i 0 8
    if nd(r, N_TY) != NT_ALIAS
      break
    end
    r = nd(r, N_VAL)
  end
  ret r
endfn

; a new node under p. A name a running method makes for itself goes away with the method
fn ns_new p name ty -> i64
  n = ax(X_NN)
  if n u>= AML_NODES
    aerr(9)
    ret 0
  end
  axs(X_NN, n + 1)
  tmp = 0
  if ax(X_FR) != 0
    if p == ax(X_MNODE)
      tmp = 1
    end
    if nd(p, N_TMP) != 0
      tmp = 1
    end
    if tmp == 0
      axs(X_PERMN, ax(X_PERMN) + 1)
    end
  end
  nds(n, N_NAME, name)
  nds(n, N_PAR, p)
  nds(n, N_CHILD, 0)
  nds(n, N_NEXT, nd(p, N_CHILD))
  nds(n, N_TY, ty)
  nds(n, N_VAL, 0)
  nds(n, N_AUX, 0)
  nds(n, N_TMP, tmp)
  nds(p, N_CHILD, n)
  ret n
endfn

; 1 when a name can start with this byte
fn nm_lead b -> i64
  r = 0
  if b u>= 0x41
    if b u<= 0x5a
      r = 1
    end
  end
  if b == 0x5f
    r = 1
  end
  if b == 0x5c
    r = 1
  end
  if b == 0x5e
    r = 1
  end
  if b == 0x2e
    r = 1
  end
  if b == 0x2f
    r = 1
  end
  ret r
endfn

; The name written at the place being read, and that place moved past it. make 0: the node it names, 0 when there is none.
; make 1: the node, made when it is not there yet (the last part of the name; what leads to it must exist).
fn ns_path make -> i64
  pc = ax(X_PC)
  sc = ax(X_SCOPE)
  b = cb(pc)
  fixed = 0
  if b == 0x5c
    sc = 1
    fixed = 1
    pc += 1
    b = cb(pc)
  end
  while b == 0x5e
    p = nd(sc, N_PAR)
    if p != 0
      sc = p
    end
    fixed = 1
    pc += 1
    b = cb(pc)
  end
  cnt = 1
  if b == 0
    cnt = 0
    pc += 1
  end
  if b == 0x2e
    cnt = 2
    pc += 1
  end
  if b == 0x2f
    cnt = cb(pc + 1)
    pc += 2
  end
  axs(X_PC, pc + cnt * 4)
  if cnt == 0
    ret sc
  end
  if pc + cnt * 4 u> ax(X_CLEN)
    aerr(8)
    ret 0
  end
  c = static AMC
  first = c[pc] | (c[pc + 1] << 8) | (c[pc + 2] << 16) | (c[pc + 3] << 24)
  n = 0
  lead = cnt
  if make != 0
    lead = cnt - 1
  end
  cur = sc
  if lead != 0
    ; the first part: here, or when the name is not tied to a place, in the scopes around this one
    s = sc
    loop
      n = ns_child(s, first)
      if n != 0 break
      if fixed != 0 break
      s = nd(s, N_PAR)
      if s == 0 break
    end
    if n == 0
      ret 0
    end
    cur = ns_real(n)
    for i 1 lead
      q = pc + i * 4
      name = c[q] | (c[q + 1] << 8) | (c[q + 2] << 16) | (c[q + 3] << 24)
      n = ns_child(cur, name)
      if n == 0
        ret 0
      end
      cur = ns_real(n)
    end
  end
  if make == 0
    ret cur
  end
  q = pc + (cnt - 1) * 4
  name = c[q] | (c[q + 1] << 8) | (c[q + 2] << 16) | (c[q + 3] << 24)
  n = ns_child(cur, name)
  if n == 0
    n = ns_new(cur, name, 0)
  end
  ret n
endfn

; a package length: how many bytes, and the place moved past the length itself
fn pkgl_raw -> i64
  pc = ax(X_PC)
  b0 = cb(pc)
  n = b0 >> 6
  l = b0 & 0x3f
  if n != 0
    l = b0 & 0x0f
    for i 0 n
      l = l | (cb(pc + 1 + i) << (4 + 8 * i))
    end
  end
  axs(X_PC, pc + 1 + n)
  ret l
endfn

; where the package that starts here ends
fn pkgl -> i64
  pc = ax(X_PC)
  l = pkgl_raw()
  e = pc + l
  if e u> ax(X_CLEN)
    aerr(8)
    e = ax(X_CLEN)
  end
  if e u< ax(X_PC)
    aerr(8)
    e = ax(X_PC)
  end
  ret e
endfn

; ---------------------------------------------------------------- a method's own values
; 32 words a call: 0 to 7 Local0 to Local7, 8 to 14 Arg0 to Arg6, 15 where to go on, 16 the scope, 17 nodes, 18 the method
; area, 19 nodes made elsewhere, 20 the method running before, 21 its first child
fn fl i -> i64
  f = static AMF
  ret f.u64[ax(X_FR) * 32 + i]
endfn

fn frg fr i -> i64
  f = static AMF
  ret f.u64[fr * 32 + i]
endfn

fn frs fr i v
  f = static AMF
  f.u64[fr * 32 + i] = v
endfn

; something was put into the method area for an owner older than the calls after `after`: they must not give it back
fn fr_keep after
  cur = ax(X_FR)
  top = ax(X_FP)
  f = after + 1
  while f <= cur
    frs(f, 18, top)
    f += 1
  end
endfn

; ---------------------------------------------------------------- bits in buffers
fn mask_n n -> i64
  if n u>= 64
    ret -1
  end
  ret (1 << n) - 1
endfn

; n bits (at most 64) from bit `at` of the bytes of h
fn bb_get h at n -> i64
  r = 0
  got = 0
  a = at
  ln = o(h, 1)
  while got u< n
    i = a >> 3
    sh = a & 7
    take = 8 - sh
    if take u> n - got
      take = n - got
    end
    v = 0
    if i u< ln
      v = ob(h, i)
    end
    v = (v >> sh) & mask_n(take)
    r = r | (v << got)
    got += take
    a += take
  end
  ret r
endfn

fn bb_put h at n v
  got = 0
  a = at
  ln = o(h, 1)
  while got u< n
    i = a >> 3
    sh = a & 7
    take = 8 - sh
    if take u> n - got
      take = n - got
    end
    if i u< ln
      m = mask_n(take) << sh
      old = ob(h, i)
      part = ((v >> got) << sh) & m
      obs(h, i, (old & (m ^ 0xff)) | part)
    end
    got += take
    a += take
  end
endfn

; ---------------------------------------------------------------- regions and fields
; the object of the field or region a node holds, 0 when it holds something else
fn nobj n want -> i64
  r = ns_real(n)
  if nd(r, N_TY) != NT_OBJ
    ret 0
  end
  h = nd(r, N_VAL)
  if oty(h) != want
    ret 0
  end
  ret h
endfn

; what a child of node n named name gives: a method is run without arguments. 0 when there is none
fn ns_eval_child n name -> i64 !hw
  c = ns_child(n, name)
  if c == 0
    ret 0
  end
  c = ns_real(c)
  t = nd(c, N_TY)
  if t == NT_METHOD
    st = oal(0, 8)
    r = m_run(c, st)
    ret r
  end
  if t != NT_OBJ
    ret 0
  end
  h = nd(c, N_VAL)
  if oty(h) == T_FIELD
    h = fld_read(h)
  end
  if oty(h) == T_BFIELD
    h = bf_read(h)
  end
  ret h
endfn

; the bus that what sits under node p is on
fn pci_bus p -> i64 !hw
  d = p
  loop
    if d u<= 1
      ret 0
    end
    if ns_child(d, 0x4e42425f) != 0
      ; _BBN
      h = ns_eval_child(d, 0x4e42425f)
      ret to_int(h) & 0xff
    end
    if ns_child(d, 0x4449485f) != 0
      ; _HID: a root bridge, or something that is no bridge at all
      ret 0
    end
    if ns_child(d, 0x5244415f) != 0 break
    d = nd(d, N_PAR)
  end
  ; a bridge: the bus behind it is in its configuration space
  b = pci_dev(d)
  r = aml_hw_rd(2, (b << 16) | 0x19, 1)
  ret r & 0xff
endfn

; bus/device/function of device node d, from its _ADR
fn pci_dev d -> i64 !hw
  h = ns_eval_child(d, 0x5244415f)
  adr = to_int(h)
  bus = pci_bus(nd(d, N_PAR))
  ret (bus << 8) | (((adr >> 16) & 0x1f) << 3) | (adr & 7)
endfn

; bus/device/function a PCI configuration region under node n talks to
fn pci_of n -> i64 !hw
  d = nd(n, N_PAR)
  loop
    if d u<= 1
      ret 0
    end
    if ns_child(d, 0x5244415f) != 0 break
    d = nd(d, N_PAR)
  end
  r = pci_dev(d)
  ret r
endfn

; bytes one access of field h takes
fn f_aw h -> i64
  a = o(h, 6) & 15
  r = 1
  if a == 2
    r = 2
  end
  if a == 3
    r = 4
  end
  if a == 4
    r = 8
  end
  ret r
endfn

; access number u of field h: read it (wr 0) or write v to it
fn f_unit h u wr v -> i64 !hw
  if ax(X_ERR) != 0
    ret 0
  end
  kind = o(h, 1)
  aw = f_aw(h)
  if kind == 1
    ih = nobj(o(h, 2), T_FIELD)
    dh = nobj(o(h, 3), T_FIELD)
    if ih == 0
      aerr(6)
      ret 0
    end
    if dh == 0
      aerr(6)
      ret 0
    end
    f_put(ih, 0, o(ih, 5), u * aw)
    bits = o(dh, 5)
    if bits u> 64
      bits = 64
    end
    if wr != 0
      f_put(dh, 0, bits, v)
      ret 0
    end
    r = f_get(dh, 0, bits)
    ret r
  end
  rn = o(h, 2)
  if rn == 0
    ; the region was defined after the field: look for it now
    spc = ax(X_PC)
    ssc = ax(X_SCOPE)
    axs(X_PC, o(h, 8))
    axs(X_SCOPE, o(h, 9))
    rn = ns_path(0)
    axs(X_PC, spc)
    axs(X_SCOPE, ssc)
    if rn == 0
      aerr(2)
      ret 0
    end
    os(h, 2, rn)
  end
  rh = nobj(rn, T_REGION)
  if rh == 0
    aerr(6)
    ret 0
  end
  if kind == 2
    bh = nobj(o(h, 3), T_FIELD)
    if bh == 0
      aerr(6)
      ret 0
    end
    f_put(bh, 0, o(bh, 5), o(h, 7))
  end
  sp = o(rh, 1)
  a = o(rh, 2) + u * aw
  if sp == 2
    a = (pci_of(o(rh, 4)) << 16) | (a & 0xffff)
  end
  if wr != 0
    aml_hw_wr(sp, a, aw, v)
    ret 0
  end
  r = aml_hw_rd(sp, a, aw)
  ret r & mask_n(aw * 8)
endfn

; n bits (at most 64) of field h from its bit off on
fn f_get h off n -> i64 !hw
  us = f_aw(h) * 8
  a = o(h, 4) + off
  r = 0
  got = 0
  while got u< n
    if ax(X_ERR) != 0 break
    u = udiv(a, us)
    sh = urem(a, us)
    take = us - sh
    if take u> n - got
      take = n - got
    end
    v = f_unit(h, u, 0, 0)
    v = (v >> sh) & mask_n(take)
    r = r | (v << got)
    got += take
    a += take
  end
  ret r
endfn

fn f_put h off n v !hw
  us = f_aw(h) * 8
  a = o(h, 4) + off
  rule = (o(h, 6) >> 5) & 3
  got = 0
  while got u< n
    if ax(X_ERR) != 0 break
    u = udiv(a, us)
    sh = urem(a, us)
    take = us - sh
    if take u> n - got
      take = n - got
    end
    part = (v >> got) & mask_n(take)
    if take == us
      x = f_unit(h, u, 1, part)
    else
      old = 0
      if rule == 0
        old = f_unit(h, u, 0, 0)
      end
      if rule == 1
        old = mask_n(us)
      end
      m = mask_n(take) << sh
      old = (old & (m ^ -1)) | (part << sh)
      x = f_unit(h, u, 1, old)
    end
    got += take
    a += take
  end
endfn

; what a field holds: a number when it fits in one, else a buffer
fn fld_read h -> i64 !hw
  l = o(h, 5)
  if l u<= 64
    v = f_get(h, 0, l)
    r = mk_int(v)
    ret r
  end
  nb = (l + 7) / 8
  b = mk_bytes(T_BUF, nb, 0)
  for i 0 nb
    take = l - i * 8
    if take u> 8
      take = 8
    end
    v = f_get(h, i * 8, take)
    obs(b, i, v)
  end
  ret b
endfn

fn fld_write h v !hw
  l = o(h, 5)
  if l u<= 64
    f_put(h, 0, l, to_int(v))
    ret
  end
  b = to_buf(v)
  nb = (l + 7) / 8
  ln = o(b, 1)
  for i 0 nb
    take = l - i * 8
    if take u> 8
      take = 8
    end
    x = 0
    if i u< ln
      x = ob(b, i)
    end
    f_put(h, i * 8, take, x)
  end
endfn

fn bf_read h -> i64
  l = o(h, 3)
  ; what CreateField made reads as a buffer however short it is (ACPICA and Windows do the same)
  if o(h, 4) != 0
    l = l + 64
  end
  if l u<= 64
    v = bb_get(o(h, 1), o(h, 2), l)
    r = mk_int(v)
    ret r
  end
  l = o(h, 3)
  nb = (l + 7) / 8
  b = mk_bytes(T_BUF, nb, 0)
  for i 0 nb
    take = l - i * 8
    if take u> 8
      take = 8
    end
    obs(b, i, bb_get(o(h, 1), o(h, 2) + i * 8, take))
  end
  ret b
endfn

fn bf_write h v !hw
  l = o(h, 3)
  if l u<= 64
    bb_put(o(h, 1), o(h, 2), l, to_int(v))
    ret
  end
  b = to_buf(v)
  nb = (l + 7) / 8
  ln = o(b, 1)
  for i 0 nb
    take = l - i * 8
    if take u> 8
      take = 8
    end
    x = 0
    if i u< ln
      x = ob(b, i)
    end
    bb_put(o(h, 1), o(h, 2) + i * 8, take, x)
  end
endfn

; ---------------------------------------------------------------- turning one kind of value into another
fn hexval c -> i64
  r = -1
  if c u>= 48
    if c u<= 57
      r = c - 48
    end
  end
  if c u>= 65
    if c u<= 70
      r = c - 55
    end
  end
  if c u>= 97
    if c u<= 102
      r = c - 87
    end
  end
  ret r
endfn

; the number a string spells. how 0: always in base 16 (what AML does by itself). how 1: decimal unless it starts with 0x
fn str_int h how -> i64
  n = o(h, 1)
  i = 0
  base = 16
  if how == 1
    base = 10
  end
  if n u>= 2
    if ob(h, 0) == 48
      c = ob(h, 1) | 0x20
      if c == 0x78
        i = 2
        base = 16
      end
    end
  end
  r = 0
  while i u< n
    d = hexval(ob(h, i))
    if d < 0 break
    if d >= base break
    r = r * base + d
    i += 1
  end
  ret r
endfn

fn to_int h -> i64 !hw
  t = oty(h)
  if t == T_INT
    ret o(h, 1)
  end
  if t == 0
    ret 0
  end
  if t == T_STR
    r = str_int(h, 0)
    ret r
  end
  if t == T_BUF
    n = o(h, 1)
    if n u> 8
      n = 8
    end
    r = 0
    for i 0 n
      r = r | (ob(h, i) << (i * 8))
    end
    ret r & ax(X_MASK)
  end
  if t == T_FIELD
    x = fld_read(h)
    r = to_int(x)
    ret r
  end
  if t == T_BFIELD
    x = bf_read(h)
    r = to_int(x)
    ret r
  end
  if t == T_REF
    x = deref(h)
    if oty(x) == T_REF
      aerr(6)
      ret 0
    end
    r = to_int(x)
    ret r
  end
  aerr(6)
  ret 0
endfn

; bytes of an integer in this table's width
fn int_bytes -> i64
  r = 8
  if ax(X_MASK) != -1
    r = 4
  end
  ret r
endfn

fn to_buf h -> i64 !hw
  t = oty(h)
  if t == T_BUF
    ret h
  end
  if t == T_STR
    n = o(h, 1)
    b = mk_bytes(T_BUF, n + 1, 0)
    for i 0 n
      obs(b, i, ob(h, i))
    end
    ret b
  end
  v = to_int(h)
  w = int_bytes()
  b = mk_bytes(T_BUF, w, 0)
  for i 0 w
    obs(b, i, (v >> (i * 8)) & 0xff)
  end
  ret b
endfn

fn hexch d -> i64
  r = d + 48
  if d u>= 10
    r = d + 55
  end
  ret r
endfn

; a number as text into string s from byte at on; base 10 or 16; digits: at least that many (16 only). Returns the next byte
fn a_put_num s at v base digits -> i64
  p = at
  if base == 10
    n = 1
    x = udiv(v, 10)
    while x != 0
      n += 1
      x = udiv(x, 10)
    end
    x = v
    i = n
    while i != 0
      i -= 1
      obs(s, p + i, urem(x, 10) + 48)
      x = udiv(x, 10)
    end
    ret p + n
  end
  n = 1
  x = v >> 4
  while x != 0
    n += 1
    x = x >> 4
  end
  if n < digits
    n = digits
  end
  i = n
  x = v
  while i != 0
    i -= 1
    obs(s, p + i, hexch(x & 15))
    x = x >> 4
  end
  ret p + n
endfn

; how 0: what AML does by itself (base 16, full width); 1: ToDecimalString; 2: ToHexString
fn to_str h how -> i64 !hw
  t = oty(h)
  if t == T_STR
    ret h
  end
  if t == T_BUF
    n = o(h, 1)
    s = mk_bytes(T_STR, n * 5 + 1, 0)
    p = 0
    for i 0 n
      if i != 0
        c = 44
        if how == 0
          c = 32
        end
        obs(s, p, c)
        p += 1
      end
      if how == 1
        p = a_put_num(s, p, ob(h, i), 10, 0)
      else
        if how == 2
          obs(s, p, 48)
          obs(s, p + 1, 120)
          p += 2
        end
        p = a_put_num(s, p, ob(h, i), 16, 2)
      end
    end
    os(s, 1, p)
    ret s
  end
  v = to_int(h)
  s = mk_bytes(T_STR, 24, 0)
  p = 0
  if how == 1
    p = a_put_num(s, 0, v, 10, 0)
  end
  if how == 0
    p = a_put_num(s, 0, v, 16, int_bytes() * 2)
  end
  if how == 2
    p = a_put_num(s, 0, v, 16, 1)
  end
  os(s, 1, p)
  ret s
endfn

; -1, 0 or 1: a before, equal to, or after b. b is read as the kind of value a is
fn cmp a b -> i64 !hw
  t = oty(a)
  x = b
  if t == T_STR
    x = to_str(b, 0)
  end
  if t == T_BUF
    x = to_buf(b)
  end
  if oty(x) != t
    t = T_INT
  end
  if t == T_STR
    t = T_BUF
  end
  if t != T_BUF
    u = to_int(a)
    w = to_int(b)
    r = 0
    if u u< w
      r = -1
    end
    if u u> w
      r = 1
    end
    ret r
  end
  la = o(a, 1)
  lb = o(x, 1)
  n = u_min(la, lb)
  for i 0 n
    ca = ob(a, i)
    cc = ob(x, i)
    if ca u< cc
      ret -1
    end
    if ca u> cc
      ret 1
    end
  end
  r = 0
  if la u< lb
    r = -1
  end
  if la u> lb
    r = 1
  end
  ret r
endfn

fn concat a b -> i64 !hw
  t = oty(a)
  ty = T_BUF
  x = a
  y = b
  if t == T_STR
    ty = T_STR
    y = to_str(b, 0)
  else
    x = to_buf(a)
    y = to_buf(b)
  end
  la = o(x, 1)
  lb = o(y, 1)
  r = mk_bytes(ty, la + lb, 0)
  for i 0 la
    obs(r, i, ob(x, i))
  end
  for i 0 lb
    obs(r, la + i, ob(y, i))
  end
  ret r
endfn

; ---------------------------------------------------------------- references and storing
; what a reference points at
fn deref t -> i64 !hw
  if oty(t) != T_REF
    ret t
  end
  k = o(t, 1)
  a = o(t, 2)
  b = o(t, 3)
  if k == R_LOCAL
    r = frg(a, b)
    ret r
  end
  if k == R_PKG
    if b u>= o(a, 1)
      aerr(11)
      ret 0
    end
    r = o(a, 2 + b)
    ret r
  end
  if k == R_BYTE
    if b u>= o(a, 1)
      aerr(11)
      ret 0
    end
    r = mk_int(ob(a, b))
    ret r
  end
  n = ns_real(a)
  if nd(n, N_TY) != NT_OBJ
    ret t
  end
  h = nd(n, N_VAL)
  if oty(h) == T_FIELD
    h = fld_read(h)
    ret h
  end
  if oty(h) == T_BFIELD
    h = bf_read(h)
  end
  ret h
endfn

; put the bytes of string or buffer v into cur when they fit; 1 when done
fn bytes_fit cur v -> i64
  n = o(v, 1)
  if n u> o(cur, 2)
    ret 0
  end
  for i 0 n
    obs(cur, i, ob(v, i))
  end
  cap = o(cur, 2)
  i = n
  while i u< cap
    obs(cur, i, 0)
    i += 1
  end
  os(cur, 1, n)
  ret 1
endfn

; Local or Arg number slot of call fr takes v. Through an argument that is a reference the store goes to what it points at
fn slot_store fr sn v !hw
  cur = frg(fr, sn)
  if sn u>= 8
    if oty(cur) == T_REF
      store(v, cur)
      ret
    end
  end
  tv = oty(v)
  mine = 0
  if orgn(cur) == 1
    if cur u>= frg(fr, 18)
      mine = 1
    end
  end
  if cur == 0
    mine = 0
  end
  if mine != 0
    tc = oty(cur)
    if tc == T_INT
      if tv == T_INT
        os(cur, 1, o(v, 1))
        ret
      end
    end
    if tc == tv
      if tv == T_STR
        if bytes_fit(cur, v) != 0
          ret
        end
      end
      if tv == T_BUF
        if bytes_fit(cur, v) != 0
          ret
        end
      end
    end
  end
  h = ocopy(v, 1)
  frs(fr, sn, h)
  if fr != ax(X_FR)
    fr_keep(fr)
  end
endfn

; a named object takes v. how 1: whatever it was before, it becomes a copy of v (CopyObject)
fn node_store n0 v how !hw
  n = ns_real(n0)
  ty = nd(n, N_TY)
  if ty != NT_OBJ
    if ty != 0
      aerr(6)
      ret
    end
    nds(n, N_TY, NT_OBJ)
  end
  cur = nd(n, N_VAL)
  tc = oty(cur)
  rg = 2
  if nd(n, N_TMP) != 0
    rg = 1
  end
  if how == 0
    if tc == T_FIELD
      fld_write(cur, v)
      ret
    end
    if tc == T_BFIELD
      bf_write(cur, v)
      ret
    end
    if tc == T_INT
      os(cur, 1, to_int(v) & ax(X_MASK))
      ret
    end
    if tc == T_STR
      x = to_str(v, 0)
      if bytes_fit(cur, x) != 0
        ret
      end
      h = ocopy(x, rg)
      nds(n, N_VAL, h)
      if rg == 1
        fr_keep(0)
      end
      ret
    end
    if tc == T_BUF
      x = to_buf(v)
      if bytes_fit(cur, x) != 0
        ret
      end
      h = ocopy(x, rg)
      nds(n, N_VAL, h)
      if rg == 1
        fr_keep(0)
      end
      ret
    end
  end
  x = v
  tv = oty(v)
  if tv == T_FIELD
    x = fld_read(v)
  end
  if tv == T_BFIELD
    x = bf_read(v)
  end
  h = ocopy(x, rg)
  nds(n, N_VAL, h)
  if rg == 1
    fr_keep(0)
  end
endfn

fn store v t !hw
  if t == 0
    ret
  end
  if ax(X_ERR) != 0
    ret
  end
  if oty(t) != T_REF
    aerr(6)
    ret
  end
  k = o(t, 1)
  a = o(t, 2)
  b = o(t, 3)
  if k == R_LOCAL
    slot_store(a, b, v)
    ret
  end
  if k == R_NODE
    node_store(a, v, 0)
    ret
  end
  if k == R_BYTE
    if b u>= o(a, 1)
      aerr(11)
      ret
    end
    obs(a, b, to_int(v) & 0xff)
    ret
  end
  ; an element of a package
  if b u>= o(a, 1)
    aerr(11)
    ret
  end
  cur = o(a, 2 + b)
  rg = orgn(a)
  if oty(cur) == T_INT
    if oty(v) == T_INT
      if orgn(cur) == rg
        os(cur, 1, o(v, 1))
        ret
      end
    end
  end
  h = ocopy(v, rg)
  os(a, 2 + b, h)
  if rg == 1
    ; the package may belong to a method that called this one
    cf = ax(X_FR)
    f = 1
    while f <= cf
      if frg(f, 18) u> a
        frs(f, 18, ax(X_FP))
      end
      f += 1
    end
  end
endfn

; ---------------------------------------------------------------- running
; where a value is to go: a reference, or 0 for nowhere
fn tgt -> i64 !hw
  pc = ax(X_PC)
  b = cb(pc)
  if b == 0
    axs(X_PC, pc + 1)
    ret 0
  end
  if nm_lead(b) != 0
    n = ns_path(0)
    if n == 0
      axs(X_PC, pc)
      aerr(2)
      ret 0
    end
    r = mk_ref(R_NODE, n, 0)
    ret r
  end
  if b u>= 0x60
    if b u<= 0x6e
      axs(X_PC, pc + 1)
      sn = b - 0x60
      if b u>= 0x68
        ; an argument that is itself a reference is what gets named
        cur = fl(sn)
        if oty(cur) == T_REF
          ret cur
        end
      end
      r = mk_ref(R_LOCAL, ax(X_FR), sn)
      ret r
    end
  end
  if b == 0x5b
    if cb(pc + 1) == 0x31
      ; the Debug object
      axs(X_PC, pc + 2)
      ret 0
    end
  end
  h = ev()
  if oty(h) != T_REF
    aerr(6)
    ret 0
  end
  ret h
endfn

; a name of something that is only named, not used (a mutex, an event, what to notify)
fn skip_super !hw
  pc = ax(X_PC)
  b = cb(pc)
  if nm_lead(b) != 0
    n = ns_path(0)
    ret
  end
  if b u>= 0x60
    if b u<= 0x6e
      axs(X_PC, pc + 1)
      ret
    end
  end
  h = ev()
endfn

fn ev -> i64 !hw
  if ax(X_ERR) != 0
    ret 0
  end
  d = ax(X_DEPTH)
  if d > 40
    aerr(4)
    ret 0
  end
  axs(X_DEPTH, d + 1)
  n = ax(X_STEPS) + 1
  axs(X_STEPS, n)
  if n > 4000000
    aerr(5)
  end
  r = ev1()
  axs(X_DEPTH, d)
  ret r
endfn

fn evi -> i64 !hw
  h = ev()
  r = to_int(h)
  ret r
endfn

; the string written at the place being read
fn ev_string -> i64
  pc = ax(X_PC)
  n = 0
  while cb(pc + n) != 0
    n += 1
    if ax(X_ERR) != 0 break
  end
  s = mk_bytes(T_STR, n, 0)
  for i 0 n
    obs(s, i, cb(pc + i))
  end
  axs(X_PC, pc + n + 1)
  ret s
endfn

fn ev_buffer -> i64 !hw
  e = pkgl()
  sz = evi()
  pc = ax(X_PC)
  init = 0
  if e u> pc
    init = e - pc
  end
  n = u_max(sz, init)
  h = mk_bytes(T_BUF, n, 0)
  if ax(X_ERR) == 0
    for i 0 init
      obs(h, i, cb(pc + i))
    end
  end
  axs(X_PC, e)
  ret h
endfn

; var 1: the number of elements is itself worked out
fn ev_package var -> i64 !hw
  e = pkgl()
  n = 0
  if var != 0
    n = evi()
  else
    n = rdn(1)
  end
  if n u> 65536
    aerr(3)
    n = 0
  end
  h = oal(0, 2 + n)
  os(h, 0, T_PKG)
  os(h, 1, n)
  i = 0
  while ax(X_PC) u< e
    if ax(X_ERR) != 0 break
    pc = ax(X_PC)
    b = cb(pc)
    el = 0
    if nm_lead(b) != 0
      ; a name in a package is kept as a reference to what it names, or as its text when that is not there
      nn = ns_path(0)
      if nn != 0
        el = mk_ref(R_NODE, nn, 0)
      else
        l = ax(X_PC) - pc
        el = mk_bytes(T_STR, l, 0)
        for j 0 l
          obs(el, j, cb(pc + j))
        end
      end
    else
      el = ev()
    end
    if i u< n
      os(h, 2 + i, el)
    end
    i += 1
  end
  axs(X_PC, e)
  ret h
endfn

; \_OSI: which systems the firmware should take this one for. Like Linux: every Windows it asks about, nothing else
fn native_osi -> i64 !hw
  h = ev()
  r = 0
  if oty(h) == T_STR
    if o(h, 1) u>= 7
      if ob(h, 0) == 87
        if ob(h, 1) == 105
          if ob(h, 6) == 115
            r = -1
          end
        end
      end
    end
  end
  x = mk_int(r)
  ret x
endfn

; a name where a value is wanted
fn ev_name -> i64 !hw
  p0 = ax(X_PC)
  n = ns_path(0)
  if n == 0
    axs(X_PC, p0)
    aerr(2)
    ret 0
  end
  t = nd(n, N_TY)
  if t == NT_METHOD
    argc = (nd(n, N_AUX) >> 32) & 7
    st = oal(0, 8)
    for i 0 argc
      h = ev()
      os(st, i, h)
    end
    r = m_run(n, st)
    ret r
  end
  if t == NT_NATIVE
    r = native_osi()
    ret r
  end
  if t == NT_OBJ
    h = nd(n, N_VAL)
    ty = oty(h)
    if ty == T_FIELD
      h = fld_read(h)
    end
    if ty == T_BFIELD
      h = bf_read(h)
    end
    ret h
  end
  r = mk_ref(R_NODE, n, 0)
  ret r
endfn

; run method node n with the arguments in st (8 words of objects)
fn m_run n st -> i64 !hw
  fr = ax(X_FR)
  if fr u>= 30
    aerr(10)
    ret 0
  end
  nf = fr + 1
  for i 0 8
    frs(nf, i, 0)
  end
  for i 0 7
    frs(nf, 8 + i, o(st, i))
  end
  frs(nf, 15, ax(X_PC))
  frs(nf, 16, ax(X_SCOPE))
  frs(nf, 17, ax(X_NN))
  frs(nf, 18, ax(X_FP))
  frs(nf, 19, ax(X_PERMN))
  frs(nf, 20, ax(X_MNODE))
  frs(nf, 21, nd(n, N_CHILD))
  axs(X_FR, nf)
  axs(X_SCOPE, n)
  axs(X_MNODE, n)
  axs(X_PC, nd(n, N_VAL))
  axs(X_RET, 0)
  e = nd(n, N_AUX) & 0xffffffff
  s = xblock(e)
  r = 0
  if s == 3
    r = ax(X_RET)
  end
  axs(X_RET, 0)
  axs(X_FR, fr)
  axs(X_PC, frg(nf, 15))
  axs(X_SCOPE, frg(nf, 16))
  axs(X_MNODE, frg(nf, 20))
  axs(X_FP, frg(nf, 18))
  ; the names it made for itself go
  nds(n, N_CHILD, frg(nf, 21))
  if ax(X_PERMN) == frg(nf, 19)
    axs(X_NN, frg(nf, 17))
  end
  if r == 0
    r = mk_int(0)
  end
  ret r
endfn

fn ev1 -> i64 !hw
  pc = ax(X_PC)
  op = cb(pc)
  if nm_lead(op) != 0
    r = ev_name()
    ret r
  end
  axs(X_PC, pc + 1)
  if op == 0
    r = mk_int(0)
    ret r
  end
  if op == 1
    r = mk_int(1)
    ret r
  end
  if op == 0xff
    r = mk_int(-1)
    ret r
  end
  if op == 0x0a
    r = mk_int(rdn(1))
    ret r
  end
  if op == 0x0b
    r = mk_int(rdn(2))
    ret r
  end
  if op == 0x0c
    r = mk_int(rdn(4))
    ret r
  end
  if op == 0x0e
    r = mk_int(rdn(8))
    ret r
  end
  if op == 0x0d
    r = ev_string()
    ret r
  end
  if op == 0x11
    r = ev_buffer()
    ret r
  end
  if op == 0x12
    r = ev_package(0)
    ret r
  end
  if op == 0x13
    r = ev_package(1)
    ret r
  end
  if op u>= 0x60
    if op u<= 0x6e
      r = fl(op - 0x60)
      if r == 0
        r = mk_int(0)
      end
      ret r
    end
  end
  if op == 0x5b
    r = ev_ext()
    ret r
  end
  if op u>= 0x70
    if op u<= 0x9e
      r = ev_op(op)
      ret r
    end
  end
  axs(X_PC, pc)
  aerr(1)
  ret 0
endfn

; two numbers in, one out
fn arith op a b -> i64
  r = 0
  if op == 0x72
    r = a + b
  end
  if op == 0x74
    r = a - b
  end
  if op == 0x77
    r = a * b
  end
  if op == 0x79
    if b u< 64
      r = a << b
    end
  end
  if op == 0x7a
    if b u< 64
      r = a >> b
    end
  end
  if op == 0x7b
    r = a & b
  end
  if op == 0x7c
    r = (a & b) ^ -1
  end
  if op == 0x7d
    r = a | b
  end
  if op == 0x7e
    r = (a | b) ^ -1
  end
  if op == 0x7f
    r = a ^ b
  end
  if op == 0x85
    if b == 0
      aerr(12)
      ret 0
    end
    r = urem(a, b)
  end
  ret r
endfn

fn bcd_from v -> i64
  r = 0
  m = 1
  x = v
  while x != 0
    r += (x & 15) * m
    m = m * 10
    x = x >> 4
  end
  ret r
endfn

fn bcd_to v -> i64
  r = 0
  s = 0
  x = v
  while x != 0
    r = r | (urem(x, 10) << s)
    s += 4
    x = udiv(x, 10)
    if s u>= 64 break
  end
  ret r
endfn

; one test of Match: 0 always, 1 equal, 2 at most, 3 below, 4 at least, 5 above
fn match1 how x v -> i64
  r = 0
  if how == 0
    r = 1
  end
  if how == 1
    if x == v
      r = 1
    end
  end
  if how == 2
    if x u<= v
      r = 1
    end
  end
  if how == 3
    if x u< v
      r = 1
    end
  end
  if how == 4
    if x u>= v
      r = 1
    end
  end
  if how == 5
    if x u> v
      r = 1
    end
  end
  ret r
endfn

fn ev_match -> i64 !hw
  p = ev()
  o1 = rdn(1)
  v1 = evi()
  o2 = rdn(1)
  v2 = evi()
  i = evi()
  r = -1
  if oty(p) != T_PKG
    aerr(6)
    ret 0
  end
  n = o(p, 1)
  while i u< n
    e = o(p, 2 + i)
    if oty(e) == T_INT
      x = o(e, 1)
      if match1(o1, x, v1) != 0
        if match1(o2, x, v2) != 0
          r = i
          break
        end
      end
    end
    i += 1
  end
  h = mk_int(r)
  ret h
endfn

; the number ObjectType gives for what a reference points at
fn objtype t -> i64 !hw
  if oty(t) != T_REF
    ret 0
  end
  if o(t, 1) == R_NODE
    n = ns_real(o(t, 2))
    k = nd(n, N_TY)
    if k == NT_DEVICE
      ret 6
    end
    if k == NT_EVENT
      ret 7
    end
    if k == NT_METHOD
      ret 8
    end
    if k == NT_NATIVE
      ret 8
    end
    if k == NT_MUTEX
      ret 9
    end
    if k == NT_PWR
      ret 11
    end
    if k == NT_PROC
      ret 12
    end
    if k == NT_TZ
      ret 13
    end
    if k != NT_OBJ
      ret 0
    end
    h = nd(n, N_VAL)
    ty = oty(h)
    if ty == T_REGION
      ret 10
    end
    if ty == T_BFIELD
      ret 14
    end
    ret ty
  end
  if o(t, 1) == R_BYTE
    ret 14
  end
  h = deref(t)
  r = oty(h)
  if r == T_REF
    r = 0
  end
  ret r
endfn

; part of a string or a buffer
fn ev_mid -> i64 !hw
  a = ev()
  i = evi()
  l = evi()
  t = tgt()
  ty = oty(a)
  if ty != T_STR
    if ty != T_BUF
      a = to_buf(a)
      ty = T_BUF
    end
  end
  n = o(a, 1)
  if i u> n
    i = n
  end
  if l u> n - i
    l = n - i
  end
  r = mk_bytes(ty, l, 0)
  for j 0 l
    obs(r, j, ob(a, i + j))
  end
  store(r, t)
  ret r
endfn

fn ev_tostring -> i64 !hw
  a = ev()
  l = evi()
  t = tgt()
  b = to_buf(a)
  n = o(b, 1)
  if l u< n
    n = l
  end
  k = 0
  while k u< n
    if ob(b, k) == 0 break
    k += 1
  end
  r = mk_bytes(T_STR, k, 0)
  for j 0 k
    obs(r, j, ob(b, j))
  end
  store(r, t)
  ret r
endfn

; two resource lists into one: the first without its end mark, then the second
fn ev_concatres -> i64 !hw
  a = ev()
  b = ev()
  t = tgt()
  x = to_buf(a)
  y = to_buf(b)
  la = o(x, 1)
  if la u>= 2
    la -= 2
  end
  lb = o(y, 1)
  r = mk_bytes(T_BUF, la + lb, 0)
  for i 0 la
    obs(r, i, ob(x, i))
  end
  for i 0 lb
    obs(r, la + i, ob(y, i))
  end
  store(r, t)
  ret r
endfn

fn ev_op op -> i64 !hw
  if op == 0x70
    h = ev()
    t = tgt()
    store(h, t)
    ret h
  end
  if op == 0x71
    t = tgt()
    ret t
  end
  if op == 0x73
    a = ev()
    b = ev()
    t = tgt()
    r = concat(a, b)
    store(r, t)
    ret r
  end
  if op == 0x75
    t = tgt()
    v = to_int(deref(t)) + 1
    r = mk_int(v)
    store(r, t)
    ret r
  end
  if op == 0x76
    t = tgt()
    v = to_int(deref(t)) - 1
    r = mk_int(v)
    store(r, t)
    ret r
  end
  if op == 0x78
    a = evi()
    b = evi()
    t = tgt()
    t2 = tgt()
    if b == 0
      aerr(12)
      ret 0
    end
    r = mk_int(urem(a, b))
    store(r, t)
    r = mk_int(udiv(a, b))
    store(r, t2)
    ret r
  end
  if op == 0x80
    a = evi()
    t = tgt()
    r = mk_int(a ^ -1)
    store(r, t)
    ret r
  end
  if op == 0x81
    a = evi()
    t = tgt()
    v = 0
    while a != 0
      v += 1
      a = a >> 1
    end
    r = mk_int(v)
    store(r, t)
    ret r
  end
  if op == 0x82
    a = evi()
    t = tgt()
    v = 0
    if a != 0
      v = 1
      while (a & 1) == 0
        v += 1
        a = a >> 1
      end
    end
    r = mk_int(v)
    store(r, t)
    ret r
  end
  if op == 0x83
    h = ev()
    if oty(h) == T_STR
      ; the text of a name: not followed
      aerr(6)
      ret 0
    end
    r = deref(h)
    if oty(r) == T_REF
      ; a name in a package, now wanted as its value
      r = deref(r)
    end
    ret r
  end
  if op == 0x84
    r = ev_concatres()
    ret r
  end
  if op == 0x86
    t = tgt()
    n = 0
    if oty(t) == T_REF
      if o(t, 1) == R_NODE
        n = o(t, 2)
      end
    end
    v = evi()
    amn_add(n, v)
    r = mk_int(0)
    ret r
  end
  if op == 0x87
    t = tgt()
    h = deref(t)
    ty = oty(h)
    v = 0
    if ty == T_STR
      v = o(h, 1)
    end
    if ty == T_BUF
      v = o(h, 1)
    end
    if ty == T_PKG
      v = o(h, 1)
    end
    r = mk_int(v)
    ret r
  end
  if op == 0x88
    a = ev()
    i = evi()
    t = tgt()
    ty = oty(a)
    r = 0
    if ty == T_PKG
      r = mk_ref(R_PKG, a, i)
    end
    if ty == T_BUF
      r = mk_ref(R_BYTE, a, i)
    end
    if ty == T_STR
      r = mk_ref(R_BYTE, a, i)
    end
    if r == 0
      aerr(6)
      ret 0
    end
    if i u>= o(a, 1)
      aerr(11)
      ret 0
    end
    store(r, t)
    ret r
  end
  if op == 0x89
    r = ev_match()
    ret r
  end
  if op == 0x8e
    t = tgt()
    r = mk_int(objtype(t))
    ret r
  end
  if op == 0x90
    a = evi()
    b = evi()
    v = 0
    if a != 0
      if b != 0
        v = -1
      end
    end
    r = mk_int(v)
    ret r
  end
  if op == 0x91
    a = evi()
    b = evi()
    v = 0
    if (a | b) != 0
      v = -1
    end
    r = mk_int(v)
    ret r
  end
  if op == 0x92
    a = evi()
    v = 0
    if a == 0
      v = -1
    end
    r = mk_int(v)
    ret r
  end
  if op u>= 0x93
    if op u<= 0x95
      a = ev()
      b = ev()
      c = cmp(a, b)
      v = 0
      if op == 0x93
        if c == 0
          v = -1
        end
      end
      if op == 0x94
        if c == 1
          v = -1
        end
      end
      if op == 0x95
        if c == -1
          v = -1
        end
      end
      r = mk_int(v)
      ret r
    end
  end
  if op == 0x96
    a = ev()
    t = tgt()
    r = to_buf(a)
    store(r, t)
    ret r
  end
  if op == 0x97
    a = ev()
    t = tgt()
    r = to_str(a, 1)
    store(r, t)
    ret r
  end
  if op == 0x98
    a = ev()
    t = tgt()
    r = to_str(a, 2)
    store(r, t)
    ret r
  end
  if op == 0x99
    a = ev()
    t = tgt()
    v = 0
    if oty(a) == T_STR
      v = str_int(a, 1)
    else
      v = to_int(a)
    end
    r = mk_int(v)
    store(r, t)
    ret r
  end
  if op == 0x9c
    r = ev_tostring()
    ret r
  end
  if op == 0x9d
    h = ev()
    t = tgt()
    if oty(t) == T_REF
      if o(t, 1) == R_NODE
        node_store(o(t, 2), h, 1)
        ret h
      end
    end
    store(h, t)
    ret h
  end
  if op == 0x9e
    r = ev_mid()
    ret r
  end
  ; what is left takes two numbers and gives one
  known = 0
  if op == 0x72
    known = 1
  end
  if op == 0x74
    known = 1
  end
  if op == 0x77
    known = 1
  end
  if op u>= 0x79
    if op u<= 0x7f
      known = 1
    end
  end
  if op == 0x85
    known = 1
  end
  if known == 0
    axs(X_PC, ax(X_PC) - 1)
    aerr(1)
    ret 0
  end
  a = evi()
  b = evi()
  t = tgt()
  r = mk_int(arith(op, a, b))
  store(r, t)
  ret r
endfn

; operations whose first byte is 0x5b, where a value is wanted
fn ev_ext -> i64 !hw
  pc = ax(X_PC)
  op = cb(pc)
  axs(X_PC, pc + 1)
  if op == 0x12
    ; CondRefOf: is it there? When it is, the second operand gets a reference to it
    b = cb(pc + 1)
    s = 0
    if nm_lead(b) != 0
      n = ns_path(0)
      if n != 0
        s = mk_ref(R_NODE, n, 0)
      end
    else
      s = tgt()
    end
    t = tgt()
    if s == 0
      r = mk_int(0)
      ret r
    end
    store(s, t)
    r = mk_int(-1)
    ret r
  end
  if op == 0x1f
    ; LoadTable: tables are not loaded while the system runs
    for i 0 6
      h = ev()
    end
    r = mk_int(0)
    ret r
  end
  if op == 0x20
    skip_super()
    t = tgt()
    r = mk_int(0)
    ret r
  end
  if op == 0x21
    v = evi()
    if v u> 1000
      v = 1000
    end
    aml_stall_us(v)
    r = mk_int(0)
    ret r
  end
  if op == 0x22
    v = evi()
    if v u> 2000
      v = 2000
    end
    ; all the sleeping of one run together has a limit, so that broken tables cannot hold the system up
    sl = ax(X_SLEPT) + v
    axs(X_SLEPT, sl)
    if sl u> 10000
      aerr(5)
      ret 0
    end
    aml_sleep_ms(v)
    r = mk_int(0)
    ret r
  end
  if op == 0x23
    ; Acquire: one caller at a time runs AML, so every mutex is free
    skip_super()
    v = rdn(2)
    r = mk_int(0)
    ret r
  end
  if op == 0x24
    skip_super()
    r = mk_int(0)
    ret r
  end
  if op == 0x25
    skip_super()
    v = evi()
    r = mk_int(0)
    ret r
  end
  if op == 0x26
    skip_super()
    r = mk_int(0)
    ret r
  end
  if op == 0x27
    skip_super()
    r = mk_int(0)
    ret r
  end
  if op == 0x28
    a = evi()
    t = tgt()
    r = mk_int(bcd_from(a))
    store(r, t)
    ret r
  end
  if op == 0x29
    a = evi()
    t = tgt()
    r = mk_int(bcd_to(a))
    store(r, t)
    ret r
  end
  if op == 0x2a
    skip_super()
    r = mk_int(0)
    ret r
  end
  if op == 0x30
    r = mk_int(2)
    ret r
  end
  if op == 0x31
    r = mk_int(0)
    ret r
  end
  if op == 0x32
    v = rdn(1)
    v = rdn(4)
    v = evi()
    aerr(13)
    ret 0
  end
  if op == 0x33
    r = mk_int(aml_timer())
    ret r
  end
  axs(X_PC, pc - 1)
  aerr(1)
  ret 0
endfn

; ---------------------------------------------------------------- statements and definitions
; the fields of a Field, IndexField or BankField, up to e. X_F0 kind, X_F1 and X_F2 the two nodes, X_F3 bank value, X_F4 where
; the region's name is written
fn x_fields e flags !hw
  bit = 0
  acc = flags
  sc = ax(X_SCOPE)
  rg = 2
  if ax(X_FR) != 0
    if sc == ax(X_MNODE)
      rg = 1
    end
    if nd(sc, N_TMP) != 0
      rg = 1
    end
  end
  loop
    pc = ax(X_PC)
    if pc u>= e break
    if ax(X_ERR) != 0 break
    c = cb(pc)
    if c == 0
      axs(X_PC, pc + 1)
      bit += pkgl_raw()
    end
    if c == 1
      axs(X_PC, pc + 1)
      at = rdn(1)
      x = rdn(1)
      acc = (acc & 0xf0) | (at & 0x0f)
    end
    if c == 3
      axs(X_PC, pc + 1)
      at = rdn(1)
      x = rdn(2)
      acc = (acc & 0xf0) | (at & 0x0f)
    end
    if c == 2
      axs(X_PC, pc + 1)
      if cb(pc + 1) == 0x11
        axs(X_PC, pc + 2)
        e2 = pkgl()
        axs(X_PC, e2)
      else
        n = ns_path(0)
      end
    end
    if c u> 3
      name = rdn(4)
      bits = pkgl_raw()
      n = ns_child(sc, name)
      if n == 0
        n = ns_new(sc, name, NT_OBJ)
      end
      h = oal(rg, 10)
      os(h, 0, T_FIELD)
      os(h, 1, ax(X_F0))
      os(h, 2, ax(X_F1))
      os(h, 3, ax(X_F2))
      os(h, 4, bit)
      os(h, 5, bits)
      os(h, 6, acc)
      os(h, 7, ax(X_F3))
      os(h, 8, ax(X_F4))
      os(h, 9, sc)
      nds(n, N_TY, NT_OBJ)
      nds(n, N_VAL, h)
      bit += bits
    end
  end
  axs(X_PC, e)
endfn

; the area a node's object belongs in
fn nrg n -> i64
  r = 2
  if nd(n, N_TMP) != 0
    r = 1
  end
  ret r
endfn

; CreateField and its kin: a named window of bits bits at bit `at` of a buffer
fn x_bfield src at bits made !hw
  n = ns_path(1)
  if n == 0
    ret
  end
  b = src
  if oty(b) != T_BUF
    b = to_buf(b)
  end
  rg = nrg(n)
  if orgn(b) == 0
    ; a buffer that would be gone when this statement ends: the field keeps a copy of its own
    b = ocopy(b, rg)
  end
  h = oal(rg, 5)
  os(h, 0, T_BFIELD)
  os(h, 1, b)
  os(h, 2, at)
  os(h, 3, bits)
  os(h, 4, made)
  nds(n, N_TY, NT_OBJ)
  nds(n, N_VAL, h)
endfn

; a block run with node n as the scope
fn x_scoped n e -> i64 !hw
  sv = ax(X_SCOPE)
  axs(X_SCOPE, n)
  s = xblock(e)
  axs(X_SCOPE, sv)
  if s == 0
    axs(X_PC, e)
  end
  ret s
endfn

; definitions whose first byte is 0x5b; -1 when op is none of them
fn x_ext op -> i64 !hw
  if op == 0x01
    n = ns_path(1)
    x = rdn(1)
    nds(n, N_TY, NT_MUTEX)
    ret 0
  end
  if op == 0x02
    n = ns_path(1)
    nds(n, N_TY, NT_EVENT)
    ret 0
  end
  if op == 0x13
    src = ev()
    at = evi()
    bits = evi()
    x_bfield(src, at, bits, 1)
    ret 0
  end
  if op == 0x80
    n = ns_path(1)
    sp = rdn(1)
    off = evi()
    ln = evi()
    if n == 0
      ret 0
    end
    h = oal(nrg(n), 5)
    os(h, 0, T_REGION)
    os(h, 1, sp)
    os(h, 2, off)
    os(h, 3, ln)
    os(h, 4, n)
    nds(n, N_TY, NT_OBJ)
    nds(n, N_VAL, h)
    ret 0
  end
  if op == 0x81
    e = pkgl()
    axs(X_F4, ax(X_PC))
    rn = ns_path(0)
    fg = rdn(1)
    axs(X_F0, 0)
    axs(X_F1, rn)
    axs(X_F2, 0)
    axs(X_F3, 0)
    x_fields(e, fg)
    ret 0
  end
  if op == 0x86
    e = pkgl()
    rn = ns_path(0)
    dn = ns_path(0)
    fg = rdn(1)
    axs(X_F0, 1)
    axs(X_F1, rn)
    axs(X_F2, dn)
    axs(X_F3, 0)
    axs(X_F4, 0)
    x_fields(e, fg)
    ret 0
  end
  if op == 0x87
    e = pkgl()
    axs(X_F4, ax(X_PC))
    rn = ns_path(0)
    bn = ns_path(0)
    bv = evi()
    fg = rdn(1)
    axs(X_F0, 2)
    axs(X_F1, rn)
    axs(X_F2, bn)
    axs(X_F3, bv)
    x_fields(e, fg)
    ret 0
  end
  if op == 0x88
    ; a data table region: named, and never found
    n = ns_path(1)
    h = ev()
    h = ev()
    h = ev()
    nds(n, N_TY, NT_OBJ)
    h = oal(nrg(n), 2)
    os(h, 0, T_INT)
    nds(n, N_VAL, h)
    ret 0
  end
  ty = 0
  skip = 0
  if op == 0x82
    ty = NT_DEVICE
  end
  if op == 0x83
    ty = NT_PROC
    skip = 6
  end
  if op == 0x84
    ty = NT_PWR
    skip = 3
  end
  if op == 0x85
    ty = NT_TZ
  end
  if ty == 0
    ret -1
  end
  e = pkgl()
  n = ns_path(1)
  if n == 0
    axs(X_PC, e)
    ret 0
  end
  nds(n, N_TY, ty)
  axs(X_PC, ax(X_PC) + skip)
  s = x_scoped(n, e)
  ret s
endfn

; If, with the Else that may follow it inside the block that ends at be
fn x_if be -> i64 !hw
  e = pkgl()
  c = evi()
  s = 0
  if ax(X_ERR) != 0
    ret 4
  end
  if c != 0
    s = xblock(e)
    if s != 0
      ret s
    end
  end
  axs(X_PC, e)
  if e u< be
    if cb(e) == 0xa1
      axs(X_PC, e + 1)
      e2 = pkgl()
      if c == 0
        s = xblock(e2)
        if s != 0
          ret s
        end
      end
      axs(X_PC, e2)
    end
  end
  ret 0
endfn

fn x_while -> i64 !hw
  e = pkgl()
  p0 = ax(X_PC)
  loop
    m = ax(X_SP)
    axs(X_PC, p0)
    c = evi()
    if ax(X_ERR) != 0
      ret 4
    end
    if c == 0 break
    s = xblock(e)
    if s == 1 break
    if s u>= 3
      ret s
    end
    axs(X_SP, m)
  end
  axs(X_PC, e)
  ret 0
endfn

; one statement of the block that ends at be. 0 go on, 1 Break, 2 Continue, 3 Return, 4 an error
fn xone be -> i64 !hw
  pc = ax(X_PC)
  op = cb(pc)
  axs(X_PC, pc + 1)
  if op == 0xa0
    s = x_if(be)
    ret s
  end
  if op == 0xa2
    s = x_while()
    ret s
  end
  if op == 0xa4
    h = ev()
    t = oty(h)
    if t == T_FIELD
      h = fld_read(h)
    end
    if t == T_BFIELD
      h = bf_read(h)
    end
    axs(X_RET, ocopy(h, 0))
    ret 3
  end
  if op == 0xa5
    ret 1
  end
  if op == 0x9f
    ret 2
  end
  if op == 0xa3
    ret 0
  end
  if op == 0xcc
    ret 0
  end
  if op == 0xa1
    ; an Else without its If: skipped
    e = pkgl()
    axs(X_PC, e)
    ret 0
  end
  if op == 0x06
    src = ns_path(0)
    n = ns_path(1)
    if src != 0
      if n != 0
        nds(n, N_TY, NT_ALIAS)
        nds(n, N_VAL, src)
      end
    end
    ret 0
  end
  if op == 0x08
    n = ns_path(1)
    h = ev()
    if n != 0
      if ax(X_ERR) == 0
        nds(n, N_TY, NT_OBJ)
        nds(n, N_VAL, ocopy(h, nrg(n)))
      end
    end
    ret 0
  end
  if op == 0x10
    e = pkgl()
    n = ns_path(0)
    if n == 0
      ; a scope for something that is not in these tables
      axs(X_PC, e)
      ret 0
    end
    s = x_scoped(n, e)
    ret s
  end
  if op == 0x14
    e = pkgl()
    n = ns_path(1)
    fg = rdn(1)
    if n != 0
      nds(n, N_TY, NT_METHOD)
      nds(n, N_VAL, ax(X_PC))
      nds(n, N_AUX, e | (fg << 32))
    end
    axs(X_PC, e)
    ret 0
  end
  if op == 0x15
    n = ns_path(0)
    x = rdn(2)
    ret 0
  end
  if op u>= 0x8a
    if op u<= 0x8f
      if op != 0x8e
        src = ev()
        at = evi()
        bits = 32
        if op == 0x8b
          bits = 16
        end
        if op == 0x8c
          bits = 8
        end
        if op == 0x8f
          bits = 64
        end
        if op == 0x8d
          x_bfield(src, at, 1, 0)
        else
          x_bfield(src, at * 8, bits, 0)
        end
        ret 0
      end
    end
  end
  if op == 0x5b
    op2 = cb(pc + 1)
    axs(X_PC, pc + 2)
    s = x_ext(op2)
    if s >= 0
      ret s
    end
  end
  axs(X_PC, pc)
  h = ev()
  ret 0
endfn

; the statements up to e
fn xblock e -> i64 !hw
  loop
    if ax(X_ERR) != 0
      ret 4
    end
    p0 = ax(X_PC)
    if p0 u>= e break
    m = ax(X_SP)
    s = xone(e)
    if ax(X_ERR) != 0
      ; While a table is loaded (no method runs), a statement that fails is left out and the rest of the table still counts:
      ; tables name things that only some machines have. Only for statements that say where they end
      if ax(X_FR) == 0
        q = p0 + 1
        op = cb(p0)
        ok = 0
        if op == 0xa0
          ok = 1
        end
        if op == 0xa2
          ok = 1
        end
        if op == 0x10
          ok = 1
        end
        if op == 0x5b
          op = cb(q)
          q += 1
          if op u>= 0x81
            if op u<= 0x87
              ok = 1
            end
          end
        end
        if ok != 0
          aml_note_err()
          axs(X_ERR, 0)
          axs(X_PC, q)
          e2 = pkgl()
          axs(X_PC, e2)
          s = 0
          if ax(X_ERR) != 0
            ret 4
          end
        end
      end
    end
    if s != 0
      ret s
    end
    axs(X_SP, m)
  end
  if ax(X_ERR) != 0
    ret 4
  end
  ret 0
endfn

; ---------------------------------------------------------------- for the caller
fn aml_reset
  x = static AMX
  for i 0 64
    x.u64[i] = 0
  end
  axs(X_PP, O_KEPT0)
  axs(X_FP, O_KEPT1)
  axs(X_SP, O_METH1)
  axs(X_MASK, -1)
  ; node 1 is the root, and these are there before any table
  axs(X_NN, 2)
  for i 0 8
    nds(1, i, 0)
  end
  nds(1, N_TY, NT_SCOPE)
  n = ns_new(1, 0x5f42535f, NT_SCOPE)
  n = ns_new(1, 0x4550475f, NT_SCOPE)
  n = ns_new(1, 0x5f52505f, NT_SCOPE)
  n = ns_new(1, 0x5f5a545f, NT_SCOPE)
  n = ns_new(1, 0x5f49535f, NT_SCOPE)
  n = ns_new(1, 0x49534f5f, NT_NATIVE)
  n = ns_new(1, 0x5f4c475f, NT_MUTEX)
  n = ns_new(1, 0x5645525f, NT_OBJ)
  h = oal(2, 2)
  os(h, 0, T_INT)
  os(h, 1, 2)
  nds(n, N_VAL, h)
  n = ns_new(1, 0x5f534f5f, NT_OBJ)
  h = mk_bytes(T_STR, 20, 2)
  ; "Microsoft Windows NT"
  m = static AMO
  q = (h + 3)
  m.u64[q] = 0x666f736f7263694d
  m.u64[q + 1] = 0x776f646e69572074
  m.u64[q + 2] = 0x544e2073
  nds(n, N_VAL, h)
endfn

; before a run from outside: nothing is running, the scratch and method areas are empty
fn aml_begin
  axs(X_ERR, 0)
  axs(X_FR, 0)
  axs(X_DEPTH, 0)
  axs(X_STEPS, 0)
  axs(X_SLEPT, 0)
  axs(X_SCOPE, 1)
  axs(X_MNODE, 0)
  axs(X_FP, O_KEPT1)
  axs(X_SP, O_METH1)
  a = static AARG
  for i 0 8
    a.u64[i] = 0
  end
  axs(X_EVALS, ax(X_EVALS) + 1)
endfn

fn aml_note_err !hw
  if ax(X_ERR) != 0
    axs(X_ERRS, ax(X_ERRS) + 1)
    axs(X_LASTERR, ax(X_ERR))
    axs(X_LASTPC, ax(X_ERRPC))
    aml_said_err()
  end
endfn

; the full name of node n, through aml_putc
fn aml_put_path n !hw
  if n u<= 1
    aml_putc(0x5c)
    ret
  end
  p = nd(n, N_PAR)
  aml_put_path(p)
  if p u> 1
    aml_putc(0x2e)
  end
  nm = nd(n, N_NAME)
  for i 0 4
    aml_putc((nm >> (i * 8)) & 0xff)
  end
endfn

; Run the definitions of one table: n bytes of AML that the caller has put at AMC from byte at on. rev is the revision in the
; table's header (below 2: numbers are 32 bits wide). 0 when all of it was read
fn aml_load at n rev -> i64 !hw
  aml_begin()
  if at + n u> AML_CODE
    ret 3
  end
  if at + n u> ax(X_CLEN)
    axs(X_CLEN, at + n)
  end
  if rev u< 2
    if at == 0
      axs(X_MASK, 0xffffffff)
    end
  end
  axs(X_PC, at)
  s = xblock(at + n)
  aml_note_err()
  ret ax(X_ERR)
endfn

; argument number i of the next aml_eval is the number v
fn aml_arg i v
  a = static AARG
  h = mk_int(v)
  a.u64[i] = h
endfn

; What node n gives: a method is run with the arguments set since aml_begin, a field is read. An object, or 0 with X_ERR set
fn aml_eval n0 -> i64 !hw
  n = ns_real(n0)
  axs(X_BLKEND, n)
  t = nd(n, N_TY)
  r = 0
  if t == NT_METHOD
    st = oal(0, 8)
    a = static AARG
    for i 0 7
      os(st, i, a.u64[i])
    end
    r = m_run(n, st)
  end
  if t == NT_OBJ
    r = nd(n, N_VAL)
    if oty(r) == T_FIELD
      r = fld_read(r)
    end
    if oty(r) == T_BFIELD
      r = bf_read(r)
    end
  end
  aml_note_err()
  if ax(X_ERR) != 0
    ret 0
  end
  ret r
endfn

; the number a child of node p named name gives, run as its own evaluation; dflt when there is none or it fails
fn aml_int p name dflt -> i64 !hw
  c = ns_child(p, name)
  if c == 0
    ret dflt
  end
  aml_begin()
  h = aml_eval(c)
  if h == 0
    ret dflt
  end
  t = oty(h)
  if t != T_INT
    if t != T_BUF
      if t != T_STR
        ret dflt
      end
    end
  end
  r = to_int(h)
  ret r
endfn

; 1 when what _HID or _CID of device d gives is this id: a compressed number (PNP0C0A as 0x0a0cd041) or eight letters
fn aml_id_is h eisa txt -> i64
  t = oty(h)
  if t == T_INT
    if o(h, 1) == eisa
      ret 1
    end
    ret 0
  end
  if t == T_STR
    n = o(h, 1)
    if n u< 7
      ret 0
    end
    v = 0
    k = u_min(n, 8)
    for i 0 k
      v = v | (ob(h, i) << (i * 8))
    end
    if v == txt
      ret 1
    end
    ret 0
  end
  if t == T_PKG
    n = o(h, 1)
    for i 0 n
      if aml_id_is(o(h, 2 + i), eisa, txt) != 0
        ret 1
      end
    end
  end
  ret 0
endfn

; the next device after node `after` whose _HID or _CID is the id; 0 when there is none
fn aml_find after eisa txt -> i64 !hw
  n = after + 1
  nn = ax(X_NN)
  while n u< nn
    if nd(n, N_TY) == NT_DEVICE
      for k 0 2
        name = 0x4449485f
        if k == 1
          name = 0x4449435f
        end
        c = ns_child(n, name)
        if c != 0
          aml_begin()
          h = aml_eval(c)
          if aml_id_is(h, eisa, txt) != 0
            ret n
          end
        end
      end
    end
    n += 1
  end
  ret 0
endfn

; After all tables are loaded: every device that is there is told so, the way the tables expect of a system (_STA, then _INI,
; then its children). d is where to start (1 for everything); depth guards against a loop in a broken name space
fn aml_init_tree d depth !hw
  if depth u> 24
    ret
  end
  c = nd(d, N_CHILD)
  while c != 0
    t = nd(c, N_TY)
    if t == NT_DEVICE
      sta = aml_int(c, 0x4154535f, 15)
      if (sta & 1) != 0
        x = aml_int(c, 0x494e495f, 0)
      end
      if (sta & 9) != 0
        aml_init_tree(c, depth + 1)
      end
    end
    if t == NT_SCOPE
      aml_init_tree(c, depth + 1)
    end
    c = nd(c, N_NEXT)
  end
endfn

fn aml_init_all !hw
  sb = ns_child(1, 0x5f42535f)
  x = aml_int(1, 0x494e495f, 0)
  x = aml_int(sb, 0x494e495f, 0)
  aml_init_tree(1, 0)
endfn

; the node a path written as text names ("\\_SB.BAT0._BST", every part up to four letters); 0 when there is none
fn aml_lookup s:buf n -> i64
  cur = 1
  i = 0
  if n != 0
    if s[0] == 0x5c
      i = 1
    end
  end
  while i u< n
    name = 0
    k = 0
    while k u< 4
      c = 0x5f
      if i u< n
        if s[i] != 0x2e
          c = s[i]
          i += 1
        end
      end
      name = name | (c << (k * 8))
      k += 1
    end
    if i u< n
      if s[i] == 0x2e
        i += 1
      end
    end
    cur = ns_child(cur, name)
    if cur == 0
      ret 0
    end
    cur = ns_real(cur)
  end
  ret cur
endfn

; an object as text, through aml_putc
fn aml_put_dec v !hw
  if v u>= 10
    aml_put_dec(udiv(v, 10))
  end
  aml_putc(urem(v, 10) + 48)
endfn

fn aml_put_hex v !hw
  if v u>= 16
    aml_put_hex(v >> 4)
  end
  aml_putc(hexch(v & 15))
endfn

fn aml_dump h depth !hw
  t = oty(h)
  if t == 0
    aml_putc(45)
    ret
  end
  if t == T_INT
    aml_putc(48)
    aml_putc(120)
    aml_put_hex(o(h, 1))
    ret
  end
  if t == T_STR
    aml_putc(34)
    n = o(h, 1)
    for i 0 n
      aml_putc(ob(h, i))
    end
    aml_putc(34)
    ret
  end
  if t == T_BUF
    aml_putc(60)
    n = o(h, 1)
    for i 0 n
      if i != 0
        aml_putc(32)
      end
      x = ob(h, i)
      aml_putc(hexch(x >> 4))
      aml_putc(hexch(x & 15))
    end
    aml_putc(62)
    ret
  end
  if t == T_PKG
    aml_putc(91)
    n = o(h, 1)
    if depth u< 6
      for i 0 n
        if i != 0
          aml_putc(44)
          aml_putc(32)
        end
        aml_dump(o(h, 2 + i), depth + 1)
      end
    end
    aml_putc(93)
    ret
  end
  if t == T_REF
    aml_putc(64)
    if o(h, 1) == R_NODE
      nm = nd(o(h, 2), N_NAME)
      for i 0 4
        aml_putc((nm >> (i * 8)) & 0xff)
      end
    end
    ret
  end
  aml_putc(63)
endfn
