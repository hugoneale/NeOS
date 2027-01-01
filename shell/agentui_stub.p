; The same calls as shell/agentui.p for the builds without the Bedrock agents (shell simulator, stand-alone NeBoot):
; the Task Manager's Agents tab shows that they are not installed.
fn agx_start
endfn
fn agx_have -> i64
  ret 0
endfn
fn agx_tick
endfn
fn agx_count -> i64
  ret 0
endfn
fn agx_id i:i64 -> i64
  ret 0
endfn
fn agx_name i:i64 dst:buf -> i64
  ret 0
endfn
fn agx_state i:i64 -> i64
  ret 0
endfn
fn agx_mandate i:i64 -> i64
  ret 0
endfn
fn agx_done i:i64 -> i64
  ret 0
endfn
fn agx_run i:i64 -> i64
  ret 9
endfn
fn agx_pending -> i64
  ret 0
endfn
fn agx_approve yes:i64 -> i64
  ret 0
endfn
fn agx_report dst:buf max:i64 -> i64
  ret 0
endfn
fn agx_ledger -> i64
  ret 0
endfn
fn agx_verify -> i64
  ret 0
endfn
fn agx_paused i:i64 -> i64
  ret 0
endfn
fn agx_pause i:i64 on:i64
endfn
fn agx_pause_all on:i64
endfn
fn agx_ask i:i64 text:buf -> i64
  ret 9
endfn
fn agx_ask_default i:i64 -> i64
  ret 9
endfn
fn agx_thinking -> i64
  ret 0
endfn
fn agx_how -> i64
  ret 0
endfn
fn agx_chosen dst:buf -> i64
  ret 0
endfn
fn agx_chosen_arg -> i64
  ret 0
endfn
fn agx_by_model -> i64
  ret 0
endfn
fn agx_by_script -> i64
  ret 0
endfn
fn agx_think_ticks -> i64
  ret 0
endfn
fn agx_pend_tool -> i64
  ret 0
endfn
fn agx_led k:i64 f:i64 -> i64
  ret 0
endfn
fn agx_fault m:i64
endfn
fn agx_proc_last -> i64
  ret 0
endfn
fn agx_last -> i64
  ret 9
endfn
fn agc_count -> i64
  ret 0
endfn
fn agc_busy -> i64
  ret 0
endfn
fn agc_name c:i64 dst:buf -> i64
  ret 0
endfn
fn agc_title c:i64 dst:buf -> i64
  ret 0
endfn
fn agc_steps c:i64 -> i64
  ret 0
endfn
fn agc_step c:i64 i:i64 what:i64 -> i64
  ret 0
endfn
fn agc_step_tool c:i64 i:i64 dst:buf -> i64
  ret 0
endfn
fn agc_active -> i64
  ret 0
endfn
fn agc_state -> i64
  ret 0
endfn
fn agc_cursor -> i64
  ret 0
endfn
fn agc_why -> i64
  ret 0
endfn
fn agc_step_state i:i64 -> i64
  ret 0
endfn
fn agc_start c:i64 -> i64
  ret 1
endfn
fn agc_ask text:buf -> i64
  ret -1
endfn
fn agc_guess text:buf -> i64
  ret 0
endfn
fn agc_asked -> i64
  ret 0
endfn
fn agc_best -> i64
  ret -1
endfn
fn agc_second -> i64
  ret -1
endfn
fn agc_pick c:i64 -> i64
  ret 1
endfn
fn agc_stop
endfn
fn agc_report dst:buf max:i64 off:i64 -> i64
  ret 0
endfn
fn agc_report_len -> i64
  ret 0
endfn
fn agc_jobs -> i64
  ret 0
endfn
fn agc_routed which:i64 -> i64
  ret 0
endfn
fn agc_model_calls -> i64
  ret 0
endfn
fn agc_model_ms -> i64
  ret 0
endfn
fn agc_pick1 c1:i64 -> i64
  ret 1
endfn
fn aw_svc_feed i:i64 w0:i64 state:i64 restarts:i64
endfn
fn aw_svc_want i:i64 -> i64
  ret 0
endfn
fn aq_sym_once lo:i64 hi:i64 w0:i64 w1:i64
endfn
fn aq_stop_set kind:i64 code:i64 err:i64 rip:i64 cr2:i64
endfn
fn aq_stop_caller x:i64
endfn
fn aq_rpt_take dst:buf -> i64
  ret 0
endfn
fn akd_feed i:i64 w0:i64 state:i64 again:i64 rip:i64
endfn
fn akd_want i:i64 -> i64
  ret 0
endfn
fn au_len -> i64
  ret 0
endfn
fn au_take dst:buf -> i64
  ret 0
endfn
fn au_clear
endfn
fn ag_led_count -> i64
  ret 0
endfn
fn ag_led_raw k:i64 dst:buf
endfn
fn ag_led_headcpy dst:buf
endfn
fn ag_led_chain e:buf n:i64 hd:buf -> i64
  ret 0
endfn
fn ag_led_resume hd:buf seq:i64 -> i64
  ret 0
endfn
fn agc_mark c:i64
endfn
fn ac_clock ms:i64 wall:i64
endfn
fn agc_marks -> i64
  ret 0
endfn
; the bridge to an online AI service (ai/bridge.p) is not in a build without the agents
fn bridge_service -> i64
  ret 0
endfn
fn bridge_service_set s:i64
endfn
fn bridge_key_len s:i64 -> i64
  ret 0
endfn
fn bridge_key_set s:i64 key:buf -> i64
  ret 0
endfn
fn bridge_model s:i64 dst:buf -> i64
  ret 0
endfn
fn bridge_model_set s:i64 name:buf -> i64
  ret 0
endfn
fn bridge_state -> i64
  ret 0
endfn
fn bridge_text_len -> i64
  ret 0
endfn
fn bridge_text dst:buf max:i64 off:i64 -> i64
  ret 0
endfn
fn bridge_host s:i64 dst:buf -> i64
  ret 0
endfn
fn bridge_decide yes:i64
endfn
fn bridge_words dst:buf -> i64
  ret 0
endfn
fn bridge_pack dst:buf -> i64
  ret 0
endfn
fn bridge_unpack src:buf -> i64
  ret 0
endfn
fn bridge_dirty -> i64
  ret 0
endfn
; the compiler as a program and the transfer drive (shell/pcrun.p, shell/xfer.p) are in the NeOS image only
fn pcx_ask src:i64 out:i64 fresh:i64 -> i64
  ret 2
endfn
fn pcx_result o:buf -> i64
  ret -2
endfn
fn pcx_bytes -> i64
  ret 0
endfn
fn xf_ask kind:i64 ino:i64 -> i64
  ret 2
endfn
fn xf_result -> i64
  ret -2
endfn
; the sealed box a Windows program runs in is in the NeOS image only too
fn box_start i:i64 s:buf -> i64
  ret 0
endfn
