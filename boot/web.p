; boot/web.p: a page from the web for whoever asks (the Terminal's `fetch`). Runs in the network thread, which alone touches
; the network. The asker writes the address into SYSW and sets SYS_WEB to 1 (shell/pstbump.p); web_round fetches it over HTTPS
; (kernel/https.p: the certificate is checked up to a root NeOS carries) and leaves the answer's status, its size and the
; start of its text there. Only https: a page that is not checked is not fetched.
; On the debug console: 'W' and what came of it (0 answered, 1 no address for the name, 2 no connection, 3 the certificate
; was refused, 4 no way of talking both sides know, 5 no answer, 6 not an https address).
static WEBR 61440

fn web_round !hw
  u = call sys_get SYS_WEB
  if ne u 1
    ret
  end
  call sys_set SYS_WEB 2
  w = static SYSW
  rb = static WEBR
  wa = addr w
  ra = addr rb
  n = ld64 w 32
  if ugt n 250
    n = 250
  end
  out = 0
  o = 0
  first = ld64 w 0
  if eq first 0x2f2f3a7370747468
    o = 8
  else
    x = and first 0xffffffffffffff
    if eq x 0x2f2f3a70747468
      out = 6
    end
  end
  ; the host ends at ':' (a port follows), '/' (the path follows) or the end
  hs = o
  while ult o n
    c = ld8 w o
    if eq c 58
      break
    end
    if eq c 47
      break
    end
    o = add o 1
  end
  hn = sub o hs
  port = 443
  if ult o n
    c = ld8 w o
    if eq c 58
      o = add o 1
      port = call wb_num w n o
      while ult o n
        c = ld8 w o
        if eq c 47
          break
        end
        o = add o 1
      end
    end
  end
  pn = sub n o
  ha = add wa hs
  pa = add wa o
  st64 w 33 0
  st64 w 34 0
  st64 w 35 0
  if eq out 0
    call https_room 60000
    st = call https_get ha hn port pa pn ra
    far = call https_info 0
    tf = call https_info 1
    got = call https_info 3
    out = 5
    if eq far 5
      out = 0
    end
    if ule far 1
      out = 1
    end
    if eq far 2
      out = 2
    end
    if eq far 3
      out = 4
      if eq tf 4
        out = 3
      end
      if eq tf 5
        out = 3
      end
    end
    st64 w 33 st
    st64 w 34 got
    if eq out 0
      t = slice w 512 3584
      tl = call wb_page ra got t 1800
      st64 w 35 tl
    end
  end
  mf = call irq_save
  outb 0xe9 87
  c = add out 48
  outb 0xe9 c
  call irq_restore mf
  u = add out 10
  call sys_set SYS_WEB u
endfn
