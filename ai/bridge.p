; ai/bridge.p: the bridge to an online AI service (roadmap 5.7; docs/RULES.md, rules 5 and 7; docs/CIRCUITS.md).
; One thing can cross it: the words of a circuit's `say` step, which are a fixed sentence and the report of the step before.
; Nothing crosses it unless all of this holds: the user chose a service in Settings, typed their own key for it, and said
; Allow to this one message after it was shown to them in full. The answer is text for the circuit's report and can do nothing.
; The services are pieces of one shape (bridge_build): where the request goes, how the key is named, how the text is wrapped.
; What comes back is read the same way for all of them (the strings named "text").
; This file opens no connection. boot/bridge.p, in the network thread, sends the request this file wrote (BRQ) to the
; name this file wrote (BRH) and leaves the answer in BRR.
; BRG words: 0 the service (0 none: the bridge is off; 1 Claude, 2 OpenAI, 3 Google Gemini)
;   1 state: 0 nothing, 1 a message waits for Allow or Deny, 2 allowed, to be sent, 3 being sent, 4 an answer is in,
;     5 it failed (word 4 says why), 6 the user said no
;   2 bytes of the message (BRT)   3 bytes of the request (BRQ)   4 why it failed: 1 no address for the name, 2 no connection,
;     3 the certificate was refused, 4 no answer, 5 the service said no (word 5 the status), 6 no words in the answer,
;     7 the message does not fit   5 the HTTP status   6 bytes of the words (BRA)   7 the agent
;   8-10 the keys' lengths   11-13 the model names' lengths   14 set when something is to be saved   15 messages sent
;   17 milliseconds the answer took   19 the host name's length (BRH)   20 the port   21, 22 the writer's room and overflow
;   23, 24 tokens read and written, as the service counts them   25 bytes of the answer (BRR)
const BRIDGE_MAGIC 0x3147444952425345
const TL_SEND 21
static BRG 256
static BRK 768
static BRM 192
static BRT 2048
static BRH 64
static BRQ 8192
static BRR 16384
static BRA 1024

fn bg i:i64 -> i64
  g = static BRG
  v = ld64 g i
  ret v
endfn

fn bs i:i64 v:i64
  g = static BRG
  st64 g i v
endfn

; the name the ledger shows for a message that was asked about
fn bridge_init
  call agt_set TL_SEND AGT_NAME M_T_SEND
  call agt_set TL_SEND AGT_DESC M_T_SEND
  call agt_set TL_SEND AGT_LEVEL 4
endfn

fn bridge_service -> i64
  v = call bg 0
  ret v
endfn

fn bridge_state -> i64
  v = call bg 1
  ret v
endfn

fn bridge_why -> i64
  v = call bg 4
  ret v
endfn

fn bridge_status -> i64
  v = call bg 5
  ret v
endfn

fn bridge_sent -> i64
  v = call bg 15
  ret v
endfn

; is there a key for service s (its length; the key itself is never handed back)
fn bridge_key_len s:i64 -> i64
  if lt s 1
    ret 0
  end
  if gt s 3
    ret 0
  end
  i = add 7 s
  v = call bg i
  ret v
endfn

; the bridge is on: a service is chosen and its key is there
fn bridge_on -> i64
  s = call bg 0
  n = call bridge_key_len s
  if eq n 0
    ret 0
  end
  ret 1
endfn

; the user's choice in Settings: 0 turns the bridge off
fn bridge_service_set s:i64
  if lt s 0
    ret
  end
  if gt s 3
    ret
  end
  call bs 0 s
  call bs 14 1
endfn

; the user's key for service s, as typed in Settings: 1 when it was taken. Letters, digits and signs only, at most 250; an
; empty one removes the key
fn bridge_key_set s:i64 key:buf -> i64
  if lt s 1
    ret 0
  end
  if gt s 3
    ret 0
  end
  n = len key
  if gt n 250
    ret 0
  end
  for i 0 n
    c = ld8 key i
    if lt c 33
      ret 0
    end
    if gt c 126
      ret 0
    end
  end
  k = static BRK
  o = sub s 1
  o = shl o 8
  for i 0 256
    j = add o i
    st8 k j 0
  end
  for i 0 n
    c = ld8 key i
    j = add o i
    st8 k j c
  end
  i = add 7 s
  call bs i n
  call bs 14 1
  ret 1
