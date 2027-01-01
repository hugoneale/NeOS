; Twin Core boot tests (kernel/hv.p). They run where the processor has AMD-V with nested paging; elsewhere the kernel says why not.
static THV 64
; THV words: 0 result of the guest run by another CPU's thread (0 waiting, 1 good, 2 bad)

; the page of guest g that holds address 0x1000, as a window
fn hv_t_hello g:i64 !hw
  pa = call hv_gpa g 0x1000
  w = phys pa 4096
  n = call hv_img_hello w
  call hv_guest_prot g 0x1000 0x8000
  call hv_reg_set g HGR_RCX 0x1111
  call hv_reg_set g HGR_RDX 0x2222
  call hv_reg_set g HGR_RDI 0x3333
endfn

; 1 when the guest's console text is exactly the hello text
fn hv_t_text g:i64 -> i64 !hw
  x = static KTXT
  n = call hv_txt_hello x
  got = call hvg_get g HG_CON
  if ne got n
    ret 0
  end
  cb = static HVCON
  r = 1
  for i 0 n
    k = shl g 8
    k = add k i
    a = ld8 cb k
    b = ld8 x i
    if ne a b
      r = 0
    end
  end
  ret r
endfn

fn hv_t_say g:i64 !hw
  call pr_HV_SAYS
  cb = static HVCON
  n = call hvg_get g HG_CON
  for i 0 n
    k = shl g 8
    k = add k i
    a = ld8 cb k
    call putc a
  end
  call knl
endfn

fn hv_t_worker arg:i64 !hw
  t = static THV
  r = 2
  g = call hv_guest_new 16
  if ge g 0
    call hv_t_hello g
    why = call hv_run g 200
    ok = call hv_t_text g
    c = call cpu_id
    if eq why HWY_HALT
      if ne ok 0
        if ne c 0
          r = 1
        end
      end
    end
    call hv_guest_free g
  end
  astore t 0 r
  call thread_exit
endfn

; a small guest from one image; returns its number. which: 1 escape, 2 spin, 3 msr, 4 nest, 5 call, 6 writer, 7 reader,
; 8 real mode, 9 to 11 the 64-bit guests long, regs and fx, 12 to 14 the virtual PC's ticks, window and serial
fn hv_t_new which:i64 -> i64 !hw
  g = call hv_guest_new 64
  if lt g 0
    ret g
  end
  pa = call hv_gpa g 0x1000
  w = phys pa 4096
  n = 0
  if eq which 1
    n = call hv_img_escape w
  end
  if eq which 2
    n = call hv_img_spin w
  end
  if eq which 3
    n = call hv_img_msr w
  end
  if eq which 4
    n = call hv_img_nest w
  end
  if eq which 5
    n = call hv_img_call w
  end
  if eq which 6
    n = call hv_img_writer w
  end
  if eq which 7
    n = call hv_img_reader w
  end
  if eq which 12
    n = call hv_img_ticks w
  end
  if eq which 13
    n = call hv_img_window w
  end
  if eq which 14
    n = call hv_img_serial w
  end
  call hv_guest_prot g 0x1000 0x8000
  if eq which 9
    n = call hv_img_long w
  end
  if eq which 10
    n = call hv_img_regs w
  end
  if eq which 11
    n = call hv_img_fx w
  end
  if uge which 9
    if ule which 11
      call hv_guest_long g 0x1000 0x8000
    end
  end
  if eq which 8
    n = call hv_img_real w
    call hv_guest_real g 0x1000 0x8000
  end
  ret g
endfn

