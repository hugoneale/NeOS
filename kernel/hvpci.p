; Twin Core, step T5: a drive for the guest (docs/TWIN.md).
; The guest sees a PCI bus with a host bridge and, only when NeOS gave this guest a drive, one virtio block device of the
; old port-driven kind (virtio 0.9 "legacy", which every Linux and the virtio drivers for Windows carry). All of it is ports,
; which already come to NeOS one by one: the two PCI configuration ports 0xcf8 and 0xcfc, and 64 ports of the device.
; The drive is a source (kernel/hvsrc.p): a run of the PC's memory or a file, named by the caller of hv_disk_give or hv_disk_src. A guest reads and writes only inside it:
; every request is checked against its length, and every address the guest names is looked up in the guest's own memory.
static HVP 2048
; HVP: 64 words per guest
const HP_ADDR 0
const HP_INVAL 1
const HP_BASE 2
const HP_SECT 3
const HP_RO 4
const HP_FEAT 5
const HP_PFN 6
const HP_SEL 7
const HP_STAT 8
const HP_ISR 9
const HP_LAST 10
const HP_CMD 11
const HP_BAR 12
const HP_NRD 13
const HP_NWR 14
const HP_NBAD 15
const HP_LINE 16
const HP_TSEC 20
const HP_TWROTE 21
const HP_OWN 22
const HP_QN 128
const HP_IRQ 11

fn hvp_get g:i64 f:i64 -> i64
  t = static HVP
  i = shl g 6
  i = add i f
  r = ld64 t i
  ret r
endfn

fn hvp_set g:i64 f:i64 x:i64
  t = static HVP
  i = shl g 6
  i = add i f
  st64 t i x
endfn

fn hvp_reset g:i64
  old = call hvp_get g HP_BASE
  own = call hvp_get g HP_OWN
  if ne old 0
    if ne own 0
      old = sub old 1
      call hv_src_free old
    end
  end
  for i 0 64
    call hvp_set g i 0
  end
  call hvp_set g HP_BAR 0xc001
  call hvp_set g HP_LINE HP_IRQ
endfn

; The gate: a guest has no drive until this is called for it. base: where the drive's bytes are in the PC's memory,
; bytes: how many (whole sectors of 512 are used), ro: 1 for a drive the guest may only read
fn hv_disk_give g:i64 base:i64 bytes:i64 ro:i64
  old = call hvp_get g HP_BASE
  if ne old 0
    ; the same guest's drive again (read-only switched): the old source goes, if NeOS made it here
    own = call hvp_get g HP_OWN
    if ne own 0
      old = sub old 1
      call hv_src_free old
    end
  end
  src = call hv_src_mem base bytes
  call hv_disk_src g src ro
  call hvp_set g HP_OWN 1
endfn

; the same gate for a drive that is a source (kernel/hvsrc.p), a file for one: what the guest writes is kept there.
; The source stays the caller's to free after the guest has ended
fn hv_disk_src g:i64 src:i64 ro:i64
  if lt src 0
    ret
  end
  bytes = call hv_src_len src
  s = shr bytes 9
  k = add src 1
  call hvp_set g HP_BASE k
  call hvp_set g HP_SECT s
  call hvp_set g HP_RO ro
  call hvp_set g HP_OWN 0
endfn

; sectors read, sectors written, requests refused
fn hv_disk_stat g:i64 which:i64 -> i64
  k = add HP_NRD which
  r = call hvp_get g k
  ret r
endfn

; n bytes (1 to 8) of guest memory at any address, lowest first; -1 when the guest has no memory there
fn hvp_ld g:i64 gpa:i64 n:i64 -> i64 !hw
  r = 0
  for i 0 n
    a = add gpa i
    b = call hv_ld8 g a
    if lt b 0
      ret -1
    end
    s = shl i 3
    b = shl b s
    r = or r b
  end
  ret r
endfn

fn hvp_st g:i64 gpa:i64 n:i64 x:i64 !hw
  for i 0 n
    a = add gpa i
    b = and x 0xff
    call hv_st8 g a b
    x = shr x 8
  end
endfn

