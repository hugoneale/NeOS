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

; ---------------------------------------------------------------- a whole page for the browser
; The browser is a program outside the kernel with one right, to ask for pages (prog/PROGS, right nw). It asks the desktop
; (shell/deskcalls.p, ud_web_ask), the desktop writes the address here, and this thread fetches it the same way as above:
; https only, the certificate checked, one request. The whole answer, headers and all, stays in WPB for the program
; to read; nothing of it is looked at here. One page at a time.
; WPQ words: 0 state (0 free, 1 asked, 2 being fetched, 10 + what came of it as above), 1 the program that asked, 2 the
; address's length, 3 the HTTP status, 4 bytes of answer, 5 bytes of a file to save gathered at the start of WPB
; (shell/deskcalls.p, ud_web_keep); the address from byte 512
; WPX: what goes with the next request besides its address: words 0 the program it is from, 1 bytes of cookies, 2 of the
; page's origin (then it is a POST), 3 of a form's fields or another body, 4 of a method's name, 5 of more lines, 6 that Accept is one
; of them, each at its place (kernel/https.p, HX_). Only ud_web_add writes it, and
; only while nothing is being fetched; it goes with one request and is empty after it
static WPX 278848
const WPB_MAX 8388608
static WPQ 4096
static WPB 8388608

fn webp_round !hw
  q = static WPQ
  u = ld64 q 0
  if ne u 1
    ; a connection that was kept for the page's next request goes when none came
    call https_idle
    ret
  end
  st64 q 0 2
  rb = static WPB
  ra = addr rb
  w = slice q 512 3072
  wa = addr w
  n = ld64 q 2
  if ugt n 3000
    n = 3000
  end
  out = 6
  o = 0
  if uge n 8
    first = ld64 w 0
    if eq first 0x2f2f3a7370747468
      o = 8
      out = 0
    end
  end
  hs = o
  while ult o n
    c = ld8 w o
    if eq c 58
      break
    end
    if eq c 47
      break
    end
    if eq c 63
      break
    end
    if eq c 35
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
        if eq c 63
          break
        end
        o = add o 1
      end
    end
  end
  ; what follows '#' is the reader's own business and is not sent
  e = o
  while ult e n
    c = ld8 w e
    if eq c 35
      break
    end
    e = add e 1
  end
  pn = sub e o
  ha = add wa hs
  pa = add wa o
  st64 q 3 0
  st64 q 4 0
  if eq out 0
    call https_room WPB_MAX
    wx = static WPX
    xa = addr wx
    call https_with xa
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
    st64 q 3 st
    if eq out 0
      st64 q 4 got
    end
  end
  wx = static WPX
  st64 wx 0 0
  st64 wx 1 0
  st64 wx 2 0
  st64 wx 3 0
  st64 wx 4 0
  st64 wx 5 0
  st64 wx 6 0
  mf = call irq_save
  outb 0xe9 80
  c = add out 48
  outb 0xe9 c
  call irq_restore mf
  u = add out 10
  st64 q 0 u
endfn