; T2: 64-bit guests
fn hv_tests64 !hw
  g = call hv_t_new 9
  why = call hv_run g 200
  ok = 0
  x = call hv_ld64 g 0x2000
  y = call hv_reg_get g 0
  if eq why HWY_HALT
    if eq x 0x1122334455667788
      if eq y 0x0123456789abcdef
        ok = 1
      end
    end
  end
  call t_begin ok
  call pr_T_HVLONG
  call knl
  call hv_guest_free g

  ; the guest's own special registers, and the host's untouched
  g = call hv_t_new 10
  h0 = rdmsr 0xc0000101
  e0 = rdmsr 0xc0000080
  why = call hv_run g 200
  h1 = rdmsr 0xc0000101
  e1 = rdmsr 0xc0000080
  vm = call hvg_get g HG_VMCB
  v = phys vm 4096
  gs = ld64 v 139
  x = call hv_ld32 g 0x2008
  ok = 0
  if eq why HWY_HALT
    if eq gs 0x5678
      if eq x 0x500
        ok = 1
      end
    end
  end
  call t_begin ok
  call pr_T_HVOWN
  call knl
  ok = 0
  if eq h0 h1
    if eq e0 e1
      ok = 1
    end
  end
  call t_begin ok
  call pr_T_HVHOST
  call knl
  call hv_guest_free g

  ; two guests take turns; each finds its own value in the vector register after the other's turn
  g = call hv_t_new 11
  g2 = call hv_t_new 11
  call hv_reg_set g HGR_RBX 0x1111111122222222
  call hv_reg_set g2 HGR_RBX 0x3333333344444444
  w1 = call hv_run g 200
  w2 = call hv_run g2 200
  ok = 0
  if eq w1 HWY_PAUSE
    if eq w2 HWY_PAUSE
      ok = 1
    end
  end
  w1 = call hv_run g 200
  w2 = call hv_run g2 200
  x = call hv_ld64 g 0x2000
  y = call hv_ld64 g2 0x2000
  if ne w1 HWY_HALT
    ok = 0
  end
  if ne w2 HWY_HALT
    ok = 0
  end
  if ne x 0x1111111122222222
    ok = 0
  end
  if ne y 0x3333333344444444
    ok = 0
  end
  call t_begin ok
  call pr_T_HVFX
  call knl
  call hv_guest_free g
  call hv_guest_free g2
endfn

; T3: the virtual PC's timer, interrupts and serial port
fn hv_testsdev !hw
  g = call hv_t_new 12
  t0 = call ticks_now
  why = call hv_run g 300
  t1 = call ticks_now
  d = sub t1 t0
  x = call hv_ld32 g 0x2000
  n = call hv_serial_count g
  ch = call hv_serial_byte g 0
  ok = 0
  if eq why HWY_HALT
    if uge x 5
      if eq n 1
        if eq ch 84
          ok = 1
        end
      end
    end
  end
  call t_begin ok
  call pr_T_HVTICKS
  call knl
  ; five periods of 10 ms cannot pass in less than 4 of NeOS's own ticks, and should not take 150 even on a slow build machine
  ok = 0
  if uge d 4
    if ult d 150
      ok = 1
    end
  end
  call t_begin ok
  call pr_T_HVTIME
  call knl
  call hv_guest_free g

  g = call hv_t_new 13
  why = call hv_run g 600
  x = call hv_ld32 g 0x2004
  ok = 0
  if eq why HWY_HALT
    if eq x 1
      ok = 1
    end
  end
  call t_begin ok
  call pr_T_HVWIN
  call knl
  call hv_guest_free g

  g = call hv_t_new 14
  why = call hv_run g 200
  n = call hv_serial_count g
  c0 = call hv_serial_byte g 0
  c1 = call hv_serial_byte g 1
  c2 = call hv_serial_byte g 2
  ok = 0
  if eq why HWY_HALT
    if eq n 3
      if eq c0 111
        if eq c1 107
          if eq c2 10
            ok = 1
          end
        end
      end
    end
  end
  call t_begin ok
  call pr_T_HVSER
  call knl
  call hv_guest_free g
endfn