; copy n bytes between the guest's memory at gpa and the PC's memory at host. tog: 1 into the guest. Returns 0 when the
; guest has no memory somewhere in that range
fn hvp_copy g:i64 gpa:i64 host:i64 n:i64 tog:i64 -> i64 !hw
  done = 0
  while ult done n
    a = add gpa done
    pa = call hv_gpa g a
    if eq pa 0
      ret 0
    end
    off = and pa 0xfff
    c = sub 4096 off
    left = sub n done
    if ugt c left
      c = left
    end
    pg = and pa 0xfffffffffffff000
    gw = phys pg 4096
    ha = add host done
    hw = phys ha c
    if ne tog 0
      for i 0 c
        x = ld8 hw i
        k = add off i
        st8 gw k x
      end
    else
      for i 0 c
        k = add off i
        x = ld8 gw k
        st8 hw i x
      end
    end
    done = add done c
  end
  ret 1
endfn

; one piece of a request's data: dl bytes at the guest's address da, which the guest lets NeOS write (wr) or not.
; Returns 0, or 1 (refused: outside the drive, not whole sectors, a write to a read-only drive), or 2 (a request NeOS does not know)
fn hvb_piece g:i64 typ:i64 da:i64 dl:i64 wr:i64 -> i64 !hw
  if eq typ 4
    ; "make it lasting": the drive is memory, there is nothing to do
    ret 0
  end
  if eq typ 8
    ; the drive's name, 20 bytes
    if eq wr 0
      ret 1
    end
    if ult dl 20
      ret 1
    end
    call hvp_st g da 8 0x6977742d534f654e
    a = add da 8
    call hvp_st g a 8 0x00006b7369642d6e
    a = add da 16
    call hvp_st g a 4 0
    x = call hvp_get g HP_TWROTE
    x = add x 20
    call hvp_set g HP_TWROTE x
    ret 0
  end
  if ugt typ 1
    ret 2
  end
  ro = call hvp_get g HP_RO
  if eq typ 0
    if eq wr 0
      ret 1
    end
  else
    if ne wr 0
      ret 1
    end
    if ne ro 0
      ret 1
    end
  end
  low = and dl 511
  if ne low 0
    ret 1
  end
  sec = call hvp_get g HP_TSEC
  nsect = call hvp_get g HP_SECT
  cnt = shr dl 9
  e = add sec cnt
  if ugt e nsect
    ret 1
  end
  if ult e sec
    ret 1
  end
  ha = shl sec 9
  src = call hvp_get g HP_BASE
  src = sub src 1
  ok = 0
  if eq typ 0
    ok = call hv_src_guest g src ha da dl 1
    x = call hvp_get g HP_TWROTE
    x = add x dl
    call hvp_set g HP_TWROTE x
    x = call hvp_get g HP_NRD
    x = add x cnt
    call hvp_set g HP_NRD x
  else
    ok = call hv_src_guest g src ha da dl 0
    x = call hvp_get g HP_NWR
    x = add x cnt
    call hvp_set g HP_NWR x
  end
  call hvp_set g HP_TSEC e
  if eq ok 0
    ret 1
  end
  ret 0
endfn

; one request of the guest: a chain of descriptors that starts at `head`. Returns the bytes NeOS wrote into the guest
fn hvb_req g:i64 dt:i64 head:i64 -> i64 !hw
  d = shl head 4
  d = add d dt
  ha = call hvp_ld g d 8
  d8 = add d 8
  hl = call hvp_ld g d8 4
  d12 = add d 12
  fl = call hvp_ld g d12 2
  d14 = add d 14
  nx = call hvp_ld g d14 2
  typ = -1
  sec = 0
  if uge hl 16
    typ = call hvp_ld g ha 4
    a = add ha 8
    sec = call hvp_ld g a 8
  end
  st = 0
  call hvp_set g HP_TWROTE 0
  call hvp_set g HP_TSEC sec
  steps = 0
  more = and fl 1
  while ne more 0
    steps = add steps 1
    if ugt steps HP_QN
      st = 1
      break
    end
    if uge nx HP_QN
      st = 1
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
    wr = and fl 2
    ind = and fl 4
    if ne ind 0
      st = 2
    end
    if eq more 0
      ; the last piece is the one byte NeOS answers in
      if eq wr 0
        break
      end
      if eq dl 0
        break
      end
      call hvp_st g da 1 st
      x = call hvp_get g HP_TWROTE
      x = add x 1
      call hvp_set g HP_TWROTE x
      break
    end
    if eq st 0
      st = call hvb_piece g typ da dl wr
    end
  end
  wrote = call hvp_get g HP_TWROTE
  if ne st 0
    x = call hvp_get g HP_NBAD
    x = add x 1
    call hvp_set g HP_NBAD x
  end
  ret wrote
