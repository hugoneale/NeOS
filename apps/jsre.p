; apps/jsre.p: search patterns (regular expressions) of the browser's JavaScript. A pattern becomes a small program of 32 bit words whose jumps
; are counted from where they stand, so a part can be moved and repeated; it runs with a stack of its own of what to try next.
; A pattern object: JO_A its text, JO_B a piece [program, flags, how many groups, their names (a list: name, number, ...), registers], JO_LEN lastIndex.
static JRC 262144
static JRB 262144
const JRC_N 60000
static JRX 256
static JRG 16384
static JRS 3145728
const JRS_N 131000
; JRX: the text of the pattern, its length, where we are, words so far, groups so far and in all, marks, error, flags, backwards, depth, names
const RX_P 0
const RX_N 1
const RX_I 2
const RX_PC 3
const RX_G 4
const RX_ALL 5
const RX_M 6
const RX_ERR 7
const RX_F 8
const RX_BACK 9
const RX_DEEP 10
const RX_NAMES 11
; while it runs: the program, the subject and its length, the top of the stack, steps
const RX_CODE 12
const RX_S 13
const RX_SN 14
const RX_TOP 15
const RX_STEPS 16
; flags: g i m s u y d v
const RF_G 1
const RF_I 2
const RF_M 4
const RF_S 8
const RF_U 16
const RF_Y 32
const RF_D 64
const RF_V 128
const RO_CHAR 1
const RO_ANY 2
const RO_ALL 3
const RO_CLASS 4
const RO_BOL 5
const RO_EOL 6
const RO_WB 7
const RO_NWB 8
const RO_SAVE 9
const RO_SPLIT 10
const RO_SPLITL 11
const RO_JMP 12
const RO_BREF 13
const RO_LOOK 14
const RO_MATCH 15
const RO_CLEAR 16
const RO_MARK 17
const RO_CHECK 18
const RO_GREEDY 19
const RO_BOLM 20
const RO_EOLM 21
const ROF_BACK 256
const ROF_I 512
const ROF_U 1024
const RX_MANY 0x7fffffff

fn rx k:i64 -> i64
  x = static JRX
  ret x.u64[k]
endfn

fn rxs k:i64 v:i64
  x = static JRX
  x.u64[k] = v
endfn

fn rx_e w:i64
  x = static JRX
  c = static JRC
  k = x.u64[RX_PC]
  if k >= JRC_N
    x.u64[RX_ERR] = 1
    ret
  end
  c.u32[k] = w
  x.u64[RX_PC] = k + 1
endfn

; sign at the place plus k, -1 behind the end
fn rx_c k:i64 -> i64
  x = static JRX
  i = x.u64[RX_I] + k
  if i >= x.u64[RX_N]
    ret -1
  end
  ret js_ch(x.u64[RX_P], i)
endfn

fn rx_go k:i64
  x = static JRX
  x.u64[RX_I] = x.u64[RX_I] + k
endfn

; a whole sign of the pattern: with u two halves are one
fn rx_full -> i64
  c = rx_c(0)
  rx_go(1)
  if (c & 0xfffffc00) == 0xd800
    if (rx(RX_F) & (RF_U | RF_V)) != 0
      d = rx_c(0)
      if (d & 0xfffffc00) == 0xdc00
        rx_go(1)
        ret 0x10000 + ((c & 1023) << 10) + (d & 1023)
      end
    end
  end
  ret c
endfn

; k words from a on move by d
fn rx_shift a:i64 d:i64
  c = static JRC
  i = rx(RX_PC)
  if i + d >= JRC_N
    rxs(RX_ERR, 1)
    ret
  end
  rxs(RX_PC, i + d)
  while i > a
    i -= 1
    c.u32[i + d] = c.u32[i]
  end
endfn

fn rx_opflags -> i64
  f = 0
  if rx(RX_BACK) != 0
    f = ROF_BACK
  end
  if rx(RX_F) & RF_I != 0
    f = f | ROF_I
  end
  if rx(RX_F) & (RF_U | RF_V) != 0
    f = f | ROF_U
  end
  ret f
endfn

; how many groups the pattern has, and their names
fn rx_count
  x = static JRX
  n = x.u64[RX_N]
  p = x.u64[RX_P]
  g = 0
  set = 0
  i = 0
  while i < n
    c = js_ch(p, i)
    if c == 92
      i += 2
      cont
    end
    if c == 91
      set = 1
    end
    if c == 93
      set = 0
    end
    if c == 40
      if set == 0
        oc_ = 0
        if i + 1 < n
          if js_ch(p, i + 1) == 63
            oc_ = 1
          end
        end
        if oc_ != 0
          if i + 3 < n
            if js_ch(p, i + 2) == 60
              d = js_ch(p, i + 3)
              if d != 61
                if d != 33
                  g += 1
                  j = i + 3
                  loop
                    if j >= n
                      break
                    end
                    if js_ch(p, j) == 62
                      break
                    end
                    j += 1
                  end
                  if x.u64[RX_NAMES] == JV_UNDEF
                    x.u64[RX_NAMES] = ja_new(0)
                  end
                  ja_push(x.u64[RX_NAMES], js_key(js_sub(jsv(p), i + 3, j)))
                  ja_push(x.u64[RX_NAMES], jint(g))
                end
              end
            end
          end
        else
          g += 1
        end
      end
    end
    i += 1
  end
  x.u64[RX_ALL] = g
endfn

; one thing or another
fn rx_alt
  c = static JRC
  x = static JRX
  d = x.u64[RX_DEEP]
  if d > 60
    x.u64[RX_ERR] = 1
    ret
  end
  x.u64[RX_DEEP] = d + 1
  chain = 0
  loop
    s = x.u64[RX_PC]
    rx_seq()
    oc_ = 0
    if rx_c(0) != 124
      oc_ = 1
    end
    if oc_ == 0
      if x.u64[RX_ERR] != 0
        oc_ = 1
      end
    end
    if oc_ != 0
      break
    end
    rx_go(1)
    rx_shift(s, 2)
    if x.u64[RX_ERR] != 0
      ret
    end
    c.u32[s] = RO_SPLIT
    rx_e(RO_JMP)
    rx_e(chain)
    chain = x.u64[RX_PC] - 1
    c.u32[s + 1] = x.u64[RX_PC] - s
  end
  e = x.u64[RX_PC]
  while chain != 0
    k = c.u32[chain]
    c.u32[chain] = e - chain + 1
    chain = k
  end
  x.u64[RX_DEEP] = d
endfn

fn rx_seq
  c = static JRC
  b = static JRB
  x = static JRX
  s0 = x.u64[RX_PC]
  while x.u64[RX_ERR] == 0
    k = rx_c(0)
    oc_ = 0
    if k == -1
      oc_ = 1
    end
    if oc_ == 0
      if k == 124
        oc_ = 1
      end
    end
    if oc_ == 0
      if k == 41
        oc_ = 1
      end
    end
    if oc_ != 0
      ret
    end
    s = x.u64[RX_PC]
    g = x.u64[RX_G]
    q = rx_term()
    if x.u64[RX_ERR] != 0
      ret
    end
    rx_quant(s, g, q)
    if x.u64[RX_BACK] != 0
      if s > s0
        if x.u64[RX_ERR] == 0
          ; backwards: what comes later is matched first
          e = x.u64[RX_PC]
          m = e - s
          for i 0 m
            b.u32[i] = c.u32[s + i]
          end
          i = s
          while i > s0
            i -= 1
            c.u32[i + m] = c.u32[i]
          end
          for i 0 m
            c.u32[s0 + i] = b.u32[i]
          end
        end
      end
    end
  end
endfn

; how often: the words from s on are what is repeated, groups after g are inside. can 0: it may not be
fn rx_quant s:i64 g:i64 can:i64
  i = 0
  j = 0
  c = static JRC
  b = static JRB
  x = static JRX
  k = rx_c(0)
  lo = 0
  hi = RX_MANY
  if k == 43
    lo = 1
  else
    if k == 63
      hi = 1
    else
      if k == 123
        i = x.u64[RX_I]
        rx_go(1)
        lo = rx_dec()
        if lo < 0
          x.u64[RX_I] = i
          ret
        end
        hi = lo
        if rx_c(0) == 44
          rx_go(1)
          hi = rx_dec()
          if hi < 0
            hi = RX_MANY
          end
        end
        if rx_c(0) != 125
          x.u64[RX_I] = i
          ret
        end
      else
        if k != 42
          ret
        end
      end
    end
  end
  rx_go(1)
  oc_ = 0
  if can == 0
    oc_ = 1
  end
  if oc_ == 0
    if hi < lo
      oc_ = 1
    end
  end
  if oc_ != 0
    x.u64[RX_ERR] = 1
    ret
  end
  lazy = 0
  if rx_c(0) == 63
    lazy = 1
    rx_go(1)
  end
  m = x.u64[RX_PC] - s
  op = c.u32[s] & 255
  one = 0
  if op == RO_CHAR
    if m == 2
      one = 1
    end
  end
  oc_ = 0
  if op == RO_ANY
    if m == 1
      oc_ = 1
    end
  end
  if oc_ == 0
    if op == RO_ALL
      if m == 1
        oc_ = 1
      end
    end
  end
  if oc_ != 0
    one = 1
  end
  if op == RO_CLASS
    if m == 3 + c.u32[s + 2] * 2
      one = 1
    end
  end
  if one != 0
    if lazy == 0
      rx_shift(s, 3)
      c.u32[s] = RO_GREEDY
      c.u32[s + 1] = lo
      c.u32[s + 2] = hi
      ret
    end
  end
  for i 0 m
    b.u32[i] = c.u32[s + i]
  end
  x.u64[RX_PC] = s
  if lo * m > JRC_N
    x.u64[RX_ERR] = 1
    ret
  end
  for j 0 lo
    rx_clear(g)
    for i 0 m
      rx_e(b.u32[i])
    end
  end
  sp = RO_SPLIT
  if lazy != 0
    sp = RO_SPLITL
  end
  if hi == RX_MANY
    r = x.u64[RX_M]
    x.u64[RX_M] = r + 1
    a = x.u64[RX_PC]
    rx_e(sp)
    rx_e(0)
    if one == 0
      rx_e(RO_MARK)
      rx_e(r)
    end
    rx_clear(g)
    for i 0 m
      rx_e(b.u32[i])
    end
    if one == 0
      rx_e(RO_CHECK)
      rx_e(r)
    end
    rx_e(RO_JMP)
    rx_e(a - x.u64[RX_PC] + 1)
    c.u32[a + 1] = x.u64[RX_PC] - a
    ret
  end
  if (hi - lo) * (m + 2) > JRC_N
    x.u64[RX_ERR] = 1
    ret
  end
  chain = 0
  for j lo hi
    rx_e(sp)
    rx_e(chain)
    chain = x.u64[RX_PC] - 1
    rx_clear(g)
    for i 0 m
      rx_e(b.u32[i])
    end
  end
  e = x.u64[RX_PC]
  if x.u64[RX_ERR] != 0
    ret
  end
  while chain != 0
    k = c.u32[chain]
    c.u32[chain] = e - chain + 1
    chain = k
  end
