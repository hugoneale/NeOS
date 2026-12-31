; T10: one page over HTTPS. https_get resolves the host, connects to its port, makes the TLS connection (kernel/tls.p, which
; checks the certificate chain up to a root NeOS carries), sends one GET and keeps what comes back.
; HTPS words: 0 how far it got (0 not tried, 1 no address for the name, 2 no connection, 3 TLS refused, 4 no answer, 5 answered),
;   1 the TLS failure code when 3 (4 = the certificate, 5 = the server's signature; kernel/tls.p), 2 the HTTP status (200 ...),
;   3 bytes received (headers and body)   6 how many waits of three seconds without a byte end the answer (0: five)
;   7 how many bytes of an answer may be kept
; https_send is the same way out for a request its caller wrote in full (a POST with a body): boot/bridge.p alone uses it.
static HTPS 64
static HTPQ 1024

fn https_info i:i64 -> i64
  h = static HTPS
  r = ld64 h i
  ret r
endfn

fn ht_put pos:i64 v:i64 -> i64
  q = static HTPQ
  if ult pos 1000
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

; n bytes at qa go out, what comes back is kept in dst; the HTTP status, 0 without one
fn https_talk qa:i64 p:i64 dst:i64 -> i64 !hw
  h = static HTPS
  sent = call tls_send qa p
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
  r = call https_talk req rn dst
  ret r
endfn

; how long https_send waits for an answer: n times three seconds without a byte (0: as a page, five)
fn https_waits n:i64
  h = static HTPS
  st64 h 6 n
endfn

fn https_fetch host:i64 hn:i64 port:i64 path:i64 pn:i64 dst:i64 -> i64 !hw
  if ugt pn 600
    h = static HTPS
    st64 h 0 1
    ret 0
  end
  ok = call https_open host hn port
  if eq ok 0
    ret 0
  end
  ; "GET " path " HTTP/1.1\r\nHost: " host "\r\nUser-Agent: NeOS\r\nAccept: */*\r\nConnection: close\r\n\r\n"
  p = call ht_word 0 0x20544547 4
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
  p = call ht_word p 0x0d2a2f2a203a7470 8
  p = call ht_word p 0x7463656e6e6f430a 8
  p = call ht_word p 0x6c63203a6e6f69 7
  p = call ht_word p 0x0a0d0a0d65736f 7
  q = static HTPQ
  qa = addr q
  r = call https_talk qa p dst
  ret r
endfn