endfn

; the guest says requests wait: do them all, write down that they are done, and ask for the device's interrupt
fn hvb_run g:i64 !hw
  pfn = call hvp_get g HP_PFN
  if eq pfn 0
    ret
  end
  st = call hvp_get g HP_STAT
  st = and st 4
  if eq st 0
    ret
  end
  dt = shl pfn 12
  av = add dt 2048
  us = add dt 4096
  last = call hvp_get g HP_LAST
  a = add av 2
  aidx = call hvp_ld g a 2
  if lt aidx 0
    ret
  end
  a = add us 2
  uidx = call hvp_ld g a 2
  did = 0
  while ne last aidx
    if uge did HP_QN
      break
    end
    k = and last 127
    k = shl k 1
    k = add k 4
    k = add k av
    head = call hvp_ld g k 2
    n = 0
    if ult head HP_QN
      n = call hvb_req g dt head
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
    did = add did 1
  end
  call hvp_set g HP_LAST last
  if ne did 0
    call hvp_set g HP_ISR 1
    ln = call hvp_get g HP_LINE
    ln = and ln 15
    call hvd_irq_raise g ln
  end
endfn

; one byte of the device's 64 ports
fn hvb_byte g:i64 off:i64 -> i64
  x = 0
  sh = 0
  hit = 0
  if ult off 4
    ro = call hvp_get g HP_RO
    x = shl ro 5
    sh = off
    hit = 1
  end
  if uge off 8
    if ult off 12
      x = call hvp_get g HP_PFN
      sh = sub off 8
      hit = 1
    end
  end
  if uge off 12
    if ult off 14
      sel = call hvp_get g HP_SEL
      if eq sel 0
        x = HP_QN
      end
      sh = sub off 12
      hit = 1
    end
  end
  if uge off 14
    if ult off 16
      x = call hvp_get g HP_SEL
      sh = sub off 14
      hit = 1
    end
  end
  if eq off 18
    x = call hvp_get g HP_STAT
    hit = 1
  end
  if eq off 19
    x = call hvp_get g HP_ISR
    call hvp_set g HP_ISR 0
    hit = 1
  end
  if uge off 20
    if ult off 28
      x = call hvp_get g HP_SECT
      sh = sub off 20
      hit = 1
    end
  end
  if eq hit 0
    ret 0
  end
  sh = shl sh 3
  x = shr x sh
  x = and x 0xff
  ret x
endfn

fn hvb_out g:i64 off:i64 sz:i64 val:i64 !hw
  if eq off 4
    call hvp_set g HP_FEAT val
  end
  if eq off 8
    sel = call hvp_get g HP_SEL
    if eq sel 0
      val = and val 0xffffffff
      call hvp_set g HP_PFN val
      call hvp_set g HP_LAST 0
    end
  end
  if eq off 14
    val = and val 0xffff
    call hvp_set g HP_SEL val
  end
  if eq off 16
    val = and val 0xffff
    if eq val 0
      call hvb_run g
    end
  end
  if eq off 18
    val = and val 0xff
    call hvp_set g HP_STAT val
    if eq val 0
      call hvp_set g HP_PFN 0
      call hvp_set g HP_LAST 0
      call hvp_set g HP_ISR 0
      call hvp_set g HP_FEAT 0
      call hvp_set g HP_SEL 0
    end
  end
endfn

