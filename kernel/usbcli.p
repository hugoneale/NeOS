; The kernel's side of the USB service (svc/usb.p). The controllers, the hubs, the keyboards and the drives' commands are a
; process outside the kernel. Keys and pointer events come in by themselves (kernel/input.p). What is kept here is the table of
; USB drives, because a drive has to outlive the driver: NeOS may be running from one.
;
; A drive is known by its size and by what its first sector adds up to, as it always was when a stick was pulled out and put
; back (kernel/usbms.p). When the service ends, for whatever reason, every drive here loses its place at the service and keeps
; everything else: its row in the block table, its number, whoever is in the middle of a read or write. The watcher starts a
; new service (kernel/svc.p), that one finds the devices again, uc_refresh matches each drive it reports to the one known
; here, and the caller asks again. Reading or writing the same sectors twice does no harm, so nothing is lost; the caller
; only sees a pause. A write to the first sector changes what the drive is known by: the new sum is noted before the write is
; sent, and either sum is taken for the same drive until the write is known to have gone through.
;
; Two links, each with its own turn: one for reads and writes, which may wait a long time for a drive that was pulled out, and
; one for questions, which are answered quickly even then.
const UC_MAX 8
const UC_W 8
; how long a caller waits for a drive that is not there (the service is being started again, or the stick is out): 30 seconds
const UC_WAIT 3000
; how long an answer to a read or write may take: the service itself waits 15 seconds for a drive that was pulled out
const UC_PATIENCE 6000
static UCS 256
; UCS words: 0 the questions' link end + 1, 1 the reads' and writes' link end + 1, 2 how often a new service was found, 3 the
;   questions' turn, 4 the reads' and writes' turn, 5 the number of the last request, 6 controllers running, 7 devices,
;   8 the service's buffer, 9 drives go into the block table as they come, 10 which service this is (its process and that
;   process's generation), 11 a service has answered, 12 times left to end the service in the middle of a request (the test),
;   13 requests since that was asked for, 14 requests asked again, 15 reads and writes, 16 something was written to a drive
;   since the drives last wrote out what they hold
static UCD 512
; UCD words per drive (8 each): 0 known, 1 its place at the service + 1 (0: not there now), 2 sectors, 3 what its first sector
;   adds up to, 4 its row in the block table + 1, 5 read-only, 6 what the first sector will add up to once the write that is
;   on its way has gone through, 7 bit 0: such a write is on its way, bit 1: nobody waits for this drive any more,
;   bit 2: it is pulled out at the moment
static UCQ 64
static UCA 256
static UCQ2 64
static UCA2 256
static UCN 16

; what each drive says it is, 4 words each: 0 the service has been asked, 1 to 3 the 24 bytes of its maker and product. A
; stranger's bytes: whoever shows them picks the letters out
static UCNM 256
fn ucd_name i:i64 k:i64 -> i64
  t = static UCNM
  if uge i UC_MAX
    ret 0
  end
  if uge k 3
    ret 0
  end
  j = shl i 2
  j = add j 1
  j = add j k
  r = ld64 t j
  ret r
endfn

fn ucs_get k:i64 -> i64
  s = static UCS
  r = ld64 s k
  ret r
endfn

fn ucs_set k:i64 v:i64
  s = static UCS
  st64 s k v
endfn

fn ucd_get i:i64 k:i64 -> i64
  s = static UCD
  j = mul i UC_W
  j = add j k
  r = ld64 s j
  ret r
endfn

fn ucd_set i:i64 k:i64 v:i64
  s = static UCD
  j = mul i UC_W
  j = add j k
  st64 s j v
endfn

; a turn: which 0 for questions, 1 for reads and writes
fn uc_take which:i64 !hw
  k = add which 3
  loop
    f = call irq_save
    l = call ucs_get k
    if eq l 0
      call ucs_set k 1
      call irq_restore f
      ret
    end
    call irq_restore f
    call sched_sleep 1
  end