endfn

fn rx_clear g:i64
  n = rx(RX_G)
  if n > g
    rx_e(RO_CLEAR)
    rx_e(g + 1)
    rx_e(n + 1)
  end
endfn

fn rx_dec -> i64
  v = -1
  loop
    c = rx_c(0) - 48
    if c u> 9
      ret v
    end
    if v < 0
      v = 0
    end
    v = jmin(v * 10 + c, RX_MANY)
    rx_go(1)
  end
  ret 0
endfn

; one part. 1 when it may be repeated
fn rx_term -> i64
  x = static JRX
  c = static JRC
  f = x.u64[RX_F]
  k = rx_full()
  if k < 46
    if k < 42
      if k == 36
        if f & RF_M != 0
          rx_e(RO_EOLM)
        else
          rx_e(RO_EOL)
        end
        ret 0
      else
        if k == 40
          ret rx_group()
        end
      end
    else
      if k == 42
        x.u64[RX_ERR] = 1
        ret 0
      else
        if k == 43
          x.u64[RX_ERR] = 1
          ret 0
        end
      end
    end
  else
    if k < 91
      if k == 46
        if f & RF_S != 0
          rx_e(RO_ALL | rx_opflags())
        else
          rx_e(RO_ANY | rx_opflags())
        end
        ret 1
      else
        if k == 63
          x.u64[RX_ERR] = 1
          ret 0
        end
      end
    else
      if k < 92
        if k == 91
          rx_class()
          ret 1
        end
      else
        if k == 92
          ret rx_escape()
        else
          if k == 94
            if f & RF_M != 0
              rx_e(RO_BOLM)
            else
              rx_e(RO_BOL)
            end
            ret 0
          end
        end
      end
    end
  end
  rx_char(k)
  ret 1
endfn

fn rx_char k:i64
  f = rx_opflags()
  if f & ROF_I != 0
    k = js_fold(k)
    ; what has no other case needs no folding
    if js_upc(k) == k
      if js_lowc(k) == k
        f = f & ~ROF_I
      end
    end
  end
  rx_e(RO_CHAR | f)
  rx_e(k)
endfn

fn rx_group -> i64
  x = static JRX
  c = static JRC
  save = x.u64[RX_F]
  if rx_c(0) == 63
    k = rx_c(1)
    d = rx_c(2)
    if k == 58
      rx_go(2)
      rx_alt()
    else
      oc_ = 0
      if k == 61
        oc_ = 1
      end
      if oc_ == 0
        if k == 33
          oc_ = 1
        end
      end
      if oc_ == 0
        if k == 60
          if d == 61
            oc_ = 1
          end
        end
      end
      if oc_ == 0
        if k == 60
          if d == 33
            oc_ = 1
          end
        end
      end
      if oc_ != 0
        how = 0
        back = x.u64[RX_BACK]
        if k == 60
          how = 2
          x.u64[RX_BACK] = 1
          k = d
          rx_go(1)
        else
          x.u64[RX_BACK] = 0
        end
        if k == 33
          how = how | 1
        end
        rx_go(2)
        rx_e(RO_LOOK)
        rx_e(how)
        rx_e(0)
        s = x.u64[RX_PC]
        rx_alt()
        rx_e(RO_MATCH)
        c.u32[s - 1] = x.u64[RX_PC] - s
        x.u64[RX_BACK] = back
        if rx_c(0) != 41
          x.u64[RX_ERR] = 1
          ret 0
        end
        rx_go(1)
        if how & 2 != 0
          ret 0
        end
        ret 1
      else
        if k == 60
          rx_go(2)
          loop
            if rx_c(0) == 62
              break
            end
            if rx_c(0) == -1
              break
            end
            rx_go(1)
          end
          rx_go(1)
          rx_capture()
        else
          ; (?i:...) and its kind
          rx_go(1)
          on = 1
          f = save
          loop
            k = rx_c(0)
            rx_go(1)
            if k == 58
              break
            end
            w = 0
            if k == 105
              w = RF_I
            end
            if k == 109
              w = RF_M
            end
            if k == 115
              w = RF_S
            end
            if k == 45
              on = 0
            else
              if w == 0
                x.u64[RX_ERR] = 1
                ret 0
              end
            end
            if on != 0
              f = f | w
            else
              f = f & ~w
            end
          end
          x.u64[RX_F] = f
          rx_alt()
          x.u64[RX_F] = save
        end
      end
    end
  else
    rx_capture()
  end
  if rx_c(0) != 41
    x.u64[RX_ERR] = 1
    ret 0
  end
  rx_go(1)
  ret 1
endfn

fn rx_capture
  x = static JRX
  g = x.u64[RX_G] + 1
  x.u64[RX_G] = g
  b = x.u64[RX_BACK]
  rx_e(RO_SAVE)
  rx_e(g * 2 + b)
  rx_alt()
  rx_e(RO_SAVE)
  rx_e(g * 2 + 1 - b)
endfn

fn rx_escape -> i64
  x = static JRX
  k = rx_c(0)
  if k == -1
    x.u64[RX_ERR] = 1
    ret 0
  end
  if k == 98
    rx_go(1)
    rx_e(RO_WB)
    ret 0
  end
  if k == 66
    rx_go(1)
    rx_e(RO_NWB)
    ret 0
  end
  if k >= 49
    if k <= 57
      i = x.u64[RX_I]
      v = rx_dec()
      if v <= x.u64[RX_ALL]
        rx_e(RO_BREF | rx_opflags())
        rx_e(v)
        ret 1
      end
      x.u64[RX_I] = i
      if x.u64[RX_F] & RF_U != 0
        x.u64[RX_ERR] = 1
        ret 0
      end
    end
  end
  if k == 107
    if x.u64[RX_NAMES] != JV_UNDEF
      rx_go(2)
      i = x.u64[RX_I]
      loop
        if rx_c(0) == 62
          break
        end
        if rx_c(0) == -1
          break
        end
        rx_go(1)
      end
      nm = js_key(js_sub(jsv(x.u64[RX_P]), i, x.u64[RX_I]))
      rx_go(1)
      l = x.u64[RX_NAMES]
      n = ja_len(l)
      i = 0
      while i < n
        if jl_get(l, i) == nm
          rx_e(RO_BREF | rx_opflags())
          rx_e(jival(jl_get(l, i + 1)))
          ret 1
        end
        i += 2
      end
      x.u64[RX_ERR] = 1
      ret 0
    end
  end
  s = x.u64[RX_PC]
  rx_e(RO_CLASS | rx_opflags())
  rx_e(0)
  rx_e(0)
  if rx_set(k) != 0
    rx_go(1)
    oc_ = 0
    if k == 112
      oc_ = 1
    end
    if oc_ == 0
      if k == 80
        oc_ = 1
      end
    end
    if oc_ != 0
      rx_prop(k)
    end
    rx_setend(s)
    ret 1
  end
  x.u64[RX_PC] = s
  rx_char(rx_esc())
  ret 1
endfn

fn rx_setend s:i64
  c = static JRC
  c.u32[s + 2] = (rx(RX_PC) - s - 3) / 2
endfn

fn rx_r a:i64 b:i64
  rx_e(a)
  rx_e(b)
endfn