; a 32-bit word of a device's PCI configuration. dev 0: the bridge every PCI bus starts with. dev 1: the drive, when given
fn hvp_cfg g:i64 dev:i64 reg:i64 -> i64
  if eq dev 0
    if eq reg 0
      ret 0x00014e45
    end
    if eq reg 8
      ret 0x06000000
    end
    ret 0
  end
  if eq dev 2
    r = call hvn_cfg g reg
    ret r
  end
  if ne dev 1
    ret 0xffffffff
  end
  s = call hvp_get g HP_SECT
  if eq s 0
    ret 0xffffffff
  end
  if eq reg 0
    ret 0x10011af4
  end
  if eq reg 4
    r = call hvp_get g HP_CMD
    ret r
  end
  if eq reg 8
    ret 0x01000000
  end
  if eq reg 0x10
    r = call hvp_get g HP_BAR
    ret r
  end
  if eq reg 0x2c
    ret 0x00021af4
  end
  if eq reg 0x3c
    r = call hvp_get g HP_LINE
    r = and r 0xff
    r = or r 0x100
    ret r
  end
  ret 0
endfn

; a port of the guest's PCI bus or of its drive? 1: yes, and for a read hvp_inval holds what it reads (sz bytes)
fn hvp_io g:i64 port:i64 isin:i64 sz:i64 val:i64 -> i64 !hw
  r = 0
  if eq port 0xcf8
    if eq sz 4
      if ne isin 0
        r = call hvp_get g HP_ADDR
      else
        val = and val 0xffffffff
        call hvp_set g HP_ADDR val
      end
      call hvp_set g HP_INVAL r
      ret 1
    end
  end
  if uge port 0xcfc
    if ule port 0xcff
      ad = call hvp_get g HP_ADDR
      en = shr ad 31
      r = 0xffffffff
      bus = shr ad 16
      bus = and bus 0xff
      dev = shr ad 11
      dev = and dev 31
      fnn = shr ad 8
      fnn = and fnn 7
      reg = and ad 0xfc
      if ne bus 0
        en = 0
      end
      if ne fnn 0
        en = 0
      end
      sh = and port 3
      sh = shl sh 3
      m = 0xffffffff
      if eq sz 1
        m = 0xff
      end
      if eq sz 2
        m = 0xffff
      end
      if ne en 0
        r = call hvp_cfg g dev reg
        if eq isin 0
          if eq dev 2
            if ne r 0xffffffff
              mm = shl m sh
              nv = and val m
              nv = shl nv sh
              keep = xor mm 0xffffffff
              w = and r keep
              w = or w nv
              call hvn_cfgw g reg w
            end
          end
          if eq dev 1
            if ne r 0xffffffff
              ; put the written bytes into the word, then keep the parts a guest may set
              mm = shl m sh
              nv = and val m
              nv = shl nv sh
              keep = xor mm 0xffffffff
              w = and r keep
              w = or w nv
              if eq reg 4
                w = and w 0x0407
                call hvp_set g HP_CMD w
              end
              if eq reg 0x10
                w = and w 0xffc0
                w = or w 1
                call hvp_set g HP_BAR w
              end
              if eq reg 0x3c
                w = and w 0xff
                call hvp_set g HP_LINE w
              end
            end
          end
        end
      end
      r = shr r sh
      r = and r m
      call hvp_set g HP_INVAL r
      ret 1
    end
  end
  nt = call hvn_io g port isin sz val
  if ne nt 0
    ret 1
  end
  s = call hvp_get g HP_SECT
  if eq s 0
    ret 0
  end
  b = call hvp_get g HP_BAR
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
  cmd = call hvp_get g HP_CMD
  cmd = and cmd 1
  if eq cmd 0
    ret 0
  end
  if ne isin 0
    for i 0 sz
      k = add off i
      x = call hvb_byte g k
      s = shl i 3
      x = shl x s
      r = or r x
    end
  else
    call hvb_out g off sz val
  end
  call hvp_set g HP_INVAL r
  ret 1
endfn

fn hvp_inval g:i64 -> i64
  r = call hvp_get g HP_INVAL
  ret r
endfn