endfn

fn uc_give which:i64
  k = add which 3
  call ucs_set k 0
endfn

fn uc_drop which:i64 !hw
  e = call ucs_get which
  if ne e 0
    e = sub e 1
    call kl_unlink e
    call ucs_set which 0
  end
endfn

; one request on a link and its answer (in UCA for questions, UCA2 for reads and writes); the number of bytes that came,
; negative when the service did not answer. The caller holds that link's turn
fn uc_ask which:i64 op:i64 a1:i64 a2:i64 a3:i64 -> i64 !hw
  q = static UCQ
  a = static UCA
  wait = 300
  if ne which 0
    q = static UCQ2
    a = static UCA2
    wait = UC_PATIENCE
  end
  e = call ucs_get which
  if eq e 0
    nm = static UCN
    st64 nm 0 0x6273752f6e75722f
    e = call kl_link nm 8
    if lt e 0
      ret -1
    end
    e = add e 1
    call ucs_set which e
  end
  e = sub e 1
  f = call irq_save
  seq = call ucs_get 5
  seq = add seq 1
  call ucs_set 5 seq
  call irq_restore f
  st64 q 0 op
  st64 q 1 a1
  st64 q 2 a2
  st64 q 3 a3
  st64 q 4 seq
  r = call kl_send e q 40 100
  ; the test: the service is ended in the middle of a read or write, every fiftieth
  if ne which 0
    left = call ucs_get 12
    if ne left 0
      c = call ucs_get 13
      c = add c 1
      call ucs_set 13 c
      c = urem c 50
      if eq c 25
        left = sub left 1
        call ucs_set 12 left
        sv = call svc_find 0x627375
        if ge sv 0
          call svc_kill sv 0
        end
      end
    end
  end
  if eq r 0
    ; an answer to an older request that came late is passed over
    loop
      r = call kl_recv e a 256 wait
      if lt r 16
        break
      end
      x = ld64 a 0
      if eq x seq
        break
      end
    end
  end
  if lt r 16
    call uc_drop which
    ret -1
  end
  ret r
endfn

; what 512 bytes of b from byte off add up to, as kernel/usbms.p counts a drive's first sector
fn uc_sum b:buf off:i64 -> i64
  h = 0x4e654f53
  o = shr off 3
  for i 0 64
    j = add o i
    x = ld64 b j
    h = mul h 0x100000001b3
    h = xor h x
  end
  ret h
endfn

; a drive the service reports, which no drive here stands for yet: the known drive it is (same size, same first sector), or a
; new one. Its number here, or -1 when the table is full
fn uc_match j:i64 sec:i64 sum:i64 ro:i64 -> i64 !hw
  r = -1
  for i 0 UC_MAX
    k = call ucd_get i 0
    at = call ucd_get i 1
    if ne k 0
      if eq at 0
        s = call ucd_get i 2
        if eq s sec
          ok = 0
          x = call ucd_get i 3
          if eq x sum
            ok = 1
          end
          fl = call ucd_get i 7
          pw = and fl 1
          if ne pw 0
            x = call ucd_get i 6
            if eq x sum
              ok = 1
            end
          end
          if ne ok 0
            if lt r 0
              r = i
            end
          end
        end
      end
    end
  end
  if ge r 0
    x = add j 1
    call ucd_set r 1 x
    fl = call ucd_get r 7
    fl = and fl 1
    call ucd_set r 7 fl
    if ne ro 0
      call ucd_set r 5 1
    end
    ret r
  end
  for i 0 UC_MAX
    k = call ucd_get i 0
    if eq k 0
      if lt r 0
        r = i
      end
    end
  end
  if lt r 0
    ret -1
  end
  for k 0 UC_W
    call ucd_set r k 0
  end
  nt = static UCNM
  for k 0 4
    x = shl r 2
    x = add x k
    st64 nt x 0
  end
  x = add j 1
  call ucd_set r 1 x
  call ucd_set r 2 sec
  call ucd_set r 3 sum
  call ucd_set r 5 ro
  call ucd_set r 0 1
  call uc_row r
  ret r
