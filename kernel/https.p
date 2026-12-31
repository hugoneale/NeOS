; T10: one page over HTTPS. https_get resolves the host, connects to its port, makes the TLS connection (kernel/tls.p, which
; checks the certificate chain up to a root NeOS carries), sends one GET and keeps what comes back.
; HTPS words: 0 how far it got (0 not tried, 1 no address for the name, 2 no connection, 3 TLS refused, 4 no answer, 5 answered),
;   1 the TLS failure code when 3 (4 = the certificate, 5 = the server's signature; kernel/tls.p), 2 the HTTP status (200 ...),
;   3 bytes received (headers and body)   6 how many waits of three seconds without a byte end the answer (0: five)
;   7 how many bytes of an answer may be kept   8 what goes with the next request besides its address (https_with), 0 for
;   nothing. It is used once: https_fetch takes it and clears it
; https_send is the same way out for a request its caller wrote in full (a POST with a body): boot/bridge.p alone uses it.
static HTPS 128
static HTPQ 12288

fn https_info i:i64 -> i64
  h = static HTPS
  r = ld64 h i
  ret r
endfn

fn ht_put pos:i64 v:i64 -> i64
  q = static HTPQ
  if ult pos 12280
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
; HX_BODY). The desktop has checked every byte (shell/deskcalls.p, ud_web_add): none of them can end a line of the request
const HX_COOK 64
const HX_ORIG 8128
const HX_BODY 8448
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

; the connection, checked: 1 when TLS is up with a server whose certificate holds for the name
fn https_open host:i64 hn:i64 port:i64 -> i64 !hw
  h = static HTPS
  st64 h 0 1
  if eq hn 0
    ret 0
  end
  if ugt hn 253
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
  ret 1
endfn

; p bytes at qa go out, and after them bn bytes at ba when there are any (a form's fields); what comes back is kept in dst.
; The HTTP status, 0 without one
fn https_talk qa:i64 p:i64 ba:i64 bn:i64 dst:i64 -> i64 !hw
  h = static HTPS
  sent = call tls_send qa p
  if ne bn 0
    sent = call tls_send ba bn
  end
  got = 0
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
  ok = call https_open host hn port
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
  if ne xa 0
    xw = phys xa 32
    cn = ld64 xw 1
    on = ld64 xw 2
    bn = ld64 xw 3
  end
  if ugt pn 3000
    st64 h 0 1
    ret 0
  end
  ok = call https_open host hn port
  if eq ok 0
    ret 0
  end
  ; "GET " path " HTTP/1.1\r\nHost: " host "\r\nUser-Agent: NeOS\r\nAccept: */*\r\nConnection: close\r\n\r\n", and before the empty line what https_with gave
  p = 0
  if eq on 0
    p = call ht_word p 0x20544547 4
  else
    p = call ht_word p 0x2054534f50 5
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
  p = call ht_word p 0x656363410a0d534f 8
  p = call ht_word p 0xd2a2f2a203a7470 8
  p = call ht_word p 0x7463656e6e6f430a 8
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
    p = call ht_word p 0x6e65746e6f430a0d 8
    p = call ht_word p 0x203a657079542d74 8
    p = call ht_word p 0x746163696c707061 8
    p = call ht_word p 0x77772d782f6e6f69 8
    p = call ht_word p 0x752d6d726f662d77 8
    p = call ht_word p 0x65646f636e656c72 8
    p = call ht_word p 0x65746e6f430a0d64 8
    p = call ht_word p 0x74676e654c2d746e 8
    p = call ht_word p 0x203a68 3
    p = call ht_dec p bn
    p = call ht_word p 0x0a0d 2
  end
  p = call ht_word p 0x0a0d 2
  q = static HTPQ
  qa = addr q
  ; a form's fields go out after the lines, and only with a POST
  ba = 0
  if ne on 0
    ba = add xa HX_BODY
  else
    bn = 0
  end
  r = call https_talk qa p ba bn dst
  ret r
endfn
