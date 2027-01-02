; ai/model.p: the language model as something NeOS can afford, slow down, do without and survive (docs/MEMORY.md, docs/AI.md).
; This is the full image's file; a build without a scheduler has ai/model_sync.p instead, where a pass runs where it is asked for.
;
; Before this file the model was read where it lay, a pass ran in the desktop's own thread (a second of the desktop standing still
; for every token on a PC, six in a virtual machine), its 64 MiB of caches were taken at start-up whether a model was there or not
; fitting (stop 3 when they did not fit), and a model file with a wrong number in it stopped NeOS at the first read past its end.
;
;   fit      mdl_init reads the file's own numbers and checks every one against the file's size and the library's limits before
;            anything uses them, then asks the budget (kernel/budget.p) whether the weights may stay and the caches fit above the
;            system's reserve. A model that does not fit gives its memory back and VEGA says so.
;   time     a pass runs in a thread of the idle class: whatever else wants the processor has it first. The desktop's loop sleeps
;            one tick in a round that had nothing to do while a pass is waiting, and in every eighth round when it is busy.
;   room     when memory is short and nobody is asking the model anything, the caches go back (resting: the next question takes
;            them again). When a program or a guest is refused memory the caches go back at once, an answer under way is cut and
;            says why, and if that is not enough the weights go too (set aside: they come with the image, so until the next start).
;   faults   the thread is guarded (kernel/sched.p): a read outside the model's memory ends the thread, not NeOS. The model is
;            then stopped, its memory given back, and VEGA says so.
; Log lines: "mdl ready W C" (frames of weights and caches), "mdl rest", "mdl wake", "mdl aside", "mdl nofit R", "mdl bad R",
; "mdl stop V" (vector of the fault, 255 for a pass that never ended), "mdl cut".
const MS_NONE 0
const MS_READY 1
const MS_REST 2
const MS_ASIDE 3
const MS_NOFIT 4
const MS_STOP 5
const MS_BAD 6
; MDLS words: 0 state, 1 the pass (0 none, 1 asked, 2 running, 3 done), 2 its token, 3 whether the next token is wanted, 4 the result,
; 5 nobody waits for it any more, 6 the thread (-1 none), 7 faults of guarded threads seen, 8 a new conversation begins with the next
; pass, 9 frames of weights held, 10 frames of caches held, 11 tick the pass was asked at, 12 an answer was cut for memory,
; 13 passes done, 14 test: 1 the next pass reads past the model's end, 15 set up, 16 busy rounds in a row,
; 17 someone was refused memory while it rested: the weights go at the next tick, 18 the test's stage, 19 times woken
static MDLS 256

fn mdl_get i:i64 -> i64
  d = static MDLS
  v = ld64 d i
  ret v
endfn

fn mdl_set i:i64 v:i64
  d = static MDLS
  st64 d i v
endfn

fn mdl_state -> i64
  v = call mdl_get 0
  ret v
endfn

; can a question be put to it (ready, or resting and to be woken)
fn mdl_usable -> i64
  s = call mdl_get 0
  if eq s MS_READY
    ret 1
  end
  if eq s MS_REST
    ret 1
  end
  ret 0
endfn

fn mdl_log3 a:i64 b:i64 c:i64 !hw
  call putc 109
  call putc 100
  call putc 108
  call putc 32
  call putc a
  call putc b
  call putc c
endfn

fn mdl_log_num v:i64 !hw
  call putc 32
  call kdec v
endfn