endfn

; into the block table, once that is being kept (after the first blk_probe): a row of kind 7, as a USB drive always was
fn uc_row i:i64 !hw
  on = call ucs_get 9
  if eq on 0
    ret
  end
  have = call ucd_get i 4
  if ne have 0
    ret
  end
  sec = call ucd_get i 2
  d = call blk_add 7 sec i 0 0
  if ge d 0
    d = add d 1
    call ucd_set i 4 d
  end
endfn

; ask the service how it stands and bring the table of drives up to date. 0 when it answered
fn uc_refresh -> i64 !hw
  a = static UCA
  call uc_take 0
  r = call uc_ask 0 1 0 0 0
  if lt r 240
    call uc_give 0
    ret -1
  end
  ; which service answered: a new one has found the devices anew, and no drive has its old place there
  e = call ucs_get 0
  e = sub e 1
  f = call irq_save
  pid = call kl_peer e
  inst = 0
  if gt pid 0
    g = call pget pid P_GEN
    inst = shl pid 32
    inst = or inst g
    inst = add inst 1
  end
  call irq_restore f
  if eq inst 0
    call uc_drop 0
    call uc_give 0
    ret -1
  end
  was = call ucs_get 10
  if ne inst was
    call ucs_set 10 inst
    for i 0 UC_MAX
      call ucd_set i 1 0
    end
    x = call ucs_get 2
    x = add x 1
    call ucs_set 2 x
  end
  x = ld64 a 2
  call ucs_set 6 x
  x = ld64 a 3
  call ucs_set 7 x
  x = ld64 a 4
  call ucs_set 8 x
  n = ld64 a 5
  if ugt n UC_MAX
    n = UC_MAX
  end
  for j 0 n
    k = mul j 3
    k = add k 6
    st = ld64 a k
    ro = shr st 8
    ro = and ro 1
    st = and st 255
    k = add k 1
    sec = ld64 a k
    k = add k 1
    sum = ld64 a k
    ; the drive here that stands for place j, if there is one
    mine = -1
    want = add j 1
    for i 0 UC_MAX
      kn = call ucd_get i 0
      at = call ucd_get i 1
      if ne kn 0
        if eq at want
          mine = i
        end
      end
    end
    if eq st 1
      if lt mine 0
        mine = call uc_match j sec sum ro
      else
        if ne ro 0
          call ucd_set mine 5 1
        end
        ; somebody waits for it again
        fl = call ucd_get mine 7
        fl = and fl 1
        call ucd_set mine 7 fl
      end
    end
    if eq st 2
      if ge mine 0
        fl = call ucd_get mine 7
        fl = or fl 4
        call ucd_set mine 7 fl
      end
    end
  end
  ; what the drives that are new here say they are
  nt = static UCNM
  for i 0 UC_MAX
    kn = call ucd_get i 0
    at = call ucd_get i 1
    b = shl i 2
    have = ld64 nt b
    if eq kn 0
      at = 0
    end
    if ne have 0
      at = 0
    end
    if ne at 0
      at = sub at 1
      r = call uc_ask 0 6 at 0 0
      if lt r 0
        call uc_give 0
        ret 0
      end
      if ge r 40
        x = ld64 a 1
        if eq x 0
          for k 0 3
            j = add k 2
            x = ld64 a j
            j = add b 1
            j = add j k
            st64 nt j x
          end
          st64 nt b 1
        end
      end
    end
  end
  call ucs_set 11 1
  call uc_give 0
  ret 0
endfn