; the sets with a letter: \d \w \s and what is not in them. 0 when k is none
fn rx_set k:i64 -> i64
  if k < 100
    if k < 83
      if k == 68
        rx_r(0, 47)
        rx_r(58, 0x10ffff)
      else
        if k == 80
          if (rx(RX_F) & (RF_U | RF_V)) == 0
            ret 0
          end
        else
          ret 0
        end
      end
    else
      if k == 83
        rx_r(0, 8)
        rx_r(14, 31)
        rx_r(33, 159)
        rx_r(161, 0x167f)
        rx_r(0x1681, 0x1fff)
        rx_r(0x200b, 0x2027)
        rx_r(0x202a, 0x202e)
        rx_r(0x2030, 0x205e)
        rx_r(0x2060, 0x2fff)
        rx_r(0x3001, 0xfefe)
        rx_r(0xff00, 0x10ffff)
      else
        if k == 87
          rx_r(0, 47)
          rx_r(58, 64)
          rx_r(91, 94)
          rx_r(96, 96)
          rx_r(123, 0x10ffff)
        else
          ret 0
        end
      end
    end
  else
    if k < 115
      if k == 100
        rx_r(48, 57)
      else
        if k == 112
          if (rx(RX_F) & (RF_U | RF_V)) == 0
            ret 0
          end
        else
          ret 0
        end
      end
    else
      if k == 115
        rx_r(9, 13)
        rx_r(32, 32)
        rx_r(160, 160)
        rx_r(0x1680, 0x1680)
        rx_r(0x2000, 0x200a)
        rx_r(0x2028, 0x2029)
        rx_r(0x202f, 0x202f)
        rx_r(0x205f, 0x205f)
        rx_r(0x3000, 0x3000)
        rx_r(0xfeff, 0xfeff)
      else
        if k == 119
          rx_r(48, 57)
          rx_r(65, 90)
          rx_r(95, 95)
          rx_r(97, 122)
        else
          ret 0
        end
      end
    end
  end
  ret 1
endfn

; \p{...}: a word of the class whose top bit is set, with the number of the property
fn rx_prop k:i64
  x = static JRX
  if rx_c(0) != 123
    x.u64[RX_ERR] = 1
    ret
  end
  rx_go(1)
  i = x.u64[RX_I]
  loop
    if rx_c(0) == 125
      break
    end
    if rx_c(0) == -1
      break
    end
    rx_go(1)
    if rx_c(-1) == 61
      i = x.u64[RX_I]
    end
  end
  s = js_sub(jsv(x.u64[RX_P]), i, x.u64[RX_I])
  rx_go(1)
  l = js_split1(ja(JA_re_props), 44)
  n = ja_len(l)
  for j 0 n
    v = jl_get(l, j)
    e = js_len(v)
    q = js_flat(v)
    if js_same(js_sub(v, 0, e - 1), s) != 0
      m = 0
      if k == 80
        m = 1
      end
      rx_r(0x80000000 | js_ch(q, e - 1), m)
      ret
    end
  end
  x.u64[RX_ERR] = 1
endfn

; the parts of a text between the signs c
fn js_split1 v:i64 c:i64 -> i64
  r = ja_new(0)
  p = js_flat(v)
  n = js_len(v)
  a = 0
  for i 0 n
    if js_ch(p, i) == c
      ja_push(r, js_sub(v, a, i))
      a = i + 1
    end
  end
  ja_push(r, js_sub(v, a, n))
  ret r
endfn

; is c one of property k (a letter of re_props)
fn rx_isprop c:i64 k:i64 -> i64
  if k < 97
    if k < 78
      if k < 73
        if k == 67
          oc_ = 0
          if c < 32
            oc_ = 1
          end
          if oc_ == 0
            if c >= 127
              if c < 160
                oc_ = 1
              end
            end
          end
          if oc_ == 0
            if c == 173
              oc_ = 1
            end
          end
          if oc_ == 0
            if c >= 0x200b
              if c <= 0x200f
                oc_ = 1
              end
            end
          end
          if oc_ == 0
            if c >= 0x202a
              if c <= 0x202e
                oc_ = 1
              end
            end
          end
          if oc_ == 0
            if c >= 0x2060
              if c <= 0x206f
                oc_ = 1
              end
            end
          end
          if oc_ == 0
            if c == 0xfeff
              oc_ = 1
            end
          end
          if oc_ != 0
            ret 1
          end
        else
          if k == 69
            oc_ = 0
            if c >= 0x1f300
              if c <= 0x1faff
                oc_ = 1
              end
            end
            if oc_ == 0
              if c >= 0x2600
                if c <= 0x27bf
                  oc_ = 1
                end
              end
            end
            if oc_ == 0
              if c == 0x231a
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 0x231b
                oc_ = 1
              end
            end
            if oc_ == 0
              if c >= 0x23e9
                if c <= 0x23f3
                  oc_ = 1
                end
              end
            end
            if oc_ == 0
              if c == 0x2b50
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 0x2b55
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 0x2b1b
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 0x2b1c
                oc_ = 1
              end
            end
            if oc_ == 0
              if c >= 0x1f1e6
                if c <= 0x1f1ff
                  oc_ = 1
                end
              end
            end
            if oc_ == 0
              if c == 0x1f004
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 0x1f0cf
                oc_ = 1
              end
            end
            if oc_ == 0
              if c >= 0x1f170
                if c <= 0x1f251
                  oc_ = 1
                end
              end
            end
            if oc_ != 0
              ret 1
            end
          end
        end
      else
        if k < 76
          if k == 73
            oc_ = 0
            if c == 95
              oc_ = 1
            end
            if oc_ == 0
              if js_letter(c) != 0
                oc_ = 1
              end
            end
            if oc_ != 0
              ret 1
            end
            ret rx_isprop(c, 78) | rx_isprop(c, 77)
          end
        else
          if k == 76
            ret js_letter(c)
          else
            if k == 77
              oc_ = 0
              if c >= 0x300
                if c <= 0x36f
                  oc_ = 1
                end
              end
              if oc_ == 0
                if c >= 0x483
                  if c <= 0x489
                    oc_ = 1
                  end
                end
              end
              if oc_ == 0
                if c >= 0x591
                  if c <= 0x5bd
                    oc_ = 1
                  end
                end
              end
              if oc_ == 0
                if c >= 0x64b
                  if c <= 0x65f
                    oc_ = 1
                  end
                end
              end
              if oc_ == 0
                if c >= 0x1ab0
                  if c <= 0x1aff
                    oc_ = 1
                  end
                end
              end
              if oc_ == 0
                if c >= 0x1dc0
                  if c <= 0x1dff
                    oc_ = 1
                  end
                end
              end
              if oc_ == 0
                if c >= 0x20d0
                  if c <= 0x20ff
                    oc_ = 1
                  end
                end
              end
              if oc_ == 0
                if c >= 0xfe00
                  if c <= 0xfe0f
                    oc_ = 1
                  end
                end
              end
              if oc_ == 0
                if c >= 0xfe20
                  if c <= 0xfe2f
                    oc_ = 1
                  end
                end
              end
              if oc_ != 0
                ret 1
              end
            end
          end
        end
      end
    else
      if k < 83
        if k == 78
          oc_ = 0
          if c >= 48
            if c <= 57
              oc_ = 1
            end
          end
          if oc_ == 0
            if c == 178
              oc_ = 1
            end
          end
          if oc_ == 0
            if c == 179
              oc_ = 1
            end
          end
          if oc_ == 0
            if c == 185
              oc_ = 1
            end
          end
          if oc_ == 0
            if c >= 188
              if c <= 190
                oc_ = 1
              end
            end
          end
          if oc_ == 0
            if c >= 0x660
              if c <= 0x669
                oc_ = 1
              end
            end
          end
          if oc_ == 0
            if c >= 0x6f0
              if c <= 0x6f9
                oc_ = 1
              end
            end
          end
          if oc_ == 0
            if c >= 0x966
              if c <= 0x96f
                oc_ = 1
              end
            end
          end
          if oc_ != 0
            ret 1
          end
          oc_ = 0
          if c >= 0x2070
            if c <= 0x2089
              oc_ = 1
            end
          end
          if oc_ == 0
            if c >= 0x2150
              if c <= 0x218b
                oc_ = 1
              end
            end
          end
          if oc_ == 0
            if c >= 0x2460
              if c <= 0x249b
                oc_ = 1
              end
            end
          end
          if oc_ == 0
            if c >= 0xff10
              if c <= 0xff19
                oc_ = 1
              end
            end
          end
          if oc_ != 0
            ret 1
          end
        else
          if k == 80
            oc_ = 0
            if c >= 33
              if c <= 47
                if c != 36
                  if c != 43
                    oc_ = 1
                  end
                end
              end
            end
            if oc_ == 0
              if c == 58
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 59
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 63
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 64
                oc_ = 1
              end
            end
            if oc_ == 0
              if c >= 91
                if c <= 93
                  oc_ = 1
                end
              end
            end
            if oc_ == 0
              if c == 95
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 123
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 125
                oc_ = 1
              end
            end
            if oc_ != 0
              ret 1
            end
            oc_ = 0
            if c == 161
              oc_ = 1
            end
            if oc_ == 0
              if c == 167
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 171
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 182
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 183
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 187
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 191
                oc_ = 1
              end
            end
            if oc_ == 0
              if c >= 0x2010
                if c <= 0x2027
                  oc_ = 1
                end
              end
            end
            if oc_ == 0
              if c >= 0x2030
                if c <= 0x205e
                  if c != 0x2044
                    if c != 0x2052
                      oc_ = 1
                    end
                  end
                end
              end
            end
            if oc_ != 0
              ret 1
            end
            oc_ = 0
            if c >= 0x3001
              if c <= 0x3003
                oc_ = 1
              end
            end
            if oc_ == 0
              if c >= 0x3008
                if c <= 0x3011
                  oc_ = 1
                end
              end
            end
            if oc_ == 0
              if c >= 0xff01
                if c <= 0xff0f
                  oc_ = 1
                end
              end
            end
            if oc_ == 0
              if c == 0xff1a
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 0xff1b
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 0xff1f
                oc_ = 1
              end
            end
            if oc_ != 0
              ret 1
            end
          end
        end
      else
        if k < 85
          if k == 83
            oc_ = 0
            if c == 36
              oc_ = 1
            end
            if oc_ == 0
              if c == 43
                oc_ = 1
              end
            end
            if oc_ == 0
              if c >= 60
                if c <= 62
                  oc_ = 1
                end
              end
            end
            if oc_ == 0
              if c == 94
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 96
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 124
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 126
                oc_ = 1
              end
            end
            if oc_ == 0
              if c >= 162
                if c <= 169
                  if c != 167
                    oc_ = 1
                  end
                end
              end
            end
            if oc_ == 0
              if c == 172
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 174
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 175
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 176
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 177
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 180
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 184
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 215
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 247
                oc_ = 1
              end
            end
            if oc_ != 0
              ret 1
            end
            oc_ = 0
            if c >= 0x20a0
              if c <= 0x20c0
                oc_ = 1
              end
            end
            if oc_ == 0
              if c >= 0x2100
                if c <= 0x214f
                  if js_letter(c) == 0
                    oc_ = 1
                  end
                end
              end
            end
            if oc_ == 0
              if c >= 0x2190
                if c <= 0x23ff
                  oc_ = 1
                end
              end
            end
            if oc_ == 0
              if c >= 0x2500
                if c <= 0x2767
                  oc_ = 1
                end
              end
            end
            if oc_ == 0
              if c >= 0x2794
                if c <= 0x27bf
                  oc_ = 1
                end
              end
            end
            if oc_ == 0
              if c >= 0x1f000
                if c <= 0x1faff
                  oc_ = 1
                end
              end
            end
            if oc_ != 0
              ret 1
            end
          end
        else
          if k == 85
            if js_lowc(c) != c
              ret 1
            end
          else
            if k == 90
              oc_ = 0
              if c == 32
                oc_ = 1
              end
              if oc_ == 0
                if c == 160
                  oc_ = 1
                end
              end
              if oc_ == 0
                if c == 0x1680
                  oc_ = 1
                end
              end
              if oc_ == 0
                if c >= 0x2000
                  if c <= 0x200a
                    oc_ = 1
                  end
                end
              end
              if oc_ == 0
                if c == 0x2028
                  oc_ = 1
                end
              end
              if oc_ == 0
                if c == 0x2029
                  oc_ = 1
                end
              end
              if oc_ == 0
                if c == 0x202f
                  oc_ = 1
                end
              end
              if oc_ == 0
                if c == 0x205f
                  oc_ = 1
                end
              end
              if oc_ == 0
                if c == 0x3000
                  oc_ = 1
                end
              end
              if oc_ != 0
                ret 1
              end
            end
          end
        end
      end
    end
  else
    if k < 104
      if k < 99
        if k == 97
          oc_ = 0
          if c >= 65
            if c <= 90
              oc_ = 1
            end
          end
          if oc_ == 0
            if c >= 97
              if c <= 122
                oc_ = 1
              end
            end
          end
          if oc_ == 0
            if c == 170
              oc_ = 1
            end
          end
          if oc_ == 0
            if c == 186
              oc_ = 1
            end
          end
          if oc_ == 0
            if c >= 192
              if c <= 0x24f
                if c != 215
                  if c != 247
                    oc_ = 1
                  end
                end
              end
            end
          end
          if oc_ == 0
            if c >= 0x1e00
              if c <= 0x1eff
                oc_ = 1
              end
            end
          end
          if oc_ != 0
            ret 1
          end
        else
          if k == 98
            if c >= 0x591
              if c <= 0x5f4
                ret 1
              end
            end
          end
        end
      else
        if k < 100
          if k == 99
            if c >= 0x400
              if c <= 0x52f
                ret 1
              end
            end
          end
        else
          if k == 100
            oc_ = 0
            if c >= 48
              if c <= 57
                oc_ = 1
              end
            end
            if oc_ == 0
              if c >= 0x660
                if c <= 0x669
                  oc_ = 1
                end
              end
            end
            if oc_ == 0
              if c >= 0x6f0
                if c <= 0x6f9
                  oc_ = 1
                end
              end
            end
            if oc_ == 0
              if c >= 0x966
                if c <= 0x96f
                  oc_ = 1
                end
              end
            end
            if oc_ == 0
              if c >= 0xff10
                if c <= 0xff19
                  oc_ = 1
                end
              end
            end
            if oc_ != 0
              ret 1
            end
          else
            if k == 103
              oc_ = 0
              if c >= 0x370
                if c <= 0x3ff
                  oc_ = 1
                end
              end
              if oc_ == 0
                if c >= 0x1f00
                  if c <= 0x1fff
                    oc_ = 1
                  end
                end
              end
              if oc_ != 0
                ret 1
              end
            end
          end
        end
      end
    else
      if k < 108
        if k < 105
          if k == 104
            oc_ = 0
            if c >= 0x4e00
              if c <= 0x9fff
                oc_ = 1
              end
            end
            if oc_ == 0
              if c >= 0x3400
                if c <= 0x4dbf
                  oc_ = 1
                end
              end
            end
            if oc_ == 0
              if c >= 0x20000
                if c <= 0x323af
                  oc_ = 1
                end
              end
            end
            if oc_ == 0
              if c >= 0xf900
                if c <= 0xfaff
                  oc_ = 1
                end
              end
            end
            if oc_ == 0
              if c == 0x3005
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 0x3007
                oc_ = 1
              end
            end
            if oc_ != 0
              ret 1
            end
          end
        else
          if k == 105
            if c >= 0x3041
              if c <= 0x309f
                ret 1
              end
            end
          else
            if k == 107
              oc_ = 0
              if c >= 0x30a0
                if c <= 0x30ff
                  oc_ = 1
                end
              end
              if oc_ == 0
                if c >= 0x31f0
                  if c <= 0x31ff
                    oc_ = 1
                  end
                end
              end
              if oc_ == 0
                if c >= 0xff66
                  if c <= 0xff9d
                    oc_ = 1
                  end
                end
              end
              if oc_ != 0
                ret 1
              end
            end
          end
        end
      else
        if k < 110
          if k == 108
            oc_ = 0
            if js_upc(c) != c
              oc_ = 1
            end
            if oc_ == 0
              if c == 223
                oc_ = 1
              end
            end
            if oc_ != 0
              ret 1
            end
          end
        else
          if k == 110
            oc_ = 0
            if c >= 0xac00
              if c <= 0xd7a3
                oc_ = 1
              end
            end
            if oc_ == 0
              if c >= 0x1100
                if c <= 0x11ff
                  oc_ = 1
                end
              end
            end
            if oc_ == 0
              if c >= 0x3130
                if c <= 0x318f
                  oc_ = 1
                end
              end
            end
            if oc_ != 0
              ret 1
            end
          else
            if k == 114
              oc_ = 0
              if c >= 0x600
                if c <= 0x6ff
                  oc_ = 1
                end
              end
              if oc_ == 0
                if c >= 0x750
                  if c <= 0x77f
                    oc_ = 1
                  end
                end
              end
              if oc_ == 0
                if c >= 0xfb50
                  if c <= 0xfdff
                    oc_ = 1
                  end
                end
              end
              if oc_ == 0
                if c >= 0xfe70
                  if c <= 0xfeff
                    oc_ = 1
                  end
                end
              end
              if oc_ != 0
                ret 1
              end
            end
          end
        end
      end
    end
  end
  ret 0
