; N1: the network-adapter layer. A driver family fills NICS and provides send/receive; everything above
; (kernel/net.p) sees only nic_send, nic_recv and the MAC address.
static NICS 128
static NRXB 2048
static NTXB 2048
; NICS words: 0 kind (0 none, 1 virtio-net, 2 e1000, 3 rtl8139, 4 rtl8125; 8168/8169 are recognised but refused), 1 link up, 2 MAC (6 bytes, byte 0 lowest),
;             3 frames sent, 4 frames received, 5 send failures, 6 receive drops, 7 base (port or mmio), 8 bdf,
;             9 receive buffers go back to the adapter every so many frames (0 or 1: each one; kernel/smart.p may learn it),
;             10 frames taken since they last went back, 11 processor cycles spent asking the adapter for frames,
;             12 and 13 what the start-up log says about an RTL8125 (kernel/rtl8125.p)

; A driver that has taken a frame asks whether it is time to tell the adapter that its buffers are free again. Telling costs a
; write to a register, which in a virtual machine and in a service is the dearest thing a driver does; telling once for several
; frames is allowed by every adapter here as long as it is told before its buffers run out, and at the latest when nothing
; more is waiting (nic_owed). Each driver has its own upper limit.
fn nic_giveback -> i64
  n = static NICS
  ev = ld64 n 9
  p = ld64 n 10
  p = add p 1
  if uge p ev
    st64 n 10 0
    ret 1
  end
  st64 n 10 p
  ret 0
endfn

; nothing more is waiting: 1 when the adapter has not been told yet about frames that were taken
fn nic_owed -> i64
  n = static NICS
  p = ld64 n 10
  if eq p 0
    ret 0
  end
  st64 n 10 0
  ret 1
endfn

fn nic_get i:i64 -> i64
  n = static NICS
  r = ld64 n i
  ret r
endfn

fn nic_set i:i64 v:i64
  n = static NICS
  st64 n i v
endfn

fn nic_count i:i64
  n = static NICS
  v = ld64 n i
  v = add v 1
  st64 n i v
endfn

; busy-wait about n PIT ticks (10 ms each) while still polling nothing; used by drivers during reset
fn nic_delay n:i64 !hw
  t0 = call kst_get 2
  lim = add t0 n
  loop
    now = call kst_get 2
    if uge now lim
      break
    end
    pause
  end
endfn

; find an adapter on the PCI bus and bring it up. Returns the driver kind (0 = none found or failed).
fn nic_init -> i64 !hw
  call pci_scan
  cnt = call pci_count
  bdf = 0
  vend = 0
  devid = 0
  k = 0
  ix = 0
  while lt ix cnt
    vd = call pci_get ix 1
    v = and vd 0xffff
    d = shr vd 16
    kk = call pci_nic_kind v d
    if ne kk 0
      bdf = call pci_get ix 0
      vend = v
      devid = d
      k = kk
      break
    end
    ix = add ix 1
  end
  if eq bdf 0
    ret 0
  end
  call pci_enable bdf
  call nic_set 8 bdf
  ok = 0
  if eq k 1
    ok = call vio_init bdf
  end
  if eq k 2
    ok = call e1k_init bdf
  end
  if eq k 3
    ok = call rtl_init bdf
  end
  if eq k 4
    ok = call r169_init bdf
  end
  r = 0
  if ne ok 0
    call nic_set 0 k
    call nic_set 1 1
    r = k
  end
  ret r
endfn

; send the frame at physical address a (len bytes, at most 1514). Returns 1 on success.
fn nic_hw_send a:i64 ln:i64 -> i64 !hw
  k = call nic_get 0
  r = 0
  if ugt ln 1514
    ret 0
  end
  if eq k 1
    r = call vio_send a ln
  end
  if eq k 2
    r = call e1k_send a ln
  end
  if eq k 3
    r = call rtl_send a ln
  end
  if eq k 4
    r = call r169_send a ln
  end
  if ne r 0
    call nic_count 3
  else
    call nic_count 5
  end
  ret r
endfn

; the next received frame, copied to NRXB; returns its length or 0
fn nic_hw_recv -> i64 !hw
  k = call nic_get 0
  r = 0
  c0 = rdtsc
  if eq k 1
    r = call vio_recv
  end
  if eq k 2
    r = call e1k_recv
  end
  if eq k 3
    r = call rtl_recv
  end
  if eq k 4
    r = call r169_recv
  end
  c1 = rdtsc
  c1 = sub c1 c0
  n = static NICS
  c0 = ld64 n 11
  c1 = add c1 c0
  st64 n 11 c1
  if ne r 0
    call nic_count 4
  end
  ret r
endfn

fn nic_mac_byte i:i64 -> i64
  m = call nic_get 2
  s = mul i 8
  m = shr m s
  m = and m 255
  ret m
endfn

; the net.p-facing entry points: through the 802.11 layer when the virtual radio is in use
; bytes sent and received since the start
static NBYT 16
fn nic_send a:i64 ln:i64 -> i64 !hw
  ; a guest's network card hangs on NeOS's stack (kernel/hvnet.p): a frame for a guest alone does not go to the adapter
  tw = call hvn_host_send a ln
  if ne tw 0
    ret 1
  end
  nb = static NBYT
  v = ld64 nb 0
  v = add v ln
  st64 nb 0 v
  m = call wg 12
  if eq m 0
    r = call nic_hw_send a ln
    ret r
  end
  r = call wl_tx_eth a ln
  ret r
endfn

fn nic_recv -> i64 !hw
  ; a frame from a guest's network card comes first
  tw = call hvn_host_recv
  if ne tw 0
    ret tw
  end
  m = call wg 12
  if eq m 0
    r = call nic_hw_recv
    nb = static NBYT
    v = ld64 nb 1
    v = add v r
    st64 nb 1 v
    ret r
  end
  loop
    n = call nic_hw_recv
    if eq n 0
      ret 0
    end
    nb = static NBYT
    v = ld64 nb 1
    v = add v n
    st64 nb 1 v
    r = call wl_rx n
    if ne r 0
      ret r
    end
  end
  ret 0
endfn

; the adapter's hardware address, as one of the things the random number generator is seeded with (kernel/rng.p)
fn rng_mac -> i64
  r = call nic_get 2
  ret r
endfn