; ---------------------------------------------------------------- the file's own numbers
; Is the model of `size` bytes one the library can run without reading outside it? 0 yes, otherwise which check failed.
; Everything the desktop's own thread reads (the token table, the merges, the byte map) is walked here once; what only a pass
; reads is held to the file's size, and a pass is guarded besides.
fn mdl_check size:i64 -> i64
  m = static MODEL
  if ult size 256
    ret 1
  end
  mg = call lm_hdr 0
  if ne mg 0x314d454e
    ret 1
  end
  tot = call lm_hdr 25
  if ugt tot size
    ret 2
  end
  if ult tot 256
    ret 2
  end
  nl = call lm_hdr H_NL
  dim = call lm_hdr H_DIM
  ffn = call lm_hdr H_FFN
  nh = call lm_hdr H_NH
  nkv = call lm_hdr H_NKV
  hd = call lm_hdr H_HD
  voc = call lm_hdr H_VOC
  cx = call lm_hdr H_CTX
  if eq nl 0
    ret 3
  end
  if ugt nl LM_LAYX
    ret 3
  end
  if eq dim 0
    ret 4
  end
  if ugt dim LM_DIMX
    ret 4
  end
  x = and dim 31
  if ne x 0
    ret 4
  end
  if eq ffn 0
    ret 5
  end
  if ugt ffn LM_FFNX
    ret 5
  end
  x = and ffn 31
  if ne x 0
    ret 5
  end
  if eq voc 0
    ret 6
  end
  if ugt voc LM_VOCX
    ret 6
  end
  if eq cx 0
    ret 7
  end
  if ugt cx LM_CTX
    ret 7
  end
  ; heads: all of them make the width, the key heads are some of them and fit the caches
  if eq nh 0
    ret 8
  end
  if eq hd 0
    ret 8
  end
  if ugt nh 64
    ret 8
  end
  if ugt hd LM_DIMX
    ret 8
  end
  x = mul nh hd
  if ne x dim
    ret 8
  end
  x = and hd 1
  if ne x 0
    ret 8
  end
  if eq nkv 0
    ret 9
  end
  if ugt nkv nh
    ret 9
  end
  x = mul nkv hd
  if ugt x LM_KVX
    ret 9
  end
  ; the tokens the prompt is built with
  x = call lm_hdr H_EOS
  if uge x voc
    ret 10
  end
  x = call lm_hdr H_IMS
  if uge x voc
    ret 10
  end
  x = call lm_hdr H_IME
  if uge x voc
    ret 10
  end
  x = call lm_hdr H_NLID
  if uge x voc
    ret 10
  end
  r = call mdl_check_tables tot
  ret r
endfn

fn mdl_check_tables tot:i64 -> i64
  m = static MODEL
  nl = call lm_hdr H_NL
  dim = call lm_hdr H_DIM
  hd = call lm_hdr H_HD
  voc = call lm_hdr H_VOC
  cx = call lm_hdr H_CTX
  ; the token table: voc + 1 offsets that never go down, into bytes inside the file, and no token longer than VEGA's line buffer
  to = call lm_hdr H_TOKOFF
  tb = call lm_hdr H_TOKB
  x = and to 3
  if ne x 0
    ret 11
  end
  e = add voc 1
  e = shl e 2
  e = add e to
  if ugt e tot
    ret 11
  end
  if ugt tb tot
    ret 11
  end
  room = sub tot tb
  ti = shr to 2
  prev = ld32 m ti
  bad = 0
  lim = add voc 1
  for i 1 lim
    a = add ti i
    o = ld32 m a
    if ult o prev
      bad = 1
    end
    n = sub o prev
    if ugt n 1000
      bad = 1
    end
    if ugt o room
      bad = 1
    end
    prev = o
  end
  if ne bad 0
    ret 12
  end
  ; the merges: a table of 16-byte rows, a power of two of them, with an empty row for a search to end at
  mo = call lm_hdr H_MERG
  mn = call lm_hdr H_MERGN
  x = and mo 3
  if ne x 0
    ret 13
  end
  if eq mn 0
    ret 13
  end
  x = sub mn 1
  x = and x mn
  if ne x 0
    ret 13
  end
  if ugt mn 4194304
    ret 13
  end
  e = shl mn 4
  e = add e mo
  if ugt e tot
    ret 13
  end
  mi = shr mo 2
  empty = 0
  for i 0 mn
    a = shl i 2
    a = add a mi
    a = add a 3
    o = ld32 m a
    if eq o 0xffffffff
      empty = 1
    end
  end
  if eq empty 0
    ret 14
  end
  ; the byte map (256 words), the final norm, the embedding with its multipliers, the rotation table
  x = call lm_hdr H_BYTEM
  o = and x 3
  if ne o 0
    ret 15
  end
  x = add x 1024
  if ugt x tot
    ret 15
  end
  x = call lm_hdr H_FNORM
  o = and x 3
  if ne o 0
    ret 16
  end
  o = shl dim 2
  x = add x o
  if ugt x tot
    ret 16
  end
  x = call lm_hdr H_EMB
  o = shr dim 4
  o = add o dim
  o = mul o voc
  x = add x o
  if ugt x tot
    ret 17
  end
  x = call lm_hdr H_ROPE
  o = and x 3
  if ne o 0
    ret 18
  end
  o = mul cx hd
  o = shl o 1
  x = add x o
  if ugt x tot
    ret 18
  end
  ; the layers: nl records of one length, each with 32 words in front that name places inside the record
  lo = call lm_hdr H_LAY
  ls = call lm_hdr H_LSTR
  x = and lo 3
  if ne x 0
    ret 19
  end
  if ult ls 128
    ret 19
  end
  x = mul nl ls
  x = add x lo
  if ugt x tot
    ret 19
  end
  li = shr lo 2
  bad = 0
  for l 0 nl
    b = mul l ls
    b = shr b 2
    b = add b li
    for i 0 12
      a = add b i
      o = ld32 m a
      if uge o ls
        bad = 1
      end
    end
  end
  if ne bad 0
    ret 20
  end
  ret 0
