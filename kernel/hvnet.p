; Twin Core, step T5: a network card for the guest (docs/TWIN.md).
; Only after hv_net_give was called for a guest does it find a second device on its PCI bus: a virtio network card of the
; port-driven kind. The card's cable goes to one place only: NeOS's own network stack. A frame the guest sends is handed to
; NeOS when it is addressed to NeOS or to everyone, and thrown away otherwise; a frame NeOS sends to the guest's address or
; to everyone is handed to the guest. Nothing of the guest's reaches the PC's real adapter, and nothing from outside reaches
; the guest: that is a later switch, off until it is turned on for that guest (rule 7).
; Two rings of 16 frames each carry them between the thread that runs the guest and the thread that owns the stack: one
; side only writes a ring's head, the other only its tail.
static HVN 2048
const HN_ON 0
const HN_MAC 1
const HN_RING 2
const HN_TGH 3
const HN_TGT 4
const HN_FGH 5
const HN_FGT 6
const HN_FEAT 7
const HN_PFN0 8
const HN_PFN1 9
const HN_SEL 10
const HN_STAT 11
const HN_ISR 12
const HN_LAST0 13
const HN_LAST1 14
const HN_CMD 15
const HN_BAR 16
const HN_LINE 17
const HN_NTX 18
const HN_NRX 19
const HN_NDROP 20
const HN_NFULL 21
const HN_QN 128
const HN_IRQ 10
const HN_PAGES 16

fn hvn_get g:i64 f:i64 -> i64
  t = static HVN
  i = shl g 6
  i = add i f
  r = ld64 t i
  ret r
endfn

fn hvn_set g:i64 f:i64 x:i64
  t = static HVN
  i = shl g 6
  i = add i f
  st64 t i x
endfn

fn hvn_inc g:i64 f:i64
  x = call hvn_get g f
  x = add x 1
  call hvn_set g f x
endfn

; the card as it is when a guest is made or ended: not there. The rings' memory goes back
fn hvn_reset g:i64 !hw
  r = call hvn_get g HN_RING
  call hvn_set g HN_ON 0
  if ne r 0
    for i 0 HN_PAGES
      a = shl i 12
      a = add a r
      call pmm_free a
    end
  end
  for i 0 64
    call hvn_set g i 0
  end
  call hvn_set g HN_BAR 0xc041
  call hvn_set g HN_LINE HN_IRQ
endfn

; The gate: a guest has no network card until this is called for it. mac: its address, first byte lowest. 1 when given
fn hv_net_give g:i64 mac:i64 -> i64 !hw
  on = call hvn_get g HN_ON
  if ne on 0
    ret 1
  end
  r = call hv_pages HN_PAGES
  if eq r 0
    ret 0
  end
  call hvn_set g HN_RING r
  call hvn_set g HN_MAC mac
  call hvn_set g HN_ON 1
  ret 1
endfn

; frames the guest sent that reached NeOS, frames handed to the guest, frames of the guest's thrown away, frames lost to a full ring
fn hv_net_stat g:i64 which:i64 -> i64
  k = add HN_NTX which
  r = call hvn_get g k
  ret r
endfn

fn hvn_on g:i64 -> i64
  r = call hvn_get g HN_ON
  ret r
endfn

; where slot i of a ring is. which: 0 to the guest, 1 from the guest. A slot: its frame's length, then from byte 22 the ten
; zero bytes a virtio card puts before every frame, then from byte 32 the frame
fn hvn_slot g:i64 which:i64 i:i64 -> i64
  r = call hvn_get g HN_RING
  i = and i 15
  i = shl i 11
  r = add r i
  which = shl which 15
  r = add r which
  ret r
endfn

; six bytes at w as an address, first byte lowest
fn hvn_mac6 w:buf off:i64 -> i64
  r = 0
  for i 0 6
    k = add off i
    b = ld8 w k
    s = shl i 3
    b = shl b s
    r = or r b
  end
  ret r
endfn

