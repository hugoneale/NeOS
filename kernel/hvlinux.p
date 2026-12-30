; Twin Core, step T4: an unchanged Linux kernel as a guest (docs/TWIN.md).
; The image is the file a Linux distribution ships (bzImage). NeOS follows Linux's own 64-bit boot protocol: the kernel part of
; the file goes to the address the file asks for, a page of start-up facts (memory map, command line, RAM disk) is filled in,
; and the guest starts in 64-bit mode at the kernel's 64-bit entry with that page's address in rsi. Nothing in the image is changed.
; Layout in the guest's memory, all below 640 KiB: GDT 0x9000, page tables 0xa000 to 0xffff (the first 4 GiB, one to one),
; start-up facts 0x10000, command line 0x20000. The RAM disk goes to the top of memory.
static HVL 64
; HVL words: 0 why the last start was refused (1 not a Linux image, 2 too old or not 64-bit, 3 does not fit, 4 no guest, 5 could not be read)

fn hv_st64 g:i64 gpa:i64 x:i64 !hw
  call hv_st32 g gpa x
  a = add gpa 4
  hi = shr x 32
  call hv_st32 g a hi
endfn

fn hv_st8 g:i64 gpa:i64 x:i64 !hw
  pa = call hv_gpa g gpa
  if eq pa 0
    ret
  end
  pg = and pa 0xfffffffffffff000
  w = phys pg 4096
  i = and pa 0xfff
  st8 w i x
endfn

; copy n bytes of the PC's memory at src to the guest's address gpa (a multiple of 4096); the last page is filled with zeros
fn hv_copy_in g:i64 gpa:i64 src:i64 n:i64 !hw
  off = 0
  while ult off n
    a = add gpa off
    pa = call hv_gpa g a
    if eq pa 0
      break
    end
    d = phys pa 4096
    left = sub n off
    sa = add src off
    if uge left 4096
      sw = phys sa 4096
      for i 0 512
        x = ld64 sw i
        st64 d i x
      end
    else
      sw = phys sa left
      for i 0 512
        st64 d i 0
      end
      for i 0 left
        x = ld8 sw i
        st8 d i x
      end
    end
    off = add off 4096
  end
endfn

; start Linux from an image at kern (klen bytes) with a RAM disk at rd (rdlen bytes, 0 for none), with `pages` pages of memory.
; Returns the guest, ready for hv_run, or -1 (hv_linux_whynot says why)
fn hv_linux_new kern:i64 klen:i64 rd:i64 rdlen:i64 pages:i64 -> i64 !hw
  ks = call hv_src_mem kern klen
  rs = -1
  if ne rdlen 0
    rs = call hv_src_mem rd rdlen
  end
  g = call hv_linux_load ks rs pages
  call hv_src_free ks
  if ge rs 0
    call hv_src_free rs
  end
  ret g
endfn

; the same from sources (kernel/hvsrc.p): ks the kernel image, rs the RAM disk or -1. Files on the drive are sources too
fn hv_linux_load ks:i64 rs:i64 pages:i64 -> i64 !hw
  l = static HVL
  st64 l 0 1
  klen = call hv_src_len ks
  rdlen = 0
  if ge rs 0
    rdlen = call hv_src_len rs
  end
  if ult klen 0x4000
    ret -1
  end
  hp = call hv_pages 1
  if eq hp 0
    st64 l 0 4
    ret -1
  end
  ok = call hv_src_rw ks 0 4096 hp 0
  g = -1
  if ne ok 0
    g = call hv_linux_load2 ks rs pages hp
  end
  call pmm_free hp
  ret g
endfn