endfn

; ---------------------------------------------------------------- memory
; the frames the model's file lies in go back to the frame allocator. Nothing may read `static MODEL` after this
fn mdl_weights_free !hw
  m = static MODEL
  n = len m
  a = addr m
  e = add a n
  e = shr e 12
  s = add a 4095
  s = shr s 12
  f = call irq_save
  while ult s e
    u = call pmm_used s
    if ne u 0
      pa = shl s 12
      call pmm_free pa
    end
    s = add s 1
  end
  wf = call mdl_get 9
  call bud_give BUD_AI wf
  call mdl_set 9 0
  call irq_restore f
endfn

fn mdl_caches_take -> i64 !hw
  cf = add LATE_LM_KC_BYTES 4095
  cf = shr cf 12
  x = add LATE_LM_VC_BYTES 4095
  x = shr x 12
  cf = add cf x
  f = call irq_save
  ok = 0
  r = call bud_take BUD_AI cf
  if eq r BUD_OK
    a = call late_try LATE_LM_KC LATE_LM_KC_BYTES
    b = call late_try LATE_LM_VC LATE_LM_VC_BYTES
    ok = and a b
    if eq ok 0
      call late_give LATE_LM_KC LATE_LM_KC_BYTES
      call late_give LATE_LM_VC LATE_LM_VC_BYTES
      call bud_give BUD_AI cf
    else
      call mdl_set 10 cf
    end
  end
  call irq_restore f
  ret ok
endfn

fn mdl_caches_give !hw
  f = call irq_save
  cf = call mdl_get 10
  if ne cf 0
    call late_give LATE_LM_KC LATE_LM_KC_BYTES
    call late_give LATE_LM_VC LATE_LM_VC_BYTES
    call bud_give BUD_AI cf
    call mdl_set 10 0
  end
  call irq_restore f
endfn

; ---------------------------------------------------------------- the thread a pass runs in
fn mdl_thread arg:i64 !hw
  d = static MDLS
  m = static MODEL
  loop
    f = call irq_save
    j = ld64 d 1
    t = ld64 d 2
    w = ld64 d 3
    if eq j 1
      st64 d 1 2
    end
    call irq_restore f
    if eq j 1
      x = ld64 d 14
      if eq x 1
        ; what a model file with a wrong number in it does: a read past its end
        st64 d 14 0
        n = len m
        x = ld8 m n
      end
      r = call lm_feed t w
      f = call irq_save
      st64 d 4 r
      ab = ld64 d 5
      if ne ab 0
        st64 d 5 0
        st64 d 1 0
      else
        st64 d 1 3
      end
      n = ld64 d 13
      n = add n 1
      st64 d 13 n
      call irq_restore f
    else
      call sched_sleep 1
    end
  end
endfn

fn mdl_worker_start !hw
  t = call mdl_get 6
  if ge t 0
    ret
  end
  f = call irq_save
  e = fnaddr mdl_thread
  t = call thread_create e 0 3
  if ge t 0
    call tset t T_GUARD 1
  end
  call mdl_set 6 t
  call irq_restore f
endfn

; a fault ended the thread since the last look: 1, with the thread forgotten
fn mdl_fault_poll -> i64
  n = call guard_faults
  seen = call mdl_get 7
  if eq n seen
    ret 0
  end
  call mdl_set 7 n
  t = call guard_fault_word 4
  mine = call mdl_get 6
  if ne t mine
    ret 0
  end
  call mdl_set 6 -1
  call mdl_set 1 0
  call mdl_set 5 0
  ret 1
endfn

; end the thread, with whatever pass it is in. 1 when it is gone (or there was none)
fn mdl_worker_stop -> i64 !hw
  x = call mdl_fault_poll
  t = call mdl_get 6
  if lt t 0
    ret 1
  end
  r = call thread_end t
  if ne r 0
    call mdl_set 6 -1
    call mdl_set 1 0
    call mdl_set 5 0
  end
  ret r
