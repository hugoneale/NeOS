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
fn agx_fault m:i64
endfn
fn agx_proc_last -> i64
  ret 0
endfn
fn agx_last -> i64
  ret 9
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
