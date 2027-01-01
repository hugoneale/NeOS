; VEGA, the Bedrock repair agent and the Reflex Engine: the glue between NeOS and the aP-LM / aP-RX libraries
; (P-Language lib/lm.p, lib/rx.p). The model is whatever NEM1 file the image carries in `static MODEL`; with no model
; (the standard ISO) lm_init fails and VEGA says so instead of answering.
;
; The model runs one forward pass per call of vega_tick, so the shell keeps drawing between tokens.
; ST words: 0 state (0 idle, 1 reading the prompt, 2 answering)  1 input length  2 transcript length  3 prompt index
;           4 prompt tokens  5 next token  6 generated tokens  7 model present  8 who asked (0 VEGA window, 1 Bedrock)
;           9 token limit  10 transcript cursor already shown (Bedrock)  11 line length (Bedrock)  12 events  13 reflex age (shell ticks)
;           15 clock in ms given by the host (0: none)  16 clock at the last Reflex step
;           14 where an agent's answer starts in the transcript (ai/agent_lm.p)  17 bytes of context for the next question (VG_CTX)
;           18 prompt tokens and 19 answer tokens of an agent's request
;           23 a pass of the model is asked for and not back yet (ai/model.p)
;           20 clock when the model began on the last question, 21 ms it took, 22 set when a VEGA answer is whole (for the log line)
static VG_IN 256
static VG_OUT 6144
static VG_ST 256
static VG_LN 1024
static VG_SYS 1280
static VG_CTX 512
static VG_USR 1536
static VG_TEL 64

fn vg_get k:i64 -> i64
  s = static VG_ST
  v = ld64 s k
  ret v
endfn

fn vg_set k:i64 v:i64
  s = static VG_ST
  st64 s k v
endfn

; append bytes of message k to the transcript
fn vg_out_msg k:i64
  n = call vg_msg k
  m = static VG_MSG
  for i 0 n
    c = ld8 m i
    call vg_put c
  end
endfn

fn vg_put c:i64
  o = static VG_OUT
  n = call vg_get 2
  if ge n 6000
    ; the transcript is full: start again (keeps the last answer short)
    n = 0
  end
  st8 o n c
  n = add n 1
  call vg_set 2 n
endfn

fn vega_init
  ok = call mdl_init
  call vg_set 7 ok
  call vg_set 0 0
  call vg_set 1 0
  call vg_set 2 0
  call vg_set 10 0
  call vg_set 11 0
  call vg_set 14 0
  call rx_init
  if eq ok 0
    call vg_out_msg 0
    call vg_put 10
  else
    call vg_out_msg 21
    call vg_put 10
  end
endfn

fn vega_present -> i64
  v = call mdl_usable
  ret v
endfn

; why the model cannot answer, in words (ai/model.p): none in this build, set aside, does not fit, stopped, damaged, no room just now
fn vega_why
  st = call mdl_state
  k = 0
  if eq st MS_ASIDE
    k = 26
  end
  if eq st MS_NOFIT
    k = 27
  end
  if eq st MS_STOP
    k = 28
  end
  if eq st MS_BAD
    k = 29
  end
  if eq st MS_REST
    k = 30
  end
  c = call mdl_was_cut
  if ne c 0
    k = 31
  end
  call vg_out_msg k
  call vg_put 10
endfn

; the model went away in the middle of a conversation: say why and end it
fn vega_gone
  call vg_put 10
  call vega_why
  call vega_stop
endfn

fn vega_busy -> i64
  v = call vg_get 0
  ret v
endfn

; copy message k into dst at offset at, returns the new offset
fn vg_cat k:i64 dst:buf at:i64 -> i64
  n = call vg_msg k
  m = static VG_MSG
  for i 0 n
    c = ld8 m i
    p = add at i
    st8 dst p c
  end
  r = add at n
  ret r
endfn

; What VEGA should know before the next question: it follows the system line of that one question and is then dropped.
; The chat gives the memories that fit the question here (apps/engram.p); n = 0 gives none.
fn vega_context s:buf n:i64
  c = static VG_CTX
  if gt n 500
    n = 500
  end
  for i 0 n
    b = ld8 s i
    st8 c i b
  end
  call vg_set 17 n
endfn

