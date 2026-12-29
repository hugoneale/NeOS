; The battery, the mains adapter and the lid, as the PC's ACPI tables describe them (kernel/aml.p runs the methods).
; No hardware here: the kernel's power thread (kernel/acpi.p) and the Linux test bench (tests/aml_host.p) both call bat_scan
; once and bat_poll whenever they want fresh values.
; BATD words: 0 battery devices found (at most 4), 1 to 4 their nodes, 5 the mains adapter's node, 6 the lid's node
static BATD 64
; BATV: what the last bat_poll found
const BV_PRESENT 0
; batteries that are in the machine now
const BV_PCT 1
; 0 to 100, or -1 when it cannot be worked out
const BV_STATE 2
; bit 0 discharging, bit 1 charging, bit 2 critical (as _BST gives them)
const BV_RATE 3
const BV_REMAIN 4
const BV_FULL 5
const BV_DESIGN 6
const BV_VOLT 7
; mW and mWh (unit 0) or mA and mAh (unit 1); -1 where the battery does not say
const BV_UNIT 8
const BV_AC 9
; 1 on mains, 0 on battery, -1 when the tables have no adapter
const BV_MIN 10
; minutes until empty (discharging) or full (charging), -1 when not known
const BV_LID 11
; 1 open, 0 closed, -1 no lid
const BV_POLLS 12
const BV_ERRS 13
static BATV 128

fn bat_get i -> i64
  v = static BATV
  ret v.u64[i]
endfn

fn bat_set i x
  v = static BATV
  v.u64[i] = x
endfn

; element i of package h as a number; -1 when it is not there, not a number, or the battery's "unknown" (all 32 bits set)
fn pk_num h i -> i64 !hw
  if oty(h) != T_PKG
    ret -1
  end
  if i u>= o(h, 1)
    ret -1
  end
  e = o(h, 2 + i)
  t = oty(e)
  if t != T_INT
    if t != T_REF
      if t != T_BUF
        ret -1
      end
    end
  end
  r = to_int(e)
  if ax(X_ERR) != 0
    ret -1
  end
  r = r & 0xffffffff
  if r == 0xffffffff
    ret -1
  end
  ret r
endfn

; look for the devices; how many batteries the tables describe
fn bat_scan -> i64 !hw
  d = static BATD
  for i 0 8
    d.u64[i] = 0
  end
  n = 0
  at = 0
  loop
    at = aml_find(at, 0x0a0cd041, 0x41304330504e50)
    if at == 0 break
    n += 1
    d.u64[n] = at
    if n u>= 4 break
  end
  d.u64[0] = n
  d.u64[5] = aml_find(0, -1, 0x3330303049504341)
  d.u64[6] = aml_find(0, 0x0d0cd041, 0x44304330504e50)
  for i 0 16
    bat_set(i, -1)
  end
  bat_set(BV_PRESENT, 0)
  bat_set(BV_STATE, 0)
  bat_set(BV_POLLS, 0)
  bat_set(BV_ERRS, 0)
  ret n
endfn

; one battery (its node): what it is and how it is, into BAT1: 0 state or -1 when it did not answer, 1 rate, 2 remaining,
; 3 voltage, 4 unit, 5 design capacity, 6 capacity when last full
static BAT1 64
fn bat_one node !hw
  b = static BAT1
  for i 0 8
    b.u64[i] = -1
  end
  ; what the battery is: _BIX (newer) has one more value in front than _BIF
  c = ns_child(node, 0x5849425f)
  h = 0
  if c != 0
    aml_begin()
    h = aml_eval(c)
    b.u64[4] = pk_num(h, 1)
    b.u64[5] = pk_num(h, 2)
    b.u64[6] = pk_num(h, 3)
  end
  if oty(h) != T_PKG
    c = ns_child(node, 0x4649425f)
    if c != 0
      aml_begin()
      h = aml_eval(c)
      b.u64[4] = pk_num(h, 0)
      b.u64[5] = pk_num(h, 1)
      b.u64[6] = pk_num(h, 2)
    end
  end
  ; how it is: _BST
  c = ns_child(node, 0x5453425f)
  if c != 0
    aml_begin()
    h = aml_eval(c)
    b.u64[0] = pk_num(h, 0)
    b.u64[1] = pk_num(h, 1)
    b.u64[2] = pk_num(h, 2)
    b.u64[3] = pk_num(h, 3)
  end