endfn

; ---------------------------------------------------------------- states
; the model is stopped for good (until the next start) with state st: its thread ends and all its memory goes back
fn mdl_drop st:i64 !hw
  x = call mdl_worker_stop
  call mdl_caches_give
  call mdl_weights_free
  call mdl_set 0 st
endfn

; at start-up, from vega_init: 1 when there is a model and it may be used
fn mdl_init -> i64 !hw
  up = call mdl_get 15
  if ne up 0
    r = call mdl_usable
    ret r
  end
  call mdl_set 15 1
  call mdl_set 6 -1
  x = call guard_faults
  call mdl_set 7 x
  m = static MODEL
  n = len m
  mg = call lm_hdr 0
  if ne mg 0x314d454e
    call mdl_set 0 MS_NONE
    ret 0
  end
  ; the tests' switches on the kernel's command line: mdltest1 a pass reads past the model's end, mdltest2 AI's share of the
  ; memory is too small for this model, mdltest3 memory is asked back during an answer and again later (tests/test_os_model.py)
  x = call cmd_has 0x31747365746c646d 8
  if ne x 0
    call mdl_set 14 1
  end
  x = call cmd_has 0x32747365746c646d 8
  if ne x 0
    call mdl_set 14 2
    call bud_limit BUD_AI 64
  end
  x = call cmd_has 0x33747365746c646d 8
  if ne x 0
    call mdl_set 14 3
  end
  wf = shr n 12
  call mdl_set 9 wf
  r = call mdl_check n
  if ne r 0
    call mdl_drop MS_BAD
    call mdl_log3 98 97 100
    call mdl_log_num r
    call putc 10
    ret 0
  end
  ; the weights came with the image and are in memory already: they may stay when AI's share of the machine holds them
  r = call bud_hold BUD_AI wf
  if ne r BUD_OK
    call mdl_set 9 0
    call mdl_weights_free
    call mdl_set 0 MS_NOFIT
    call mdl_log3 110 111 102
    call mdl_log_num r
    call putc 10
    ret 0
  end
  ok = call mdl_caches_take
  if eq ok 0
    call mdl_drop MS_NOFIT
    call mdl_log3 110 111 102
    call mdl_log_num 9
    call putc 10
    ret 0
  end
  call lm_reset
  call mdl_set 0 MS_READY
  call mdl_worker_start
  call mdl_log3 114 100 121
  call mdl_log_num wf
  cf = call mdl_get 10
  call mdl_log_num cf
  call putc 10
  ret 1
endfn

; the caches go back; the weights stay and the next question takes the caches again
fn mdl_rest !hw
  call mdl_caches_give
  call mdl_set 0 MS_REST
  call mdl_set 8 1
  call mdl_log3 114 115 116
  call putc 10
endfn

fn mdl_wake -> i64 !hw
  ok = call mdl_caches_take
  if eq ok 0
    ret 0
  end
  call mdl_set 0 MS_READY
  call mdl_set 8 1
  call mdl_worker_start
  n = call mdl_get 19
  n = add n 1
  call mdl_set 19 n
  call mdl_log3 119 97 107
  call putc 10
  ret 1
endfn

; the weights go too: the model is gone until NeOS starts again
fn mdl_aside !hw
  call mdl_drop MS_ASIDE
  call mdl_log3 97 115 100
  call putc 10
endfn

; ---------------------------------------------------------------- what the budget asks (kernel/budget.p)
; someone was refused memory: give up what can be done without (shell/reclaim.p). Returns the frames that went back
fn mdl_reclaim -> i64 !hw
  freed = 0
  f = call irq_save
  st = call mdl_get 0
  if eq st MS_READY
    j = call mdl_get 1
    ok = call mdl_worker_stop
    if ne ok 0
      if ne j 0
        ; an answer was under way: VEGA tells the user why it ends here
        call mdl_set 12 1
        call mdl_log3 99 117 116
        call putc 10
      end
      freed = call mdl_get 10
      call mdl_rest
    end
  else
    if eq st MS_REST
      ; the weights are read by the desktop's own thread too (the tokens' text), and this may have interrupted it in the middle:
      ; they go at its next tick (mdl_tick), not here
      call mdl_set 17 1
    end
  end
  call irq_restore f
  ret freed
endfn