; ---- the guest's side
; the guest says frames wait to be sent
fn hvn_tx g:i64 !hw
  pfn = call hvn_get g HN_PFN1
  if eq pfn 0
    ret
  end
  dt = shl pfn 12
  av = add dt 2048
  us = add dt 4096
  last = call hvn_get g HN_LAST1
  a = add av 2
  aidx = call hvp_ld g a 2
  if lt aidx 0
    ret
  end
  a = add us 2
  uidx = call hvp_ld g a 2
  did = 0
  while ne last aidx
    if uge did HN_QN
      break
    end
    k = and last 127
    k = shl k 1
    k = add k 4
    k = add k av
    head = call hvp_ld g k 2
    if ult head HN_QN
      call hvn_tx1 g dt head
    end
    k = and uidx 127
    k = shl k 3
    k = add k 4
    k = add k us
    call hvp_st g k 4 head
    k = add k 4
    call hvp_st g k 4 0
    uidx = add uidx 1
    uidx = and uidx 0xffff
    a = add us 2
    call hvp_st g a 2 uidx
    last = add last 1
    last = and last 0xffff
    did = add did 1
  end
  call hvn_set g HN_LAST1 last
  if ne did 0
    call hvn_set g HN_ISR 1
    ln = call hvn_get g HN_LINE
    ln = and ln 15
    call hvd_irq_raise g ln
  end
endfn

; one frame of the guest's, a chain of pieces that starts at `head`, into the ring towards NeOS
fn hvn_tx1 g:i64 dt:i64 head:i64 !hw
  h = call hvn_get g HN_FGH
  t = call hvn_get g HN_FGT
  used = sub h t
  if uge used 16
    call hvn_inc g HN_NFULL
    ret
  end
  slot = call hvn_slot g 1 h
  skip = 10
  n = 0
  ok = 1
  nx = head
  steps = 0
  more = 1
  while ne more 0
    steps = add steps 1
    if ugt steps HN_QN
      ok = 0
      break
    end
    if uge nx HN_QN
      ok = 0
      break
    end
    d = shl nx 4
    d = add d dt
    da = call hvp_ld g d 8
    d8 = add d 8
    dl = call hvp_ld g d8 4
    d12 = add d 12
    fl = call hvp_ld g d12 2
    d14 = add d 14
    nx = call hvp_ld g d14 2
    more = and fl 1
    wr = and fl 6
    if ne wr 0
      ok = 0
      break
    end
    if ule dl skip
      skip = sub skip dl
    else
      da = add da skip
      dl = sub dl skip
      skip = 0
      e = add n dl
      if ugt e 1514
        ok = 0
        break
      end
      ha = add slot 32
      ha = add ha n
      c = call hvp_copy g da ha dl 0
      if eq c 0
        ok = 0
        break
      end
      n = e
    end
  end
  if ult n 14
    ok = 0
  end
  if eq ok 0
    call hvn_inc g HN_NDROP
    ret
  end
  w = phys slot 32
  st64 w 0 n
  h = add h 1
  call hvn_set g HN_FGH h
endfn

; frames NeOS sent wait for the guest: hand over as many as the guest has room for. Called before every turn of the guest
fn hvn_pump g:i64 !hw
  on = call hvn_get g HN_ON
  if eq on 0
    ret
  end
  h = call hvn_get g HN_TGH
  t = call hvn_get g HN_TGT
  if eq h t
    ret
  end
  pfn = call hvn_get g HN_PFN0
  st = call hvn_get g HN_STAT
  st = and st 4
  if eq pfn 0
    st = 0
  end
  if eq st 0
    ; the guest has not set the card up: frames for it are not kept
    call hvn_set g HN_TGT h
    ret
  end
  dt = shl pfn 12
  av = add dt 2048
  us = add dt 4096
  last = call hvn_get g HN_LAST0
  a = add av 2
  aidx = call hvp_ld g a 2
  a = add us 2
  uidx = call hvp_ld g a 2
  did = 0
  while ne t h
    if eq last aidx
      break
    end
    k = and last 127
    k = shl k 1
    k = add k 4
    k = add k av
    head = call hvp_ld g k 2
    slot = call hvn_slot g 0 t
    n = 0
    if ult head HN_QN
      n = call hvn_rx1 g dt head slot
    end
    k = and uidx 127
    k = shl k 3
    k = add k 4
    k = add k us
    call hvp_st g k 4 head
    k = add k 4
    call hvp_st g k 4 n
    uidx = add uidx 1
    uidx = and uidx 0xffff
    a = add us 2
    call hvp_st g a 2 uidx
    last = add last 1
    last = and last 0xffff
    t = add t 1
    did = add did 1
    if ne n 0
      call hvn_inc g HN_NRX
    end
  end
  call hvn_set g HN_LAST0 last
  call hvn_set g HN_TGT t
  if ne did 0
    call hvn_set g HN_ISR 1
    ln = call hvn_get g HN_LINE
    ln = and ln 15
    call hvd_irq_raise g ln
  end