fn hv_tests !hw
  rdy = call hv_ready
  if eq rdy 0
    call pr_HV_NO
    y = call hv_whynot
    if eq y 1
      call pr_HV_NO1
    end
    if eq y 2
      call pr_HV_NO2
    end
    if eq y 3
      call pr_HV_NO3
    end
    if eq y 4
      call pr_HV_NO4
    end
    if eq y 5
      call pr_HV_NO5
    end
    call knl
    g = call hv_guest_new 16
    ok = 0
    if lt g 0
      ok = 1
    end
    call t_begin ok
    call pr_T_HVNONE
    call knl
    ret
  end
  call pr_HV_YES
  call knl
  free0 = call pmm_free_count

  ; 1. a guest runs, speaks, computes and halts
  g = call hv_guest_new 16
  call hv_t_hello g
  why = call hv_run g 200
  ok = 0
  if eq why HWY_HALT
    ok = 1
  end
  call t_begin ok
  call pr_T_HVRUN
  call knl
  call hv_t_say g
  call pr_HV_EXITS
  x = call hvg_get g HG_EXITS
  call kdec x
  call knl
  ok = call hv_t_text g
  call t_begin ok
  call pr_T_HVCON
  call knl
  ok = 1
  x = call hv_ld32 g 0x2010
  if ne x 0x1111
    ok = 0
  end
  x = call hv_ld32 g 0x2014
  if ne x 0x2222
    ok = 0
  end
  x = call hv_ld32 g 0x2018
  if ne x 0x3333
    ok = 0
  end
  x = call hv_reg_get g HGR_RBX
  x = and x 0xffffffff
  if ne x 0x534f4e54
    ok = 0
  end
  call t_begin ok
  call pr_T_HVREG
  call knl
  ok = 1
  x = call hv_ld32 g 0x2000
  if ne x 0x534f654e
    ok = 0
  end
  x = call hv_ld32 g 0x2004
  if ne x 0x6e697754
    ok = 0
  end
  x = call hv_ld32 g 0x2008
  if ne x 0x65726f43
    ok = 0
  end
  call t_begin ok
  call pr_T_HVCPUID
  call knl
  ok = 0
  x = call hv_ld32 g 0x200c
  if eq x 5050
    ok = 1
  end
  call t_begin ok
  call pr_T_HVSUM
  call knl
  call hv_guest_free g

  ; 2. reaching outside its memory
  g = call hv_t_new 1
  why = call hv_run g 200
  x = call hvg_get g HG_INFO
  ok = 0
  if eq why HWY_MEM
    if eq x 0x80000
      ok = 1
    end
  end
  call t_begin ok
  call pr_T_HVESC
  call knl
  call hv_guest_free g

  ; 2b. the same from a guest with no paging of its own: stopped at the address on a real processor; not let in at all
  ; where the processor would not keep it apart
  g = call hv_t_new 8
  why = call hv_run g 200
  x = call hvg_get g HG_INFO
  ok = 0
  rf = call hv_unpaged_refused
  if eq rf 0
    call pr_HV_NP1
    if eq why HWY_MEM
      if eq x 0x80000
        ok = 1
      end
    end
  else
    call pr_HV_NP2
    n0 = call hvg_get g HG_EXITS
    if eq why HWY_INVALID
      if eq n0 0
        ok = 1
      end
    end
  end
  call knl
  call t_begin ok
  call pr_T_HVREAL
  call knl
  call hv_guest_free g

  ; 3. never stopping, with interrupts off inside the guest
  g = call hv_t_new 2
  t0 = call kst_get 2
  why = call hv_run g 10
  t1 = call kst_get 2
  ok = 0
  if eq why HWY_TIME
    ok = 1
  end
  call t_begin ok
  call pr_T_HVSPIN
  call knl
  ok = 0
  d = sub t1 t0
  x = call hvg_get g HG_INTR
  if uge d 10
    if uge x 5
      ok = 1
    end
  end
  call t_begin ok
  call pr_T_HVTICK
  call knl
  call hv_guest_free g

  ; 4. a register of the host
  g = call hv_t_new 3
  why = call hv_run g 200
  ok = 0
  n = call hvg_get g HG_CON
  cb = static HVCON
  k = shl g 8
  ch = ld8 cb k
  if eq why HWY_HALT
    if eq n 1
      if eq ch 33
        ok = 1
      end
    end
  end
  call t_begin ok
  call pr_T_HVMSR
  call knl
  call hv_guest_free g

  ; 5. a guest inside the guest
  g = call hv_t_new 4
  why = call hv_run g 200
  ok = 0
  if eq why HWY_FORBID
    ok = 1
  end
  call t_begin ok
  call pr_T_HVNEST
  call knl
  call hv_guest_free g

  ; 6. a result for NeOS
  g = call hv_t_new 5
  why = call hv_run g 200
  x = call hvg_get g HG_INFO
  ok = 0
  if eq why HWY_DONE
    if eq x 0x1234
      ok = 1
    end
  end
  call t_begin ok
  call pr_T_HVCALL
  call knl
  call hv_guest_free g

  ; 7. two guests at once, same addresses; and with all four places taken a fifth is refused
  g = call hv_t_new 6
  g2 = call hv_t_new 7
  why = call hv_run g 200
  w2 = call hv_run g2 200
  ok = 0
  x = call hv_ld32 g 0x3000
  y2 = call hv_ld32 g2 0x2000
  if eq why HWY_HALT
    if eq w2 HWY_HALT
      if eq x 0xbeef
        if eq y2 0
          ok = 1
        end
      end
    end
  end
  call t_begin ok
  call pr_T_HVTWO
  call knl
  g3 = call hv_guest_new 16
  g4 = call hv_guest_new 16
  g5 = call hv_guest_new 16
  ok = 0
  if ge g4 0
    if lt g5 0
      ok = 1
    end
  end
  call t_begin ok
  call pr_T_HVFULL
  call knl
  call hv_guest_free g
  call hv_guest_free g2
  call hv_guest_free g3
  call hv_guest_free g4

  call hv_tests64
  call hv_testsdev
  call hv_testsdisk
  call hv_testsnet

  ; 8. on another processor
  nc = call smp_get SM_ONLINE
  if ugt nc 1
    t = static THV
    astore t 0 0
    e = fnaddr hv_t_worker
    tid = call thread_create_on e 0 2 1
    for i 0 400
      r = aload t 0
      if ne r 0
        break
      end
      call sched_sleep 1
    end
    r = aload t 0
    ok = 0
    if eq r 1
      ok = 1
    end
    call t_begin ok
    call pr_T_HVCPU2
    call knl
    call sched_sleep 3
  end

  free1 = call pmm_free_count
  ok = 0
  if eq free0 free1
    ok = 1
  end
  call t_begin ok
  call pr_T_HVFREE
  call knl
