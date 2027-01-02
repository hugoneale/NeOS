; boot/netask.p: the one question to the network that a person can type in the Terminal besides `fetch`: what address a name has
; (lookup), and whether a computer answers (ping). The Terminal's program leaves the question (the right tm, prog/desk.txt), the
; network thread asks it (boot/os.p, net_entry) and the answer waits for the program. Nothing is connected to and nothing is sent but
; the name to the name server and one ping. One question at a time.
; NEQ: 0 nothing, 1 asked, 2 being asked, 3 answered; 1 what was asked (1 lookup, 2 ping); 2 letters of the name;
;      3 what came of it (1 there, 2 no address, 3 no answer, 4 no network); 4 the address; 5 thousandths of a second; 6 whose it is
static NEQ 64
static NEN 256
fn mc_net_ask pid:i64 what:i64 s:buf -> i64
  q = static NEQ
  u = ld64 q 0
  if eq u 1
    ret 0
  end
  if eq u 2
    ret 0
  end
  n = len s
  if eq n 0
    ret 0
  end
  if ugt n 200
    ret 0
  end
  b = static NEN
  for i 0 n
    c = ld8 s i
    ; letters, digits, '.', '-' and '_': what a name or an address is made of
    k = or c 32
    ok = 0
    if uge k 97
      if ule k 122
        ok = 1
      end
    end
    if uge c 48
      if ule c 57
        ok = 1
      end
    end
    if eq c 45
      ok = 1
    end
    if eq c 46
      ok = 1
    end
    if eq c 95
      ok = 1
    end
    if eq ok 0
      ret 0
    end
    st8 b i c
  end
  st64 q 1 what
  st64 q 2 n
  st64 q 3 0
  st64 q 4 0
  st64 q 5 0
  st64 q 6 pid
  st64 q 0 1
  ret 1
endfn
; the answer, once: what came of it, and in o word 1 the address and word 2 the time. 0 while there is none
fn mc_net_got pid:i64 o:buf -> i64
  q = static NEQ
  u = ld64 q 0
  if ne u 3
    ret 0
  end
  w = ld64 q 6
  if ne w pid
    ret 0
  end
  n = len o
  if lt n 24
    ret 0
  end
  v = ld64 q 4
  st64 o 1 v
  v = ld64 q 5
  st64 o 2 v
  r = ld64 q 3
  st64 o 0 r
  st64 q 0 0
  ret r
endfn
; four numbers with points between them as an address, or -1 when the name is none
fn mc_quad n:i64 -> i64
  b = static NEN
  r = 0
  v = -1
  parts = 0
  i = 0
  while ule i n
    c = 46
    if ult i n
      c = ld8 b i
    end
    if eq c 46
      if eq v -1
        ret -1
      end
      r = shl r 8
      r = or r v
      parts = add parts 1
      v = -1
    else
      if ult c 48
        ret -1
      end
      if ugt c 57
        ret -1
      end
      if eq v -1
        v = 0
      end
      v = mul v 10
      c = sub c 48
      v = add v c
      if ugt v 255
        ret -1
      end
    end
    i = add i 1
  end
  if ne parts 4
    ret -1
  end
  ret r
endfn
; in the network thread, each round
fn mc_netround !hw
  q = static NEQ
  u = ld64 q 0
  if ne u 1
    ret
  end
  st64 q 0 2
  n = ld64 q 2
  res = 4
  ms = 0
  ip = call mc_quad n
  up = call nc_cached 1
  if ne up 0
    if eq ip -1
      b = static NEN
      a = addr b
      ip = call nc_resolve a n
    end
    res = 2
    if ne ip 0
      res = 1
      what = ld64 q 1
      if eq what 2
        t = call nc_ping ip 300
        if eq t 0
          res = 3
        else
          ms = sub t 1
          ms = mul ms 10
          ms = add ms 1
        end
      end
    end
  end
  st64 q 4 ip
  st64 q 5 ms
  st64 q 3 res
  st64 q 0 3
endfn