endfn

; the model's name for service s: what the user typed, or the one NeOS came with. Returns its length
fn bridge_model s:i64 dst:buf -> i64
  if lt s 1
    ret 0
  end
  if gt s 3
    ret 0
  end
  i = add 10 s
  n = call bg i
  if eq n 0
    k = add M_B_M1 s
    k = sub k 1
    p = call ag_cat k dst 0
    ret p
  end
  m = static BRM
  o = sub s 1
  o = shl o 6
  cap = len dst
  if gt n cap
    n = cap
  end
  for i 0 n
    j = add o i
    c = ld8 m j
    st8 dst i c
  end
  ret n
endfn

; a model name typed in Settings: letters, digits, dot, dash and underscore, at most 60; an empty one goes back to NeOS's own
fn bridge_model_set s:i64 name:buf -> i64
  if lt s 1
    ret 0
  end
  if gt s 3
    ret 0
  end
  n = len name
  if gt n 60
    ret 0
  end
  for i 0 n
    c = ld8 name i
    ok = 0
    x = or c 32
    if ge x 97
      if le x 122
        ok = 1
      end
    end
    if ge c 45
      if le c 57
        if ne c 47
          ok = 1
        end
      end
    end
    if eq c 95
      ok = 1
    end
    if eq ok 0
      ret 0
    end
  end
  m = static BRM
  o = sub s 1
  o = shl o 6
  for i 0 n
    c = ld8 name i
    j = add o i
    st8 m j c
  end
  i = add 10 s
  call bs i n
  call bs 14 1
  ret 1
endfn

; ---------------------------------------------------------------- what is kept on the sealed drive (apps/bridgestore.p)
; 1088 bytes: a mark, the service, the six lengths, the keys, the model names
fn bridge_pack dst:buf -> i64
  n = len dst
  if lt n 1088
    ret 0
  end
  st64 dst 0 BRIDGE_MAGIC
  v = call bg 0
  st64 dst 1 v
  for i 0 6
    j = add 8 i
    v = call bg j
    j = add 2 i
    st64 dst j v
  end
  k = static BRK
  for i 0 768
    c = ld8 k i
    j = add 128 i
    st8 dst j c
  end
  m = static BRM
  for i 0 192
    c = ld8 m i
    j = add 896 i
    st8 dst j c
  end
  ret 1088
endfn

; 1 when src was such a file and its values are now the bridge's
fn bridge_unpack src:buf -> i64
  n = len src
  if lt n 1088
    ret 0
  end
  v = ld64 src 0
  if ne v BRIDGE_MAGIC
    ret 0
  end
  v = ld64 src 1
  if ugt v 3
    ret 0
  end
  for i 0 3
    j = add 2 i
    x = ld64 src j
    if ugt x 250
      ret 0
    end
    j = add 5 i
    x = ld64 src j
    if ugt x 60
      ret 0
    end
  end
  call bs 0 v
  for i 0 6
    j = add 2 i
    x = ld64 src j
    j = add 8 i
    call bs j x
  end
  k = static BRK
  for i 0 768
    j = add 128 i
    c = ld8 src j
    st8 k i c
  end
  m = static BRM
  for i 0 192
    j = add 896 i
    c = ld8 src j
    st8 m i c
  end
  ret 1
endfn

; 1 once after something changed that is to be saved
fn bridge_dirty -> i64
  v = call bg 14
  call bs 14 0
  ret v
endfn