endfn

; ---- the guest's drive (kernel/hvpci.p), driven the way a guest's driver does it: through the ports and a request queue
; that NeOS writes into the guest's memory here. Queue at 0x4000, request header 0x8000, data 0x9000, answer byte 0xa000.
fn hvt_dreq g:i64 typ:i64 sec:i64 n:i64 -> i64 !hw
  call hv_st32 g 0x8000 typ
  call hv_st32 g 0x8004 0
  call hv_st64 g 0x8008 sec
  ; the data piece is the guest's to write for a read (flags 3), NeOS's to read for a write (flags 1)
  fl = 3
  if eq typ 1
    fl = 1
  end
  call hvp_st g 0x401c 2 fl
  call hv_st8 g 0xa000 0x55
  k = and n 127
  k = shl k 1
  k = add k 0x4804
  call hvp_st g k 2 0
  n = add n 1
  call hvp_st g 0x4802 2 n
  z = call hvp_io g 0xc010 0 2 0
  r = call hv_ld8 g 0xa000
  ret r
endfn

fn hv_testsdisk !hw
  ok = call hv_ready
  if eq ok 0
    ret
  end
  g = call hv_guest_new 16
  dk = call hv_pages 2
  if lt g 0
    ret
  end
  if eq dk 0
    ret
  end
  dw = phys dk 8192
  for i 0 1024
    st64 dw i 0
  end
  ; sector 3 holds a pattern
  for i 0 64
    x = mul i 0x0101010101010101
    x = add x 0x1122334455667788
    k = add i 192
    st64 dw k x
  end
  call hv_disk_give g dk 8192 0
  z = call hvp_io g 0xcf8 0 4 0x80000800
  z = call hvp_io g 0xcfc 1 4 0
  id = call hvp_inval g
  z = call hvp_io g 0xcf8 0 4 0x80000804
  z = call hvp_io g 0xcfc 0 2 1
  z = call hvp_io g 0xc012 0 1 7
  z = call hvp_io g 0xc008 0 4 4
  z = call hvp_io g 0xc014 1 4 0
  cap = call hvp_inval g
  ; three pieces: header, 512 bytes of data, the answer byte
  call hv_st64 g 0x4000 0x8000
  call hv_st32 g 0x4008 16
  call hvp_st g 0x400c 2 1
  call hvp_st g 0x400e 2 1
  call hv_st64 g 0x4010 0x9000
  call hv_st32 g 0x4018 512
  call hvp_st g 0x401e 2 2
  call hv_st64 g 0x4020 0xa000
  call hv_st32 g 0x4028 1
  call hvp_st g 0x402c 2 2
  call hvp_st g 0x402e 2 0
  s1 = call hvt_dreq g 0 3 0
  ui = call hvp_ld g 0x5002 2
  ul = call hvp_ld g 0x5008 4
  d0 = call hv_ld64 g 0x9000
  d63 = call hv_ld64 g 0x91f8
  z = call hvp_io g 0xc013 1 1 0
  isr = call hvp_inval g
  z = call hvp_io g 0xc013 1 1 0
  isr2 = call hvp_inval g
  k = add 8 HPC_IRR
  irr = call hvd_get g k
  irr = and irr 8
  ; the same 512 bytes written to sector 5
  s2 = call hvt_dreq g 1 5 1
  w0 = ld64 dw 320
  w63 = ld64 dw 383
  w64 = ld64 dw 384
  ok = 0
  if eq id 0x10011af4
    if eq cap 16
      if eq s1 0
        if eq ui 1
          if eq ul 513
            if eq d0 0x1122334455667788
              if eq d63 w63
                if eq isr 1
                  if eq isr2 0
                    if ne irr 0
                      if eq s2 0
                        if eq w0 d0
                          if eq w64 0
                            ok = 1
                          end
                        end
                      end
                    end
                  end
                end
              end
            end
          end
        end
      end
    end
  end
  call t_begin ok
  call pr_T_HVDISK1
  call knl

  ; one sector past the end; then the drive made read-only and a write to sector 1
  s3 = call hvt_dreq g 0 16 2
  s4 = call hvt_dreq g 0 0xffffffffffffffff 3
  call hv_disk_give g dk 8192 1
  s5 = call hvt_dreq g 1 1 4
  w1 = ld64 dw 64
  s6 = call hvt_dreq g 0 15 5
  bad = call hv_disk_stat g 2
  ok = 0
  if eq s3 1
    if eq s4 1
      if eq s5 1
        if eq w1 0
          if eq s6 0
            if eq bad 3
              ok = 1
            end
          end
        end
      end
    end
  end
  call t_begin ok
  call pr_T_HVDISK2
  call knl
  call hv_guest_free g

  g = call hv_guest_new 16
  z = call hvp_io g 0xcf8 0 4 0x80000800
  z = call hvp_io g 0xcfc 1 4 0
  id = call hvp_inval g
  z = call hvp_io g 0xcf8 0 4 0x80000000
  z = call hvp_io g 0xcfc 1 4 0
  br = call hvp_inval g
  z = call hvp_io g 0xc012 1 1 0
  ok = 0
  if eq id 0xffffffff
    if eq br 0x00014e45
      if eq z 0
        ok = 1
      end
    end
  end
  call t_begin ok
  call pr_T_HVDISK3
  call knl
  call hv_guest_free g
  call pmm_free dk
  dk = add dk 4096
  call pmm_free dk
