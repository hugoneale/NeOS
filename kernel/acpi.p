; ACPI in the running system: the PC's tables are loaded into the interpreter (kernel/aml.p), and one kernel thread, the power
; thread, is the only code that ever runs AML. It keeps the battery, the mains adapter, the lid and the power button up to date
; for everyone else to read (PWS and kernel/battery.p's BATV), and it is the one that puts the machine to sleep (kernel/sleep.p).
; Compact P-Type, lowered by `p op` in the build.
;
; PWS words
const PW_READY 0
; 1 once the tables are loaded and the devices started; 2 when there is nothing to load or `noacpi` was given
const PW_TABLES 1
const PW_NAMES 2
const PW_ERRS 3
const PW_TSC 4
; cycles of the processor's counter in a second
const PW_ECD 5
const PW_ECC 6
; the embedded controller's data and command ports, 0 when the tables name none
const PW_EVT 7
; the port of the power button's status, 0 when this PC has none
const PW_BUTTON 8
; times the power button was pressed
const PW_SAID 9
const PW_ECERR 10
const PW_BATS 11
const PW_ROUND 12
static PWS 256

fn pw_get i -> i64
  s = static PWS
  ret s.u64[i]
endfn

fn pw_set i v
  s = static PWS
  s.u64[i] = v
endfn

; ---------------------------------------------------------------- the firmware's list of tables
; table number i of the list, 0 past its end
fn acpi_tab i -> i64 !hw
  rp = call acpi_rsdp
  if rp == 0
    ret 0
  end
  w = phys rp 36
  rs = ld32 w 4
  es = 4
  rev = ld8 w 15
  if rev u>= 2
    xs = ld64 w 3
    if xs != 0
      rs = xs
      es = 8
    end
  end
  if rs == 0
    ret 0
  end
  h = phys rs 8
  ln = ld32 h 1
  if ln u< 36
    ret 0
  end
  n = udiv(ln - 36, es)
  if i u>= n
    ret 0
  end
  k = rs + 36 + i * es
  aw = phys k 8
  a = ld32 aw 0
  if es == 8
    a = ld64 aw 0
  end
  ret a
endfn

; the AML of the table at ta into the interpreter, after what is there already (at bytes); how many bytes are there now
fn acpi_load1 ta at -> i64 !hw
  h = phys ta 36
  ln = ld32 h 1
  rev = ld8 h 8
  if ln u<= 36
    ret at
  end
  body = ln - 36
  if body u> AML_CODE - at
    ret at
  end
  src0 = ta + 36
  src = phys src0 body
  c = static AMC
  for i 0 body
    c[at + i] = src[i]
  end
  e = aml_load(at, body, rev)
  pw_set(PW_TABLES, pw_get(PW_TABLES) + 1)
  ret at + body
endfn

; the DSDT, then every SSDT in the firmware's order; how many tables
fn acpi_load_all -> i64 !hw
  aml_reset()
  pw_set(PW_TABLES, 0)
  fa = call acpi_table 0x50434146
  if fa == 0
    ret 0
  end
  da = call fadt_get fa 140 8
  if da == 0
    da = call fadt_get fa 40 4
  end
  if da == 0
    ret 0
  end
  at = acpi_load1(da, 0)
  i = 0
  loop
    t = acpi_tab(i)
    if t == 0 break
    h = phys t 8
    sig = ld32 h 0
    if sig == 0x54445353
      at = acpi_load1(t, at)
    end
    if sig == 0x54445350
      at = acpi_load1(t, at)
    end
    i += 1
    if i u> 255 break
  end
  ret pw_get(PW_TABLES)
endfn

; ---------------------------------------------------------------- the embedded controller
; A small computer of its own in every laptop: it charges the battery, reads the lid and the keys. Two ports, a command and a
; data port; a read is command 0x80 and the address, a write 0x81, the address and the value. Each step waits for the
; controller to be ready, and gives up after about a third of a second so that a missing controller cannot stop the thread.
fn ec_wait bit want -> i64 !hw
  cp = pw_get(PW_ECC)
  t0 = rdtsc
  loop
    s = inb cp
    if (s & bit) == want
      ret 1
    end
    late = call waited t0 1
    if late != 0
      ret 0
    end
    pause
  end
  ret 0
endfn

fn ec_fail
  pw_set(PW_ECERR, pw_get(PW_ECERR) + 1)
endfn

fn ec_rd a -> i64 !hw
  cp = pw_get(PW_ECC)
  dp = pw_get(PW_ECD)
  if cp == 0
    aerr(7)
    ret 0
  end
  ; a value left over from earlier is taken away first
  s = inb cp
  if (s & 1) != 0
    x = inb dp
  end
  if ec_wait(2, 0) == 0
    ec_fail()
    ret 0
  end
  outb cp 0x80
  if ec_wait(2, 0) == 0
    ec_fail()
    ret 0
  end
  outb dp a
  if ec_wait(1, 1) == 0
    ec_fail()
    ret 0
  end
  r = inb dp
  ret r
endfn

fn ec_wr a v !hw
  cp = pw_get(PW_ECC)
  dp = pw_get(PW_ECD)
  if cp == 0
    aerr(7)
    ret
  end
  if ec_wait(2, 0) == 0
    ec_fail()
    ret
  end
  outb cp 0x81
  if ec_wait(2, 0) == 0
    ec_fail()
    ret
  end
  outb dp a
  if ec_wait(2, 0) == 0
    ec_fail()
    ret
  end
  outb dp v
  x = ec_wait(2, 0)
endfn

; Where the controller's ports are: the ECDT table says, else the _CRS of the device with the id PNP0C09 (two port ranges, the
; data port first), else nowhere and the tables' controller fields cannot be read
fn ec_setup !hw
  pw_set(PW_ECD, 0)
  pw_set(PW_ECC, 0)
  t = call acpi_table 0x54444345
  if t != 0
    w = phys t 64
    sc = ld8 w 36
    sd = ld8 w 48
    ; each address is 8 bytes, 4 bytes into its 12-byte description (at 36 the command port's, at 48 the data port's)
    c = ld64 w 5
    d = ld64 w 6
    if sc == 1
      if sd == 1
        pw_set(PW_ECC, c & 0xffff)
        pw_set(PW_ECD, (d >> 32) & 0xffff)
        ret
      end
    end
  end
  n = aml_find(0, 0x090cd041, 0x39304330504e50)
  if n == 0
    ret
  end
  c = ns_child(n, 0x5352435f)
  if c == 0
    ret
  end
  aml_begin()
  h = aml_eval(c)
  if oty(h) != T_BUF
    ret
  end
  ; small resource descriptors: 0x47 a port range (8 bytes), 0x4b a fixed port (4 bytes), 0x79 the end
  ln = o(h, 1)
  i = 0
  got = 0
  while i u< ln
    tag = ob(h, i)
    if (tag & 0x80) != 0
      i += 3 + ob(h, i + 1) + (ob(h, i + 2) << 8)
    else
      port = 0
      if tag == 0x47
        port = ob(h, i + 2) | (ob(h, i + 3) << 8)
      end
      if tag == 0x4b
        port = ob(h, i + 1) | (ob(h, i + 2) << 8)
      end
      if port != 0
        if got == 0
          pw_set(PW_ECD, port)
        end
        if got == 1
          pw_set(PW_ECC, port)
        end
        got += 1
      end
      if tag == 0x79 break
      i += 1 + (tag & 7)
    end
  end
  if got u< 2
    pw_set(PW_ECD, 0)
    pw_set(PW_ECC, 0)
  end
