; USB drives: sticks, disks in a USB case, and cards in a USB reader. Bulk-Only Transport with the SCSI transparent command set:
; INQUIRY, TEST UNIT READY, REQUEST SENSE, READ CAPACITY (10), MODE SENSE (6), READ (10), WRITE (10), SYNCHRONIZE CACHE (10).
; 512-byte blocks, up to 8 per command (one 4 KiB frame, which is also one block of NeFS).
;
; A drive is one logical unit of one device: a stick has one, a card reader one for each slot. Each drive that holds a medium is
; a row of kind 7 in the block table (kernel/blk.p), so NeBoot, the sealed volume, the updater and the installer use it like any
; other disk. Slots without a card are asked again once a second.
;
; A drive that is pulled out, or whose card is taken out, keeps its row. A caller in the middle of a read or write waits there
; for up to UD_WAIT ticks. The drive that comes back is taken for the same one only when it has the same size and the same first
; sector, and then the caller goes on and has only seen a pause. Another stick in the same socket is another drive.
;
; A command that goes wrong in the transport is followed by the reset the standard asks for (the class request, then both
; endpoints cleared), and a read or write is tried three times.
const UD_MAX 8
const UD_W 8
const UD_WAIT 1500
const UD_NOWAIT 1024
static UMD 512
; UMD words per drive (8 each): 0 state (0 free, 1 there, 2 gone), 1 unit, 2 logical unit, 3 sectors, 4 what its first sector
;   adds up to, 5 its row in the block table + 1, 6 read-only, 7 nobody waits for it any more
static UMS 128
; UMS words: 0 drives go into the block table as they come (after the first blk_probe), 1 commands, 2 transport resets,
;   3 sense of the last refused command (key << 16 | code << 8 | qualifier), 4 tick of the last look at empty slots,
;   5 the installer's rule: no drive that cannot be written, and not the disc this was started from, 6 drives passed over by it,
;   7 reads and writes tried again, 8 drives that came back

; what a drive says it is: 24 bytes of its answer to INQUIRY, the maker (8) and the product (16), as the device wrote them.
; UMINQ holds the last eight answers, 4 words each: the unit and logical unit + 1, then the bytes. UMDNM has them for each drive
static UMINQ 256
static UMINQT 8
static UMDNM 256

; the answer to INQUIRY in the unit's frame is kept for when the logical unit becomes a drive
fn ums_inq_keep u:i64 lun:i64 dp:i64 !hw
  t = static UMINQ
  key = shl u 8
  key = or key lun
  key = add key 1
  at = -1
  for i 0 8
    j = shl i 2
    x = ld64 t j
    if eq x key
      at = i
    end
  end
  if lt at 0
    tn = static UMINQT
    at = ld64 tn 0
    x = add at 1
    x = and x 7
    st64 tn 0 x
  end
  j = shl at 2
  st64 t j key
  va = call dma_va dp
  w = phys va 36
  for k 0 24
    o = add k 8
    c = ld8 w o
    b = shl j 3
    b = add b 8
    b = add b k
    st8 t b c
  end
endfn

; drive i is logical unit lun of unit u: its name is the answer kept for that one, or nothing
fn umd_name_set i:i64 u:i64 lun:i64
  t = static UMINQ
  nm = static UMDNM
  key = shl u 8
  key = or key lun
  key = add key 1
  b = shl i 2
  for k 0 3
    j = add b k
    st64 nm j 0
  end
  for s 0 8
    j = shl s 2
    x = ld64 t j
    if eq x key
      for k 0 3
        a = add j 1
        a = add a k
        v = ld64 t a
        a = add b k
        st64 nm a v
      end
    end
  end
endfn

; word k (0 to 2) of the name of drive i
fn umd_name i:i64 k:i64 -> i64
  nm = static UMDNM
  if uge i UD_MAX
    ret 0
  end
  if uge k 3
    ret 0
  end
  j = shl i 2
  j = add j k
  r = ld64 nm j
  ret r
endfn

fn umd_get i:i64 k:i64 -> i64
  s = static UMD
  j = mul i UD_W
  j = add j k
  r = ld64 s j
  ret r
endfn