; ---------------------------------------------------------------- the message, and the question to the user
; A `say` step has words to ask for and no model of NeOS's own took them: the message is put together and waits for the user.
; 1 when it waits, 0 when the bridge is off or busy. The message is plain text: the fixed sentence the model of NeOS's own
; is given, and the report, of which only printable signs and line ends are kept. What is shown is what is sent.
fn bridge_offer agent:i64 report:buf -> i64
  on = call bridge_on
  if eq on 0
    ret 0
  end
  st = call bg 1
  if ne st 0
    ret 0
  end
  t = static BRT
  tl = slice t 0 600
  p = call ag_cat M_PR_HEAD tl 0
  nm = call aga agent AGA_NAME
  p = call ag_cat nm tl p
  p = call ag_cat M_PR_SAY tl p
  st8 t p 10
  p = add p 1
  st8 t p 10
  p = add p 1
  n = len report
  if gt n 1200
    n = 1200
  end
  for i 0 n
    c = ld8 report i
    if lt c 32
      if ne c 10
        c = 32
      end
    end
    if gt c 126
      c = 63
    end
    st8 t p c
    p = add p 1
  end
  call bs 2 p
  call bs 7 agent
  call bs 4 0
  call bs 5 0
  call bs 6 0
  call bs 1 1
  x = call ag_led_add agent TL_SEND LV_ASK p 0
  ret 1
endfn

; the message that waits or went last, for the windows that show it: up to max bytes from off into dst
fn bridge_text dst:buf max:i64 off:i64 -> i64
  n = call bg 2
  t = static BRT
  k = 0
  cap = len dst
  if gt max cap
    max = cap
  end
  while lt k max
    j = add off k
    if ge j n
      break
    end
    c = ld8 t j
    st8 dst k c
    k = add k 1
  end
  ret k
endfn

fn bridge_text_len -> i64
  v = call bg 2
  ret v
endfn

; where service s is: its name on the network, into dst
fn bridge_host s:i64 dst:buf -> i64
  if lt s 1
    ret 0
  end
  if gt s 3
    ret 0
  end
  k = add M_B_H1 s
  k = sub k 1
  p = call ag_cat k dst 0
  ret p
endfn

; ---------------------------------------------------------------- the request, written when the user said Allow
fn bq_c c:i64
  p = call bg 3
  cap = call bg 21
  if uge p cap
    call bs 22 1
    ret
  end
  q = static BRQ
  st8 q p c
  p = add p 1
  call bs 3 p
endfn

fn bq_m k:i64
  n = call ag_msg k
  m = static AG_MSG
  for i 0 n
    c = ld8 m i
    call bq_c c
  end
endfn

fn bq_b b:buf n:i64
  for i 0 n
    c = ld8 b i
    call bq_c c
  end
endfn

; text inside a JSON string
fn bq_j b:buf n:i64
  for i 0 n
    c = ld8 b i
    if eq c 10
      call bq_c 92
      c = 110
    end
    if eq c 34
      call bq_c 92
    end
    if eq c 92
      call bq_c 92
    end
    call bq_c c
  end
endfn

fn bq_dec v:i64
  d = 1
  loop
    x = udiv v d
    if ult x 10
      break
    end
    d = mul d 10
  end
  while ne d 0
    x = udiv v d
    x = urem x 10
    x = add x 48
    call bq_c x
    d = udiv d 10
  end
endfn

; the body for service s, from byte 2048 of BRQ: the model's name and the message, wrapped as that service reads them
fn bridge_body s:i64
  call bs 3 2048
  call bs 21 6144
  t = static BRT
  n = call bg 2
  tx = slice t 0 n
  mb = static BRA
  ms = slice mb 0 64
  mn = call bridge_model s ms
  if eq s 3
    call bq_m M_B_J3A
    call bq_j tx n
    call bq_m M_B_J3C
    ret
  end
  call bq_m M_B_JA
  call bq_b ms mn
  if eq s 1
    call bq_m M_B_J1B
    call bq_j tx n
    call bq_m M_B_J1C
  else
    call bq_m M_B_J2B
    call bq_j tx n
    call bq_m M_B_J2C
  end
endfn

; the head for service s and a body of bn bytes: where it goes, the key under the name that service reads it by
fn bridge_head s:i64 bn:i64
  call bs 3 0
  call bs 21 1536
  call bq_m M_B_POST
  if eq s 1
    call bq_m M_B_P1
  end
  if eq s 2
    call bq_m M_B_P2
  end
  if eq s 3
    call bq_m M_B_P3A
    mb = static BRA
    ms = slice mb 0 64
    mn = call bridge_model s ms
    call bq_b ms mn
    call bq_m M_B_P3B
  end
  call bq_m M_B_HTTP
  k = add M_B_H1 s
  k = sub k 1
  call bq_m k
  k = add M_B_K1 s
  k = sub k 1
  call bq_m k
  kb = static BRK
  o = sub s 1
  o = shl o 8
  kn = call bridge_key_len s
  ks = slice kb o kn
  call bq_b ks kn
  call bq_m M_B_CT
  call bq_dec bn
  call bq_m M_B_END