endfn

; a sign behind a backslash that is no set; the backslash is read already
fn rx_esc -> i64
  x = static JRX
  k = rx_full()
  if k < 99
    if k < 52
      if k < 50
        if k == 48
          c = rx_c(0)
          if c >= 48
            if c <= 55
              if (x.u64[RX_F] & RF_U) == 0
                ret rx_oct(0)
              end
            end
          end
          ret 0
        else
          if k == 49
            ret rx_oct(k - 48)
          end
        end
      else
        if k == 50
          ret rx_oct(k - 48)
        else
          if k == 51
            ret rx_oct(k - 48)
          end
        end
      end
    else
      if k < 54
        if k == 52
          ret rx_oct(k - 48)
        else
          if k == 53
            ret rx_oct(k - 48)
          end
        end
      else
        if k == 54
          ret rx_oct(k - 48)
        else
          if k == 55
            ret rx_oct(k - 48)
          end
        end
      end
    end
  else
    if k < 116
      if k < 110
        if k == 99
          c = rx_c(0) | 32
          if c >= 97
            if c <= 122
              rx_go(1)
              ret c - 96
            end
          end
          rx_go(-1)
          ret 92
        else
          if k == 102
            ret 12
          end
        end
      else
        if k == 110
          ret 10
        else
          if k == 114
            ret 13
          end
        end
      end
    else
      if k < 118
        if k == 116
          ret 9
        else
          if k == 117
            if rx_c(0) == 123
              if (x.u64[RX_F] & (RF_U | RF_V)) != 0
                rx_go(1)
                v = 0
                while jc_hex(rx_c(0)) >= 0
                  v = (v * 16 + jc_hex(rx_c(0))) & 0xffffff
                  rx_go(1)
                end
                oc_ = 0
                if rx_c(0) != 125
                  oc_ = 1
                end
                if oc_ == 0
                  if v > 0x10ffff
                    oc_ = 1
                  end
                end
                if oc_ != 0
                  x.u64[RX_ERR] = 1
                end
                rx_go(1)
                ret v
              end
            end
            v = rx_hex(4, k)
            if (v & 0xfc00) == 0xd800
              if (x.u64[RX_F] & (RF_U | RF_V)) != 0
                if rx_c(0) == 92
                  if rx_c(1) == 117
                    rx_go(2)
                    w = rx_hex(4, 0)
                    if (w & 0xfc00) == 0xdc00
                      ret 0x10000 + ((v & 1023) << 10) + (w & 1023)
                    end
                    rx_go(-6)
                  end
                end
              end
            end
            ret v
          end
        end
      else
        if k == 118
          ret 11
        else
          if k == 120
            ret rx_hex(2, k)
          end
        end
      end
    end
  end
  ret k