fn umd_set i:i64 k:i64 v:i64
  s = static UMD
  j = mul i UD_W
  j = add j k
  st64 s j v
endfn

fn ums_get k:i64 -> i64
  s = static UMS
  r = ld64 s k
  ret r
endfn

fn ums_set k:i64 v:i64
  s = static UMS
  st64 s k v
endfn

fn ums_bump k:i64
  s = static UMS
  v = ld64 s k
  v = add v 1
  st64 s k v
endfn

; a storage command may take its time: a stick that is tidying up answers after seconds. About ten seconds at 3 GHz
const UD_PATIENCE 30

fn bulk_xfer slot:i64 dci:i64 pa:i64 len:i64 -> i64 !hw
  x = call ring_push slot dci pa len 0 0x420
  call ug_set 12 UD_PATIENCE
  cc = call xhci_wait slot dci
  call ug_set 12 0
  ret cc
endfn

; the device's side of an endpoint that refused (the controller's side is put in order by xhci_wait)
fn ms_unhalt u:i64 ea:i64 !hw
  s = call usb_setup 0x02 1 0 ea 0
  cc = call usb_ctrl u s 0 0 0
endfn

; Bulk-Only Mass Storage Reset, then both endpoints: what the standard asks for after a transport error
fn ms_reset u:i64 !hw
  call ums_bump 2
  ifn = call xd_get u 11
  s = call usb_setup 0x21 0xff 0 ifn 0
  cc = call usb_ctrl u s 0 0 0
  ea = call xd_get u 49
  call ms_unhalt u ea
  ea = call xd_get u 50
  call ms_unhalt u ea
endfn

; how long the command block of an operation is
fn ms_cblen op:i64 -> i64
  r = 12
  if ult op 0x60
    r = 10
  end
  if ult op 0x20
    r = 6
  end
  ret r
endfn

; one command, as the transport has it. cb0 and cb1 hold the first 16 command bytes as two words. dl = 1 when data comes from the
; device, + logical unit * 256. The data is len bytes at physical address dpa.
; 0 done, 5 the device refused the command (ask for its sense), anything else: the transport went wrong
fn ms_bot u:i64 cb0:i64 cb1:i64 dpa:i64 len:i64 dl:i64 -> i64 !hw
  dirin = and dl 1
  lun = shr dl 8
  lun = and lun 15
  buf = call xd_get u 6
  tag = call ug_get 2
  tag = add tag 1
  tag = and tag 0xffffffff
  call ug_set 2 tag
  bufv = call dma_va buf
  w = phys bufv 64
  for i 0 8
    st64 w i 0
  end
  st32 w 0 0x43425355
  st32 w 1 tag
  st32 w 2 len
  fl = 0
  if ne dirin 0
    fl = 0x80
  end
  st8 w 12 fl
  st8 w 13 lun
  op = and cb0 255
  cl = call ms_cblen op
  st8 w 14 cl
  for i 0 16
    ci = add 15 i
    v = cb0
    ii = i
    if uge i 8
      v = cb1
      ii = sub i 8
    end
    sh = mul ii 8
    v = shr v sh
    v = and v 255
    st8 w ci v
  end
  call ums_bump 1
  dout = call xd_get u 9
  din = call xd_get u 8
  cc = call bulk_xfer u dout buf 31
  if ne cc 1
    ret 1
  end
  if ne len 0
    ea = 0
    if ne dirin 0
      cc = call bulk_xfer u din dpa len
      ea = call xd_get u 49
    else
      cc = call bulk_xfer u dout dpa len
      ea = call xd_get u 50
    end
    ok = call cc_ok cc
    if eq ok 0
      if ne cc 6
        ret 2
      end
      ; the device ended the data with a refusal: its status follows
      call ms_unhalt u ea
    end
  end
  csw = add buf 512
  cc = call bulk_xfer u din csw 13
  if eq cc 6
    ea = call xd_get u 49
    call ms_unhalt u ea
    cc = call bulk_xfer u din csw 13
  end
  if ne cc 1
    ret 3
  end
  sg = call m32 csw
  if ne sg 0x53425355
    ret 4
  end
  c4 = add csw 4
  tg = call m32 c4
  if ne tg tag
    ret 4
  end
  c12 = add csw 12
  st = call m8 c12
  if eq st 0
    ret 0
  end
  if eq st 1
    ret 5
  end
  ret 6