endfn

; 1 when the request stands in BRQ whole and the name it goes to in BRH
fn bridge_build -> i64
  s = call bg 0
  call bs 22 0
  call bridge_body s
  be = call bg 3
  bn = sub be 2048
  call bridge_head s bn
  hn = call bg 3
  ov = call bg 22
  if ne ov 0
    ret 0
  end
  q = static BRQ
  for i 0 bn
    j = add 2048 i
    c = ld8 q j
    j = add hn i
    st8 q j c
  end
  rn = add hn bn
  call bs 3 rn
  h = static BRH
  hs = slice h 0 64
  n = call bridge_host s hs
  call bs 19 n
  call bs 20 443
  call bridge_test_to
  ret 1
endfn

; the user's answer to the message that waits. Yes: the request is written and the network thread takes it from here.
fn bridge_decide yes:i64
  st = call bg 1
  if ne st 1
    ret
  end
  ag = call bg 7
  n = call bg 2
  if eq yes 0
    x = call ag_led_add ag TL_SEND LV_REFUSED n 0
    call bs 1 6
    ret
  end
  x = call ag_led_add ag TL_SEND LV_APPROVED n 0
  ok = call bridge_build
  if eq ok 0
    call bs 4 7
    call bs 1 5
    ret
  end
  v = call bg 15
  v = add v 1
  call bs 15 v
  call bs 1 2
endfn

; the circuit that asked is over or was stopped: a message that waits is withdrawn, an answer that comes is not used
fn bridge_drop
  st = call bg 1
  if eq st 3
    ret
  end
  call bs 1 0
endfn

; ---------------------------------------------------------------- the answer
; where the answer's body starts in BRR and, in word 25, where it ends. A body sent in pieces is joined in place.
fn bridge_unwrap -> i64
  r = static BRR
  n = call bg 25
  h = 0
  loop
    e = add h 4
    if ugt e n
      ret n
    end
    v = ld8 r h
    if eq v 13
      j = add h 1
      a = ld8 r j
      j = add h 2
      b = ld8 r j
      j = add h 3
      c = ld8 r j
      if eq a 10
        if eq b 13
          if eq c 10
            break
          end
        end
      end
    end
    h = add h 1
  end
  ; "chunked" among the headers
  ch = 0
  lim = 0
  if ugt h 6
    lim = sub h 6
  end
  for i 0 lim
    v = call bj_word r i
    if eq v 1
      ch = 1
    end
  end
  st = add h 4
  if eq ch 0
    ret st
  end
  w = st
  p = st
  loop
    sz = 0
    dg = 0
    while ult p n
      c = ld8 r p
      x = call bj_hex c
      if lt x 0
        break
      end
      sz = shl sz 4
      sz = add sz x
      dg = add dg 1
      p = add p 1
    end
    if eq dg 0
      break
    end
    if eq sz 0
      break
    end
    if ugt sz n
      sz = n
    end
    ; to the end of the size's line
    while ult p n
      c = ld8 r p
      p = add p 1
      if eq c 10
        break
      end
    end
    for i 0 sz
      if uge p n
        break
      end
      c = ld8 r p
      st8 r w c
      w = add w 1
      p = add p 1
    end
    p = add p 2
  end
  call bs 25 w
  ret st
endfn

; 1 when "chunked" stands at byte i of r, in small or capital letters
fn bj_word r:buf i:i64 -> i64
  n = call ag_msg M_B_CHUNK
  m = static AG_MSG
  for k 0 n
    j = add i k
    c = ld8 r j
    c = or c 32
    x = ld8 m k
    if ne c x
      ret 0
    end
  end
  ret 1
endfn

fn bj_hex c:i64 -> i64
  if ge c 48
    if le c 57
      v = sub c 48
      ret v
    end
  end
  c = or c 32
  if ge c 97
    if le c 102
      v = sub c 87
      ret v
    end
  end
  ret -1
endfn

