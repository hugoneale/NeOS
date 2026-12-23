; VEGA, the Bedrock repair agent and the Reflex Engine: the glue between NeOS and the aP-LM / aP-RX libraries
; (P-Language lib/lm.p, lib/rx.p). The model is whatever NEM1 file the image carries in `static MODEL`; with no model
; (the standard ISO) lm_init fails and VEGA says so instead of answering.
;
; The model runs one forward pass per call of vega_tick, so the shell keeps drawing between tokens.
; ST words: 0 state (0 idle, 1 reading the prompt, 2 answering)  1 input length  2 transcript length  3 prompt index
;           4 prompt tokens  5 next token  6 generated tokens  7 model present  8 who asked (0 VEGA window, 1 Bedrock)
;           9 token limit  10 transcript cursor already shown (Bedrock)  11 line length (Bedrock)  12 events  13 reflex age (shell ticks)
;           15 clock in ms given by the host (0: none)  16 clock at the last Reflex step
static VG_IN 256
static VG_OUT 6144
static VG_ST 256
static VG_LN 192
static VG_SYS 640
static VG_USR 1536
static VG_TEL 64
static VG_LS 512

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
  ok = call lm_init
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
  v = call vg_get 7
  ret v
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
  ok = call vg_get 7
  if eq ok 0
    call vg_out_msg 0
    call vg_put 10
    ret
  end
  for i 0 n
    c = ld8 b i
    st8 usr i c
  end
  sn = call vg_cat 2 sys 0
  u = slice usr 0 n
  s = slice sys 0 sn
  cnt = call lm_chat s sn u n
  call lm_reset
  call vg_set 3 0
  call vg_set 4 cnt
  call vg_set 6 0
  call vg_set 8 0
  call vg_set 9 160
  call vg_set 0 1
  call vg_out_msg 13
endfn

; one forward pass of the running conversation (called every shell tick, and by Bedrock)
fn vega_tick
  st0 = call vg_get 0
  if eq st0 0
    ret
  end
  if eq st0 1
    i = call vg_get 3
    cnt = call vg_get 4
    last = sub cnt 1
    w = 0
    if eq i last
      w = 1
    end
    t = call lm_id i
    nx = call lm_feed t w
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
    call vg_set 0 0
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
  nx = call lm_feed t 1
  call vg_set 5 nx
  g = add g 1
  call vg_set 6 g
endfn

; ---------------------------------------------------------------- drawing (the VEGA window)
; line starts of the transcript, wrapped at 54 columns; returns the line count (VG_LS words)
fn vg_lines -> i64
  o = static VG_OUT
  ls = static VG_LS
  n = call vg_get 2
  st64 ls 0 0
  cnt = 1
  start = 0
  lastsp = -1
  for i 0 n
    c = ld8 o i
    if eq c 10
      nx = add i 1
      if lt cnt 120
        st64 ls cnt nx
        cnt = add cnt 1
      end
      start = nx
      lastsp = -1
    else
      if eq c 32
        lastsp = i
      end
      w = sub i start
      w = add w 1
      if ge w 54
        nx = add i 1
        if gt lastsp start
          nx = add lastsp 1
        end
        if lt cnt 120
          st64 ls cnt nx
          cnt = add cnt 1
        end
        start = nx
        lastsp = -1
      end
    end
  end
  ret cnt
endfn

fn vega_draw fb:buf x:i64 y:i64
  ink = call th_ink
  fld = call ui_field
  o = static VG_OUT
  ls = static VG_LS
  ln = static VG_LN
  id = call wm_find 6
  h = 520
  if ne id 0
    h = call wget id W_H
  end
  bx = add x 28
  ; status line: Reflex proposal
  ty = add y 112
  call vega_reflex_line bx ty
  avail = sub h 290
  avail = div avail 26
  if lt avail 3
    avail = 3
  end
  cnt = call vg_lines
  first = 0
  if gt cnt avail
    first = sub cnt avail
  end
  n = call vg_get 2
  yy = add y 156
  for k first cnt
    s0 = ld64 ls k
    e0 = n
    k1 = add k 1
    if lt k1 cnt
      e0 = ld64 ls k1
    end
    m = sub e0 s0
    ; drop the trailing newline
    if gt m 0
      lc = add s0 m
      lc = sub lc 1
      cc = ld8 o lc
      if eq cc 10
        m = sub m 1
      end
    end
    for j 0 m
      p = add s0 j
      cc = ld8 o p
      st8 ln j cc
    end
    if gt m 0
      sl = slice ln 0 m
      call udyn F_BODY bx yy sl ink
    end
    yy = add yy 26
  end
  ; input box
  iy = add y h
  iy = sub iy 120
  call sty 18 fld 235
  call flat fb bx iy 520 38
  b = static VG_IN
  il = call vg_get 1
  tx = add bx 14
  ty2 = add iy 26
  if gt il 0
    sl = slice b 0 il
    call udyn F_BODY tx ty2 sl ink
  end
  tk = call gget G_TICK
  tk = shr tk 4
  tk = and tk 1
  st0 = call vg_get 0
  if eq st0 0
    if eq tk 1
      w = 0
      if gt il 0
        sl = slice b 0 il
        w = call tbuf_w F_BODY sl
      end
      cx = add tx w
      cx = add cx 2
      cy = add iy 8
      call sty 1 0xc8102e 255
      call flat fb cx cy 2 22
    end
  end
  if ne st0 0
    call sty 12 0xc8102e 255
    cx = add bx 500
    cy = add iy 19
    call disc fb cx cy 5
  end
endfn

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
fn vega_reflex_line x:i64 y:i64
  mut = call th_muted
  ln = static VG_LN
  cl = call rx_get 0
  at = 0
  at = call vg_cat 14 ln at
  k = add 15 cl
  at = call vg_cat k ln at
  at = call vg_cat 18 ln at
  q = call rx_get 3
  if ge q 10
    d = udiv q 10
    d = add d 48
    st8 ln at d
    at = add at 1
  end
  r = urem q 10
  r = add r 48
  st8 ln at r
  at = add at 1
  at = call vg_cat 19 ln at
  p = call rx_get 4
  p = add p 48
  st8 ln at p
  at = add at 1
  al = call rx_get 1
  if ne al 0
    at = call vg_cat 20 ln at
  end
  sl = slice ln 0 at
  call udyn F_SMALL x y sl mut
endfn

; ---------------------------------------------------------------- Bedrock: the repair agent (Quack) asks the local model
; checks: c1 header, c3 volume, c4 Bedrock partition (1 = good). Builds the prompt and starts the conversation.
fn vega_bed_start c1:i64 c3:i64 c4:i64
  ok = call vg_get 7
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
  call lm_reset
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

