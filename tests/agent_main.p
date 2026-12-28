; Bedrock agent tests: runs the harness and every agent as a Linux program and prints what happened. tests/test_agents.py reads the output.
;   V id value   a number          R id ... .   a report (AG_OUT)          S ... .   the drafted driver source
; Names in @w0:name@ / @w1:name@ are replaced by the packed 16-byte name (P-Type has no string literals).
static TO 65536
static TS 64

fn to_c c:i64
  s = static TS
  n = ld64 s 0
  if lt n 65000
    o = static TO
    st8 o n c
    n = add n 1
    st64 s 0 n
  end
endfn

fn to_dec v:i64
  x = v
  if lt x 0
    call to_c 45
    x = sub 0 x
  end
  if eq x 0
    call to_c 48
    ret
  end
  t = static TS
  k = 0
  while ne x 0
    d = urem x 10
    j = add 8 k
    st8 t j d
    x = udiv x 10
    k = add k 1
  end
  while gt k 0
    k = sub k 1
    j = add 8 k
    d = ld8 t j
    d = add d 48
    call to_c d
  end
endfn

fn val id:i64 v:i64 !os
  call to_c 86
  call to_c 32
  call to_dec id
  call to_c 32
  call to_dec v
  call to_c 10
  call flush
endfn

fn rep id:i64 !os
  call to_c 82
  call to_c 32
  call to_dec id
  call to_c 10
  n = call ag_out_len
  o = static AG_OUT
  for i 0 n
    c = ld8 o i
    call to_c c
  end
  call to_c 10
  call to_c 46
  call to_c 10
endfn

fn dump_src
  call to_c 83
  call to_c 10
  n = call ak_draft_len
  o = static AG_SRC
  for i 0 n
    c = ld8 o i
    call to_c c
  end
  call to_c 10
  call to_c 46
  call to_c 10
endfn

fn flush !os
  s = static TS
  n = ld64 s 0
  o = static TO
  p = 0
  while lt p n
    q = sub n p
    w = slice o p q
    r = syscall 1 1 w
    if le r 0
      ret
    end
    p = add p r
  end
  st64 s 0 0
endfn

; put message k into the kernel log ring
fn klog_msg k:i64
  n = call ag_msg k
  m = static AG_MSG
  for i 0 n
    c = ld8 m i
    call ag_klog_put c
  end
endfn

fn run1 agent:i64 tool:i64 a:i64 b:i64 -> i64
  call ag_task_begin agent
  call ag_script_add tool a b
  r = call ag_run agent
  ret r
endfn