; the end of the string that starts after the quote at i: where its closing quote is (n when there is none)
fn bj_end r:buf n:i64 i:i64 -> i64
  j = add i 1
  while ult j n
    c = ld8 r j
    if eq c 34
      ret j
    end
    if eq c 92
      j = add j 1
    end
    j = add j 1
  end
  ret n
endfn

; after from, the next place where message k stands as a name: where its value starts, or -1
fn bj_find r:buf n:i64 k:i64 from:i64 -> i64
  kn = call ag_msg k
  m = static AG_MSG
  i = from
  while ult i n
    c = ld8 r i
    if ne c 34
      i = add i 1
      cont
    end
    e = call bj_end r n i
    ln = sub e i
    ln = sub ln 1
    same = 0
    if eq ln kn
      same = 1
      for q 0 kn
        j = add i q
        j = add j 1
        a = ld8 r j
        b = ld8 m q
        if ne a b
          same = 0
        end
      end
    end
    i = add e 1
    if eq same 0
      cont
    end
    while ult i n
      c = ld8 r i
      if ugt c 32
        break
      end
      i = add i 1
    end
    if uge i n
      ret -1
    end
    c = ld8 r i
    if ne c 58
      cont
    end
    i = add i 1
    while ult i n
      c = ld8 r i
      if ugt c 32
        break
      end
      i = add i 1
    end
    if uge i n
      ret -1
    end
    ret i
  end
  ret -1
endfn

; a sign beyond the plain ones, as NeOS's report shows it
fn bj_plain cp:i64 -> i64
  if lt cp 32
    ret 32
  end
  if lt cp 127
    ret cp
  end
  if eq cp 160
    ret 32
  end
  if ge cp 0x2018
    if le cp 0x201b
      ret 39
    end
  end
  if ge cp 0x201c
    if le cp 0x201f
      ret 34
    end
  end
  if ge cp 0x2010
    if le cp 0x2015
      ret 45
    end
  end
  if eq cp 0x2026
    ret 46
  end
  ret 63
endfn

fn ba_c c:i64
  o = call bg 6
  if uge o 1000
    ret
  end
  a = static BRA
  st8 a o c
  o = add o 1
  call bs 6 o
endfn

; byte j of an answer of n bytes; beyond its end a space
fn bj_at r:buf n:i64 j:i64 -> i64
  if uge j n
    ret 32
  end
  v = ld8 r j
  ret v
endfn

; the string whose quote is at i, read into BRA as plain signs; where it ends
fn bj_value r:buf n:i64 i:i64 -> i64
  e = call bj_end r n i
  j = add i 1
  while ult j e
    c = call bj_at r n j
    j = add j 1
    if eq c 92
      c = call bj_at r n j
      j = add j 1
      if eq c 117
        cp = 0
        for q 0 4
          x = call bj_at r n j
          x = call bj_hex x
          if lt x 0
            x = 0
          end
          cp = shl cp 4
          cp = add cp x
          j = add j 1
        end
        c = call bj_plain cp
      else
        if eq c 110
          c = 32
        end
        if eq c 116
          c = 32
        end
        if eq c 114
          c = 32
        end
      end
      call ba_c c
      cont
    end
    if ult c 128
      c = call bj_plain c
      call ba_c c
      cont
    end
    ; a sign of several bytes
    more = 1
    cp = and c 31
    if uge c 224
      more = 2
      cp = and c 15
    end
    if uge c 240
      more = 3
      cp = and c 7
    end
    for q 0 more
      if ult j e
        x = call bj_at r n j
        x = and x 63
        cp = shl cp 6
        cp = or cp x
        j = add j 1
      end
    end
    c = call bj_plain cp
    call ba_c c
  end
  ret e
endfn

; the number that follows name k in the answer, 0 without one
fn bj_num r:buf n:i64 k:i64 -> i64
  i = call bj_find r n k 0
  if lt i 0
    ret 0
  end
  v = 0
  while ult i n
    c = ld8 r i
    c = sub c 48
    if ugt c 9
      break
    end
    v = mul v 10
    v = add v c
    i = add i 1
  end
  ret v
endfn