endfn

; the same, and the transport is put in order again when it went wrong
fn ms_cmd u:i64 cb0:i64 cb1:i64 dpa:i64 len:i64 dl:i64 -> i64 !hw
  r = call ms_bot u cb0 cb1 dpa len dl
  if ne r 0
    if ne r 5
      live = call xd_get u 47
      ab = call ug_get 11
      if ne live 0
        if ne ab u
          call ms_reset u
        end
      end
    end
  end
  ret r
endfn

; REQUEST SENSE: why the last command was refused. key << 16 | code << 8 | qualifier; -1 when the device does not say
fn ms_sense u:i64 lun:i64 -> i64 !hw
  buf = call xd_get u 6
  sb = add buf 1024
  cb = shl 18 32
  cb = or cb 0x03
  dl = shl lun 8
  dl = or dl 1
  r = call ms_cmd u cb 0 sb 18 dl
  if ne r 0
    call ums_set 3 -1
    ret -1
  end
  a = add sb 2
  key = call m8 a
  key = and key 15
  a = add sb 12
  asc = call m8 a
  a = add sb 13
  q = call m8 a
  v = shl key 16
  asc = shl asc 8
  v = or v asc
  v = or v q
  call ums_set 3 v
  ret v
endfn

; a 32-bit number the other way round
fn ms_be32 v:i64 -> i64
  a = shr v 24
  a = and a 0xff
  b = shr v 8
  b = and b 0xff00
  c = shl v 8
  c = and c 0xff0000
  d = shl v 24
  d = and d 0xff000000
  r = or a b
  r = or r c
  r = or r d
  ret r
endfn

; READ (10) or WRITE (10) of n blocks (1 to 8) at lba, between the device and the unit's frame. 0 when done
fn ums_io u:i64 lun:i64 wr:i64 lba:i64 n:i64 -> i64 !hw
  if ugt n 8
    ret 9
  end
  dp = call xd_get u 28
  if eq dp 0
    ret 9
  end
  len = shl n 9
  op = 0x28
  if ne wr 0
    op = 0x2a
  end
  ; op, flags 0, lba (4 bytes, highest first), group 0, count (2 bytes), control 0
  cb0 = op
  l3 = shr lba 24
  l3 = and l3 255
  l2 = shr lba 16
  l2 = and l2 255
  l1 = shr lba 8
  l1 = and l1 255
  l0 = and lba 255
  t = shl l3 16
  cb0 = or cb0 t
  t = shl l2 24
  cb0 = or cb0 t
  t = shl l1 32
  cb0 = or cb0 t
  t = shl l0 40
  cb0 = or cb0 t
  cb1 = and n 255
  dl = shl lun 8
  if eq wr 0
    dl = or dl 1
  end
  r = call ms_cmd u cb0 cb1 dp len dl
  ret r
endfn

; what 512 bytes add up to: enough to tell one drive's first sector from another's
fn ums_sum pa:i64 -> i64 !hw
  pa = call dma_va pa
  w = phys pa 512
  h = 0x4e654f53
  for i 0 64
    x = ld64 w i
    h = mul h 0x100000001b3
    h = xor h x
  end
  ret h
endfn

; ---- the table of drives ----
; the drive of (unit, logical unit) that is there; -1 when none
fn umd_find u:i64 lun:i64 -> i64
  for i 0 UD_MAX
    st = call umd_get i 0
    if eq st 1
      a = call umd_get i 1
      b = call umd_get i 2
      if eq a u
        if eq b lun
          ret i
        end
      end
    end
  end
  ret -1
endfn

; into the block table, once that is being kept
fn umd_row i:i64 !hw
  on = call ums_get 0
  if eq on 0
    ret
  end
  have = call umd_get i 5
  if ne have 0
    ret
  end
  sec = call umd_get i 3
  d = call blk_add 7 sec i 0 0
  if ge d 0
    d = add d 1
    call umd_set i 5 d
  end
endfn