fn main -> i64 !os
  call ag_init
  ; ---- 1 the harness with the sample agent: wake, task, tool call, result, sleep
  call flush
  call val 1 0
  r = call ag_wake AG_ECHO
  call val 2 r
  st = call ag_state AG_ECHO
  call val 3 st
  r = call run1 AG_ECHO TL_ECHO 7 0
  call val 4 r
  r = call ag_result
  call val 5 r
  call rep 6
  call ag_sleep AG_ECHO
  st = call ag_state AG_ECHO
  call val 7 st
  ; a sleeping agent cannot act
  r = call ag_call AG_ECHO TL_ECHO 1 0
  call val 8 r
  ; ---- 2 budget exhaustion stops cleanly (budget 6)
  call flush
  r = call ag_wake AG_ECHO
  call ag_task_begin AG_ECHO
  for i 0 10
    call ag_script_add TL_ECHO i 0
  end
  r = call ag_run AG_ECHO
  call val 10 r
  r = call aga AG_ECHO AGA_USED
  call val 11 r
  ; ---- 3 a crashing tool is contained, the next task still runs
  call flush
  call ag_task_begin AG_ECHO
  call ag_script_add TL_CRASH 0 0
  call ag_script_add TL_ECHO 5 0
  r = call ag_run AG_ECHO
  call val 12 r
  r = call ag_panic_line
  mq = sub r M_P_ECHO
  call val 13 mq
  r = call aga AG_ECHO AGA_FAIL
  call val 14 r
  r = call run1 AG_ECHO TL_ECHO 9 0
  call val 15 r
  r = call ag_result
  call val 16 r
  ; ---- 4 mandates and ownership
  call flush
  r = call ag_call AG_ECHO TL_DANGER 0 0
  call val 20 r
  r = call ag_call AG_ECHO TL_JOURNAL 3 0
  call val 21 r
  call ag_sleep AG_ECHO
  ; ---- 5 the memory pool: echo 16 + quack 96 + gremlin 96 + wrench 64 + herald 32 = 304 of 320, sparkplug 128 does not fit
  call flush
  r = call ag_wake AG_QUACK
  call val 30 r
  r = call ag_wake AG_GREMLIN
  call val 31 r
  r = call ag_wake AG_WRENCH
  call val 32 r
  r = call ag_wake AG_HERALD
  call val 33 r
  r = call ag_wake AG_KESTREL
  call val 34 r
  r = call ag_mem_used
  call val 35 r
  call ag_sleep AG_WRENCH
  r = call ag_wake AG_KESTREL
  call val 36 r
  call ag_sleep AG_WRENCH
  r = call ag_wake AG_WRENCH
  call val 37 r

  ; ---- 6 QUACK: a real panic bundle in the log, a symbol table and two manifests
  call flush
  call klog_msg M_X_BOOT1
  call klog_msg M_X_BOOT2
  call klog_msg M_X_BOOT3
  call klog_msg M_X_PANIC
  call aq_sym_add 0x204900 0x204c00 @w0:nvme_exec@ @w1:nvme_exec@
  call aq_sym_add 0x203000 0x203400 @w0:sched_tick@ @w1:sched_tick@
  call aq_man_set 0 0 @w0:sched.p@ @w1:sched.p@ 11
  call aq_man_set 0 1 @w0:nvme.p@ @w1:nvme.p@ 22
  call aq_man_set 0 2 @w0:pci.p@ @w1:pci.p@ 33
  call aq_man_set 1 0 @w0:sched.p@ @w1:sched.p@ 11
  call aq_man_set 1 1 @w0:nvme.p@ @w1:nvme.p@ 99
  call aq_man_set 1 2 @w0:pci.p@ @w1:pci.p@ 33
  call aq_man_set 1 3 @w0:e1000.p@ @w1:e1000.p@ 44
  r = call run1 AG_QUACK TL_JOURNAL 4 0
  call val 40 r
  call rep 41
  r = call run1 AG_QUACK TL_REPRO 0 0
  call val 42 r
  call rep 43
  r = call run1 AG_QUACK TL_BISECT 0 0
  call val 44 r
  call rep 45

  ; ---- 7 GREMLIN: self tests, fuzzing, the gate
  call flush
  r = call run1 AG_GREMLIN TL_TESTRUN 0 0
  call val 50 r
  call rep 51
  r = call ag_result
  call val 52 r
  r = call run1 AG_GREMLIN TL_FUZZ 1 400
  call val 53 r
  r = call ag_result
  call val 54 r
  r = call run1 AG_GREMLIN TL_FUZZ 2 400
  call val 55 r
  r = call ag_result
  call val 56 r
  r = call run1 AG_GREMLIN TL_FUZZ 3 100
  call val 57 r
  call rep 58
  call ag_fuzz_seed_bug
  r = call run1 AG_GREMLIN TL_FUZZ 3 3000
  r = call ag_result
  call val 59 r
  call rep 60
  r = call ag_g AGS_GATE
  call val 61 r
  r = call run1 AG_GREMLIN TL_GATE 0 0
  call rep 62

  ; ---- 8 WRENCH: services, a signed-by-hash bundle, a sandbox profile
  call flush
  call aw_svc_def 0 @w0:netd@ @w1:netd@ 1 4096
  call aw_svc_def 1 @w0:storaged@ @w1:storaged@ 2 8192
  call aw_svc_def 2 @w0:audiod@ @w1:audiod@ 0 2048
  r = call run1 AG_WRENCH TL_SVCSTAT -1 0
  call val 70 r
  call rep 71
  r = call run1 AG_WRENCH TL_SVCRESTART 1 0
  call val 72 r
  call rep 73
  r = call aw_svc_state 1
  call val 74 r
  ; the bundle: name, permissions and 104 bytes of payload; its SHA-256 is staged as the expected hash
  for i 0 128
    call aw_bundle_byte i 0
  end
  call aw_bundle_byte 0 99
  call aw_bundle_byte 1 97
  call aw_bundle_byte 2 108
  call aw_bundle_byte 3 99
  call aw_bundle_byte 16 2
  call aw_bundle_byte 100 77
  pk = static AG_PKG
  pp = slice pk 64 128
  call sha_buf pp 128
  d = static DIG
  h0 = ld64 d 0
  h1 = ld64 d 1
  h2 = ld64 d 2
  h3 = ld64 d 3
  call aw_stage_bundle h0 h1 h2 h3 128
  r = call run1 AG_WRENCH TL_PKGINSTALL 0 0
  call val 75 r
  call rep 76
  r = call ag_pending
  call val 77 r
  r = call ag_approve 1
  call val 78 r
  call rep 79
  r = call ag_result
  call val 80 r
  ; a second bundle with a flipped byte must be refused even though the user approves
  call aw_bundle_byte 101 5
  r = call run1 AG_WRENCH TL_PKGINSTALL 0 0
  r = call ag_approve 1
  call rep 81
  r = call ag_result
  call val 82 r
  ; the user says no to a removal
  r = call run1 AG_WRENCH TL_PKGREMOVE 1 0
  r = call ag_approve 0
  call val 83 r
  r = call aw_app_name0 1
  call val 84 r
  r = call run1 AG_WRENCH TL_PKGREMOVE 1 0
  r = call ag_approve 1
  r = call aw_app_name0 1
  call val 85 r
  r = call run1 AG_WRENCH TL_SANDBOX 2 0
  call rep 86
  r = call run1 AG_WRENCH TL_SANDBOX 5 0
  r = call ag_result
  call val 87 r
  r = call run1 AG_WRENCH TL_SANDBOX 1 0
  r = call ag_result
  call val 88 r

  ; ---- 9 TOWN CRIER: Do Not Disturb holds toasts back, the brief is stored
  call flush
  call ah_dnd_set 1
  r = call run1 AG_HERALD TL_NOTIFY M_X_UPDATE 1
  call rep 90
  r = call ah_toasts
  call val 91 r
  call ah_dnd_set 0
  r = call ah_toasts
  call val 92 r
  r = call run1 AG_HERALD TL_NOTIFY M_X_BATT 2
  call rep 93
  r = call ah_toasts
  call val 94 r
  r = call run1 AG_HERALD TL_SUMMARISE 0 0
  call rep 95
  r = call ah_brief_len
  call val 96 r

  ; ---- 10 SPARKPLUG: crash records, firmware, drafting a driver, the gate, staging
  call flush
  call ag_sleep AG_QUACK
  call ag_sleep AG_HERALD
  r = call ag_wake AG_KESTREL
  call val 99 r
  call akd_def 0 0x20018086 @w0:nvme@ @w1:nvme@ 1 0
  call akd_def 1 0x10ec8139 @w0:rtl8139@ @w1:rtl8139@ 1 0
  call akd_def 2 0x00018086 @w0:wifi@ @w1:wifi@ 3 @w0:wifi-fw.bin@
  call akd_fw1 2 @w1:wifi-fw.bin@
  call akd_crash 1 0x205120
  call akd_crash 1 0x205120
  r = call run1 AG_KESTREL TL_DIAGNOSE 1 0
  call rep 100
  r = call run1 AG_KESTREL TL_DIAGNOSE 2 0
  call rep 101
  ; turning the crashed driver on again asks
  r = call run1 AG_KESTREL TL_MODPROBE 1 1
  call val 102 r
  r = call akd_state 1
  call val 103 r
  r = call ag_approve 0
  r = call akd_state 1
  call val 104 r
  r = call run1 AG_KESTREL TL_MODPROBE 0 1
  call val 105 r
  ; draft a driver from a description: a virtual timer card with three registers
  call akd_dev_set 0x1234 0x5678 0x11 1 @w0:vtimer@ @w1:vtimer@
  call akd_dev_reg 0 32 1 @w0:ctrl@ @w1:ctrl@
  call akd_dev_reg 4 32 0 @w0:status@ @w1:status@
  call akd_dev_reg 8 16 2 @w0:kick@ @w1:kick@
  r = call run1 AG_KESTREL TL_DRAFT 0 0
  call val 110 r
  call rep 111
  call dump_src
  ; staging before the gate is refused
  r = call run1 AG_KESTREL TL_STAGE 0 0
  call val 112 r
  r = call ag_approve 1
  call val 113 r
  call rep 114
  r = call ak_staged_len
  call val 115 r
  ; the gate
  r = call run1 AG_GREMLIN TL_GATE 0 0
  call val 116 r
  call rep 117
  r = call ag_g AGS_GATE
  call val 118 r
  ; an edit after the gate is caught at staging
  call ak_draft_poke 3 88
  r = call run1 AG_KESTREL TL_STAGE 0 0
  r = call ag_approve 1
  call val 119 r
  call rep 120
  call ak_draft_poke 3 82
  ; the user declines
  r = call run1 AG_KESTREL TL_STAGE 0 0
  r = call ag_approve 0
  r = call ak_staged_len
  call val 121 r
  ; and approves
  r = call run1 AG_KESTREL TL_STAGE 0 0
  r = call ag_approve 1
  call rep 122
  r = call ak_staged_len
  call val 123 r
  ; bad descriptions are refused: unaligned register, a name that is not safe, no registers
  call akd_dev_set 0x1234 0x5678 0x11 0 @w0:badcard@ @w1:badcard@
  call akd_dev_reg 2 32 1 @w0:ctrl@ @w1:ctrl@
  r = call run1 AG_KESTREL TL_DRAFT 0 0
  call val 124 r
  call rep 125
  call akd_dev_set 0x1234 0x5678 0x11 0 @w0:Bad;name@ @w1:Bad;name@
  call akd_dev_reg 0 32 1 @w0:ctrl@ @w1:ctrl@
  r = call run1 AG_KESTREL TL_DRAFT 0 0
  call val 126 r
  call rep 128
  call akd_dev_set 0x1234 0x5678 0x11 0 @w0:empty@ @w1:empty@
  r = call run1 AG_KESTREL TL_DRAFT 0 0
  call val 127 r
  call rep 129

  ; ---- 11 the model's side: the prompt and reading its answer
  call flush
  pb = static AG_FZB
  ps = slice pb 0 1024
  n = call ag_prompt AG_QUACK ps
  call val 130 n
  call to_c 80
  call to_c 10
  for i 0 n
    c = ld8 pb i
    call to_c c
  end
  call to_c 10
  call to_c 46
  call to_c 10
  ; answers: "TOOL journal_read 12" -> journal_read with 12; prose that only mentions a tool -> nothing;
  ; another agent's tool -> nothing; the earliest valid TOOL line wins
  m = static AG_MSG
  a1 = call ag_msg M_PR_TOOL
  ; build "TOOL journal_read 12" by hand in AG_LIN
  ln = static AG_LIN
  for i 0 a1
    c = ld8 m i
    st8 ln i c
  end
  k = call ag_msg M_T_JOURNAL
  for i 0 k
    c = ld8 m i
    j = add a1 i
    st8 ln j c
  end
  j = add a1 k
  st8 ln j 32
  j = add j 1
  st8 ln j 49
  j = add j 1
  st8 ln j 50
  j = add j 1
  ans = slice ln 0 j
  t = call ag_parse_action AG_QUACK ans
  call val 131 t
  r = call ag_parsed_arg
  call val 132 r
  t = call ag_parse_action AG_GREMLIN ans
  call val 133 t
  ; prose that only mentions the tool is nothing; the bare name as the whole answer is that tool
  a2 = call ag_msg M_D_FUZZ
  for i 0 a2
    c = ld8 m i
    st8 ln i c
  end
  ans2 = slice ln 0 a2
  t = call ag_parse_action AG_GREMLIN ans2
  call val 134 t
  a2 = call ag_msg M_T_JOURNAL
  for i 0 a2
    c = ld8 m i
    st8 ln i c
  end
  st8 ln a2 32
  j = add a2 1
  st8 ln j 55
  j = add j 1
  ans3 = slice ln 0 j
  t = call ag_parse_action AG_QUACK ans3
  call val 135 t
  r = call ag_parsed_arg
  call val 136 r
  t = call ag_parse_action AG_GREMLIN ans3
  call val 137 t

  ; ---- 12 idle agents go back to sleep
  call flush
  call ag_set_idle_max AG_HERALD 5
  for i 0 6
    call ag_tick
  end
  r = call ag_state AG_HERALD
  call val 140 r

  ; ---- 13 the ledger
  call flush
  r = call ag_led_verify
  call val 150 r
  r = call ag_led_count
  call val 151 r
  r = call ag_led_tally LV_DENY 0
  call val 152 r
  r = call ag_led_tally LV_ASK 0
  call val 153 r
  r = call ag_led_tally LV_APPROVED 0
  call val 154 r
  r = call ag_led_tally LV_FAULT 0
  call val 155 r
  ; rewrite an old entry: the chain must break at the next one
  led = static AG_LED
  x = ld64 led 5
  st64 led 5 12345
  r = call ag_led_verify
  call val 156 r
  st64 led 5 x
  r = call ag_led_verify
  call val 157 r

  ; ---- 14 the rules (docs/RULES.md, tests/test_rules.py)
  call flush
  for id 1 7
    call ag_sleep id
  end
  ru_m = 0
  for id 1 7
    ru_x = call aga id AGA_MAND
    ru_m = add ru_m ru_x
  end
  call val 199 ru_m
  r = call ag_wake AG_ECHO
  r = call ag_wake AG_KESTREL
  ; rule 4: the entry is in the ledger before the tool runs, and the result after it
  ru_n0 = call ag_led_count
  r = call run1 AG_ECHO TL_ECHO 3 0
  r = call ag_led_get ru_n0 4
  call val 200 r
  ru_n1 = add ru_n0 1
  r = call ag_led_get ru_n1 4
  call val 201 r
  ; a ledger with no room left: the call is refused, not run unrecorded
  call ag_task_begin AG_ECHO
  ru_keep = call ag_g AGS_LCOUNT
  call ag_s AGS_LCOUNT LED_MAX
  ru_c0 = call agt TL_ECHO AGT_CALLS
  r = call ag_call AG_ECHO TL_ECHO 4 0
  call val 202 r
  ru_c1 = call agt TL_ECHO AGT_CALLS
  ru_c1 = sub ru_c1 ru_c0
  call val 203 ru_c1
  call ag_s AGS_LCOUNT ru_keep
  ; rule 5: one switch stops every agent. A question is waiting when it goes on
  r = call run1 AG_KESTREL TL_STAGE 0 0
  call val 209 r
  ru_s0 = call ak_staged_len
  call ag_stop_all 1
  call ag_task_begin AG_ECHO
  ru_c0 = call agt TL_ECHO AGT_CALLS
  r = call ag_call AG_ECHO TL_ECHO 5 0
  call val 210 r
  ru_c1 = call agt TL_ECHO AGT_CALLS
  ru_c1 = sub ru_c1 ru_c0
  call val 211 ru_c1
  r = call ag_wake AG_QUACK
  call val 212 r
  r = call ag_approve 1
  call val 213 r
  r = call ag_pending
  call val 214 r
  ru_s1 = call ak_staged_len
  ru_s1 = sub ru_s1 ru_s0
  call val 215 ru_s1
  r = call run1 AG_ECHO TL_ECHO 6 0
  call val 216 r
  r = call ag_stopped
  call val 217 r
  call ag_stop_all 0
  r = call ag_approve 0
  call val 218 r
  r = call run1 AG_ECHO TL_ECHO 7 0
  call val 219 r
  r = call ag_led_tally LV_STOPPED 0
  call val 220 r
  ; a tool the language model chose is a proposal: it asks first, though the mandate lets the fixed steps run the same tool unasked
  r = call ag_wake AG_WRENCH
  r = call ag_state AG_WRENCH
  call val 230 r
  lm_c0 = call agt TL_SVCRESTART AGT_CALLS
  call ag_task_begin AG_WRENCH
  call ag_script_add_lm TL_SVCRESTART 0 0
  r = call ag_run AG_WRENCH
  call val 231 r
  lm_c1 = call agt TL_SVCRESTART AGT_CALLS
  lm_c1 = sub lm_c1 lm_c0
  call val 232 lm_c1
  r = call ag_approve 0
  call val 233 r
  lm_c1 = call agt TL_SVCRESTART AGT_CALLS
  lm_c1 = sub lm_c1 lm_c0
  call val 234 lm_c1
  call ag_task_begin AG_WRENCH
  call ag_script_add_lm TL_SVCSTAT 0 0
  r = call ag_run AG_WRENCH
  call val 235 r
  lm_c2 = call agt TL_SVCSTAT AGT_CALLS
  r = call ag_approve 1
  call val 238 r
  lm_c3 = call agt TL_SVCSTAT AGT_CALLS
  lm_c3 = sub lm_c3 lm_c2
  call val 239 lm_c3
  r = call ag_run AG_WRENCH
  call val 240 r
  r = call run1 AG_WRENCH TL_SVCRESTART 0 0
  call val 236 r
  lm_c1 = call agt TL_SVCRESTART AGT_CALLS
  lm_c1 = sub lm_c1 lm_c0
  call val 237 lm_c1
  r = call ag_led_verify
  call val 221 r
  ru_m = 0
  for id 1 7
    ru_x = call aga id AGA_MAND
    ru_m = add ru_m ru_x
  end
  call val 222 ru_m
  call flush
  ret 0
endfn
