; Twin Core: the two hooks of the adapter layer (kernel/nic.p) into a guest's network card (kernel/hvnet.p).
; Images with the hypervisor but without the adapter layer, and the other way round, carry kernel/hvn_none.p instead.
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