; a drive with a medium was found: one that was here before comes back to its row, any other gets a new one. Its number, or -1
fn umd_add u:i64 lun:i64 sec:i64 sum:i64 -> i64 !hw
  r = -1
  for i 0 UD_MAX
    st = call umd_get i 0
    if eq st 2
      a = call umd_get i 3
      b = call umd_get i 4
      if eq a sec
        if eq b sum
          if lt r 0
            r = i
          end
        end
      end
    end
  end
  if ge r 0
    call umd_set r 1 u
    call umd_set r 2 lun
    call umd_set r 7 0
    call umd_set r 0 1
    call ums_bump 8
    ret r
  end
  for i 0 UD_MAX
    st = call umd_get i 0
    if eq st 0
      if lt r 0
        r = i
      end
    end
  end
  if lt r 0
    ret -1
  end
  call umd_set r 1 u
  call umd_set r 2 lun
  call umd_set r 3 sec
  call umd_set r 4 sum
  call umd_set r 5 0
  call umd_set r 6 0
  call umd_set r 7 0
  call umd_set r 0 1
  call umd_row r
  ret r
endfn

; ---- finding out what a logical unit holds ----
; 1 a drive (it is in the table now), 0 nothing there yet (no card, or not ready: ask again later), 2 never (not a disk, or
; blocks that are not 512 bytes). tries: how often to ask whether it is ready, a tenth of a second apart
fn ums_lun_up u:i64 lun:i64 tries:i64 -> i64 !hw
  dp = call xd_get u 28
  dl = shl lun 8
  dl = or dl 1
  ready = 0
  for t 0 tries
    r = call ms_cmd u 0 0 0 0 dl
    if eq r 0
      ready = 1
      break
    end
    if ne r 5
      ret 0
    end
    sn = call ms_sense u lun
    if lt sn 0
      ret 0
    end
    asc = shr sn 8
    asc = and asc 255
    if eq asc 0x3a
      ; no medium: an empty slot of a card reader
      ret 0
    end
    live = call xd_get u 47
    if eq live 0
      ret 0
    end
    ; "I was just switched on" and "my medium may have changed" are said once and the next question is answered: no wait
    key = shr sn 16
    more = add t 1
    if ult more tries
      if ne key 6
        call usb_ms 100
      end
    end
  end
  if eq ready 0
    ret 0
  end
  ; READ CAPACITY (10): the last block and the block length, highest byte first
  r = call ms_cmd u 0x25 0 dp 8 dl
  if ne r 0
    if eq r 5
      sn = call ms_sense u lun
    end
    ret 0
  end
  last = call m32 dp
  d4 = add dp 4
  bs = call m32 d4
  last = call ms_be32 last
  bs = call ms_be32 bs
  if ne bs 512
    ret 2
  end
  ; a drive of 2 TiB or more answers with all ones: what READ (10) can reach of it is used
  sec = add last 1
  if eq last 0xffffffff
    sec = last
  end
  if eq sec 0
    ret 0
  end
  ; MODE SENSE (6), all pages: the third byte says whether the medium may be written (a card with its switch at "lock").
  ; A device that does not answer this is taken as writable
  ro = 0
  cb = shl 192 32
  cb = or cb 0x3f0000
  cb = or cb 0x1a
  dpv = call dma_va dp
  w = phys dpv 8
  st64 w 0 0
  r = call ms_cmd u cb 0 dp 192 dl
  if eq r 0
    d2 = add dp 2
    x = call m8 d2
    x = and x 0x80
    if ne x 0
      ro = 1
    end
  else
    if eq r 5
      sn = call ms_sense u lun
    end
  end
  r = call ums_io u lun 0 0 1
  if ne r 0
    if eq r 5
      sn = call ms_sense u lun
    end
    ret 0
  end
  sum = call ums_sum dp
  i = call umd_add u lun sec sum
  if ge i 0
    call umd_name_set i u lun
  end
  if lt i 0
    ret 2
  end
  call umd_set i 6 ro
  have = call xd_get u 14
  if eq have 0
    call xd_set u 14 sec
    call xd_set u 15 bs
  end
  first = call ug_get 1
  if eq first 0
    call ug_set 1 u
  end
  ret 1
endfn