endfn

; ---- the guest's network card (kernel/hvnet.p), with NeOS playing the guest's driver. Receive queue at 0x4000, send queue
; at 0x6000; a frame to send at 0x8000 (ten bytes of virtio header, then the frame), a buffer to receive into at 0x9000.
fn hvt_nsend g:i64 dst:i64 n:i64 !hw
  call hv_st64 g 0x8000 0
  call hv_st64 g 0x8008 0
  ; the frame from byte 10: to dst, from the guest, type 0x88b5 (for experiments), then a mark
  a = 0x800a
  call hvp_st g a 6 dst
  a = 0x8010
  call hvp_st g a 6 0x01654e005452
  a = 0x8016
  call hvp_st g a 2 0xb588
  a = 0x8018
  call hvp_st g a 8 0x4e6f547375427754
  call hv_st64 g 0x6000 0x8000
  call hv_st32 g 0x6008 74
  call hvp_st g 0x600c 2 0
  call hvp_st g 0x600e 2 0
  k = and n 127
  k = shl k 1
  k = add k 0x6804
  call hvp_st g k 2 0
  n = add n 1
  call hvp_st g 0x6802 2 n
  z = call hvp_io g 0xc050 0 2 1
endfn

fn hv_testsnet !hw
  ok = call hv_ready
  if eq ok 0
    ret
  end
  free0 = call pmm_free_count
  g = call hv_guest_new 16
  if lt g 0
    ret
  end
  z = call hvp_io g 0xcf8 0 4 0x80001000
  z = call hvp_io g 0xcfc 1 4 0
  none = call hvp_inval g
  gv = call hv_net_give g 0x01654e005452
  z = call hvp_io g 0xcfc 1 4 0
  id = call hvp_inval g
  z = call hvp_io g 0xcf8 0 4 0x80001004
  z = call hvp_io g 0xcfc 0 2 1
  z = call hvp_io g 0xc054 1 4 0
  mac4 = call hvp_inval g
  z = call hvp_io g 0xc04e 0 2 1
  z = call hvp_io g 0xc048 0 4 6
  z = call hvp_io g 0xc04e 0 2 0
  z = call hvp_io g 0xc048 0 4 4
  z = call hvp_io g 0xc052 0 1 7
  ; to everyone, then to an address that is neither NeOS's nor everyone's
  call hvt_nsend g 0xffffffffffff 0
  call hvt_nsend g 0x020000000002 1
  n1 = call hvn_host_recv
  b = static NRXB
  m0 = ld64 b 0
  n2 = call hvn_host_recv
  dr = call hv_net_stat g 2
  ui = call hvp_ld g 0x7002 2
  ok = 0
  if eq none 0xffffffff
    if eq gv 1
      if eq id 0x10001af4
        if eq mac4 0x4e005452
          if eq n1 64
            if eq m0 0x5452ffffffffffff
              if eq n2 0
                if eq dr 1
                  if eq ui 2
                    ok = 1
                  end
                end
              end
            end
          end
        end
      end
    end
  end
  call t_begin ok
  call pr_T_HVNET1
  call knl

  ; NeOS sends 60 bytes to the guest: one receive buffer of 1526 bytes waits at 0x9000
  call hv_st64 g 0x4000 0x9000
  call hv_st32 g 0x4008 1526
  call hvp_st g 0x400c 2 2
  call hvp_st g 0x400e 2 0
  call hvp_st g 0x4804 2 0
  call hvp_st g 0x4802 2 1
  fr = call hv_pages 1
  fw = phys fr 4096
  for i 0 8
    st64 fw i 0x1111111111111111
  end
  st64 fw 0 0x000001654e005452
  sent0 = call nic_get 3
  cons = call nic_send fr 60
  sent1 = call nic_get 3
  sent0 = sub sent1 sent0
  ; one to another address is not for the guest
  st64 fw 0 0x0000020000000002
  oth = call hvn_host_send fr 60
  call hvn_pump g
  rx = call hv_net_stat g 1
  ul = call hvp_ld g 0x5008 4
  h0 = call hv_ld64 g 0x9000
  d0 = call hvp_ld g 0x900a 8
  d7 = call hvp_ld g 0x903e 8
  z = call hvp_io g 0xc053 1 1 0
  isr = call hvp_inval g
  k = add 8 HPC_IRR
  irr = call hvd_get g k
  irr = and irr 4
  call pmm_free fr
  ok = 0
  if eq cons 1
    if eq sent0 0
      if eq oth 0
        if eq rx 1
          if eq ul 70
            if eq h0 0
              if eq d0 0x000001654e005452
                if eq d7 0x1111111111111111
                  if eq isr 1
                    if ne irr 0
                      ok = 1
                    end
                  end
                end
              end
            end
          end
        end
      end
    end
  end
  call t_begin ok
  call pr_T_HVNET2
  call knl
  call hv_guest_free g

  g = call hv_guest_new 16
  z = call hvp_io g 0xcf8 0 4 0x80001000
  z = call hvp_io g 0xcfc 1 4 0
  none = call hvp_inval g
  z = call hvp_io g 0xc052 1 1 0
  call hv_guest_free g
  free1 = call pmm_free_count
  ok = 0
  if eq none 0xffffffff
    if eq z 0
      if eq free0 free1
        ok = 1
      end
    end
  end
  call t_begin ok
  call pr_T_HVNET3
  call knl
endfn
