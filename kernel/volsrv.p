; kernel/volsrv.p: the sealed volume for the files service (svc/files.p). The drive's key and everything that uses it
; (kernel/vol.p) stay in the kernel. This thread links to /run/files, says that it is the volume, and from then on answers what
; the service asks on that link: a block unsealed into the service's memory, a block taken from there, sealed and written.
; The service names the address of its 4096 bytes; the copy goes through the service's own page tables, with the link looked
; at under the kernel's lock, so it can only ever name memory of its own.
; When the service ends, the link is gone; the thread links to the new one and says hello again.
static VSQ 64
static VSA 64
static VSB 4096
static VSN 16
static VSS 32
; VSS: 0 blocks read, 1 blocks written, 2 times linked

fn vs_copy e:i64 va:i64 out:i64 -> i64 !hw
  b = static VSB
  f = call irq_save
  pid = call kl_peer e
  r = -1
  if gt pid 0
    if ne out 0
      r = call ucopy_out pid va b 4096
    else
      r = call ucopy_in pid va b 4096
    end
  end
  call irq_restore f
  ret r
endfn

fn vs_serve e:i64 -> i64 !hw
  q = static VSQ
  b = static VSB
  s = static VSS
  op = ld64 q 0
  bno = ld64 q 1
  va = ld64 q 2
  r = -38
  if eq op 1
    r = call vol_read b bno
    if eq r 0
      c = call vs_copy e va 1
      if ne c 0
        r = -14
      end
    end
    x = ld64 s 0
    x = add x 1
    st64 s 0 x
  end
  if eq op 2
    r = call vs_copy e va 0
    if eq r 0
      r = call vol_write b bno
    else
      r = -14
    end
    x = ld64 s 1
    x = add x 1
    st64 s 1 x
  end
  if eq op 3
    r = call vol_blocks
  end
  if eq op 4
    g = static VSS
    dev = ld64 g 3
    r = call vol_adopt dev
  end
  if eq op 5
    call vol_grow
    r = 0
  end
  if eq op 6
    call vol2_on
    r = 0
  end
  if eq op 7
    call vol2_off
    r = 0
  end
  if eq op 8
    r = call vol2_mark
  end
  if eq op 9
    r = -22
    if ult bno 8
      r = call vol_word bno
    end
  end
  if eq op 10
    call blk_flush
    r = 0
  end
  ret r
endfn

; the block device the volume is on (boot/os.p knows it)
fn volsrv_dev d:i64
  s = static VSS
  st64 s 3 d
endfn

fn volsrv_stat i:i64 -> i64
  s = static VSS
  r = ld64 s i
  ret r
endfn

fn vol_thread arg:i64 !hw
  q = static VSQ
  a = static VSA
  s = static VSS
  nm = static VSN
  loop
    st64 nm 0 0x6c69662f6e75722f
    st8 nm 8 101
    st8 nm 9 115
    e = call kl_link nm 10
    if lt e 0
      call sched_sleep 5
    else
      x = ld64 s 2
      x = add x 1
      st64 s 2 x
      st64 q 0 2
      st64 q 1 0
      st64 q 2 0
      st64 q 3 0
      st64 q 4 0
      r = call kl_send e q 40 100
      if eq r 0
        r = call kl_recv e a 64 500
      end
      while ge r 0
        r = call kl_recv e q 64 1000
        if eq r -11
          r = 0
        else
          if ge r 24
            v = call vs_serve e
            st64 a 0 v
            r = call kl_send e a 8 100
          end
        end
      end
      call kl_unlink e
    end
  end
endfn
