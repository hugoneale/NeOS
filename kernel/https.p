; T10: one page over HTTPS. https_get resolves the host, connects to its port, makes the TLS connection (kernel/tls.p, which
; checks the certificate chain up to a root NeOS carries), sends one GET and keeps what comes back.
; HTPS words: 0 how far it got (0 not tried, 1 no address for the name, 2 no connection, 3 TLS refused, 4 no answer, 5 answered),
;   1 the TLS failure code when 3 (4 = the certificate, 5 = the server's signature; kernel/tls.p), 2 the HTTP status (200 ...),
;   3 bytes received (headers and body)   6 how many waits of three seconds without a byte end the answer (0: five)
;   7 how many bytes of an answer may be kept   8 what goes with the next request besides its address (https_with), 0 for
;   nothing. It is used once: https_fetch takes it and clears it
; https_send is the same way out for a request its caller wrote in full (a POST with a body): boot/bridge.p alone uses it.
static HTPS 128
static HTPQ 24576

; the connection that stays open after an answer whose end is known, for the next request to the same host and port: a page asks for its pictures
; and scripts one after the other, and each connection costs several journeys to the site and back. HTKA words: 0 1 while there is one, 1 its
; port, 2 the length of the host's name, 3 the clock when it was last used; the name from byte 64 on. It is closed when another host is asked,
; when it was not used for HTKA_IDLE ticks (https_idle), and when anything about the last answer was not as it should be
const HTKA_IDLE 1000
static HTKA 320
; an answer as it comes in: words: 0 where its body begins (0 not known yet), 1 what ends it (1 a length, 2 its pieces, 3 only the end of the
; connection), 2 where it ends, or where the next piece's length stands, 3 1 when the site keeps the connection, 4 1 when no body comes (HEAD)
static HTAN 40

fn https_info i:i64 -> i64
  h = static HTPS
  r = ld64 h i
  ret r
endfn

fn ht_put pos:i64 v:i64 -> i64
  q = static HTPQ
  if ult pos 24568
    st8 q pos v
    pos = add pos 1
  end
  ret pos
endfn

fn ht_puts pos:i64 a:i64 n:i64 -> i64 !hw
  if eq n 0
    ret pos
  end
  w = phys a n
  for i 0 n
    c = ld8 w i
    pos = call ht_put pos c
  end
  ret pos
endfn

; words of text packed eight bytes to a word, lowest first; n bytes of v
fn ht_word pos:i64 v:i64 n:i64 -> i64
  for i 0 n
    sh = shl i 3
    c = shr v sh
    c = and c 255
    pos = call ht_put pos c
  end
  ret pos
endfn

; GET https://host:port/path. The answer goes to dst, as many bytes of it as https_room said there is room for. Returns the HTTP status, 0 when there was none
; (https_info says why). The name is checked against the certificate as it is given: a name, not an address.
fn https_get host:i64 hn:i64 port:i64 path:i64 pn:i64 dst:i64 -> i64 !hw
  h = static HTPS
  for i 0 7
    st64 h i 0
  end
  r = call https_fetch host hn port path pn dst
  ret r
endfn

; how many bytes of an answer https_get may keep (the caller's buffer)
fn https_room mx:i64
  h = static HTPS
  st64 h 7 mx
endfn

; what the next request carries besides its address, for the browser (boot/web.p, WPX): words 1 to 3 of it are the lengths of a
; line of cookies (at HX_COOK), of the page's origin (at HX_ORIG; with one the request is a POST) and of a form's fields (at
; HX_BODY). A script of a page may ask in more ways: word 4 is the length of the method's name (at HX_METH), and then word 5 that of
; whole lines of its own (at HX_LINE), among them what the body is; word 6 is 1 when one of them is Accept. The desktop has checked every
; byte (shell/deskcalls.p, ud_web_add): none of them can end a line of the request
const HX_COOK 64
const HX_ORIG 8128
const HX_METH 8448
const HX_LINE 8512
const HX_BODY 16704
fn https_with x:i64
  h = static HTPS
  st64 h 8 x
endfn

; v as decimal digits
fn ht_dec pos:i64 v:i64 -> i64
  d = 1
  loop
    t = udiv v d
    if ult t 10
      break
    end
    d = mul d 10
  end
  loop
    t = udiv v d
    u = mul t d
    v = sub v u
    t = add t 48
    pos = call ht_put pos t
    d = udiv d 10
    if eq d 0
      break
    end
  end
  ret pos
endfn

; a new connection to host, up to the end of TLS's greeting; 0 when it came to nothing (HTPS says how far)
fn ht_open host:i64 hn:i64 port:i64 -> i64 !hw
  h = static HTPS
  st64 h 0 1
  ip = call tl_resolve host hn
  if eq ip 0
    ret 0
  end
  st64 h 0 2
  s = call tl_connect ip port
  if lt s 0
    ret 0
  end
  st64 h 0 3
  ok = call tls_connect s host hn
  if eq ok 0
    f = call tg6 6
    st64 h 1 f
    call tl_close s
    ret 0
  end
  ret 1
endfn

; close the connection that was kept, if there is one
fn https_drop !hw
  k = static HTKA
  on = ld64 k 0
  if ne on 0
    st64 k 0 0
    call tls_close
  end
endfn

; nothing is asked at the moment: a connection that was not used for a while goes
fn https_idle !hw
  k = static HTKA
  on = ld64 k 0
  if eq on 0
    ret
  end
  t = ld64 k 3
  now = call tl_now
  d = sub now t
  if ugt d HTKA_IDLE
    call https_drop
  end
endfn

; 1 when the connection that was kept leads to this host and port
fn ht_same host:i64 hn:i64 port:i64 -> i64 !hw
  k = static HTKA
  on = ld64 k 0
  if eq on 0
    ret 0
  end
  a = ld64 k 1
  if ne a port
    ret 0
  end
  a = ld64 k 2
  if ne a hn
    ret 0
  end
  w = phys host hn
  for i 0 hn
    c = ld8 w i
    j = add i 64
    x = ld8 k j
    if ne c x
      ret 0
    end
  end
  st = call tg6 1
  if ne st 2
    ret 0
  end
  s = call tg6 0
  st = call tl_state s
  if ne st 2
    ret 0
  end
  ret 1
endfn

; the byte at i of the answer, small letters
fn ht_low w:buf i:i64 -> i64
  c = ld8 w i
  if uge c 65
    if ule c 90
      c = add c 32
    end
  end
  ret c
endfn

; 1 when the eight bytes at i, in small letters, are v
fn ht_is w:buf i:i64 v:i64 -> i64
  for j 0 8
    k = add i j
    c = call ht_low w k
    sh = shl j 3
    x = shr v sh
    x = and x 255
    if ne c x
      ret 0
    end
  end
  ret 1
endfn

; the headers end at e: what they say of the body. The lines looked at: content-length, transfer-encoding, connection
fn ht_heads w:buf e:i64
  t = static HTAN
  st64 t 0 e
  st64 t 1 3
  st64 t 3 1
  ; HTTP/1.0 closes, and a status below 200 is not the answer yet: such a connection is read to its end and not kept
  c = ld8 w 7
  if ne c 49
    st64 t 3 0
  end
  c = ld8 w 9
  if eq c 49
    st64 t 3 0
    ret
  end
  i = 12
  z = sub e 17
  if lt z i
    z = i
  end
  many = 0
  while ult i z
    c = ld8 w i
    i = add i 1
    if ne c 10
      cont
    end
    ; "content-length:"
    y = call ht_is w i 0x2d746e65746e6f63
    if ne y 0
      j = add i 7
      y = call ht_is w j 0x3a6874676e656c2d
      if ne y 0
        j = add i 15
        n = 0
        g = 0
        loop
          c = ld8 w j
          if eq c 32
            j = add j 1
            cont
          end
          c = sub c 48
          if ugt c 9
            break
          end
          n = mul n 10
          n = add n c
          g = add g 1
          j = add j 1
          if ugt g 12
            break
          end
        end
        if ne g 0
          many = add many 1
          old = ld64 t 1
          if ne old 2
            st64 t 1 1
            n = add n e
            st64 t 2 n
          end
        end
      end
    end
    ; "transfer-encoding:"
    y = call ht_is w i 0x726566736e617274
    if ne y 0
      st64 t 1 2
      st64 t 2 e
      many = add many 1
    end
    ; "connection:" ... "close"
    y = call ht_is w i 0x697463656e6e6f63
    if ne y 0
      j = add i 8
      loop
        c = call ht_low w j
        if eq c 10
          break
        end
        if eq c 115
          ; the s of close, which keep-alive has not
          st64 t 3 0
        end
        if uge j e
          break
        end
        j = add j 1
      end
    end
  end
  if ugt many 1
    ; two lines that speak of the length: whom to believe is not decided here, the connection is read to its end
    st64 t 1 3
  end
  ; no body comes with these
  c = ld8 w 9
  a = ld8 w 10
  b = ld8 w 11
  no = ld64 t 4
  if eq c 50
    if eq a 48
      if eq b 52
        no = 1
      end
    end
  end
  if eq c 51
    if eq a 48
      if eq b 52
        no = 1
      end
    end
  end
  if ne no 0
    st64 t 1 1
    st64 t 2 e
  end
endfn

; got bytes of the answer are at dst: 1 when that is all of it, 2 when it is more than all of it
fn ht_whole dst:i64 got:i64 -> i64 !hw
  t = static HTAN
  w = phys dst got
  e = ld64 t 0
  if eq e 0
    if ult got 16
      ret 0
    end
    i = ld64 t 2
    z = sub got 3
    while ult i z
      v = ld8 w i
      if eq v 13
        j = add i 1
        v = ld8 w j
        j = add i 3
        x = ld8 w j
        if eq v 10
          if eq x 10
            e = add i 4
            break
          end
        end
      end
      i = add i 1
    end
    if eq e 0
      st64 t 2 i
      ret 0
    end
    st64 t 2 0
    call ht_heads w e
  end
  how = ld64 t 1
  if eq how 3
    ret 0
  end
  at = ld64 t 2
  if eq how 1
    if ult got at
      ret 0
    end
    if eq got at
      ret 1
    end
    ret 2
  end
  ; in pieces: a line with the length of each in sixteens, the piece, an empty line; the last one has no bytes
  loop
    i = at
    n = 0
    g = 0
    nl = 0
    while ult i got
      c = call ht_low w i
      i = add i 1
      if eq c 10
        nl = 1
        break
      end
      c = sub c 48
      if ugt c 9
        c = sub c 39
        if ult c 10
          c = 99
        end
      end
      if ugt c 15
        ; an extension, or the line's end: what comes up to the line end is no number
        g = or g 0x100
        cont
      end
      x = and g 0x100
      if ne x 0
        cont
      end
      n = shl n 4
      n = or n c
      g = add g 1
      if ugt g 8
        st64 t 1 3
        ret 0
      end
    end
    if eq nl 0
      ret 0
    end
    x = and g 255
    if eq x 0
      st64 t 1 3
      ret 0
    end
    if eq n 0
      ; after the last piece: lines, mostly none, up to an empty one
      loop
        j = i
        c = 0
        while ult i got
          c = ld8 w i
          i = add i 1
          if eq c 10
            break
          end
        end
        if eq c 10
          ln = sub i j
          if ule ln 2
            if eq i got
              ret 1
            end
            if ult i got
              ret 2
            end
          end
        end
        if uge i got
          ret 0
        end
      end
    end
    at = add i n
    at = add at 2
    if ugt at got
      ; this piece is not all there; the next look begins at its length again
      ret 0
    end
    st64 t 2 at
  end
  ret 0
endfn

; p bytes at qa go out, and after them bn bytes at ba when there are any (a form's fields); what comes back is kept in dst.
; The HTTP status, 0 without one
fn https_talk qa:i64 p:i64 ba:i64 bn:i64 dst:i64 -> i64 !hw
  h = static HTPS
  st64 h 0 4
  sent = call tls_send qa p
  if ne bn 0
    sent = call tls_send ba bn
  end
  got = 0
  st64 h 3 0
  mx = ld64 h 7
  lim = ld64 h 6
  if eq lim 0
    lim = 5
  end
  idle = 0
  loop
    if uge got mx
      break
    end
    d = add dst got
    left = sub mx got
    n = call tls_recv d left 300
    if lt n 0
      break
    end
    if eq n 0
      idle = add idle 1
      if uge idle lim
        break
      end
      ; the server has closed its side and nothing is left to read: the answer is whole (or as whole as it will get). Both have to
      ; be asked: the last look before the wait ended may have brought the answer and the close together
      s = call tg6 0
      sst = call tl_state s
      av = call tl_avail s
      if eq av 0
        if eq sst 5
          break
        end
      end
    else
      ; what has begun goes on without long waits
      idle = 0
      lim = 5
      got = add got n
      ; seen by whoever waits: how far it is
      st64 h 3 got
    end
  end
  call tls_close
  st64 h 3 got
  ; "HTTP/1.x NNN"
  if ult got 12
    ret 0
  end
  w = phys dst 12
  v = ld32 w 0
  if ne v 0x50545448
    ret 0
  end
  c = 0
  for i 9 12
    x = ld8 w i
    x = sub x 48
    if ugt x 9
      ret 0
    end
    c = mul c 10
    c = add c x
  end
  st64 h 2 c
  st64 h 0 5
  ret c
endfn

; a request written in full by the caller (rn bytes at req) to https://host:port; the answer as https_get leaves it.
; waits: how many times three seconds may pass without a byte (an answer that is worked out takes its time)
fn https_send host:i64 hn:i64 port:i64 req:i64 rn:i64 dst:i64 -> i64 !hw
  h = static HTPS
  for i 0 6
    st64 h i 0
  end
  if eq hn 0
    ret 0
  end
  if ugt hn 253
    ret 0
  end
  ; the browser's connection, when one was kept, makes room: there is one at a time
  call https_drop
  ok = call ht_open host hn port
  if eq ok 0
    ret 0
  end
  r = call https_talk req rn 0 0 dst
  ret r
endfn

; how long https_send waits for an answer: n times three seconds without a byte (0: as a page, five)
fn https_waits n:i64
  h = static HTPS
  st64 h 6 n
endfn

fn https_fetch host:i64 hn:i64 port:i64 path:i64 pn:i64 dst:i64 -> i64 !hw
  h = static HTPS
  xa = ld64 h 8
  st64 h 8 0
  cn = 0
  on = 0
  bn = 0
  mn = 0
  ln = 0
  own = 0
  if ne xa 0
    xw = phys xa 64
    cn = ld64 xw 1
    on = ld64 xw 2
    bn = ld64 xw 3
    mn = ld64 xw 4
    ln = ld64 xw 5
    own = ld64 xw 6
  end
  st64 h 0 1
  if eq hn 0
    ret 0
  end
  if ugt hn 253
    ret 0
  end
  if ugt pn 3000
    ret 0
  end
  ka = static HTKA
  ; the connection that is open may do. When it turns out to be closed, a question is asked again on a new one. What must not arrive twice (a form,
  ; a script's PUT) is not sent again by itself, so it goes only over a connection that was used within the last three seconds
  old = call ht_same host hn port
  once = or on bn
  if ne mn 0
    a = add xa HX_METH
    mw = phys a 8
    c = ld8 mw 0
    if ne c 71
      once = 1
    end
  end
  if ne once 0
    if ne old 0
      t = ld64 ka 3
      now = call tl_now
      d = sub now t
      if ugt d 300
        old = 0
      end
    end
  end
  if eq old 0
    call https_drop
    st = call ht_open host hn port
    if eq st 0
      ret 0
    end
  end
  st64 h 0 4
  ; "GET " path " HTTP/1.1\r\nHost: " host "\r\nUser-Agent: NeOS\r\nAccept: */*\r\nConnection: keep-alive\r\n\r\n", and before the empty line what https_with gave
  p = 0
  if ne mn 0
    a = add xa HX_METH
    p = call ht_puts p a mn
    p = call ht_put p 32
  else
    if eq on 0
      p = call ht_word p 0x20544547 4
    else
      p = call ht_word p 0x2054534f50 5
    end
  end
  if eq pn 0
    p = call ht_put p 47
  end
  p = call ht_puts p path pn
  p = call ht_word p 0x2e312f5054544820 8
  p = call ht_word p 0x736f480a0d31 6
  p = call ht_word p 0x203a74 3
  p = call ht_puts p host hn
  p = call ht_word p 0x412d726573550a0d 8
  p = call ht_word p 0x654e203a746e6567 8
  p = call ht_word p 0x534f 2
  if eq own 0
    p = call ht_word p 0x7470656363410a0d 8
    p = call ht_word p 0x3a 1
    p = call ht_word p 0x2a2f2a20 4
  end
  p = call ht_word p 0x63656e6e6f430a0d 8
  p = call ht_word p 0x74 1
  p = call ht_word p 0x65656b203a6e6f69 8
  p = call ht_word p 0x0d6576696c612d70 8
  p = call ht_word p 0x0a 1
  if ne cn 0
    p = call ht_word p 0x203a65696b6f6f43 8
    a = add xa HX_COOK
    p = call ht_puts p a cn
    p = call ht_word p 0x0a0d 2
  end
  if ne on 0
    p = call ht_word p 0x203a6e696769724f 8
    a = add xa HX_ORIG
    p = call ht_puts p a on
    p = call ht_word p 0x0a0d 2
  end
  if ne ln 0
    a = add xa HX_LINE
    p = call ht_puts p a ln
  end
  ; how long the body is: for a form, and for a script's request that has one
  body = on
  if ne mn 0
    body = bn
    a = add xa HX_METH
    mw = phys a 8
    c = ld8 mw 0
    if eq c 80
      ; POST, PUT and PATCH say so too when there is nothing in it
      body = 1
    end
  end
  if ne body 0
    if eq mn 0
      p = call ht_word p 0x6e65746e6f43 6
      p = call ht_word p 0x203a657079542d74 8
      p = call ht_word p 0x746163696c707061 8
      p = call ht_word p 0x77772d782f6e6f69 8
      p = call ht_word p 0x752d6d726f662d77 8
      p = call ht_word p 0x65646f636e656c72 8
      p = call ht_word p 0x0a0d64 3
    end
    p = call ht_word p 0x2d746e65746e6f43 8
    p = call ht_word p 0x6874676e654c 6
    p = call ht_word p 0x203a 2
    p = call ht_dec p bn
    p = call ht_word p 0x0a0d 2
  end
  p = call ht_word p 0x0a0d 2
  q = static HTPQ
  qa = addr q
  sent = call tls_send qa p
  if ne body 0
    if ne bn 0
      a = add xa HX_BODY
      sent = call tls_send a bn
    end
  end
  got = 0
  mx = ld64 h 7
  idle = 0
  t = static HTAN
  for i 0 5
    st64 t i 0
  end
  if ne mn 0
    a = add xa HX_METH
    mw = phys a 8
    c = ld8 mw 0
    if eq c 72
      ; HEAD
      st64 t 4 1
    end
  end
  whole = 0
  loop
    if uge got mx
      break
    end
    d = add dst got
    left = sub mx got
    n = call tls_recv d left 300
    if lt n 0
      if ne got 0
        break
      end
      if eq old 0
        break
      end
      if ne once 0
        break
      end
      ; the site had closed the connection that was kept: once more, on a new one
      old = 0
      call https_drop
      st = call ht_open host hn port
      if eq st 0
        ret 0
      end
      st64 h 0 4
      sent = call tls_send qa p
      cont
    end
    if eq n 0
      idle = add idle 1
      if ugt idle 4
        break
      end
    else
      idle = 0
      got = add got n
      ; seen by whoever waits: how far it is
      st64 h 3 got
      whole = call ht_whole dst got
      if ne whole 0
        break
      end
    end
  end
  keep = 0
  if eq whole 1
    keep = ld64 t 3
    ; nothing may be left over that was not asked for
    a = call tg6 4
    b = call tg6 5
    if ne a b
      keep = 0
    end
  end
  st64 ka 0 1
  if eq keep 0
    call https_drop
  else
    now = call tl_now
    st64 ka 1 port
    st64 ka 2 hn
    st64 ka 3 now
    hw_ = phys host hn
    for i 0 hn
      c = ld8 hw_ i
      j = add i 64
      st8 ka j c
    end
  end
  st64 h 3 got
  ; "HTTP/1.x NNN"
  if ult got 12
    ret 0
  end
  w = phys dst 12
  v = ld32 w 0
  if ne v 0x50545448
    ret 0
  end
  c = 0
  for i 9 12
    x = ld8 w i
    x = sub x 48
    if ugt x 9
      ret 0
    end
    c = mul c 10
    c = add c x
  end
  st64 h 2 c
  st64 h 0 5
  ret c
endfn
