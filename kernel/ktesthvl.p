; Twin Core: the run of a Linux guest that tests/test_twin_linux.py asks for (docs/TWIN.md). The loader is kernel/hvlinux.p.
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