endfn

; ask the tables how things are now; how many batteries are in the machine
fn bat_poll -> i64 !hw
  d = static BATD
  b = static BAT1
  n = d.u64[0]
  present = 0
  remain = 0
  full = 0
  dcap = 0
  rate = 0
  state = 0
  known = 1
  e0 = ax(X_ERRS)
  bat_set(BV_VOLT, -1)
  bat_set(BV_UNIT, -1)
  for i 0 n
    node = d.u64[1 + i]
    sta = aml_int(node, 0x4154535f, 0x1f)
    if (sta & 0x10) != 0
      bat_one(node)
      if b.u64[0] >= 0
        present += 1
        state = state | (b.u64[0] & 7)
        bat_set(BV_UNIT, b.u64[4])
        bat_set(BV_VOLT, b.u64[3])
        f = b.u64[6]
        ds = b.u64[5]
        rm = b.u64[2]
        rt = b.u64[1]
        if f <= 0
          f = ds
        end
        if rm < 0
          known = 0
        end
        if f <= 0
          known = 0
        end
        if known != 0
          remain += rm
          full += f
        end
        if ds > 0
          dcap += ds
        end
        if rt > 0
          ; some firmware gives the rate while discharging as a negative 16-bit number
          if rt u>= 0x8000
            if rt u< 0x10000
              rt = 0x10000 - rt
            end
          end
          rate += rt
        end
      end
    end
  end
  bat_set(BV_PRESENT, present)
  bat_set(BV_STATE, state)
  pct = -1
  mins = -1
  if present != 0
    if known != 0
      if full > 0
        pct = udiv(remain * 100 + full / 2, full)
        if pct > 100
          pct = 100
        end
        if rate > 0
          if (state & 1) != 0
            mins = udiv(remain * 60, rate)
          end
          if (state & 2) != 0
            if full > remain
              mins = udiv((full - remain) * 60, rate)
            end
          end
        end
      end
    end
    bat_set(BV_RATE, rate)
    bat_set(BV_REMAIN, remain)
    bat_set(BV_FULL, full)
    bat_set(BV_DESIGN, dcap)
  else
    bat_set(BV_RATE, -1)
    bat_set(BV_REMAIN, -1)
    bat_set(BV_FULL, -1)
    bat_set(BV_DESIGN, -1)
  end
  bat_set(BV_PCT, pct)
  bat_set(BV_MIN, mins)
  ac = -1
  if d.u64[5] != 0
    ac = aml_int(d.u64[5], 0x5253505f, -1)
    if ac > 0
      ac = 1
    end
  end
  bat_set(BV_AC, ac)
  lid = -1
  if d.u64[6] != 0
    lid = aml_int(d.u64[6], 0x44494c5f, -1)
    if lid > 0
      lid = 1
    end
  end
  bat_set(BV_LID, lid)
  bat_set(BV_POLLS, bat_get(BV_POLLS) + 1)
  bat_set(BV_ERRS, bat_get(BV_ERRS) + ax(X_ERRS) - e0)
  ret present
endfn

; After the tables are loaded: every device is told it is there, and every embedded controller that its region can be used
; (_REG 3 1). Firmware keeps a flag for that, and answers "no battery" until it is set
fn acpi_bringup !hw
  aml_init_all()
  at = 0
  loop
    at = aml_find(at, 0x090cd041, 0x39304330504e50)
    if at == 0 break
    c = ns_child(at, 0x4745525f)
    if c != 0
      aml_begin()
      aml_arg(0, 3)
      aml_arg(1, 1)
      h = aml_eval(c)
    end
  end
endfn