; ---------------------------------------------------------------- what VEGA and the agents call
; a new conversation: the model forgets the last one when its next pass begins
fn mdl_reset
  call mdl_set 8 1
endfn

; nobody waits for the pass under way any more
fn mdl_cancel !hw
  f = call irq_save
  j = call mdl_get 1
  if eq j 2
    call mdl_set 5 1
  else
    call mdl_set 1 0
  end
  call irq_restore f
endfn

; Feed token t (want 1: the next token is the answer). The first call asks for the pass, the calls after it with the same
; token wait for it: -1 not yet, -2 the model cannot be used (mdl_state says why), otherwise what lm_feed returned
fn mdl_feed t:i64 want:i64 -> i64 !hw
  st = call mdl_get 0
  if eq st MS_REST
    x = call mdl_wake
    st = call mdl_get 0
  end
  if ne st MS_READY
    ret -2
  end
  r = -1
  f = call irq_save
  j = call mdl_get 1
  if eq j 3
    r = call mdl_get 4
    call mdl_set 1 0
  end
  if eq j 0
    rs = call mdl_get 8
    if ne rs 0
      call lm_reset
      call mdl_set 8 0
    end
    call mdl_set 2 t
    call mdl_set 3 want
    now = call ticks_now
    call mdl_set 11 now
    call mdl_set 1 1
  end
  call irq_restore f
  ret r
endfn

; was the last answer cut because memory was needed (read once)
fn mdl_was_cut -> i64
  c = call mdl_get 12
  call mdl_set 12 0
  ret c
endfn

; from the desktop's own thread: weights that were asked back while the model rested go now, not at the next tick
fn mdl_settle !hw
  w = call mdl_get 17
  st = call mdl_get 0
  if ne w 0
    if eq st MS_REST
      call mdl_aside
    end
    call mdl_set 17 0
  end
endfn

; mdltest3: what a program that is refused memory sets off, without the program. Once in the middle of the first answer (its fourth
; pass), and twice in a row when the model has been woken again and is idle
fn mdl_test_tick busy:i64 !hw
  k = call mdl_get 14
  if ne k 3
    ret
  end
  stage = call mdl_get 18
  if eq stage 0
    n = call mdl_get 13
    if uge n 4
      call mdl_set 18 1
      x = call mdl_reclaim
    end
    ret
  end
  if eq stage 1
    w = call mdl_get 19
    st = call mdl_get 0
    j = call mdl_get 1
    if ne w 0
      if eq st MS_READY
        if eq busy 0
          if eq j 0
            call mdl_set 18 2
            x = call mdl_reclaim
            x = call mdl_reclaim
          end
        end
      end
    end
  end
endfn

; every tick of the desktop, and of Bedrock; busy = someone is in a conversation with the model
fn mdl_tick busy:i64 !hw
  st = call mdl_get 0
  if eq st MS_NONE
    ret
  end
  x = call mdl_fault_poll
  if ne x 0
    v = call guard_fault_word 1
    call mdl_drop MS_STOP
    call mdl_log3 115 116 112
    call mdl_log_num v
    call putc 10
    ret
  end
  ; a pass that has not ended in five minutes never will
  j = call mdl_get 1
  if eq j 2
    now = call ticks_now
    was = call mdl_get 11
    d = sub now was
    if ugt d 30000
      call mdl_drop MS_STOP
      call mdl_log3 115 116 112
      call mdl_log_num 255
      call putc 10
      ret
    end
  end
  call mdl_test_tick busy
  st = call mdl_get 0
  j = call mdl_get 1
  lv = call bud_level
  if eq st MS_READY
    if ne lv 0
      if eq busy 0
        if eq j 0
          call mdl_rest
        end
      end
    end
  end
  if eq st MS_REST
    w = call mdl_get 17
    if eq lv 2
      w = 1
    end
    if ne w 0
      call mdl_aside
    end
  end
  call mdl_set 17 0
endfn

; the desktop's loop, every round: a pass that is waiting gets the processor for a tick when the round had nothing to do, and
; after eight busy rounds in a row, so that it is slowed by work on the screen and never stopped by it
fn mdl_idle busy:i64 !hw
  j = call mdl_get 1
  if eq j 0
    ret
  end
  if eq j 3
    ret
  end
  if ne busy 0
    n = call mdl_get 16
    n = add n 1
    call mdl_set 16 n
    if ult n 8
      ret
    end
  end
  call mdl_set 16 0
  call sched_sleep 1
endfn