endfn

fn rx_oct v:i64 -> i64
  loop
    c = rx_c(0) - 48
    oc_ = 0
    if c u> 7
      oc_ = 1
    end
    if oc_ == 0
      if v * 8 + c > 255
        oc_ = 1
      end
    end
    if oc_ != 0
      ret v
    end
    v = v * 8 + c
    rx_go(1)
  end
  ret 0
endfn

fn rx_hex n:i64 k:i64 -> i64
  v = 0
  for i 0 n
    d = jc_hex(rx_c(i))
    if d < 0
      ret k
    end
    v = v * 16 + d
  end
  rx_go(n)
  ret v
endfn

fn rx_class
  x = static JRX
  c = static JRC
  s = x.u64[RX_PC]
  rx_e(RO_CLASS | rx_opflags())
  neg = 0
  if rx_c(0) == 94
    neg = 1
    rx_go(1)
  end
  rx_e(neg)
  rx_e(0)
  loop
    if x.u64[RX_ERR] != 0
      ret
    end
    k = rx_c(0)
    if k == -1
      x.u64[RX_ERR] = 1
      ret
    end
    if k == 93
      rx_go(1)
      break
    end
    a = rx_classpart()
    if a == -1
      cont
    end
    b = a
    if rx_c(0) == 45
      if rx_c(1) != 93
        if rx_c(1) != -1
          rx_go(1)
          b = rx_classpart()
          if b == -1
            rx_r(45, 45)
            b = a
          end
        end
      end
    end
    if b < a
      x.u64[RX_ERR] = 1
      ret
    end
    rx_r(a, b)
  end
  rx_setend(s)
endfn

; a sign of a class, or -1 when it was a set (which is written already)
fn rx_classpart -> i64
  k = rx_c(0)
  if k != 92
    ret rx_full()
  end
  rx_go(1)
  k = rx_c(0)
  if k == 98
    rx_go(1)
    ret 8
  end
  if k == 45
    rx_go(1)
    ret 45
  end
  if rx_set(k) != 0
    rx_go(1)
    oc_ = 0
    if k == 112
      oc_ = 1
    end
    if oc_ == 0
      if k == 80
        oc_ = 1
      end
    end
    if oc_ != 0
      rx_prop(k)
    end
    ret -1
  end
  ret rx_esc()
endfn

; ---------------------------------------------------------------- running
; the program at pc is one sign: where the text goes on after it from i, or -1
fn rx_one pc:i64 i:i64 -> i64
  c = 0
  e = 0
  h = static JH
  x = static JRX
  q = x.u64[RX_CODE] + pc
  w = h.u32[q]
  s = x.u64[RX_S]
  if w & ROF_BACK != 0
    if i <= 0
      ret -1
    end
    i -= 1
    c = js_ch(s, i)
    e = i
    if (w & ROF_U) != 0
      if (c & 0xfc00) == 0xdc00
        if i > 0
          d = js_ch(s, i - 1)
          if (d & 0xfc00) == 0xd800
            e = i - 1
            c = 0x10000 + ((d & 1023) << 10) + (c & 1023)
          end
        end
      end
    end
  else
    n = x.u64[RX_SN]
    if i >= n
      ret -1
    end
    c = js_ch(s, i)
    e = i + 1
    if (w & ROF_U) != 0
      if (c & 0xfc00) == 0xd800
        if e < n
          d = js_ch(s, e)
          if (d & 0xfc00) == 0xdc00
            e = i + 2
            c = 0x10000 + ((c & 1023) << 10) + (d & 1023)
          end
        end
      end
    end
  end
  op = w & 255
  if op == RO_CHAR
    k = h.u32[q + 1]
    if c == k
      ret e
    end
    if w & ROF_I != 0
      if js_fold(c) == k
        ret e
      end
    end
    ret -1
  end
  if op == RO_ALL
    ret e
  end
  if op == RO_ANY
    oc_ = 0
    if c == 10
      oc_ = 1
    end
    if oc_ == 0
      if c == 13
        oc_ = 1
      end
    end
    if oc_ == 0
      if c == 0x2028
        oc_ = 1
      end
    end
    if oc_ == 0
      if c == 0x2029
        oc_ = 1
      end
    end
    if oc_ != 0
      ret -1
    end
    ret e
  end
  neg = h.u32[q + 1]
  r = rx_inset(q + 2, c)
  if r == 0
    if (w & ROF_I) != 0
      k = js_lowc(c)
      if k != c
        r = rx_inset(q + 2, k)
      end
      if r == 0
        k = js_upc(c)
        if k != c
          r = rx_inset(q + 2, k)
        end
      end
    end
  end
  if r != neg
    ret e
  end
  ret -1
endfn

fn rx_inset q:i64 c:i64 -> i64
  h = static JH
  n = h.u32[q]
  q += 1
  e = q + n * 2
  while q < e
    a = h.u32[q]
    if a & 0x80000000 != 0
      if rx_isprop(c, a & 255) != h.u32[q + 1]
        ret 1
      end
    else
      if c >= a
        if c <= h.u32[q + 1]
          ret 1
        end
      end
    end
    q += 2
  end
  ret 0
endfn

fn rx_word i:i64 -> i64
  oc_ = 0
  if i < 0
    oc_ = 1
  end
  if oc_ == 0
    if i >= rx(RX_SN)
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  c = js_ch(rx(RX_S), i)
  oc_ = 0
  if c >= 48
    if c <= 57
      oc_ = 1
    end
  end
  if oc_ == 0
    if c >= 65
      if c <= 90
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if c == 95
      oc_ = 1
    end
  end
  if oc_ == 0
    if c >= 97
      if c <= 122
        oc_ = 1
      end
    end
  end
  if oc_ != 0
    ret 1
  end
  ret 0
endfn

fn rx_lineend i:i64 -> i64
  c = js_ch(rx(RX_S), i)
  oc_ = 0
  if c == 10
    oc_ = 1
  end
  if oc_ == 0
    if c == 13
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 0x2028
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 0x2029
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 1
  end
  ret 0
endfn

; how long the instruction at q is that rx_one runs
fn rx_size q:i64 -> i64
  h = static JH
  op = h.u32[q] & 255
  if op == RO_CHAR
    ret 2
  end
  if op == RO_CLASS
    ret 3 + h.u32[q + 2] * 2
  end
  ret 1
endfn