endfn

; ---------------------------------------------------------------- what the interpreter asks of the machine
; where the kernel reaches physical address a; 0 for addresses AML has no business with (the kernel's own memory, page 0)
fn acpi_mem a -> i64 !hw
  if a u< 4096
    ret 0
  end
  if a u>= 0x100000
    de = dataend
    if a u< de
      ret 0
    end
  end
  pg = a & (0xfff ^ -1)
  m = call mmio_map pg 8192
  if m == 0
    ret 0
  end
  ret m + (a & 0xfff)
endfn

fn aml_hw_rd sp a wd -> i64 !hw
  if sp == 0
    m = acpi_mem(a)
    if m == 0
      aerr(7)
      ret 0
    end
    w = phys m 8
    r = 0
    if wd == 1
      r = ld8 w 0
    end
    if wd == 2
      r = ld16 w 0
    end
    if wd == 4
      r = ld32 w 0
    end
    if wd == 8
      r = ld64 w 0
    end
    ret r
  end
  if sp == 1
    r = 0
    if wd == 1
      r = inb a
    end
    if wd == 2
      r = inw a
    end
    if wd u>= 4
      r = inl a
      r = r & 0xffffffff
    end
    if wd == 8
      a2 = a + 4
      hi = inl a2
      r = r | (hi << 32)
    end
    ret r
  end
  if sp == 2
    bdf = a >> 16
    off = a & 0xffff
    if off u> 0xff
      ; beyond the first 256 bytes there is only the memory-mapped way, which this kernel does not use yet
      ret -1
    end
    r = 0
    for i 0 wd
      o2 = off + i
      x = call pci_r32 bdf o2
      x = (x >> ((o2 & 3) * 8)) & 0xff
      r = r | (x << (i * 8))
    end
    ret r
  end
  if sp == 3
    r = ec_rd(a & 0xff)
    ret r
  end
  if sp == 5
    f = call irq_save
    x = a & 0x7f
    outb 0x70 x
    r = inb 0x71
    call irq_restore f
    ret r
  end
  aerr(7)
  ret 0
endfn

fn aml_hw_wr sp a wd v !hw
  if sp == 0
    m = acpi_mem(a)
    if m == 0
      aerr(7)
      ret
    end
    w = phys m 8
    if wd == 1
      st8 w 0 v
    end
    if wd == 2
      st16 w 0 v
    end
    if wd == 4
      st32 w 0 v
    end
    if wd == 8
      st64 w 0 v
    end
    ret
  end
  if sp == 1
    if wd == 1
      outb a v
    end
    if wd == 2
      outw a v
    end
    if wd u>= 4
      outl a v
    end
    if wd == 8
      a2 = a + 4
      hi = v >> 32
      outl a2 hi
    end
    ret
  end
  if sp == 2
    bdf = a >> 16
    off = a & 0xffff
    if off u> 0xff
      ret
    end
    for i 0 wd
      o2 = off + i
      al = o2 & 0xfc
      sh = (o2 & 3) * 8
      x = call pci_r32 bdf al
      x = (x & ((0xff << sh) ^ -1)) | (((v >> (i * 8)) & 0xff) << sh)
      call pci_w32 bdf al x
    end
    ret
  end
  if sp == 3
    ec_wr(a & 0xff, v & 0xff)
    ret
  end
  if sp == 5
    f = call irq_save
    x = a & 0x7f
    outb 0x70 x
    outb 0x71 v
    call irq_restore f
    ret
  end
  aerr(7)
endfn

fn aml_sleep_ms n !hw
  t = (n + 9) / 10
  if t == 0
    t = 1
  end
  call sched_sleep t
endfn

fn aml_stall_us n !hw
  hz = pw_get(PW_TSC)
  want = udiv(hz, 1000000) * n
  t0 = rdtsc
  loop
    t = rdtsc
    if t - t0 u>= want break
    pause
  end
endfn

; time in tenths of a microsecond
fn aml_timer -> i64 !hw
  hz = pw_get(PW_TSC)
  t = rdtsc
  d = udiv(hz, 10000000)
  if d == 0
    d = 1
  end
  ret udiv(t, d)
endfn

fn aml_putc c !hw
  call putc c
endfn

; the first few errors go to the log, with the name of what was being run: on a new PC that is what tells what is missing
fn aml_said_err !hw
  n = pw_get(PW_SAID)
  pw_set(PW_SAID, n + 1)
  if n u>= 8
    ret
  end
  f = call irq_save
  call pr_ACPI_ERR
  aml_put_dec(ax(X_LASTERR))
  aml_putc(32)
  aml_put_path(ax(X_BLKEND))
  aml_putc(32)
  aml_put_hex(ax(X_LASTPC))
  call knl
  call irq_restore f
endfn

; ---------------------------------------------------------------- the power button
; In the FADT: the port of the "PM1 event" registers. Bit 8 of the status says the button was pressed, and stays until a 1 is
; written to it. A PC built without these registers ("hardware reduced") reports its button another way, not read here yet.
fn pwrbtn_setup !hw
  pw_set(PW_EVT, 0)
  fa = call acpi_table 0x50434146
  if fa == 0
    ret
  end
  fl = call fadt_get fa 112 4
  if (fl & 0x100000) != 0
    ret
  end
  p = call pm1_port fa 56 148
  if p == 0
    ret
  end
  pw_set(PW_EVT, p)
  ; what was pressed before now (to switch the PC on) does not count
  outw p 0x100
endfn

; 1 when the button was pressed since the last call
fn pwrbtn_poll -> i64 !hw
  p = pw_get(PW_EVT)
  if p == 0
    ret 0
  end
  s = inw p
  if (s & 0x100) == 0
    ret 0
  end
  outw p 0x100
  pw_set(PW_BUTTON, pw_get(PW_BUTTON) + 1)
  ret 1
endfn

; The firmware may still own the power registers: ask for them (the same request kernel/power.p makes before power off)
fn acpi_enable !hw
  fa = call acpi_table 0x50434146
  if fa == 0
    ret
  end
  fl = call fadt_get fa 112 4
  if (fl & 0x100000) != 0
    ret
  end
  pa = call pm1_port fa 64 172
  if pa == 0
    ret
  end
  v = inw pa
  if (v & 1) != 0
    ret
  end
  sm = call fadt_get fa 48 4
  b = fa + 52
  en = call a_r8 b
  if sm == 0
    ret
  end
  if en == 0
    ret
  end
  outb sm en
  t0 = rdtsc
  loop
    v = inw pa
    if (v & 1) != 0 break
    late = call waited t0 8
    if late != 0 break
  end
endfn

; ---------------------------------------------------------------- the power thread
; cycles of the processor's counter in a second: what the processor says, else measured against the scheduler's clock
fn acpi_tsc !hw
  hz = call tsc_hz_cpuid
  if hz == 0
    t0 = rdtsc
    call sched_sleep 10
    t1 = rdtsc
    hz = (t1 - t0) * 10
  end
  if hz u< 1000000
    hz = 1000000
  end
  pw_set(PW_TSC, hz)
endfn

; one line for the log: tables, names, errors, batteries. The marker "ACPI:" is what the tests wait for
fn acpi_report !hw
  f = call irq_save
  call pr_ACPI_HEAD
  aml_put_dec(pw_get(PW_TABLES))
  call pr_ACPI_NAMES
  aml_put_dec(ax(X_NN))
  call pr_ACPI_ERRS
  aml_put_dec(ax(X_ERRS))
  call pr_ACPI_BATS
  aml_put_dec(pw_get(PW_BATS))
  call knl
  call irq_restore f
endfn

; the battery as one line: present percent state rate remaining full mains minutes lid
fn bat_report !hw
  f = call irq_save
  call pr_ACPI_BAT
  for i 0 12
    aml_putc(32)
    x = bat_get(i)
    if x < 0
      aml_putc(45)
      x = 0 - x
    end
    aml_put_dec(x)
  end
  call knl
  call irq_restore f
endfn

; load the tables and start what they describe. A PC whose tables describe neither a battery nor a lid is left alone: none
; of its firmware's methods are run, and it only gets its power button read
fn acpi_start !hw
  acpi_tsc()
  pw_set(PW_READY, 0)
  pw_set(PW_BATS, 0)
  p = 0x6970636e6f6e
  x = call cmd_has p 6
  if x != 0
    pw_set(PW_READY, 2)
    ret
  end
  n = acpi_load_all()
  if n == 0
    pw_set(PW_READY, 2)
    pwrbtn_setup()
    ret
  end
  acpi_enable()
  pwrbtn_setup()
  nb = bat_scan()
  pw_set(PW_BATS, nb)
  d = static BATD
  if nb + d.u64[6] != 0
    ec_setup()
    acpi_bringup()
    x = bat_poll()
  end
  pw_set(PW_NAMES, ax(X_NN))
  pw_set(PW_ERRS, ax(X_ERRS))
  pw_set(PW_READY, 1)
  acpi_report()
endfn

; ---------------------------------------------------------------- boot test (kernel switch `acpitest`, tests/test_battery.py)
; loads the tables, prints what it found and five readings of the battery a second apart
fn acpi_tests !hw
  p = 0x7473657469706361
  x = call cmd_has p 8
  if x == 0
    ret
  end
  acpi_start()
  for i 0 5
    if pw_get(PW_READY) == 1
      x = bat_poll()
    end
    bat_report()
    call sched_sleep 100
  end
  call kexit 0
endfn
