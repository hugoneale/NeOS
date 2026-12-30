; KESTREL, "Sparkplug" (drivers): diagnoses driver failures, switches drivers on and off, and drafts new drivers.
;
; Drafting is deliberately NOT done by the language model. The model picks the tool; the draft comes from a template that takes every
; register offset, width and name from the devid description it was given, so a draft cannot contain a register nobody described
; (the prompt pack's rule: do not invent register offsets). A draft is never loaded. It is checked (ap_check), gated by GREMLIN
; (ag_gate_tool), and only after the user approves does stage_driver copy it into the staging buffer for the INACTIVE slot.

static AG_DRV 512
static AG_DEV 512
; per driver, once the booted system feeds the table: word i 1 (the kernel's modules are the source), word 8 + i what Sparkplug
; asked of the kernel (1 take it out, 2 load it)
static AG_DRVK 128

; AG_DRV: 8 drivers x 8 words: 0 vend | devid << 16, 1 state (0 off, 1 on, 2 crashed and kept off, 3 off for missing firmware),
; 2 crash count, 3 4 name, 5 firmware file name (first 8 bytes), 6 rip of the last crash, 7 firmware file name (next 8 bytes)
fn akd_def i:i64 id:i64 w0:i64 w1:i64 state:i64 fw0:i64
  d = static AG_DRV
  b = shl i 3
  st64 d b id
  j = add b 1
  st64 d j state
  j = add b 2
  st64 d j 0
  j = add b 3
  st64 d j w0
  j = add b 4
  st64 d j w1
  j = add b 5
  st64 d j fw0
endfn

fn akd_fw1 i:i64 w:i64
  d = static AG_DRV
  b = shl i 3
  j = add b 7
  st64 d j w
endfn

; host, in the booted system: module i as the kernel has it. Its name, whether it is loaded (state 1), known but out (0) or left
; down after it kept ending (2), how often it was started again and where its last fault was
fn akd_feed i:i64 w0:i64 state:i64 again:i64 rip:i64
  d = static AG_DRV
  k = static AG_DRVK
  b = shl i 3
  j = add b 1
  st64 d j state
  j = add b 2
  st64 d j again
  j = add b 3
  st64 d j w0
  j = add b 4
  st64 d j 0
  j = add b 6
  st64 d j rip
  st64 k i 1
endfn

; what Sparkplug asked for on driver i, taken: 0 nothing, 1 take it out, 2 load it
fn akd_want i:i64 -> i64
  k = static AG_DRVK
  j = add 8 i
  v = ld64 k j
  st64 k j 0
  ret v
endfn

; host: a driver crashed (the crash record the kernel keeps)
fn akd_crash i:i64 rip:i64
  d = static AG_DRV
  b = shl i 3
  j = add b 2
  c = ld64 d j
  c = add c 1
  st64 d j c
  j = add b 1
  st64 d j 2
  j = add b 6
  st64 d j rip
endfn

fn akd_crashes i:i64 -> i64
  if lt i 0
    ret 0
  end
  if ge i 8
    ret 0
  end
  d = static AG_DRV
  b = shl i 3
  j = add b 2
  c = ld64 d j
  ret c
endfn

fn akd_state i:i64 -> i64
  d = static AG_DRV
  b = shl i 3
  j = add b 1
  c = ld64 d j
  ret c
endfn

fn akd_exists i:i64 -> i64
  if lt i 0
    ret 0
  end
  if ge i 8
    ret 0
  end
  d = static AG_DRV
  b = shl i 3
  j = add b 3
  w = ld64 d j
  if eq w 0
    ret 0
  end
  ret 1
endfn

fn ak_drv_name i:i64
  d = static AG_DRV
  b = shl i 3
  j = add b 3
  w0 = ld64 d j
  j = add b 4
  w1 = ld64 d j
  call ao_name w0 w1
endfn

; explain a driver from its crash record and firmware needs. Returns its state.
fn ak_diagnose a:i64 -> i64
  ex = call akd_exists a
  if eq ex 0
    call ao_msg M_R_NODRV
    ret -1
  end
  d = static AG_DRV
  b = shl a 3
  st = call akd_state a
  cr = call akd_crashes a
  call ao_msg M_R_DRV
  call ak_drv_name a
  if gt cr 0
    call ao_msg M_R_CRASHED
    call ao_dec cr
    call ao_msg M_R_TIMES
    j = add b 6
    rip = ld64 d j
    call ao_hex rip 16
    call ao_msg M_R_KEEPOFF
  else
    if eq st 3
      call ao_msg M_R_OFF
      call ao_msg M_R_FW
      j = add b 5
      f0 = ld64 d j
      j = add b 7
      f1 = ld64 d j
      call ao_name f0 f1
      call ao_msg M_R_FWPUT
    else
      if eq st 1
        call ao_msg M_R_ON
      else
        call ao_msg M_R_OFF
      end
      call ao_msg M_R_DRVOK
    end
  end
  call ao_nl
  ret st
endfn

; driver a: b = 0 off, 1 on, 2 status. Returns the new state.
fn ak_modprobe a:i64 b:i64 -> i64
  ex = call akd_exists a
  if eq ex 0
    call ao_msg M_R_NODRV
    ret -1
  end
  d = static AG_DRV
  bs = shl a 3
  j = add bs 1
  kk = static AG_DRVK
  live = ld64 kk a
  if ne live 0
    if ult b 2
      ; the kernel takes it out or loads it; the table shows what came of it at the next look
      w = add b 1
      q = add 8 a
      st64 kk q w
      if eq b 0
        call ao_msg M_R_MODASKOFF
      else
        call ao_msg M_R_MODASKON
      end
      call ak_drv_name a
      call ao_nl
      st = ld64 d j
      ret st
    end
  end
  if eq b 0
    st64 d j 0
  end
  if eq b 1
    st64 d j 1
  end
  call ao_msg M_R_DRV
  call ak_drv_name a
  st = ld64 d j
  if eq st 1
    call ao_msg M_R_ON
  else
    call ao_msg M_R_OFF
  end
  call ao_nl
  ret st
endfn

; ---------------------------------------------------------------- the devid description
; AG_DEV words: 0 vend, 1 devid, 2 class, 3 BAR number, 4 register count, 5 6 driver name (up to 12 lower-case letters, digits, _)
; registers from word 8, 6 words each: offset, width in bits (8, 16, 32), access (0 read only, 1 read and write, 2 write only), name (2 words)
fn akd_dev_set vend:i64 devid:i64 cls:i64 bar:i64 w0:i64 w1:i64
  d = static AG_DEV
  st64 d 0 vend
  st64 d 1 devid
  st64 d 2 cls
  st64 d 3 bar
  st64 d 4 0
  st64 d 5 w0
  st64 d 6 w1
endfn

fn akd_dev_reg off:i64 width:i64 acc:i64 w0:i64 w1:i64
  d = static AG_DEV
  n = ld64 d 4
  if ge n 8
    ret
  end
  b = mul n 6
  b = add b 8
  st64 d b off
  j = add b 1
  st64 d j width
  j = add b 2
  st64 d j acc
  j = add b 3
  st64 d j w0
  j = add b 4
  st64 d j w1
  n = add n 1
  st64 d 4 n
endfn

; a name is safe when it is 1 to 12 bytes: lower-case letters, digits and underscore, starting with a letter
fn ak_name_ok w0:i64 w1:i64 -> i64
  cnt = 0
  for i 0 16
    w = w0
    k = i
    if ge i 8
      w = w1
      k = sub i 8
    end
    s = shl k 3
    c = shr w s
    c = and c 255
    if eq c 0
      break
    end
    cnt = add cnt 1
    ok = 0
    if ge c 97
      if le c 122
        ok = 1
      end
    end
    if ne i 0
      if ge c 48
        if le c 57
          ok = 1
        end
      end
      if eq c 95
        ok = 1
      end
    end
    if eq ok 0
      ret 0
    end
  end
  if eq cnt 0
    ret 0
  end
  if gt cnt 12
    ret 0
  end
  ret 1
endfn

fn ak_fail m:i64
  call ao_reset
  call ao_msg M_R_BADDESC
  call ao_msg m
  call ao_c 41
  call ao_nl
endfn

; the dev name followed by a suffix message
fn ak_dn k:i64
  d = static AG_DEV
  w0 = ld64 d 5
  w1 = ld64 d 6
  call ao_name w0 w1
  if ne k 0
    call ao_msg k
  end
endfn

fn ak_reg_name i:i64
  d = static AG_DEV
  b = mul i 6
  b = add b 8
  j = add b 3
  w0 = ld64 d j
  j = add b 4
  w1 = ld64 d j
  call ao_name w0 w1
endfn

; the register's load or store: width and element index (offset / bytes)
fn ak_idx off:i64 width:i64 -> i64
  v = udiv off 1
  if eq width 16
    v = udiv off 2
  end
  if eq width 32
    v = udiv off 4
  end
  ret v
endfn

; write the draft into AG_SRC. Returns its length, or 0 with the reason in the report.
fn ak_draft -> i64
  d = static AG_DEV
  w0 = ld64 d 5
  w1 = ld64 d 6
  ok = call ak_name_ok w0 w1
  if eq ok 0
    call ak_fail M_R_NONAME
    ret 0
  end
  nr = ld64 d 4
  if eq nr 0
    call ak_fail M_R_NOREG
    ret 0
  end
  for i 0 nr
    b = mul i 6
    b = add b 8
    off = ld64 d b
    j = add b 1
    wd = ld64 d j
    j = add b 3
    r0 = ld64 d j
    j = add b 4
    r1 = ld64 d j
    ok = call ak_name_ok r0 r1
    if eq ok 0
      call ak_fail M_R_NONAME
      ret 0
    end
    okw = 0
    if eq wd 8
      okw = 1
    end
    if eq wd 16
      okw = 1
    end
    if eq wd 32
      okw = 1
    end
    if eq okw 0
      call ak_fail M_R_WIDTH
      ret 0
    end
    by = shr wd 3
    rm = urem off by
    if ne rm 0
      call ak_fail M_R_ALIGN
      ret 0
    end
    end0 = add off by
    if ugt end0 4096
      call ak_fail M_R_ALIGN
      ret 0
    end
  end
  vend = ld64 d 0
  devid = ld64 d 1
  cls = ld64 d 2
  bar = ld64 d 3
  if ugt bar 5
    call ak_fail M_R_NOREG
    ret 0
  end
  call ao_reset
  call ao_msg M_C_DRAFT
  call ao_nl
  call ao_msg M_C_DEV
  call ao_hex vend 4
  call ao_c 58
  call ao_hex devid 4
  call ao_c 32
  call ao_hex cls 2
  call ao_nl
  call ao_msg M_C_BAR
  call ao_dec bar
  call ao_nl
  call ao_msg M_C_STATIC
  call ak_dn M_C_WORDS
  call ao_nl
  call ao_msg M_C_WORDSDOC
  call ao_nl
  call ao_nl
  call ao_msg M_C_HW1
  call ao_nl
  call ao_msg M_C_FN
  call ak_dn M_C_PROBE
  call ao_nl
  call ao_msg M_C_PROBEBODY1
  call ao_c 48
  call ao_c 120
  call ao_hex devid 4
  call ao_hex vend 4
  call ao_c 32
  call ao_c 48
  call ao_nl
  call ao_msg M_C_RET_BDF
  call ao_nl
  call ao_msg M_C_ENDFN
  call ao_nl
  call ao_nl
  call ao_msg M_C_HW2
  call ao_nl
  call ao_msg M_C_FN
  call ak_dn M_C_INIT
  call ao_nl
  call ao_msg M_C_INITBODY1
  call ao_dec bar
  call ao_nl
  call ao_msg M_C_INITBODY2
  call ak_dn M_C_INITBODY3
  call ao_nl
  call ao_msg M_C_ENDFN
  call ao_nl
  for i 0 nr
    call ak_reg_fn i
  end
  call ao_nl
  n = call ag_out_len
  o = static AG_OUT
  src = static AG_SRC
  if ge n 8000
    call ak_fail M_R_NOREG
    ret 0
  end
  for i 0 n
    c = ld8 o i
    st8 src i c
  end
  call ag_s AGS_DRAFTN n
  call ag_s AGS_GATE 0
  ret n
endfn

; the read and write functions of register i
fn ak_reg_fn i:i64
  d = static AG_DEV
  b = mul i 6
  b = add b 8
  off = ld64 d b
  j = add b 1
  wd = ld64 d j
  j = add b 2
  acc = ld64 d j
  ix = call ak_idx off wd
  call ao_nl
  if ne acc 2
    call ao_msg M_C_HW3
    call ao_nl
    if eq acc 0
      call ao_msg M_C_RO
      call ao_nl
    end
    call ao_msg M_C_FN
    call ak_dn M_C_R
    call ak_reg_name i
    call ao_msg M_C_RTAIL
    call ao_nl
    call ao_msg M_C_BODY1
    call ak_dn M_C_BODY2
    call ao_nl
    call ao_msg M_C_LD
    call ao_dec wd
    call ao_msg M_C_LDX
    call ao_dec ix
    call ao_nl
    call ao_msg M_C_RETV
    call ao_nl
    call ao_msg M_C_ENDFN
    call ao_nl
  end
  if ne acc 0
    call ao_nl
    call ao_msg M_C_HW3
    call ao_nl
    if eq acc 2
      call ao_msg M_C_WO
      call ao_nl
    end
    call ao_msg M_C_FN
    call ak_dn M_C_W
    call ak_reg_name i
    call ao_msg M_C_WTAIL
    call ao_nl
    call ao_msg M_C_BODY1
    call ak_dn M_C_BODY2
    call ao_nl
    call ao_msg M_C_ST
    call ao_dec wd
    call ao_msg M_C_STX
    call ao_dec ix
    call ao_msg M_C_STV
    call ao_nl
    call ao_msg M_C_ENDFN
    call ao_nl
  end
endfn

; draft_driver: builds the draft, checks it with ap_check, reports. Returns the draft length, 0 when refused.
fn ak_draft_tool -> i64
  n = call ak_draft
  if eq n 0
    ret 0
  end
  src = static AG_SRC
  s = slice src 0 n
  e = call ap_check s
  if ne e 0
    ; a template bug: never hand out a draft that fails its own checker
    call ag_s AGS_DRAFTN 0
    call ao_reset
    call ao_msg M_R_GATENO
    call ao_msg M_R_ERRLINE
    el = call ag_g AGS_EL
    call ao_dec el
    call ao_nl
    call ag_s AGS_FAULT 1
    ret 0
  end
  call ao_reset
  call ao_msg M_R_DRAFTED
  call ak_dn 0
  call ao_c 58
  call ao_c 32
  call ao_dec n
  call ao_msg M_R_BYTES
  call ao_nl
  ret n
endfn

; stage_driver: copies the gated draft into the staging buffer (the inactive slot). Refuses without a gate pass or after any change.
fn ak_stage_tool -> i64
  n = call ag_g AGS_DRAFTN
  g = call ag_g AGS_GATE
  if eq n 0
    call ao_msg M_R_NODRAFT
    ret 0
  end
  src = static AG_SRC
  s = slice src 0 n
  h = call ag_fnv s
  hg = call ag_g AGS_DHASH
  if ne g 1
    call ao_msg M_R_NOGATE
    call ao_nl
    ret 0
  end
  if ne h hg
    call ao_msg M_R_DRAFTCHG
    call ao_nl
    ret 0
  end
  st = static AG_STAGE
  for i 0 n
    c = ld8 src i
    st8 st i c
  end
  call ag_s AGS_STAGEDN n
  call ao_msg M_R_STAGED
  call ak_dn 0
  call ao_nl
  ret n
endfn

; the staged driver source (what an update to the inactive slot would carry)
fn ak_staged_len -> i64
  v = call ag_g AGS_STAGEDN
  ret v
endfn

fn ak_draft_len -> i64
  v = call ag_g AGS_DRAFTN
  ret v
endfn

; host test hook: a deliberately damaged draft (the byte at i is replaced), as if someone edited it after the gate
fn ak_draft_poke i:i64 v:i64
  src = static AG_SRC
  st8 src i v
endfn