; keyboard input for the VEGA window
fn vega_key c:i64
  b = static VG_IN
  n = call vg_get 1
  st0 = call vg_get 0
  if ne st0 0
    ret
  end
  if eq c 8
    if gt n 0
      n = sub n 1
    end
    call vg_set 1 n
    ret
  end
  if eq c 10
    call vega_submit
    ret
  end
  if eq c 13
    call vega_submit
    ret
  end
  if ge c 32
    if le c 126
      if lt n 200
        st8 b n c
        n = add n 1
      end
    end
  end
  call vg_set 1 n
endfn

fn vega_submit
  b = static VG_IN
  usr = static VG_USR
  sys = static VG_SYS
  n = call vg_get 1
  if eq n 0
    ret
  end
  call vg_out_msg 12
  for i 0 n
    c = ld8 b i
    call vg_put c
  end
  call vg_put 10
  call vg_set 1 0
  q = slice b 0 n
  r = call lk_say q
  if ne r 0
    ; a change to the interface it knows by name: done at once, on trial (apps/look.p)
    call vg_out_msg 13
    r = add r 21
    call vg_out_msg r
    call vg_put 10
    ret
  end
  ok = call mdl_usable
  if eq ok 0
    call vega_why
    ret
  end
  for i 0 n
    c = ld8 b i
    st8 usr i c
  end
  sn = call vg_cat 2 sys 0
  cn = call vg_get 17
  call vg_set 17 0
  if gt cn 0
    ctx = static VG_CTX
    st8 sys sn 10
    sn = add sn 1
    for i 0 cn
      c = ld8 ctx i
      st8 sys sn c
      sn = add sn 1
    end
  end
  u = slice usr 0 n
  s = slice sys 0 sn
  cnt = call lm_chat s sn u n
  call mdl_reset
  call vg_set 3 0
  call vg_set 4 cnt
  call vg_set 6 0
  call vg_set 8 0
  call vg_set 9 160
  call vg_set 0 1
  call vg_out_msg 13
endfn

; the answer is whole (or is cut here): the model is free again, and the time it took is kept
fn vega_stop
  now = call vg_get 15
  was = call vg_get 20
  d = sub now was
  call vg_set 21 d
  call vg_set 0 0
  call vg_set 23 0
  call mdl_cancel
endfn

; one forward pass of the running conversation (called every shell tick, and by Bedrock)
fn vega_tick
  st0 = call vg_get 0
  ; the model's own housekeeping: faults, memory running short (ai/model.p)
  call mdl_tick st0
  if eq st0 0
    ret
  end
  ok = call mdl_usable
  if eq ok 0
    call vega_gone
    ret
  end
  ; 23: a pass has been asked for and is not back yet. It runs in a thread of its own, so this returns at once and asks again
  wt = call vg_get 23
  if eq st0 1
    i = call vg_get 3
    if eq i 0
      if eq wt 0
        now = call vg_get 15
        call vg_set 20 now
      end
    end
    cnt = call vg_get 4
    ; a prompt of more tokens than the model reads at once: the pass past its last place would be a fault. Said, not tried
    cx = call lm_hdr 9
    cx = sub cx 2
    if ge cnt cx
      call vg_out_msg 32
      call vg_put 10
      call vega_stop
      ret
    end
    last = sub cnt 1
    w = 0
    if eq i last
      w = 1
    end
    t = call lm_id i
    nx = call mdl_feed t w
    if eq nx -1
      call vg_set 23 1
      ret
    end
    call vg_set 23 0
    if eq nx -2
      call vega_gone
      ret
    end
    i = add i 1
    call vg_set 3 i
    if ge i cnt
      call vg_set 5 nx
      call vg_set 0 2
    end
    ret
  end
  ; answering
  t = call vg_get 5
  if eq wt 0
    g = call vg_get 6
    lim = call vg_get 9
    eos = call lm_hdr 11
    p = call lm_pos
    cx = call lm_hdr 9
    cx = sub cx 2
    done = 0
    if eq t eos
      done = 1
    end
    if ge g lim
      done = 1
    end
    if ge p cx
      done = 1
    end
    if ne done 0
      call vg_put 10
      call vega_stop
      who = call vg_get 8
      if eq who 0
        call vg_set 22 1
      end
      ret
    end
    ln = static VG_LN
    n = call lm_tok_bytes t ln
    for i 0 n
      c = ld8 ln i
      if ge c 128
        c = 63
      end
      if lt c 32
        if ne c 10
          c = 32
        end
      end
      call vg_put c
    end
  end
  nx = call mdl_feed t 1
  if eq nx -1
    call vg_set 23 1
    ret
  end
  call vg_set 23 0
  if eq nx -2
    call vega_gone
    ret
  end
  call vg_set 5 nx
  g = call vg_get 6
  g = add g 1
  call vg_set 6 g
