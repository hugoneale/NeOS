; the browser's unpacking (apps/gz.p) as a Linux program: reads cases, each a length, the room and the packed bytes; writes a length (-1: refused) and the plain bytes
static GB 8388608
static GQ 16

fn gh_get o:i64 n:i64 -> i64
  b = static GB
  at = 0
  while at < n
    a1 = o + at
    a2 = n - at
    s = slice b a1 a2
    r = syscall 0 0 s
    if r <= 0
      ret 0
    end
    at += r
  end
  ret 1
endfn

fn main -> i64
  b = static GB
  q = static GQ
  loop
    ; a pipe gives what is in it at the moment, which can be a part of these 16 bytes too
    if gh_get(0, 16) == 0
      ret 0
    end
    n = b.u64[0]
    room = b.u64[1]
    if gh_get(0, n) == 0
      ret 1
    end
    w = slice b 0 room
    k = gz_plain(w, n)
    q.u64[0] = k
    s = slice q 0 8
    r = syscall 1 1 s
    at = 0
    while at < k
      a2 = k - at
      s = slice b at a2
      r = syscall 1 1 s
      if r <= 0
        ret 1
      end
      at += r
    end
  end
  ret 0
endfn