endfn

; the frame in `slot` into the guest's pieces that start at `head`. Returns the bytes written, 0 when it did not fit
fn hvn_rx1 g:i64 dt:i64 head:i64 slot:i64 -> i64 !hw
  w = phys slot 32
  n = ld64 w 0
  n = add n 10
  src = add slot 22
  done = 0
  nx = head
  steps = 0
  more = 1
  while ne more 0
    if uge done n
      break
    end
    steps = add steps 1
    if ugt steps HN_QN
      ret 0
    end
    if uge nx HN_QN
      ret 0
    end
    d = shl nx 4
    d = add d dt
    da = call hvp_ld g d 8
    d8 = add d 8
    dl = call hvp_ld g d8 4
    d12 = add d 12
    fl = call hvp_ld g d12 2
    d14 = add d 14
    nx = call hvp_ld g d14 2
    more = and fl 1
    wr = and fl 2
    if eq wr 0
      ret 0
    end
    c = sub n done
    if ugt c dl
      c = dl
    end
    ha = add src done
    ok = call hvp_copy g da ha c 1
    if eq ok 0
      ret 0
    end
    done = add done c
  end
  if ult done n
    ret 0
  end
  ret n
endfn

; one byte of the card's 64 ports
fn hvn_byte g:i64 off:i64 -> i64
  x = 0
  sh = 0
  sel = call hvn_get g HN_SEL
  if ult off 4
    ; the card says its address itself (feature 5); nothing else is offered
    x = 0x20
    sh = off
  end
  if uge off 8
    if ult off 12
      if eq sel 0
        x = call hvn_get g HN_PFN0
      end
      if eq sel 1
        x = call hvn_get g HN_PFN1
      end
      sh = sub off 8
    end
  end
  if uge off 12
    if ult off 14
      if ult sel 2
        x = HN_QN
      end
      sh = sub off 12
    end
  end
  if uge off 14
    if ult off 16
      x = sel
      sh = sub off 14
    end
  end
  if eq off 18
    x = call hvn_get g HN_STAT
  end
  if eq off 19
    x = call hvn_get g HN_ISR
    call hvn_set g HN_ISR 0
  end
  if uge off 20
    if ult off 26
      x = call hvn_get g HN_MAC
      sh = sub off 20
    end
  end
  if eq off 26
    ; the cable is in
    x = 1
  end
  sh = shl sh 3
  x = shr x sh
  x = and x 0xff
  ret x
endfn

fn hvn_out g:i64 off:i64 val:i64 !hw
  sel = call hvn_get g HN_SEL
  if eq off 4
    call hvn_set g HN_FEAT val
  end
  if eq off 8
    val = and val 0xffffffff
    if eq sel 0
      call hvn_set g HN_PFN0 val
      call hvn_set g HN_LAST0 0
    end
    if eq sel 1
      call hvn_set g HN_PFN1 val
      call hvn_set g HN_LAST1 0
    end
  end
  if eq off 14
    val = and val 0xffff
    call hvn_set g HN_SEL val
  end
  if eq off 16
    val = and val 0xffff
    if eq val 1
      call hvn_tx g
    end
  end
  if eq off 18
    val = and val 0xff
    call hvn_set g HN_STAT val
    if eq val 0
      call hvn_set g HN_PFN0 0
      call hvn_set g HN_PFN1 0
      call hvn_set g HN_LAST0 0
      call hvn_set g HN_LAST1 0
      call hvn_set g HN_ISR 0
      call hvn_set g HN_FEAT 0
      call hvn_set g HN_SEL 0
    end
  end
endfn