endfn

; ---------------------------------------------------------------- drawing (the VEGA window)
; ---------------------------------------------------------------- Reflex Engine
; The kernel's trace ring does not exist yet, so the shell feeds the Reflex model telemetry derived from its own activity
; (input events, open windows, whether the model is running). Proposals are only shown; nothing applies them yet.
fn vega_note_event
  e = call vg_get 12
  e = add e 1
  call vg_set 12 e
endfn

; A host with a real clock calls vega_clock before each tick; the Reflex step is then one second of wall time however slowly
; frames are drawn. Without a clock (simulator, stand-alone NeBoot) a step is 30 shell ticks of about 33 ms.
fn vega_clock ms:i64
  call vg_set 15 ms
endfn

fn vega_reflex_tick
  a = call vg_get 13
  a = add a 1
  call vg_set 13 a
  dt = 1000
  now = call vg_get 15
  if eq now 0
    if lt a 30
      ret
    end
  else
    was = call vg_get 16
    dt = sub now was
    if ult dt 1000
      ret
    end
    call vg_set 16 now
  end
  call vg_set 13 0
  tel = static VG_TEL
  e = call vg_get 12
  call vg_set 12 0
  ; events per second: 0..6 maps to 0..1 (the model calls it interactive from about 3 a second, a steady typist gives 4 to 6)
  ev = mul e 10922000
  ev = udiv ev dt
  if gt ev 65536
    ev = 65536
  end
  busy = call vg_get 0
  cpu = 6000
  tmp = 20000
  if ne busy 0
    cpu = 60000
    tmp = 52000
  end
  c2 = shr ev 1
  cpu = add cpu c2
  if gt cpu 65536
    cpu = 65536
  end
  nw = 0
  for i 1 9
    u = call wget i W_USED
    nw = add nw u
  end
  ; an open window is not a runnable task: at 6000 each, four quiet windows looked like an anomaly to the model
  rq = mul nw 1000
  mem = mul nw 1000
  mem = add mem 20000
  ent = mul ev 3
  ent = shr ent 2
  st64 tel 0 cpu
  st64 tel 1 rq
  st64 tel 2 ev
  st64 tel 3 3000
  st64 tel 4 1000
  st64 tel 5 mem
  st64 tel 6 ent
  st64 tel 7 tmp
  call rx_tick tel
endfn

; "Reflex: interactive slice 4 ms, prefetch 2"

; ---------------------------------------------------------------- Bedrock: the repair agent (Quack) asks the local model
; checks: c1 header, c3 volume, c4 Bedrock partition (1 = good). Builds the prompt and starts the conversation.
fn vega_bed_start c1:i64 c3:i64 c4:i64
  ok = call mdl_usable
  if eq ok 0
    ret
  end
  usr = static VG_USR
  sys = static VG_SYS
  at = 0
  k = 5
  if ne c1 0
    k = 4
  end
  at = call vg_cat k usr at
  st8 usr at 32
  at = add at 1
  k = 7
  if ne c3 0
    k = 6
  end
  at = call vg_cat k usr at
  st8 usr at 32
  at = add at 1
  k = 9
  if ne c4 0
    k = 8
  end
  at = call vg_cat k usr at
  st8 usr at 32
  at = add at 1
  at = call vg_cat 10 usr at
  sn = call vg_cat 3 sys 0
  u = slice usr 0 at
  s = slice sys 0 sn
  cnt = call lm_chat s sn u at
  call mdl_reset
  call vg_set 2 0
  call vg_out_msg 11
  call vg_put 10
  call vg_set 3 0
  call vg_set 4 cnt
  call vg_set 6 0
  call vg_set 8 1
  call vg_set 9 70
  call vg_set 10 0
  call vg_set 11 0
  call vg_set 0 1
endfn