; copy n bytes between b (from byte off) and the service's buffer; 0 when done. The link is looked at under the kernel's lock,
; so the service's memory cannot go away in the middle
fn uc_copy out:i64 b:buf off:i64 n:i64 -> i64 !hw
  e = call ucs_get 1
  if eq e 0
    ; no link for reads and writes yet: the next request makes one, and this one is asked again
    ret -1
  end
  e = sub e 1
  bva = call ucs_get 8
  if eq bva 0
    ret -1
  end
  w = slice b off n
  f = call irq_save
  pid = call kl_peer e
  r = -1
  if gt pid 0
    ; only into the service that told this buffer's address
    g = call pget pid P_GEN
    inst = shl pid 32
    inst = or inst g
    inst = add inst 1
    was = call ucs_get 10
    if eq inst was
      if ne out 0
        r = call ucopy_out pid bva w n
      else
        r = call ucopy_in pid bva w n
      end
      if ne r 0
        r = -1
      end
    end
  end
  call irq_restore f
  ret r
endfn

; at most 16 sectors between b (from byte off) and place j at the service as it is now (jw: j * 2, + 1 for a write, + 256 for a
; read that does not wait for the drive when it is pulled out). 0 when done, -1 when the service has to be found again, any other value is the service's own answer
fn uc_once jw:i64 lba:i64 n:i64 b:buf off:i64 -> i64 !hw
  a = static UCA2
  op = 2
  brief = and jw 256
  if ne brief 0
    op = 7
  end
  jw = and jw 255
  j = shr jw 1
  wr = and jw 1
  nb = shl n 9
  if eq wr 0
    r = call uc_ask 1 op j lba n
    if lt r 0
      ret -1
    end
    r = ld64 a 1
    if ne r 0
      ret r
    end
    r = call uc_copy 0 b off nb
    ret r
  end
  ; a link first: the buffer is the one of the service that link reaches
  e = call ucs_get 1
  if eq e 0
    r = call uc_ask 1 5 0 0 0
    if lt r 0
      ret -1
    end
  end
  r = call uc_copy 1 b off nb
  if ne r 0
    call uc_drop 1
    ret -1
  end
  r = call uc_ask 1 3 j lba n
  if lt r 0
    ret -1
  end
  r = ld64 a 1
  ret r
endfn

; read or write n sectors of drive i (its number here); b holds 512 * n bytes. 0, or -5 the drive failed, -19 it is gone,
; -30 it cannot be written
fn uc_rw i:i64 wr:i64 lba:i64 n:i64 b:buf -> i64 !hw
  if uge i UC_MAX
    ret -19
  end
  k = call ucd_get i 0
  if eq k 0
    ret -19
  end
  if ne wr 0
    ro = call ucd_get i 5
    if ne ro 0
      ret -30
    end
  end
  call uc_take 1
  if ne wr 0
    call ucs_set 16 1
  end
  x = call ucs_get 15
  x = add x 1
  call ucs_set 15 x
  done = 0
  slept = 0
  rc = 0
  while ult done n
    at = call ucd_get i 1
    if eq at 0
      ; not at the service now: it was started again and has not found the drive yet, or there is no service
      fl = call ucd_get i 7
      gone = and fl 2
      if uge slept UC_WAIT
        gone = 1
      end
      if ne gone 0
        fl = or fl 2
        call ucd_set i 7 fl
        rc = -19
        break
      end
      x = call uc_refresh
      at = call ucd_get i 1
      if eq at 0
        call sched_sleep 10
        slept = add slept 10
      end
    else
      c = sub n done
      if ugt c 16
        c = 16
      end
      off = shl done 9
      l = add lba done
      if ne wr 0
        if eq l 0
          ; the first sector is what the drive is known by: either sum is this drive until the write is through
          sum = call uc_sum b off
          call ucd_set i 6 sum
          fl = call ucd_get i 7
          fl = or fl 1
          call ucd_set i 7 fl
        end
      end
      jw = sub at 1
      jw = shl jw 1
      jw = or jw wr
      fl = call ucd_get i 7
      fl = and fl 2
      if ne fl 0
        ; nobody waits for this drive (shell/stick.p): the service is told, or it would wait for it itself
        jw = or jw 256
      end
      rc = call uc_once jw l c b off
      if eq rc -1
        ; the service is gone, or is another one than a moment ago: this drive has no place there until it is found again
        x = call ucs_get 14
        x = add x 1
        call ucs_set 14 x
        call ucd_set i 1 0
        call sched_sleep 5
        slept = add slept 5
        x = call uc_refresh
        rc = 0
      else
        if eq rc -11
          ; the service was busy with another read or write: ask again
          call sched_sleep 2
          rc = 0
        else
          if ne rc 0
            if eq rc -30
              call ucd_set i 5 1
            end
            break
          end
          if ne wr 0
            if eq l 0
              x = call ucd_get i 6
              call ucd_set i 3 x
              fl = call ucd_get i 7
              fl = and fl 2
              call ucd_set i 7 fl
            end
          end
          done = add done c
          slept = 0
        end
      end
    end
  end
  call uc_give 1
  ret rc