; device 2 of the guest's PCI bus
fn hvn_cfg g:i64 reg:i64 -> i64
  on = call hvn_get g HN_ON
  if eq on 0
    ret 0xffffffff
  end
  if eq reg 0
    ret 0x10001af4
  end
  if eq reg 4
    r = call hvn_get g HN_CMD
    ret r
  end
  if eq reg 8
    ret 0x02000000
  end
  if eq reg 0x10
    r = call hvn_get g HN_BAR
    ret r
  end
  if eq reg 0x2c
    ret 0x00011af4
  end
  if eq reg 0x3c
    r = call hvn_get g HN_LINE
    r = and r 0xff
    r = or r 0x100
    ret r
  end
  ret 0
endfn

fn hvn_cfgw g:i64 reg:i64 w:i64
  if eq reg 4
    w = and w 0x0407
    call hvn_set g HN_CMD w
  end
  if eq reg 0x10
    w = and w 0xffc0
    w = or w 1
    call hvn_set g HN_BAR w
  end
  if eq reg 0x3c
    w = and w 0xff
    call hvn_set g HN_LINE w
  end
endfn

; a port of the card? 1: yes, and r64 for a read is left with hvp_set HP_INVAL
fn hvn_io g:i64 port:i64 isin:i64 sz:i64 val:i64 -> i64 !hw
  on = call hvn_get g HN_ON
  if eq on 0
    ret 0
  end
  b = call hvn_get g HN_BAR
  b = and b 0xffc0
  if eq b 0
    ret 0
  end
  if ult port b
    ret 0
  end
  off = sub port b
  if uge off 64
    ret 0
  end
  cmd = call hvn_get g HN_CMD
  cmd = and cmd 1
  if eq cmd 0
    ret 0
  end
  r = 0
  if ne isin 0
    for i 0 sz
      k = add off i
      x = call hvn_byte g k
      s = shl i 3
      x = shl x s
      r = or r x
    end
  else
    call hvn_out g off val
  end
  call hvp_set g HP_INVAL r
  ret 1
endfn

; ---- NeOS's side, called by the adapter layer (kernel/nic.p) on the thread that owns the network stack
; NeOS sends a frame. 1: it was for a guest alone and must not go to the adapter
fn hvn_host_send a:i64 ln:i64 -> i64 !hw
  if ult ln 14
    ret 0
  end
  if ugt ln 1514
    ret 0
  end
  w = phys a ln
  dst = call hvn_mac6 w 0
  all = and dst 1
  r = 0
  for g 0 4
    on = call hvn_get g HN_ON
    mac = call hvn_get g HN_MAC
    take = all
    if eq dst mac
      take = 1
      r = 1
    end
    if eq on 0
      take = 0
    end
    if ne take 0
      h = call hvn_get g HN_TGH
      t = call hvn_get g HN_TGT
      used = sub h t
      if uge used 16
        call hvn_inc g HN_NFULL
      else
        slot = call hvn_slot g 0 h
        sw = phys slot 2048
        for i 0 4
          st64 sw i 0
        end
        st64 sw 0 ln
        for i 0 ln
          x = ld8 w i
          k = add i 32
          st8 sw k x
        end
        h = add h 1
        call hvn_set g HN_TGH h
      end
    end
  end
  if eq all 0
    ret r
  end
  ret 0
endfn

; a frame a guest sent to NeOS or to everyone, into NeOS's receive buffer. Returns its length, 0 for none
fn hvn_host_recv -> i64 !hw
  mine = call nic_get 2
  for g 0 4
    on = call hvn_get g HN_ON
    if ne on 0
      loop
        h = call hvn_get g HN_FGH
        t = call hvn_get g HN_FGT
        if eq h t
          break
        end
        slot = call hvn_slot g 1 t
        sw = phys slot 2048
        n = ld64 sw 0
        dst = call hvn_mac6 sw 32
        all = and dst 1
        if eq dst mine
          all = 1
        end
        if ne all 0
          b = static NRXB
          for i 0 n
            k = add i 32
            x = ld8 sw k
            st8 b i x
          end
          t = add t 1
          call hvn_set g HN_FGT t
          call hvn_inc g HN_NTX
          ret n
        end
        ; for someone else: the guest's cable does not go there
        call hvn_inc g HN_NDROP
        t = add t 1
        call hvn_set g HN_FGT t
      end
    end
  end
  ret 0
endfn