; from pc at place i to the MATCH: where it ends, -1 when it does not fit. The stack above base is this call's
; an entry: a place, an address (or a register), and 0 go on there, 1 the register gets its old value, 2 one less of a greedy run down to the place in
; the upper half of the address
fn rx_run pc:i64 i:i64 -> i64
  j = 0
  h = static JH
  x = static JRX
  g = static JRG
  t = static JRS
  code = x.u64[RX_CODE]
  n = x.u64[RX_SN]
  base = x.u64[RX_TOP]
  bad = 0
  loop
    if bad != 0
      bad = 0
      k = x.u64[RX_TOP]
      if k <= base
        ret -1
      end
      k -= 1
      x.u64[RX_TOP] = k
      how = t.u64[k * 3 + 2]
      a = t.u64[k * 3 + 1]
      if how == 1
        g.u64[a] = t.u64[k * 3]
        bad = 1
        cont
      end
      i = t.u64[k * 3]
      pc = a & 0xffffffff
      if how == 2
        lo = a >> 32
        j = i - 1
        w = h.u32[code + pc]
        if w & ROF_U != 0
          if j > lo
            if (js_ch(x.u64[RX_S], j) & 0xfc00) == 0xdc00
              if (js_ch(x.u64[RX_S], j - 1) & 0xfc00) == 0xd800
                j -= 1
              end
            end
          end
        end
        pc += rx_size(code + pc)
        if j > lo
          t.u64[k * 3] = j
          x.u64[RX_TOP] = k + 1
        end
        i = j
      else
        if how == 3
          j = i + 1
          lo = a >> 32
          pc += rx_size(code + pc)
          if j < lo
            t.u64[k * 3] = j
            x.u64[RX_TOP] = k + 1
          end
          i = j
        end
      end
      s = x.u64[RX_STEPS] + 1
      x.u64[RX_STEPS] = s
      if s > 20000000
        jgs(JG_DEAD, 2)
        ret -1
      end
      if x.u64[RX_TOP] >= JRS_N
        jgs(JG_DEAD, 2)
        ret -1
      end
    end
    w = h.u32[code + pc]
    op = w & 255
    if op <= RO_CLASS
      i = rx_one(pc, i)
      if i < 0
        bad = 1
      else
        pc += rx_size(code + pc)
      end
      cont
    end
    a = h.u32[code + pc + 1]
    if op < RO_BREF
      if op < RO_SAVE
        if op < RO_WB
          if op == RO_BOL
            pc += 1
            if i != 0
              bad = 1
            end
          else
            if op == RO_EOL
              pc += 1
              if i != n
                bad = 1
              end
            else
              ret -1
            end
          end
        else
          if op == RO_WB
            pc += 1
            if rx_word(i - 1) == rx_word(i)
              bad = 1
            end
          else
            if op == RO_NWB
              pc += 1
              if rx_word(i - 1) != rx_word(i)
                bad = 1
              end
            else
              ret -1
            end
          end
        end
      else
        if op < RO_SPLITL
          if op == RO_SAVE
            rx_push(g.u64[a], a, 1)
            g.u64[a] = i
            pc += 2
          else
            if op == RO_SPLIT
              rx_push(i, pc + a, 0)
              pc += 2
            else
              ret -1
            end
          end
        else
          if op == RO_SPLITL
            rx_push(i, pc + 2, 0)
            pc += a
          else
            if op == RO_JMP
              pc += sar(a << 32, 32)
            else
              ret -1
            end
          end
        end
      end
    else
      if op < RO_MARK
        if op < RO_MATCH
          if op == RO_BREF
            s = g.u64[a * 2]
            e = g.u64[a * 2 + 1]
            pc += 2
            if s >= 0
              if e >= s
                m = e - s
                if w & ROF_BACK != 0
                  i -= m
                end
                oc_ = 0
                if i < 0
                  oc_ = 1
                end
                if oc_ == 0
                  if i + m > n
                    oc_ = 1
                  end
                end
                if oc_ != 0
                  bad = 1
                  cont
                end
                p = x.u64[RX_S]
                for j 0 m
                  c = js_ch(p, s + j)
                  d = js_ch(p, i + j)
                  if c != d
                    oc_ = 0
                    if (w & ROF_I) == 0
                      oc_ = 1
                    end
                    if oc_ == 0
                      if js_fold(c) != js_fold(d)
                        oc_ = 1
                      end
                    end
                    if oc_ != 0
                      bad = 1
                      break
                    end
                  end
                end
                if (w & ROF_BACK) == 0
                  i += m
                end
              end
            end
          else
            if op == RO_LOOK
              e = h.u32[code + pc + 2]
              k = x.u64[RX_TOP]
              s = rx_run(pc + 3, i)
              pc += 3 + e
              m = x.u64[RX_TOP]
              oc_ = 0
              if (a & 1) != 0
                oc_ = 1
              end
              if oc_ == 0
                if s < 0
                  oc_ = 1
                end
              end
              if oc_ != 0
                ; nothing of it stays
                while m > k
                  m -= 1
                  if t.u64[m * 3 + 2] == 1
                    g.u64[t.u64[m * 3 + 1]] = t.u64[m * 3]
                  end
                end
                x.u64[RX_TOP] = k
                oc_ = 0
                if (a & 1) == 0
                  oc_ = 1
                end
                if oc_ == 0
                  if s >= 0
                    oc_ = 1
                  end
                end
                if oc_ != 0
                  bad = 1
                end
              else
                ; what it found stays, what it could still try does not
                e = k
                for j k m
                  if t.u64[j * 3 + 2] == 1
                    t.u64[e * 3] = t.u64[j * 3]
                    t.u64[e * 3 + 1] = t.u64[j * 3 + 1]
                    t.u64[e * 3 + 2] = 1
                    e += 1
                  end
                end
                x.u64[RX_TOP] = e
              end
            else
              ret -1
            end
          end
        else
          if op == RO_MATCH
            ret i
          else
            if op == RO_CLEAR
              e = h.u32[code + pc + 2]
              a1_ = a * 2
              a2_ = e * 2
              for j a1_ a2_
                if g.u64[j] != -1
                  rx_push(g.u64[j], j, 1)
                  g.u64[j] = -1
                end
              end
              pc += 3
            else
              ret -1
            end
          end
        end
      else
        if op < RO_GREEDY
          if op == RO_MARK
            a += JRG_MARKS
            rx_push(g.u64[a], a, 1)
            g.u64[a] = i
            pc += 2
          else
            if op == RO_CHECK
              if g.u64[a + JRG_MARKS] == i
                bad = 1
              end
              pc += 2
            else
              ret -1
            end
          end
        else
          if op < RO_BOLM
            if op == RO_GREEDY
              e = h.u32[code + pc + 2]
              pc += 3
              k = 0
              s = i
              lo = i
              if a != 0
                lo = -1
              end
              while k < e
                j = rx_one(pc, i)
                if j < 0
                  break
                end
                i = j
                k += 1
                if k == a
                  lo = i
                end
              end
              x.u64[RX_STEPS] = x.u64[RX_STEPS] + (k >> 3)
              if k < a
                bad = 1
                cont
              end
              w = h.u32[code + pc]
              if i > lo
                rx_push(i, pc | (lo << 32), 2)
              else
                if i < lo
                  rx_push(i, pc | (lo << 32), 3)
                end
              end
              pc += rx_size(code + pc)
            else
              ret -1
            end
          else
            if op == RO_BOLM
              pc += 1
              if i != 0
                if rx_lineend(i - 1) == 0
                  bad = 1
                end
              end
            else
              if op == RO_EOLM
                pc += 1
                if i != n
                  if rx_lineend(i) == 0
                    bad = 1
                  end
                end
              else
                ret -1
              end
            end
          end
        end
      end
    end
  end
  ret 0
endfn
const JRG_MARKS 1024

fn rx_push a:i64 b:i64 c:i64
  x = static JRX
  t = static JRS
  k = x.u64[RX_TOP]
  if k >= JRS_N
    jgs(JG_DEAD, 2)
    ret
  end
  t.u64[k * 3] = a
  t.u64[k * 3 + 1] = b
  t.u64[k * 3 + 2] = c
  x.u64[RX_TOP] = k + 1
endfn

; the pattern o on string s from place i on: 1 when found (JRG has the places: pairs, the whole first)
fn rx_find o:i64 s:i64 i:i64 -> i64
  h = static JH
  x = static JRX
  g = static JRG
  q = jp(h.u64[jp(o) + JO_B])
  x.u64[RX_S] = js_flat(s)
  n = js_len(s)
  x.u64[RX_SN] = n
  code = (h.u64[q + 1] & 0xffffffff) * 2 + 2
  x.u64[RX_CODE] = code
  x.u64[RX_STEPS] = 0
  f = jival(h.u64[q + 2])
  m = jival(h.u64[q + 3]) * 2 + 2
  ; a pattern that begins with a plain sign: look for that first
  c = -1
  if (h.u32[code] & ~ROF_BACK & ~ROF_U) == RO_CHAR
    if (f & RF_Y) == 0
      c = h.u32[code + 1]
    end
  end
  if c > 0xffff
    c = -1
  end
  first = 0
  if h.u32[code] & 255 == RO_BOL
    first = 1
  end
  while i <= n
    if c >= 0
      while i < n
        if js_ch(x.u64[RX_S], i) == c
          break
        end
        i += 1
      end
      if i >= n
        ret 0
      end
    end
    for j 0 m
      g.u64[j] = -1
    end
    x.u64[RX_TOP] = 0
    e = rx_run(0, i)
    if e >= 0
      g.u64[0] = i
      g.u64[1] = e
      ret 1
    end
    if jgl(JG_DEAD) != 0
      ret 0
    end
    oc_ = 0
    if (f & RF_Y) != 0
      oc_ = 1
    end
    if oc_ == 0
      if first != 0
        oc_ = 1
      end
    end
    if oc_ != 0
      ret 0
    end
    i += 1
    if (f & (RF_U | RF_V)) != 0
      if i < n
        if (js_ch(x.u64[RX_S], i) & 0xfc00) == 0xdc00
          if (js_ch(x.u64[RX_S], i - 1) & 0xfc00) == 0xd800
            i += 1
          end
        end
      end
    end
  end
  ret 0
endfn

; ---------------------------------------------------------------- the objects
; a pattern from its text and its flags. proto: whose child it is
fn jr_new s:i64 fl:i64 proto:i64 -> i64
  x = static JRX
  h = static JH
  c = static JRC
  o = jo_new(JC_REGEXP, proto)
  h.u64[jp(o) + JO_A] = s
  h.u64[jp(o) + JO_LEN] = JV_INT0
  key = js_cat(js_cat(fl, ja(JA_slash)), s)
  l = jgl(JR_RECACHE)
  oc_ = 0
  if jv_cls(l) != JC_MAP
    oc_ = 1
  end
  if oc_ == 0
    if js_msize(jp(l)) > 400
      oc_ = 1
    end
  end
  if oc_ != 0
    l = jo_new(JC_MAP, JV_NULL)
    jgs(JR_RECACHE, l)
  end
  i = js_mfind(jp(l), key)
  if i >= 0
    h.u64[jp(o) + JO_B] = h.u64[jp(h.u64[jp(l) + JO_A]) + 2 + i * 2]
    ret o
  end
  f = 0
  p = js_flat(fl)
  n = js_len(fl)
  bad = 0
  for i 0 n
    b = 0
    k = js_ch(p, i)
    if k < 115
      if k < 105
        if k == 100
          b = RF_D
        else
          if k == 103
            b = RF_G
          end
        end
      else
        if k == 105
          b = RF_I
        else
          if k == 109
            b = RF_M
          end
        end
      end
    else
      if k < 118
        if k == 115
          b = RF_S
        else
          if k == 117
            b = RF_U
          end
        end
      else
        if k == 118
          b = RF_V
        else
          if k == 121
            b = RF_Y
          end
        end
      end
    end
    oc_ = 0
    if b == 0
      oc_ = 1
    end
    if oc_ == 0
      if (f & b) != 0
        oc_ = 1
      end
    end
    if oc_ != 0
      bad = 1
    end
    f = f | b
  end
  for i 0 32
    x.u64[i] = 0
  end
  x.u64[RX_P] = js_flat(s)
  x.u64[RX_N] = js_len(s)
  x.u64[RX_F] = f
  x.u64[RX_NAMES] = JV_UNDEF
  rx_count()
  rx_alt()
  oc_ = 0
  if rx_c(0) != -1
    oc_ = 1
  end
  if oc_ == 0
    if x.u64[RX_ALL] > 480
      oc_ = 1
    end
  end
  if oc_ == 0
    if x.u64[RX_M] > 1000
      oc_ = 1
    end
  end
  if oc_ != 0
    bad = 1
  end
  rx_e(RO_MATCH)
  oc_ = 0
  if bad != 0
    oc_ = 1
  end
  if oc_ == 0
    if x.u64[RX_ERR] != 0
      oc_ = 1
    end
  end
  if oc_ != 0
    m = js_cat(js_cat(js_cat(ja(JA_msg_regex), ja(JA_slash)), s), ja(JA_slash))
    ret js_throw(jx_error(jgl(JR_SYNERR), m))
  end
  n = x.u64[RX_PC]
  q = jh_new(1 + (n + 1) / 2, JK_RAW)
  for i 0 n
    h.u32[q * 2 + 2 + i] = c.u32[i]
  end
  r = jv_vals(4, JV_UNDEF)
  h.u64[r + 1] = jref(q)
  h.u64[r + 2] = jint(f)
  h.u64[r + 3] = jint(x.u64[RX_ALL])
  h.u64[r + 4] = x.u64[RX_NAMES]
  h.u64[jp(o) + JO_B] = jref(r)
  js_mput(jp(l), key, jref(r))
  ret o