endfn

; every drive writes out what it holds in its own memory. With nothing written since the last time there is nothing to ask, and no turn
; to wait for: a read of a stick that was just pulled out keeps the turn until it gives up, and every save of the desktop comes by here
fn uc_flush !hw
  k = call ucs_get 16
  if eq k 0
    ret
  end
  k = 0
  for i 0 UC_MAX
    x = call ucd_get i 1
    if ne x 0
      k = 1
    end
  end
  if eq k 0
    ret
  end
  call uc_take 1
  call ucs_set 16 0
  r = call uc_ask 1 4 0 0 0
  if lt r 0
    ; not answered: the next flush asks again
    call ucs_set 16 1
  end
  call uc_give 1
endfn

; wait until a service has answered, at most `ticks`; 1 when one has. With no service there is nothing to wait for
fn uc_ready ticks:i64 -> i64 !hw
  t0 = call ticks_now
  loop
    r = call uc_refresh
    if eq r 0
      ret 1
    end
    sv = call svc_find 0x627375
    if lt sv 0
      ret 0
    end
    now = call ticks_now
    dt = sub now t0
    if uge dt ticks
      ret 0
    end
    call sched_sleep 5
  end
  ret 0
endfn

; every drive that is known goes into the block table, and from now on each new one as it comes. Called by blk_probe, which
; has emptied the table before
fn uc_probe !hw
  x = call uc_ready 1000
  call ucs_set 9 1
  for i 0 UC_MAX
    call ucd_set i 4 0
    k = call ucd_get i 0
    if ne k 0
      call uc_row i
    end
  end
endfn

; what the Terminal and the tests can ask: 0 drives there, 1 times a new service was found, 2 requests asked again, 3 reads and
; writes, 4 controllers running, 5 devices
fn uc_stat k:i64 -> i64
  r = 0
  if eq k 0
    for i 0 UC_MAX
      kn = call ucd_get i 0
      at = call ucd_get i 1
      if ne kn 0
        if ne at 0
          r = add r 1
        end
      end
    end
  end
  if eq k 1
    r = call ucs_get 2
  end
  if eq k 2
    r = call ucs_get 14
  end
  if eq k 3
    r = call ucs_get 15
  end
  if eq k 4
    r = call ucs_get 6
  end
  if eq k 5
    r = call ucs_get 7
  end
  ret r
endfn

; the test: end the service in the middle of the next n reads and writes that are 50 apart (0: stop that)
fn uc_arm n:i64
  call ucs_set 12 n
  call ucs_set 13 0
endfn

; the thread that keeps the table of drives: a stick plugged in later becomes a drive, and after a new service has found the
; devices each drive gets its place there again
fn uc_thread arg:i64 !hw
  loop
    r = call uc_refresh
    call sched_sleep 100
  end
endfn
