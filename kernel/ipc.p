; K3: synchronous IPC over endpoint objects. A message is a label plus four words, copied register to register
; between the two threads' control blocks; nothing is buffered in the kernel. Send and receive need the SEND or
; RECV right on the endpoint capability. `ipc_call` sends and then waits for the receiver's `ipc_reply`.
; A message may carry one capability (T_XFER = the sender's slot, or -1) that is copied to the receiver with
; the rights it already has, if the sender's capability has GRANT. The receiver finds its slot in T_RESULT.
; Results: 0 ok, -1 invalid or insufficient capability, -2 endpoint revoked while waiting.
const E_BAD -1
const E_REVOKED -2

fn msg_set i:i64 x:i64 !hw
  t = call cur_tid
  k = add T_M0 i
  call tset t k x
endfn

fn msg_get i:i64 -> i64 !hw
  t = call cur_tid
  k = add T_M0 i
  r = call tget t k
  ret r
endfn

fn msg_xfer slot:i64 !hw
  t = call cur_tid
  call tset t T_XFER slot
endfn

fn msg_xslot -> i64 !hw
  t = call cur_tid
  r = call tget t T_RESULT
  ret r
endfn

fn msg_copy from:i64 to:i64
  for i 0 5
    k = add T_M0 i
    v = call tget from k
    call tset to k v
  end
  xs = call tget from T_XFER
  call tset from T_XFER -1
  call tset to T_RESULT -1
  if ge xs 0
    c = call cs_get from xs
    rt = shr c 16
    g = and rt R_GRANT
    if ne g 0
      s = call cap_install to c
      call tset to T_RESULT s
    end
  end
  call tset to T_SENDER from
endfn

; queue helpers: threads linked through T_NEXT, head in the endpoint (field q)
fn q_push o:i64 q:i64 t:i64
  call tset t T_NEXT -1
  h = call oget o q
  if lt h 0
    call oset o q t
  else
    loop
      n = call tget h T_NEXT
      if lt n 0
        break
      end
      h = n
    end
    call tset h T_NEXT t
  end
endfn

fn q_pop o:i64 q:i64 -> i64
  h = call oget o q
  if ge h 0
    n = call tget h T_NEXT
    call oset o q n
  end
  ret h
endfn

fn ep_create -> i64 !hw
  o = call obj_create K_EP 0 0
  ret o
endfn

; shared by send and call: wait=1 keeps the sender blocked for a reply
fn ipc_send_common slot:i64 wait:i64 -> i64 !hw
  f = call irq_save
  me = call cur_tid
  o = call cap_check me slot R_SEND K_EP
  if lt o 0
    call irq_restore f
    ret E_BAD
  end
  gen = call oget o O_GEN
  r = call q_pop o O_RECVQ
  if ge r 0
    call msg_copy me r
    call sched_wake r
    if ne wait 0
      call tset r T_REPLYTO me
      call sched_block
    end
  else
    call tset me T_WAITEP wait
    call q_push o O_SENDQ me
    call sched_block
  end
  g2 = call oget o O_GEN
  call irq_restore f
  if ne g2 gen
    ret E_REVOKED
  end
  ret 0
endfn

fn ipc_send slot:i64 -> i64 !hw
  r = call ipc_send_common slot 0
  ret r
endfn

fn ipc_call slot:i64 -> i64 !hw
  r = call ipc_send_common slot 1
  ret r
endfn

fn ipc_recv slot:i64 -> i64 !hw
  f = call irq_save
  me = call cur_tid
  o = call cap_check me slot R_RECV K_EP
  if lt o 0
    call irq_restore f
    ret E_BAD
  end
  gen = call oget o O_GEN
  s = call q_pop o O_SENDQ
  if ge s 0
    call msg_copy s me
    w = call tget s T_WAITEP
    if ne w 0
      call tset me T_REPLYTO s
    else
      call sched_wake s
    end
  else
    call q_push o O_RECVQ me
    call sched_block
  end
  g2 = call oget o O_GEN
  call irq_restore f
  if ne g2 gen
    ret E_REVOKED
  end
  ret 0
endfn

; answer the caller we last received from
fn ipc_reply -> i64 !hw
  f = call irq_save
  me = call cur_tid
  c = call tget me T_REPLYTO
  if lt c 0
    call irq_restore f
    ret E_BAD
  end
  call tset me T_REPLYTO -1
  call msg_copy me c
  call sched_wake c
  call irq_restore f
  ret 0
endfn

; revoke the endpoint behind slot s and wake everyone waiting on it (they see E_REVOKED)
fn ep_revoke t:i64 s:i64 -> i64 !hw
  f = call irq_save
  o = call cap_revoke t s K_EP
  if ge o 0
    loop
      w = call q_pop o O_SENDQ
      if lt w 0
        break
      end
      call sched_wake w
    end
    loop
      w = call q_pop o O_RECVQ
      if lt w 0
        break
      end
      call sched_wake w
    end
  end
  call irq_restore f
  ret o
endfn