; a storage function was configured: how many logical units, and what each holds. XD words of a storage unit: 26 its highest
; logical unit, 27 the ones that hold nothing yet (a bit each), 28 the frame its data goes through
fn usbms_init u:i64 !hw
  dp = call dma_page
  call xd_set u 28 dp
  call xd_set u 14 0
  ; Get Max LUN: a device with one logical unit may refuse this
  ml = 0
  ifn = call xd_get u 11
  s = call usb_setup 0xa1 0xfe 0 ifn 1
  cc = call usb_ctrl u s dp 1 1
  ok = call cc_ok cc
  if ne ok 0
    ml = call m8 dp
    if ugt ml 7
      ml = 0
    end
  end
  call xd_set u 26 ml
  ; at the start a drive gets three seconds to be ready; one plugged in later half a second here and the rest in usbms_poll
  tries = 30
  live = call ug_get 5
  if ne live 0
    tries = 5
  end
  pend = 0
  n = add ml 1
  for lun 0 n
    ; INQUIRY: only disks (type 0) and the simple disks some cameras are (14)
    dl = shl lun 8
    dl = or dl 1
    cb = shl 36 32
    cb = or cb 0x12
    dpv = call dma_va dp
    w = phys dpv 8
    st64 w 0 0
    r = call ms_cmd u cb 0 dp 36 dl
    ty = 0
    if eq r 0
      ty = call m8 dp
      ty = and ty 31
      call ums_inq_keep u lun dp
    else
      if eq r 5
        sn = call ms_sense u lun
      end
    end
    isdisk = 0
    if eq ty 0
      isdisk = 1
    end
    if eq ty 14
      isdisk = 1
    end
    if ne isdisk 0
      k = call ums_lun_up u lun tries
      if eq k 0
        bit = shl 1 lun
        pend = or pend bit
      end
    end
  end
  call xd_set u 27 pend
endfn

; the unit is going (kernel/usb.p, before its frames are given back): whoever is in the middle of a command on it is told to
; stop waiting, and its drives are gone until they come back
fn usbms_gone u:i64 !hw
  call ug_set 11 u
  call usb_lock
  for i 0 UD_MAX
    st = call umd_get i 0
    if eq st 1
      a = call umd_get i 1
      if eq a u
        call umd_set i 0 2
      end
    end
  end
  call usb_unlock
  call ug_set 11 0
endfn

; once a second: slots that held nothing are asked again, so a card put in later, or a stick that was slow, becomes a drive
fn usbms_poll !hw
  now = call ticks_now
  last = call ums_get 4
  d = sub now last
  if ult d 100
    ret
  end
  call ums_set 4 now
  for u 1 USB_UNITS
    live = call xd_get u 47
    kind = call xd_get u 0
    if ne live 0
      if eq kind 5
        pend = call xd_get u 27
        if ne pend 0
          call usb_lock
          for lun 0 8
            bit = shl 1 lun
            x = and pend bit
            if ne x 0
              k = call ums_lun_up u lun 1
              if ne k 0
                nb = xor bit -1
                pend = and pend nb
              end
            end
          end
          call xd_set u 27 pend
          call usb_unlock
        end
      end
    end
  end
endfn

; ---- the block layer's side ----
; blocks are served one request at a time
fn usb_lock !hw
  loop
    f = call irq_save
    l = call ug_get 3
    if eq l 0
      call ug_set 3 1
      call irq_restore f
      break
    end
    call irq_restore f
    ; asleep, not only giving way: whoever holds the lock may be of a lower class, and would not run while this thread is ready
    call sched_sleep 1
  end
endfn

fn usb_unlock !hw
  call ug_set 3 0
endfn

; the installer's rule (before blk_probe): drives that cannot be written and the disc it was started from are not offered
fn ublk_mode m:i64
  call ums_set 5 m
endfn

; how many drives the installer's rule passed over at the last blk_probe
fn ublk_skipped -> i64
  r = call ums_get 6
  ret r
endfn

; 1 when drive i holds a disc image (ISO 9660: "CD001" in the sector at 32768), as a stick made from the NeOS disc does
fn ums_is_disc i:i64 -> i64 !hw
  u = call umd_get i 1
  lun = call umd_get i 2
  sec = call umd_get i 3
  if ult sec 72
    ret 0
  end
  call usb_lock
  r = call ums_io u lun 0 64 1
  x = 0
  if eq r 0
    dp = call xd_get u 28
    dpv = call dma_va dp
    w = phys dpv 8
    x = ld64 w 0
    x = shr x 8
    x = and x 0xffffffffff
  end
  call usb_unlock
  if eq x 0x3130304443
    ret 1
  end
  ret 0