; hp: a page that holds the image's first 4096 bytes
fn hv_linux_load2 ks:i64 rs:i64 pages:i64 hp:i64 -> i64 !hw
  l = static HVL
  klen = call hv_src_len ks
  rdlen = 0
  if ge rs 0
    rdlen = call hv_src_len rs
  end
  k = phys hp 0x1000
  x = ld16 k 255
  if ne x 0xaa55
    ret -1
  end
  ; "HdrS" at 0x202, boot protocol 2.12 or later, with a 64-bit entry
  m0 = ld16 k 0x101
  m1 = ld16 k 0x102
  if ne m0 0x6448
    ret -1
  end
  if ne m1 0x5372
    ret -1
  end
  st64 l 0 2
  ver = ld16 k 0x103
  if ult ver 0x20c
    ret -1
  end
  xl = ld16 k 0x11b
  xl = and xl 1
  if eq xl 0
    ret -1
  end
  ss = ld8 k 0x1f1
  if eq ss 0
    ss = 4
  end
  ss = add ss 1
  ss = shl ss 9
  load = ld64 k 75
  isz = ld32 k 0x98
  hend = ld8 k 0x201
  hend = add hend 0x202
  st64 l 0 3
  if uge ss klen
    ret -1
  end
  top = shl pages 12
  need = add load isz
  rdp = add rdlen 4095
  rdp = shr rdp 12
  rdp = shl rdp 12
  need = add need rdp
  need = add need 0x100000
  if ugt need top
    ret -1
  end
  if ugt top 0x80000000
    ret -1
  end
  st64 l 0 4
  g = call hv_guest_new pages
  if lt g 0
    ret -1
  end
  st64 l 0 0
  ; the kernel
  n = sub klen ss
  ok = call hv_src_guest g ks ss load n 1
  ; the RAM disk, at the top
  rda = 0
  if ne rdlen 0
    rda = sub top rdp
    ok2 = call hv_src_guest g rs 0 rda rdlen 1
    ok = and ok ok2
  end
  if eq ok 0
    ; a file that could not be read to its end
    st64 l 0 5
    call hv_guest_free g
    ret -1
  end
  ; start-up facts: the image's own header, then what the loader fills in
  for i 0x1f1 hend
    a = add i 0x10000
    x = ld8 k i
    call hv_st8 g a x
  end
  call hv_st8 g 0x10210 0xff
  call hv_st32 g 0x10228 0x20000
  call hv_st32 g 0x10218 rda
  call hv_st32 g 0x1021c rdlen
  ; memory map: below 640 KiB, and from 1 MiB to the top
  call hv_st8 g 0x101e8 2
  call hv_st64 g 0x102d0 0
  call hv_st64 g 0x102d8 0x9fc00
  call hv_st32 g 0x102e0 1
  call hv_st64 g 0x102e4 0x100000
  x = sub top 0x100000
  call hv_st64 g 0x102ec x
  call hv_st32 g 0x102f4 1
  ; command line
  pa = call hv_gpa g 0x20000
  w = phys pa 4096
  x = call hv_txt_linux w
  ; processor state the protocol asks for: 64-bit mode, the first 4 GiB mapped one to one, code 0x10, data 0x18, interrupts off
  call hv_guest_real g 0 0
  vm = call hvg_get g HG_VMCB
  v = phys vm 4096
  call hv_st64 g 0xa000 0xb007
  for i 0 4
    a = shl i 3
    a = add a 0xb000
    x = shl i 12
    x = add x 0xc007
    call hv_st64 g a x
  end
  for i 0 2048
    a = shl i 3
    a = add a 0xc000
    x = shl i 21
    x = or x 0x87
    call hv_st64 g a x
  end
  call hv_st64 g 0x9010 0x00af9b000000ffff
  call hv_st64 g 0x9018 0x00cf93000000ffff
  call hv_seg v 0x400 0x18 0xc93 0xffffffff
  call hv_seg v 0x410 0x10 0xa9b 0xffffffff
  call hv_seg v 0x420 0x18 0xc93 0xffffffff
  call hv_seg v 0x430 0x18 0xc93 0xffffffff
  call hv_seg v 0x440 0x18 0xc93 0xffffffff
  call hv_seg v 0x450 0x18 0xc93 0xffffffff
  call hv_seg v 0x460 0 0 0x1f
  st64 v 141 0x9000
  st64 v HVX_EFER 0x1500
  st64 v HVX_CR0 0x80000033
  st64 v HVX_CR3 0xa000
  st64 v HVX_CR4 0x20
  e = add load 0x200
  st64 v HVX_RIP e
  st64 v HVX_RSP 0x8000
  call hv_reg_set g HGR_RSI 0x10000
  ret g
endfn

fn hv_linux_whynot -> i64
  l = static HVL
  r = ld64 l 0
  ret r
endfn

static HVLB 4096
; HVL words 1 and 2: how the guest ended and that it has, written by the thread that runs it while NeOS talks to it

fn hvl_thread g:i64 !hw
  why = call hv_run g 60000
  l = static HVL
  st64 l 1 why
  st64 l 2 1
  call thread_exit
endfn

; NeOS as the client of a server program in the guest: fetch a page on port 8080, ping, then a line to port 8081
fn hvl_talk ip:i64 !hw
  l = static HVL
  b = static HVLB
  a = addr b
  s = -1
  for try 0 150
    dn = ld64 l 2
    if ne dn 0
      break
    end
    s = call tcp_connect ip 8080
    if ge s 0
      break
    end
    call sched_sleep 20
  end
  if lt s 0
    call pr_HVL_NOCONN
    call knl
    ret
  end
  n = call hv_txt_get b
  x = call tcp_send s a n
  call knl
  call pr_HVL_ANS
  loop
    n = call tcp_recv s a 2048 300
    if le n 0
      break
    end
    for i 0 n
      ch = ld8 b i
      if uge ch 32
        call putc ch
      end
      if eq ch 10
        call putc 124
      end
    end
  end
  call knl
  call tcp_close s
  r = call net_ping ip 300
  if ne r 0
    call pr_HVL_PING
  else
    call pr_HVL_NOPING
  end
  call knl
  s = call tcp_connect ip 8081
  if ge s 0
    n = call hv_txt_bye b
    x = call tcp_send s a n
    call tcp_close s
  end
