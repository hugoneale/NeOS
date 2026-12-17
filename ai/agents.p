; The tool handlers of the Bedrock agents, reached through the harness only (ag_call -> ag_exec -> ag_dispatch).
; A handler writes its report into AG_OUT (ao_*), returns a result number, and sets AGS_FAULT when the tool itself failed.
; Bad arguments are not faults: the handler says so in the report and returns 0.
fn ag_dispatch tool:i64 a:i64 b:i64 -> i64
  if eq tool TL_ECHO
    call ao_msg M_R_ECHO
    call ao_dec a
    call ao_nl
    ret a
  end
  if eq tool TL_CRASH
    ; the harness test tool: the tool fails, the harness contains it
    call ag_s AGS_FAULT 1
    ret -1
  end
  if eq tool TL_DANGER
    ret 1
  end
  if eq tool TL_JOURNAL
    r = call aq_journal a
    ret r
  end
  if eq tool TL_REPRO
    r = call aq_repro
    ret r
  end
  if eq tool TL_BISECT
    r = call aq_bisect
    ret r
  end
  if eq tool TL_TESTRUN
    r = call at_tool a
    ret r
  end
  if eq tool TL_FUZZ
    r = call ag_fuzz_tool a b
    ret r
  end
  if eq tool TL_GATE
    r = call ag_gate_tool
    ret r
  end
  if eq tool TL_SVCSTAT
    r = call aw_svc_status a
    ret r
  end
  if eq tool TL_SVCRESTART
    r = call aw_svc_restart a
    ret r
  end
  if eq tool TL_PKGINSTALL
    r = call aw_pkg_install
    ret r
  end
  if eq tool TL_PKGREMOVE
    r = call aw_pkg_remove a
    ret r
  end
  if eq tool TL_SANDBOX
    r = call aw_sandbox a
    ret r
  end
  if eq tool TL_NOTIFY
    r = call ah_notify a b
    ret r
  end
  if eq tool TL_SUMMARISE
    r = call ah_summarise
    ret r
  end
  if eq tool TL_DIAGNOSE
    r = call ak_diagnose a
    ret r
  end
  if eq tool TL_DRAFT
    r = call ak_draft_tool
    ret r
  end
  if eq tool TL_STAGE
    r = call ak_stage_tool
    ret r
  end
  if eq tool TL_MODPROBE
    r = call ak_modprobe a b
    ret r
  end
  ret 0
endfn