endfn

; every drive there is goes into the block table, and from now on each new one as it comes. Called by blk_probe, which has
; emptied the table before
fn ublk_probe !hw
  call ums_set 0 1
  call ums_set 6 0
  inst = call ums_get 5
  for i 0 UD_MAX
    call umd_set i 5 0
    st = call umd_get i 0
    if ne st 0
      take = 1
      if ne inst 0
        ro = call umd_get i 6
        if ne ro 0
          take = 0
        end
        if eq st 1
          dc = call ums_is_disc i
          if ne dc 0
            take = 0
          end
        else
          take = 0
        end
      end
      if ne take 0
        call umd_row i
      else
        call ums_bump 6
      end
    end
  end
endfn

; drive i is not there any more as far as a caller can tell: its card was taken out or changed. It is looked at again by
; usbms_poll, and comes back to this row when it is the same one
fn ums_lost i:i64 !hw
  u = call umd_get i 1
  lun = call umd_get i 2
  call umd_set i 0 2
  bit = shl 1 lun
  pend = call xd_get u 27
  pend = or pend bit
  call xd_set u 27 pend
endfn

; at most 8 sectors between b (from word off) and drive i. 0, or -5 the drive failed, -19 it is gone, -30 it cannot be written.
; iw: i * 2, + 1 for a write, + UD_NOWAIT for a drive that is not waited for when it is pulled out
fn ublk_chunk iw:i64 lba:i64 n:i64 b:buf off:i64 -> i64 !hw
  brief = and iw UD_NOWAIT
  iw = xor iw brief
  i = shr iw 1
  wr = and iw 1
  if ne wr 0
    ro = call umd_get i 6
    if ne ro 0
      ret -30
    end
  end
  nw = shl n 6
  tries = 0
  slept = 0
  call usb_lock
  loop
    st = call umd_get i 0
    if eq st 1
      u = call umd_get i 1
      lun = call umd_get i 2
      dp = call xd_get u 28
      r = 9
      if ne dp 0
        dpv = call dma_va dp
        fw = phys dpv 4096
        if ne wr 0
          for k 0 nw
            j = add off k
            x = ld64 b j
            st64 fw k x
          end
        end
        r = call ums_io u lun wr lba n
        if eq r 0
          if eq wr 0
            for k 0 nw
              x = ld64 fw k
              j = add off k
              st64 b j x
            end
          else
            if eq lba 0
              ; the first sector is what the drive is known by
              sum = call ums_sum dp
              call umd_set i 4 sum
            end
          end
          call usb_unlock
          ret 0
        end
      end
      if eq r 5
        sn = call ms_sense u lun
        key = shr sn 16
        asc = shr sn 8
        asc = and asc 255
        if eq key 7
          call umd_set i 6 1
          call usb_unlock
          ret -30
        end
        lost = 0
        if eq asc 0x3a
          lost = 1
        end
        if eq asc 0x28
          lost = 1
        end
        if eq asc 0x25
          ; "no such logical unit": how some readers word an empty slot
          lost = 1
        end
        if ne lost 0
          ; the card is out, or may be another one
          call ums_lost i
        end
      end
      tries = add tries 1
      call ums_bump 7
      if uge tries 3
        ; refused three times: when the drive says it is not ready any more, its medium is out, however it worded the refusals
        nr = 0
        if eq r 5
          dl = shl lun 8
          dl = or dl 1
          r = call ms_cmd u 0 0 0 0 dl
          if eq r 5
            sn = call ms_sense u lun
            key = shr sn 16
            if eq key 2
              nr = 1
            end
            asc = shr sn 8
            asc = and asc 255
            if eq asc 0x25
              nr = 1
            end
          end
        end
        st = call umd_get i 0
        if eq st 1
          if eq nr 0
            call usb_unlock
            ret -5
          end
          call ums_lost i
        end
        tries = 0
      end
      ; a transport that went wrong is often a drive being pulled out: the USB thread gets the time to see it, and then this
      ; waits for the drive instead of failing
      call usb_unlock
      if eq r 5
        call ublk_pause 2
      else
        call ublk_pause 30
      end
      call usb_lock
    else
      if eq st 0
        call usb_unlock
        ret -19
      end
      if ne brief 0
        call usb_unlock
        ret -19
      end
      left = call umd_get i 7
      if uge slept UD_WAIT
        left = 1
      end
      if ne left 0
        call umd_set i 7 1
        call usb_unlock
        ret -19
      end
      call usb_unlock
      call ublk_pause 10
      slept = add slept 10
      call usb_lock
    end
  end
  ret -5