; An answer is in: its words into dst, at most max; how many (0: none, and bridge_why says why). With status 200 the words are
; every string named "text"; with another status the service's own message is kept for the report and the answer is none.
fn bridge_take dst:buf max:i64 -> i64
  st = call bg 1
  if ne st 4
    ret 0
  end
  call bs 6 0
  r = static BRR
  b0 = call bridge_unwrap
  b1 = call bg 25
  bn = 0
  if ugt b1 b0
    bn = sub b1 b0
  end
  body = slice r b0 bn
  code = call bg 5
  k = M_B_KTEXT
  if ne code 200
    k = M_B_KMSG
  end
  from = 0
  loop
    i = call bj_find body bn k from
    if lt i 0
      break
    end
    from = i
    c = ld8 body i
    if eq c 34
      from = call bj_value body bn i
      from = add from 1
      if ne code 200
        break
      end
    end
  end
  s = call bg 0
  ki = M_B_TI1
  ko = M_B_TO1
  if eq s 3
    ki = M_B_TI3
    ko = M_B_TO3
  end
  v = call bj_num body bn ki
  call bs 23 v
  v = call bj_num body bn ko
  call bs 24 v
  n = call bg 6
  if ne code 200
    call bs 4 5
    call bs 1 5
    ret 0
  end
  if eq n 0
    call bs 4 6
    call bs 1 5
    ret 0
  end
  if gt n max
    n = max
  end
  a = static BRA
  for i 0 n
    c = ld8 a i
    st8 dst i c
  end
  ret n
endfn

fn bridge_tokens out:i64 -> i64
  i = add 23 out
  v = call bg i
  ret v
endfn

fn bridge_ms -> i64
  v = call bg 17
  ret v
endfn

; ---------------------------------------------------------------- the circuit's report and the usage log
fn bn_dec v:i64
  d = 1
  loop
    x = udiv v d
    if ult x 10
      break
    end
    d = mul d 10
  end
  while ne d 0
    x = udiv v d
    x = urem x 10
    x = add x 48
    call aco_c x
    d = udiv d 10
  end
endfn

; before the words or instead of them: where the message went and what came of it. The usage log gets one line with the
; service's name, the bytes sent and received and the status, and never the message or the key.
fn bridge_note
  st = call bg 1
  ag = call bg 7
  s = call bg 0
  call aco_head ag 0
  call au_msg M_U_ONLINE
  if eq st 6
    call aco_msg M_CR_NOSEND
    call aco_c 10
    call au_msg M_U_NO
    call au_c 10
    ret
  end
  k = add M_B_H1 s
  k = sub k 1
  call au_msg k
  call au_msg M_U_SENT
  v = call bg 3
  call au_dec v
  call au_msg M_U_GOT
  v = call bg 25
  call au_dec v
  call au_msg M_U_STATUS
  v = call bg 5
  call au_dec v
  call au_c 10
  if eq st 4
    call aco_msg M_CR_SENT
    call aco_msg k
    call aco_c 10
    ret
  end
  call aco_msg M_CR_BFAIL
  w = call bg 4
  k = add M_BW_1 w
  k = sub k 1
  call aco_msg k
  if eq w 5
    v = call bg 5
    call bn_dec v
    call aco_c 32
    a = static BRA
    n = call bg 6
    if gt n 200
      n = 200
    end
    for i 0 n
      c = ld8 a i
      call aco_c c
    end
  end
  call aco_c 10
endfn

; the words the service gave for the job that runs or ran last, for the window that shows them: up to len dst bytes; 0 without any
fn bridge_words dst:buf -> i64
  st = call bg 1
  if ne st 0
    ret 0
  end
  n = call bg 6
  cap = len dst
  if gt n cap
    n = cap
  end
  a = static BRA
  for i 0 n
    c = ld8 a i
    st8 dst i c
  end
  ret n
endfn

; another job starts: the words of the one before are not its own
fn bridge_forget
  st = call bg 1
  if eq st 0
    call bs 6 0
  end
endfn

; the answer was used or given up: the request, which held the key, and the answer are wiped. Of a failure no words stay
fn bridge_clear
  st = call bg 1
  if ne st 4
    call bs 6 0
  end
  q = static BRQ
  call ag_zero q
  r = static BRR
  call ag_zero r
  call bs 3 0
  call bs 25 0
  call bs 1 0
endfn