endfn

; `twinlinux` on NeOS's command line, with a Linux image and a RAM disk as the boot loader's first two modules: start it, show
; what it writes on its serial port, and say how it ended. Used by tests/test_twin_linux.py.
fn hv_linux_test !hw
  p = 0x756e696c6e697774
  x = call cmd_has p 8
  if eq x 0
    ret
  end
  call pr_HVL_HEAD
  call knl
  ok = call hv_ready
  n = call mod_count
  if eq ok 0
    call pr_HVL_NOHV
    call knl
    ret
  end
  if ult n 2
    call pr_HVL_NOMOD
    call knl
    ret
  end
  k0 = call mod_start 0
  k1 = call mod_end 0
  r0 = call mod_start 1
  r1 = call mod_end 1
  kl = sub k1 k0
  rl = sub r1 r0
  g = call hv_linux_new k0 kl r0 rl 65536
  if lt g 0
    call pr_HVL_REFUSED
    y = call hv_linux_whynot
    call kdec y
    call knl
    ret
  end
  ; a third module is the guest's drive
  d0 = 0
  dl = 0
  if uge n 3
    d0 = call mod_start 2
    d1 = call mod_end 2
    dl = sub d1 d0
    call hv_disk_give g d0 dl 0
  end
  ; `twinnet`: the guest gets a network card whose cable goes to NeOS's own stack, which must be up for that
  nt = 0
  gip = 0
  p = 0x74656e6e697774
  x = call cmd_has p 7
  if ne x 0
    k = call net_init
    if ne k 0
      k = call dhcp_run
    end
    if ne k 0
      nt = call hv_net_give g 0x01654e005452
    end
    if eq nt 0
      call pr_HVL_NONET
    else
      gip = call net_src
      gip = add gip 1
      call pr_HVL_NET
      call print_ip gip
    end
    call knl
  end
  ; a line is typed to the guest before it starts; it waits on the guest's serial port until a program there reads it
  b = static HVLB
  tn = call hv_txt_typed b
  for i 0 tn
    ch = ld8 b i
    z = call hv_serial_type g ch
  end
  call hv_serial_echo g 1
  t0 = call ticks_now
  why = 0
  if eq nt 0
    why = call hv_run g 60000
  else
    l = static HVL
    st64 l 2 0
    e = fnaddr hvl_thread
    th = call thread_create e g 2
    call hvl_talk gip
    ; the stack is kept turning for the guest until it ends
    loop
      dn = ld64 l 2
      if ne dn 0
        break
      end
      z = call net_poll
      call sched_sleep 1
    end
    why = ld64 l 1
  end
  t1 = call ticks_now
  call knl
  call pr_HVL_END
  call kdec why
  call putc 32
  y = call hvg_get g HG_INFO
  call khex y 16
  call putc 32
  vm = call hvg_get g HG_VMCB
  v = phys vm 4096
  y = ld64 v HVX_RIP
  call khex y 16
  call knl
  call pr_HVL_STATS
  y = call hvg_get g HG_EXITS
  call kdec y
  call putc 32
  y = sub t1 t0
  call kdec y
  call putc 32
  y = call hv_serial_count g
  call kdec y
  call knl
  if ne dl 0
    call pr_HVL_DISK
    y = call hv_disk_stat g 0
    call kdec y
    call putc 32
    y = call hv_disk_stat g 1
    call kdec y
    call putc 32
    y = call hv_disk_stat g 2
    call kdec y
    call knl
    ; the line Linux was asked to write into a file starts a block of the file system: look at every 1024 bytes
    found = 0
    off = 0
    lim = sub dl 1024
    while ule off lim
      a = add d0 off
      w = phys a 16
      x = ld64 w 0
      if eq x 0x4f52572d4e495754
        x = ld64 w 1
        if eq x 0x00000a32342d4554
          found = 1
        end
      end
      off = add off 1024
    end
    if ne found 0
      call pr_HVL_MARK
    else
      call pr_HVL_NOMARK
    end
    call knl
  end
  if ne nt 0
    call pr_HVL_NETSTAT
    for i 0 4
      y = call hv_net_stat g i
      call kdec y
      call putc 32
    end
    call knl
  end
  call hv_guest_free g
endfn