endfn

; read or write n sectors of the drive in row d of the block table; b holds 512 * n bytes
fn ublk_rw d:i64 wr:i64 lba:i64 n:i64 b:buf -> i64 !hw
  t = static BLKT
  row = call blk_row d
  j = add row 2
  i = ld64 t j
  if uge i UD_MAX
    ret -19
  end
  iw = shl i 1
  iw = or iw wr
  done = 0
  while ult done n
    c = sub n done
    if ugt c 8
      c = 8
    end
    off = shl done 6
    l = add lba done
    rc = call ublk_chunk iw l c b off
    if ne rc 0
      ret rc
    end
    done = add done c
  end
  ret 0
endfn

; SYNCHRONIZE CACHE on every drive that is there: what was written is on the medium, not in the stick's own memory
fn ublk_flush !hw
  for i 0 UD_MAX
    st = call umd_get i 0
    if eq st 1
      call usb_lock
      st = call umd_get i 0
      if eq st 1
        u = call umd_get i 1
        lun = call umd_get i 2
        dl = shl lun 8
        r = call ms_cmd u 0x35 0 0 0 dl
        if eq r 5
          sn = call ms_sense u lun
        end
      end
      call usb_unlock
    end
  end
endfn

; what the Terminal and the tests can ask: 0 drives there, 1 commands, 2 transport resets, 3 the last sense, 4 reads and
; writes tried again, 5 drives that came back, 6 drives gone
fn ublk_stat k:i64 -> i64
  r = 0
  if eq k 0
    for i 0 UD_MAX
      st = call umd_get i 0
      if eq st 1
        r = add r 1
      end
    end
  end
  if eq k 1
    r = call ums_get 1
  end
  if eq k 2
    r = call ums_get 2
  end
  if eq k 3
    r = call ums_get 3
  end
  if eq k 4
    r = call ums_get 7
  end
  if eq k 5
    r = call ums_get 8
  end
  if eq k 6
    for i 0 UD_MAX
      st = call umd_get i 0
      if eq st 2
        r = add r 1
      end
    end
  end
  ret r
endfn

; ---- the first drive, at physical addresses (the kernel's own tests) ----
fn usb_blk_sectors -> i64 !hw
  for i 0 UD_MAX
    st = call umd_get i 0
    if eq st 1
      r = call umd_get i 3
      ret r
    end
  end
  ret 0
endfn

fn usb_blk_io wr:i64 lba:i64 n:i64 pa:i64 -> i64 !hw
  for i 0 UD_MAX
    st = call umd_get i 0
    if eq st 1
      len = shl n 9
      if ugt len 4096
        ret 9
      end
      u = call umd_get i 1
      lun = call umd_get i 2
      call usb_lock
      dp = call xd_get u 28
      a = phys pa len
      dpv = call dma_va dp
      f = phys dpv 4096
      if ne wr 0
        for k 0 len
          c = ld8 a k
          st8 f k c
        end
      end
      r = call ums_io u lun wr lba n
      if eq r 0
        if eq wr 0
          for k 0 len
            c = ld8 f k
            st8 a k c
          end
        end
      end
      call usb_unlock
      ret r
    end
  end
  ret 9
endfn

fn usb_blk_read lba:i64 n:i64 pa:i64 -> i64 !hw
  r = call usb_blk_io 0 lba n pa
  ret r
endfn

fn usb_blk_write lba:i64 n:i64 pa:i64 -> i64 !hw
  r = call usb_blk_io 1 lba n pa
  ret r
endfn
