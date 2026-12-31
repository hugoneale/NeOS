; T10: one page over HTTPS. https_get resolves the host, connects to its port, makes the TLS connection (kernel/tls.p, which
; checks the certificate chain up to a root NeOS carries), sends one GET and keeps what comes back.
; HTPS words: 0 how far it got (0 not tried, 1 no address for the name, 2 no connection, 3 TLS refused, 4 no answer, 5 answered),
;   1 the TLS failure code when 3 (4 = the certificate, 5 = the server's signature; kernel/tls.p), 2 the HTTP status (200 ...),
;   3 bytes received (headers and body), 7 the room for them, 8 what goes with the next request besides its address (https_with), 0
;   for nothing. It is used once: https_fetch takes it and clears it
static HTPS 128
static HTPQ 24576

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
  st64 h 0 4
  ; "GET " path " HTTP/1.1\r\nHost: " host "\r\nUser-Agent: NeOS\r\nAccept: */*\r\nConnection: close\r\n\r\n", and before the empty line what https_with gave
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
  p = call ht_word p 0x6f6c63203a6e6f69 8
  p = call ht_word p 0xa0d6573 4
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
      if ugt idle 4
        break
      end
    else
      idle = 0
      got = add got n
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
