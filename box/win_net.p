; box/win_net.p: the network for the program in the box (after box/win_text.p): there is none. A program that asks for it is told what a
; Windows PC without a connection tells it, so that it can go on, and where it wanted to go is kept for the window ("blocked
; call-home", docs/WINAPPS.md, W.3). Nothing here can send anything: the box's process has no right to the network at all.
;
; Winsock (by name or by number, as many programs import it), WinINet, WinHTTP and URLMon. WNS: 0 how many attempts, 1 the length of the
; first address, 2 the last Winsock error, 3 sockets made. WNA: that address
static WNS 32
static WNA 80
const WNE_ACCESS 10013
const WNE_NOTCONN 10057
const WNE_NOHOST 11001

fn wn_get k:i64 -> i64
  t = static WNS
  ret t.u64[k]
endfn

fn wn_set k:i64 v:i64
  t = static WNS
  t.u64[k] = v
endfn

fn wn_reset
  for k 0 4
    wn_set(k, 0)
  end
endfn

fn wn_put n:i64 c:i64 -> i64
  a = static WNA
  if n < 72
    a[n] = c
    ret n + 1
  end
  ret n
endfn

; an attempt to reach the place whose name stands at address p, wide or not
fn wn_name p:i64 wide:i64 !hw
  k = wn_get(0)
  wn_set(0, k + 1)
  if k != 0
    ret
  end
  n = 0
  for i 0 72
    c = 0
    if wide != 0
      if wg_ok(p + i * 2, 2) != 0
        c = wg16(p + i * 2)
      end
    else
      if wg_ok(p + i, 1) != 0
        c = wg8(p + i)
      end
    end
    if c == 0 break
    ; a stranger's letters go into the window only as plain ones
    if c < 33
      c = 63
    end
    if c > 126
      c = 63
    end
    n = wn_put(n, c)
  end
  if n == 0
    n = wn_put(n, 63)
  end
  wn_set(1, n)
endfn

fn wn_dec n:i64 v:i64 -> i64
  if v > 9
    n = wn_dec(n, v / 10)
  end
  ret wn_put(n, 48 + v % 10)
endfn

; an attempt to reach the numbered address in the sockaddr at p of n bytes
fn wn_addr p:i64 n:i64 !hw
  k = wn_get(0)
  wn_set(0, k + 1)
  if k != 0
    ret
  end
  m = 0
  ok = 0
  if n >= 16
    ok = wg_ok(p, 16)
  end
  if ok != 0
    if wg16(p) == 2
      for i 0 4
        if i != 0
          m = wn_put(m, 46)
        end
        m = wn_dec(m, wg8(p + 4 + i))
      end
      m = wn_put(m, 58)
      m = wn_dec(m, (wg8(p + 2) << 8) | wg8(p + 3))
    end
  end
  if m == 0
    m = wn_put(m, 63)
  end
  wn_set(1, m)
endfn

fn wn_ret v:i64 -> i64
  c = static WBC
  c.u64[14] = v
  ret 1
endfn

; a Winsock call that did not work, and why
fn wn_no e:i64 -> i64 !hw
  wn_set(2, e)
  wf_err(e)
  ret wn_ret(0xffffffff)
endfn

fn wn_sock f:i64 -> i64 !hw
  c = static WBC
  a0 = c.u64[13]
  a1 = c.u64[12]
  a2 = c.u64[7]
  if f == WBF_WSASTARTUP
    if wg_ok(a1, 408) == 0
      ret wn_ret(10014)
    end
    wb_zero(a1, 408)
    v = a0 & 0xffff
    wp32(a1, v | (0x0202 << 16))
    ret wn_ret(0)
  end
  m = 0
  if f == WBF_SOCKET
    m = 1
  end
  if f == WBF_WSASOCKET_A
    m = 1
  end
  if f == WBF_WSASOCKET_W
    m = 1
  end
  if m != 0
    k = wn_get(3) + 1
    wn_set(3, k)
    ret wn_ret(0x1000 + (k & 0xffff) * 4)
  end
  if f == WBF_CONNECT
    m = 1
  end
  if f == WBF_WSACONNECT
    m = 1
  end
  if m != 0
    wn_addr(a1, a2 & 0xffffffff)
    ret wn_no(WNE_ACCESS)
  end
  if f == WBF_SENDTO
    wn_addr(wb_sarg(0), wb_sarg(1) & 0xffffffff)
    ret wn_no(WNE_ACCESS)
  end
  if f == WBF_BIND
    ret wn_no(WNE_ACCESS)
  end
  if f == WBF_LISTEN
    ret wn_no(WNE_ACCESS)
  end
  if f == WBF_SEND
    ret wn_no(WNE_NOTCONN)
  end
  if f == WBF_RECV
    ret wn_no(WNE_NOTCONN)
  end
  if f == WBF_RECVFROM
    ret wn_no(WNE_NOTCONN)
  end
  if f == WBF_GETHOSTNAME
    ret wn_no(WNE_NOTCONN)
  end
  if f == WBF_GETHOSTBYNAME
    wn_name(a0, 0)
    x = wn_no(WNE_NOHOST)
    ret wn_ret(0)
  end
  if f == WBF_GETADDRINFO
    if a0 != 0
      wn_name(a0, 0)
    end
    ret wn_ret(WNE_NOHOST)
  end
  if f == WBF_GET_ADDR_INFO_W
    if a0 != 0
      wn_name(a0, 1)
    end
    ret wn_ret(WNE_NOHOST)
  end
  if f == WBF_WSAGET_LAST_ERROR
    ret wn_ret(wn_get(2))
  end
  if f == WBF_WSASET_LAST_ERROR
    wn_set(2, a0 & 0xffffffff)
    ret 1
  end
  z = 0
  if f == WBF_WSACLEANUP
    z = 1
  end
  if f == WBF_CLOSESOCKET
    z = 1
  end
  if f == WBF_SHUTDOWN
    z = 1
  end
  if f == WBF_SETSOCKOPT
    z = 1
  end
  if f == WBF_IOCTLSOCKET
    z = 1
  end
  if f == WBF_FREEADDRINFO
    z = 1
  end
  if f == WBF_FREE_ADDR_INFO_W
    z = 1
  end
  if z != 0
    ret wn_ret(0)
  end
  ; a number turned round between the PC's order and the network's
  if f == WBF_HTONS
    z = 1
  end
  if f == WBF_NTOHS
    z = 1
  end
  if z != 0
    ret wn_ret(((a0 & 255) << 8) | ((a0 >> 8) & 255))
  end
  if f == WBF_HTONL
    z = 1
  end
  if f == WBF_NTOHL
    z = 1
  end
  if z != 0
    ret wn_ret(bswap32(a0 & 0xffffffff))
  end
  if f == WBF_INET_ADDR
    ret wn_ret(wn_inet(a0))
  end
  ret 0
endfn

; the text a.b.c.d at address p as the four bytes in the network's order, or 0xffffffff
fn wn_inet p:i64 -> i64 !hw
  v = 0
  for i 0 4
    d = 0
    n = 0
    c = 0
    loop
      c = wt_at(p)
      if c < 48 break
      if c > 57 break
      d = d * 10 + c - 48
      n += 1
      p += 1
      if n > 3 break
    end
    if n == 0
      ret 0xffffffff
    end
    if d > 255
      ret 0xffffffff
    end
    v = v | (d << (i * 8))
    if i < 3
      if c != 46
        ret 0xffffffff
      end
      p += 1
    else
      if c != 0
        ret 0xffffffff
      end
    end
  end
  ret v
endfn

; WinINet, WinHTTP, URLMon: opening the library works, opening a connection does not (12029, cannot connect)
fn wn_http f:i64 -> i64 !hw
  c = static WBC
  a1 = c.u64[12]
  m = 0
  if f == WBF_INTERNET_OPEN_A
    m = 1
  end
  if f == WBF_INTERNET_OPEN_W
    m = 1
  end
  if f == WBF_WIN_HTTP_OPEN
    m = 1
  end
  if f == WBF_INTERNET_CLOSE_HANDLE
    m = 1
  end
  if f == WBF_WIN_HTTP_CLOSE_HANDLE
    m = 1
  end
  if m != 0
    ret wn_ret(0x2001)
  end
  if f == WBF_INTERNET_GET_CONNECTED_STATE
    wf_err(2250)
    ret wn_ret(0)
  end
  if f == WBF_INTERNET_CONNECT_A
    m = 1
  end
  if f == WBF_INTERNET_OPEN_URL_A
    m = 1
  end
  if f == WBF_INTERNET_CONNECT_W
    m = 2
  end
  if f == WBF_INTERNET_OPEN_URL_W
    m = 2
  end
  if f == WBF_WIN_HTTP_CONNECT
    m = 2
  end
  if m != 0
    wn_name(a1, m - 1)
    wf_err(12029)
    ret wn_ret(0)
  end
  if f == WBF_URLDOWNLOAD_TO_FILE_A
    m = 1
  end
  if f == WBF_URLDOWNLOAD_TO_FILE_W
    m = 2
  end
  if m != 0
    wn_name(a1, m - 1)
    ret wn_ret(0x800c0005)
  end
  ret 0
endfn

fn wb_net f:i64 -> i64 !hw
  if f u< WBF_WSASTARTUP
    ret 0
  end
  r = wn_sock(f)
  if r != 0
    ret r
  end
  ret wn_http(f)
endfn