endfn
const JR_RECACHE 64

fn jr_flags o:i64 -> i64
  ret jival(jh(jp(jh(jp(o) + JO_B)) + 2))
endfn

fn jl_RegExp t:i64 a:i64 n:i64 -> i64
  s = jarg(a, n, 0)
  f = jarg(a, n, 1)
  if jv_cls(s) == JC_REGEXP
    if f == JV_UNDEF
      if jgl(JG_NEWT) == JV_UNDEF
        ret s
      end
      f = jl_rget(1, s, 0, 0)
    end
    s = jh(jp(s) + JO_A)
  end
  if s == JV_UNDEF
    s = jgl(JR_EMPTY)
  end
  if f == JV_UNDEF
    f = jgl(JR_EMPTY)
  end
  proto = js_newproto(JR_REGEXP)
  s = js_str(s)
  if s == JV_EXC
    ret s
  end
  js_push(s)
  f = js_str(f)
  if f == JV_EXC
    ret f
  end
  ret jr_new(s, f, proto)
endfn

; how 0 source, 1 flags, 2 on: one flag
fn jl_rget how:i64 t:i64 a:i64 n:i64 -> i64
  if jv_cls(t) != JC_REGEXP
    if t == jgl(JR_REGEXP)
      ret JV_UNDEF
    end
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  if how == 0
    s = jh(jp(t) + JO_A)
    if js_len(s) == 0
      ret ja(JA_reempty)
    end
    ret jr_source(s)
  end
  f = jr_flags(t)
  if how == 1
    s = jgl(JR_EMPTY)
    if f & RF_D != 0
      s = js_cat(s, js_one(100))
    end
    if f & RF_G != 0
      s = js_cat(s, js_one(103))
    end
    if f & RF_I != 0
      s = js_cat(s, js_one(105))
    end
    if f & RF_M != 0
      s = js_cat(s, js_one(109))
    end
    if f & RF_S != 0
      s = js_cat(s, js_one(115))
    end
    if f & RF_U != 0
      s = js_cat(s, js_one(117))
    end
    if f & RF_V != 0
      s = js_cat(s, js_one(118))
    end
    if f & RF_Y != 0
      s = js_cat(s, js_one(121))
    end
    ret s
  end
  ret jbool((f >> (how - 2)) & 1)
endfn

; a dividing line inside a pattern is written with a backslash
fn jr_source s:i64 -> i64
  p = js_flat(s)
  n = js_len(s)
  r = jgl(JR_EMPTY)
  a = 0
  set = 0
  i = 0
  while i < n
    c = js_ch(p, i)
    if c == 92
      i += 2
      cont
    end
    if c == 91
      set = 1
    end
    if c == 93
      set = 0
    end
    oc_ = 0
    if c == 10
      oc_ = 1
    end
    if oc_ == 0
      if c == 47
        if set == 0
          oc_ = 1
        end
      end
    end
    if oc_ != 0
      r = js_cat(js_cat(r, js_sub(s, a, i)), js_one(92))
      a = i
      if c == 10
        r = js_cat(r, js_one(110))
        a = i + 1
      end
    end
    i += 1
  end
  if a == 0
    ret s
  end
  ret js_cat(r, js_sub(s, a, n))
endfn

fn jl_rstr t:i64 a:i64 n:i64 -> i64
  if jv_cls(t) != JC_REGEXP
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  s = js_cat(js_cat(ja(JA_slash), jl_rget(0, t, 0, 0)), ja(JA_slash))
  ret js_cat(s, jl_rget(1, t, 0, 0))
endfn

; what was found, as exec gives it
fn jr_result o:i64 s:i64 -> i64
  i = 0
  h = static JH
  g = static JRG
  q = jp(h.u64[jp(o) + JO_B])
  m = jival(h.u64[q + 3]) + 1
  r = ja_new(m)
  for i 0 m
    v = JV_UNDEF
    if g.u64[i * 2] >= 0
      if g.u64[i * 2 + 1] >= 0
        v = js_sub(s, g.u64[i * 2], g.u64[i * 2 + 1])
      end
    end
    ja_push(r, v)
  end
  jo_add(r, ja(JA_index), jint(g.u64[0]), JP_ALL)
  jo_add(r, ja(JA_input), s, JP_ALL)
  v = JV_UNDEF
  l = h.u64[q + 4]
  if l != JV_UNDEF
    v = jo_new(JC_OBJECT, JV_NULL)
    n = ja_len(l)
    i = 0
    while i < n
      e = jl_get(r, jival(jl_get(l, i + 1)))
      oc_ = 0
      if e != JV_UNDEF
        oc_ = 1
      end
      if oc_ == 0
        if js_own(v, jl_get(l, i)) == JV_HOLE
          oc_ = 1
        end
      end
      if oc_ != 0
        jo_def(v, jl_get(l, i), e, JP_ALL)
      end
      i += 2
    end
  end
  jo_add(r, ja(JA_groups), v, JP_ALL)
  if jr_flags(o) & RF_D != 0
    d = ja_new(m)
    for i 0 m
      v = JV_UNDEF
      if g.u64[i * 2] >= 0
        v = js_two(jint(g.u64[i * 2]), jint(g.u64[i * 2 + 1]))
      end
      ja_push(d, v)
    end
    jo_add(r, ja(JA_indices), d, JP_ALL)
  end
  ret r
endfn

; the next find from lastIndex on, which moves for g and y. 1 found, 0 not, JV_EXC
fn jr_step o:i64 s:i64 -> i64
  h = static JH
  g = static JRG
  f = jr_flags(o)
  i = 0
  if f & (RF_G | RF_Y) != 0
    v = js_num(h.u64[jp(o) + JO_LEN])
    if v == JV_EXC
      ret v
    end
    i = jmax(jn_int(v), 0)
    if i > js_len(s)
      h.u64[jp(o) + JO_LEN] = JV_INT0
      ret 0
    end
  end
  r = rx_find(o, s, i)
  if f & (RF_G | RF_Y) != 0
    if r != 0
      h.u64[jp(o) + JO_LEN] = jint(g.u64[1])
    else
      h.u64[jp(o) + JO_LEN] = JV_INT0
    end
  end
  ret r
endfn

fn jl_rexec t:i64 a:i64 n:i64 -> i64
  if jv_cls(t) != JC_REGEXP
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  s = js_str(jarg(a, n, 0))
  if s == JV_EXC
    ret s
  end
  r = jr_step(t, s)
  if r == JV_EXC
    ret r
  end
  if r == 0
    ret JV_NULL
  end
  ret jr_result(t, s)
endfn

fn jl_rtest t:i64 a:i64 n:i64 -> i64
  if jv_cls(t) != JC_REGEXP
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  s = js_str(jarg(a, n, 0))
  if s == JV_EXC
    ret s
  end
  r = jr_step(t, s)
  if r == JV_EXC
    ret r
  end
  ret jbool(r)
endfn

; matchAll, one by one: JO_A the pattern, JO_ELEMS the text
fn jr_iterstep o:i64 -> i64
  h = static JH
  g = static JRG
  p = jp(o)
  r = h.u64[p + JO_A]
  s = h.u64[p + JO_ELEMS]
  x = jr_step(r, s)
  if x == JV_EXC
    ret x
  end
  if x == 0
    h.u64[p + JO_A] = JV_UNDEF
    ret JV_HOLE
  end
  if g.u64[0] == g.u64[1]
    h.u64[jp(r) + JO_LEN] = jint(g.u64[1] + 1)
  end
  ret jr_result(r, s)
endfn

; a pattern from any value
fn jr_from v:i64 fl:i64 -> i64
  s = 0
  if jv_cls(v) == JC_REGEXP
    ret v
  end
  if v == JV_UNDEF
    s = jgl(JR_EMPTY)
  else
    s = js_str(v)
  end
  if s == JV_EXC
    ret s
  end
  ret jr_new(s, fl, jgl(JR_REGEXP))
endfn

; how 0 match, 1 matchAll, 2 search
fn jl_strmatch how:i64 t:i64 a:i64 n:i64 -> i64
  g = static JRG
  s = js_this(t)
  if s == JV_EXC
    ret s
  end
  js_push(s)
  fl = jgl(JR_EMPTY)
  if how == 1
    fl = js_one(103)
  end
  r = jr_from(jarg(a, n, 0), fl)
  if r == JV_EXC
    ret r
  end
  js_push(r)
  f = jr_flags(r)
  if how == 1
    if (f & RF_G) == 0
      ret js_type(JA_msg_needg, JV_HOLE, 0)
    end
    ; the pattern itself stays as it is
    c = jo_new(JC_REGEXP, js_proto(r))
    jhs(jp(c) + JO_A, jh(jp(r) + JO_A))
    jhs(jp(c) + JO_B, jh(jp(r) + JO_B))
    jhs(jp(c) + JO_LEN, jh(jp(r) + JO_LEN))
    i = js_iter(9, c)
    jhs(jp(i) + JO_ELEMS, s)
    ret i
  end
  if how == 2
    if rx_find(r, s, 0) != 0
      ret jint(g.u64[0])
    end
    ret jint(-1)
  end
  if (f & RF_G) == 0
    x = jr_step(r, s)
    if x == JV_EXC
      ret x
    end
    if x != 0
      ret jr_result(r, s)
    end
    ret JV_NULL
  end
  jhs(jp(r) + JO_LEN, JV_INT0)
  l = JV_NULL
  i = 0
  while rx_find(r, s, i) != 0
    if l == JV_NULL
      l = ja_new(0)
    end
    ja_push(l, js_sub(s, g.u64[0], g.u64[1]))
    i = g.u64[1]
    if i == g.u64[0]
      i += 1
    end
  end
  ret l
endfn

; the text to put in for a find: $1, $&, $<name> and so on. m: list of what was found, at: where, w: the find itself
fn js_insert t:i64 s:i64 m:i64 at:i64 w:i64 -> i64
  p = js_flat(t)
  n = js_len(t)
  r = jgl(JR_EMPTY)
  a = 0
  i = 0
  while i < n - 1
    if js_ch(p, i) != 36
      i += 1
      cont
    end
    c = js_ch(p, i + 1)
    v = JV_HOLE
    k = 2
    if c == 36
      v = js_one(36)
    else
      if c == 38
        v = w
      else
        if c == 96
          v = js_sub(s, 0, at)
        else
          if c == 39
            v = js_sub(s, at + js_len(w), js_len(s))
          else
            oc_ = 0
            if c >= 48
              if c <= 57
                if m != JV_UNDEF
                  oc_ = 1
                end
              end
            end
            if oc_ != 0
              d = c - 48
              if i + 2 < n
                e = js_ch(p, i + 2) - 48
                if e u<= 9
                  if d * 10 + e < ja_len(m)
                    if d * 10 + e > 0
                      d = d * 10 + e
                      k = 3
                    end
                  end
                end
              end
              if d > 0
                if d < ja_len(m)
                  v = jl_get(m, d)
                end
              end
              if v == JV_UNDEF
                v = jgl(JR_EMPTY)
              end
            else
              if c == 60
                if m != JV_UNDEF
                  g = js_get(m, ja(JA_groups))
                  if (g >> 48) == JT_OBJ
                    e = i + 2
                    loop
                      if e >= n
                        break
                      end
                      if js_ch(p, e) == 62
                        break
                      end
                      e += 1
                    end
                    if e < n
                      v = js_get(g, js_key(js_sub(t, i + 2, e)))
                      if v == JV_UNDEF
                        v = jgl(JR_EMPTY)
                      end
                      k = e + 1 - i
                    end
                  end
                end
              end
            end
          end
        end
      end
    end
    if v == JV_HOLE
      i += 1
      cont
    end
    if i > a
      r = js_cat(r, js_sub(t, a, i))
    end
    r = js_cat(r, v)
    i += k
    a = i
  end
  if a == 0
    ret t
  end
  ret js_cat(r, js_sub(t, a, n))
endfn

fn jl_replace all:i64 t:i64 a:i64 n:i64 -> i64
  r = 0
  b = 0
  e = 0
  v = 0
  g = static JRG
  s = js_this(t)
  if s == JV_EXC
    ret s
  end
  js_push(s)
  pat = jarg(a, n, 0)
  f = jarg(a, n, 1)
  fn_ = js_callable(f)
  if fn_ == 0
    f = js_str(f)
  end
  if f == JV_EXC
    ret f
  end
  js_push(f)
  ; the answer so far waits here
  at = jgl(JG_SP)
  js_push(jgl(JR_EMPTY))
  re = 0
  if jv_cls(pat) == JC_REGEXP
    re = 1
    fl = jr_flags(pat)
    if all != 0
      if (fl & RF_G) == 0
        ret js_type(JA_msg_needg, JV_HOLE, 0)
      end
    end
    all = fl & RF_G
    if all != 0
      jhs(jp(pat) + JO_LEN, JV_INT0)
    end
  else
    pat = js_str(pat)
    if pat == JV_EXC
      ret pat
    end
    js_push(pat)
  end
  sn = js_len(s)
  last = 0
  i = 0
  pn = 0
  if re == 0
    pn = js_len(pat)
  end
  loop
    m = JV_UNDEF
    if re != 0
      if all != 0
        r = rx_find(pat, s, i)
      else
        r = jr_step(pat, s)
      end
      if r == JV_EXC
        ret r
      end
      if r == 0
        break
      end
      b = g.u64[0]
      e = g.u64[1]
      oc_ = 0
      if fn_ != 0
        oc_ = 1
      end
      if oc_ == 0
        if js_hasdollar(f) != 0
          oc_ = 1
        end
      end
      if oc_ != 0
        m = jr_result(pat, s)
      end
    else
      b = js_find(s, pat, i)
      if b < 0
        break
      end
      e = b + pn
    end
    w = js_sub(s, b, e)
    if fn_ != 0
      k = jgl(JG_SP)
      js_push(f)
      js_push(JV_UNDEF)
      js_push(w)
      c = 1
      if re != 0
        c = ja_len(m)
        for j 1 c
          js_push(jl_get(m, j))
        end
      end
      js_push(jint(b))
      js_push(s)
      c += 2
      if re != 0
        v = js_get(m, ja(JA_groups))
        if v != JV_UNDEF
          js_push(v)
          c += 1
        end
      end
      v = js_callat(k, c)
      if v != JV_EXC
        v = js_str(v)
      end
      if v == JV_EXC
        ret v
      end
    else
      oc_ = 0
      if m == JV_UNDEF
        if js_hasdollar(f) == 0
          oc_ = 1
        end
      end
      if oc_ != 0
        v = f
      else
        v = js_insert(f, s, m, b, w)
      end
    end
    r = js_st(at)
    if b > last
      r = js_cat(r, js_sub(s, last, b))
    end
    r = js_cat(r, v)
    jhs2(at, r)
    last = e
    i = e
    if e == b
      i += 1
    end
    oc_ = 0
    if all == 0
      oc_ = 1
    end
    if oc_ == 0
      if i > sn
        oc_ = 1
      end
    end
    if oc_ == 0
      if jgl(JG_DEAD) != 0
        oc_ = 1
      end
    end
    if oc_ != 0
      break
    end
  end
  if last == 0
    if js_len(js_st(at)) == 0
      ret js_sub(s, last, sn)
    end
  end
  ret js_cat(js_st(at), js_sub(s, last, sn))
endfn

fn js_hasdollar v:i64 -> i64
  p = js_flat(v)
  n = js_len(v)
  for i 0 n
    if js_ch(p, i) == 36
      ret 1
    end
  end
  ret 0
endfn

fn jl_split t:i64 a:i64 n:i64 -> i64
  g = static JRG
  s = js_this(t)
  if s == JV_EXC
    ret s
  end
  js_push(s)
  pat = jarg(a, n, 0)
  most = jarg_int(a, n, 1, 0xffffffff)
  if most == JX_BAD
    ret JV_EXC
  end
  r = ja_new(0)
  js_push(r)
  if most == 0
    ret r
  end
  sn = js_len(s)
  if pat == JV_UNDEF
    ja_push(r, s)
    ret r
  end
  if jv_cls(pat) != JC_REGEXP
    pat = js_str(pat)
    if pat == JV_EXC
      ret pat
    end
    pn = js_len(pat)
    if pn == 0
      p = js_flat(s)
      m = jmin(sn, most)
      for i 0 m
        ja_push(r, js_one(js_ch(p, i)))
      end
      ret r
    end
    i = 0
    loop
      b = js_find(s, pat, i)
      if b < 0
        break
      end
      ja_push(r, js_sub(s, i, b))
      if ja_len(r) >= most
        ret r
      end
      i = b + pn
    end
    ja_push(r, js_sub(s, i, sn))
    ret r
  end
  if sn == 0
    if rx_find(pat, s, 0) == 0
      ja_push(r, s)
    end
    ret r
  end
  groups = jival(jh(jp(jh(jp(pat) + JO_B)) + 3))
  last = 0
  i = 0
  while i < sn
    if rx_find(pat, s, i) == 0
      break
    end
    b = g.u64[0]
    e = g.u64[1]
    oc_ = 0
    if e == b
      if b == last
        oc_ = 1
      end
    end
    if oc_ == 0
      if e == b
        if b >= sn
          oc_ = 1
        end
      end
    end
    if oc_ != 0
      ; an empty find at the edge of a part divides nothing
      if b >= sn
        break
      end
      if b == last
        i = b + 1
      end
      if b == last
        if e == last
          if rx_find(pat, s, i) == 0
            break
          end
          b = g.u64[0]
          e = g.u64[1]
          if b >= sn
            break
          end
        end
      end
    end
    if b >= sn
      break
    end
    ja_push(r, js_sub(s, last, b))
    if ja_len(r) >= most
      ret r
    end
    a1_ = groups + 1
    for j 1 a1_
      v = JV_UNDEF
      if g.u64[j * 2] >= 0
        v = js_sub(s, g.u64[j * 2], g.u64[j * 2 + 1])
      end
      ja_push(r, v)
      if ja_len(r) >= most
        ret r
      end
    end
    last = e
    i = e
    if e == b
      i = b
    end
  end
  ja_push(r, js_sub(s, last, sn))
  ret r
endfn
