; QUACK (debugger) and GREMLIN (tester): their tools, the P-Type source checker and the fuzzer.
; All parsers here are written so that no input can make them trap: every index is tested against the length before it is used.

static AG_KLOG 8192
static AG_KS 64
static AG_LIN 8192
static AG_PS 128
static AG_SYM 1024
static AG_STOP 256
static AG_RPT 256
static AG_MAN 1536
static AG_FZB 4096
static AG_SRC 8192
static AG_STAGE 8192

; AG_KS words: 0 bytes ever written to the log ring

; ---------------------------------------------------------------- the kernel log ring
fn ag_klog_put c:i64
  k = static AG_KLOG
  s = static AG_KS
  w = ld64 s 0
  i = urem w 8192
  st8 k i c
  w = add w 1
  st64 s 0 w
endfn

; copies the ring, oldest byte first, into AG_LIN; returns the length
fn aq_linear -> i64
  k = static AG_KLOG
  s = static AG_KS
  l = static AG_LIN
  w = ld64 s 0
  n = w
  start = 0
  if gt w 8192
    n = 8192
    start = urem w 8192
  end
  for i 0 n
    j = add start i
    j = urem j 8192
    c = ld8 k j
    st8 l i c
  end
  ret n
endfn

fn aq_klog_clear
  s = static AG_KS
  st64 s 0 0
endfn

; ---------------------------------------------------------------- panic bundle parser
; AG_PS words: 0 found, 1 vec, 2 err, 3 rip, 4 cr2, 5 bundle start, 6 bundle end
fn aq_pat k:i64 -> i64
  n = call ag_msg k
  m = static AG_MSG
  p = static AG_PAT
  for i 0 n
    c = ld8 m i
    st8 p i c
  end
  ret n
endfn

; first index >= from where the pattern in AG_PAT occurs before limit, else -1
fn aq_findf txt:buf from:i64 lim:i64 pl:i64 -> i64
  pat = static AG_PAT
  n = len txt
  if gt lim n
    lim = n
  end
  i = from
  last = sub lim pl
  while le i last
    ok = 1
    for j 0 pl
      q = add i j
      x = ld8 txt q
      y = ld8 pat j
      if ne x y
        ok = 0
        break
      end
    end
    if ne ok 0
      ret i
    end
    i = add i 1
  end
  ret -1
endfn

; the last index where the pattern occurs, else -1
fn aq_findlast txt:buf pl:i64 -> i64
  n = len txt
  r = -1
  from = 0
  loop
    i = call aq_findf txt from n pl
    if lt i 0
      break
    end
    r = i
    from = add i 1
  end
  ret r
endfn

fn aq_hexval c:i64 -> i64
  if ge c 48
    if le c 57
      v = sub c 48
      ret v
    end
  end
  if ge c 97
    if le c 102
      v = sub c 87
      ret v
    end
  end
  ret -1
endfn

; up to 16 hex digits starting at p, stopping at the first other byte
fn aq_hex txt:buf p:i64 lim:i64 -> i64
  n = len txt
  if gt lim n
    lim = n
  end
  v = 0
  q = p
  cnt = 0
  while lt q lim
    c = ld8 txt q
    d = call aq_hexval c
    if lt d 0
      break
    end
    if ge cnt 16
      break
    end
    v = shl v 4
    v = or v d
    q = add q 1
    cnt = add cnt 1
  end
  ret v
endfn

; value of "key" (message k) inside [from, lim), 0 when it is missing
fn aq_key txt:buf k:i64 from:i64 lim:i64 -> i64
  pl = call aq_pat k
  at = call aq_findf txt from lim pl
  if lt at 0
    ret 0
  end
  p = add at pl
  v = call aq_hex txt p lim
  ret v
endfn

; parses the newest panic bundle in txt. Returns 1 and fills AG_PS, or 0 when there is none.
fn aq_panic_parse txt:buf -> i64
  ps = static AG_PS
  for i 0 8
    st64 ps i 0
  end
  n = len txt
  pl = call aq_pat M_K_PANIC
  at = call aq_findlast txt pl
  if lt at 0
    ret 0
  end
  pl = call aq_pat M_K_ENDP
  e = call aq_findf txt at n pl
  if lt e 0
    e = n
  end
  v = call aq_key txt M_K_VEC at e
  st64 ps 1 v
  v = call aq_key txt M_K_ERR at e
  st64 ps 2 v
  v = call aq_key txt M_K_RIP at e
  st64 ps 3 v
  v = call aq_key txt M_K_CR2 at e
  st64 ps 4 v
  st64 ps 0 1
  st64 ps 5 at
  st64 ps 6 e
  ret 1
endfn

; host: a symbol covering [lo, hi), the name packed in two words
fn aq_sym_add lo:i64 hi:i64 w0:i64 w1:i64
  s = static AG_SYM
  for i 0 32
    j = shl i 2
    x = ld64 s j
    if eq x 0
      st64 s j lo
      k = add j 1
      st64 s k hi
      k = add j 2
      st64 s k w0
      k = add j 3
      st64 s k w1
      ret
    end
  end
endfn

; 1-based index of the symbol that covers addr, 0 if none
fn aq_sym_find addr:i64 -> i64
  s = static AG_SYM
  for i 0 32
    j = shl i 2
    lo = ld64 s j
    if ne lo 0
      k = add j 1
      hi = ld64 s k
      if uge addr lo
        if ult addr hi
          r = add i 1
          ret r
        end
      end
    end
  end
  ret 0
endfn

; the line of txt that holds position at, copied to the report (at most 100 bytes)
fn aq_quote txt:buf at:i64
  n = len txt
  st = at
  while gt st 0
    q = sub st 1
    c = ld8 txt q
    if eq c 10
      break
    end
    st = q
  end
  i = st
  cnt = 0
  while lt i n
    c = ld8 txt i
    if eq c 10
      break
    end
    if ge cnt 100
      break
    end
    call ao_c c
    cnt = add cnt 1
    i = add i 1
  end
endfn

; ---------------------------------------------------------------- what stopped the last run
; AG_STOP words: 0 there is a record, 1 kind (1 a processor exception, 2 the kernel stopped itself), 2 its number, 3 error code,
; 4 where, 5 the address it touched, 6 how many callers, 7.. up to 16 return addresses. Filled by the host from the record a
; stopping kernel leaves on the drive (shell/report.p); Quack reads it when this run's log holds no stop of its own.
fn aq_stop_set kind:i64 code:i64 err:i64 rip:i64 cr2:i64
  s = static AG_STOP
  st64 s 0 1
  st64 s 1 kind
  st64 s 2 code
  st64 s 3 err
  st64 s 4 rip
  st64 s 5 cr2
  st64 s 6 0
endfn

fn aq_stop_caller x:i64
  s = static AG_STOP
  n = ld64 s 6
  if ge n 16
    ret
  end
  j = add 7 n
  st64 s j x
  n = add n 1
  st64 s 6 n
endfn

; host: a symbol, unless one that starts at lo is there already
fn aq_sym_once lo:i64 hi:i64 w0:i64 w1:i64
  s = static AG_SYM
  for i 0 32
    j = shl i 2
    x = ld64 s j
    if eq x lo
      ret
    end
  end
  call aq_sym_add lo hi w0 w1
endfn

; the name of the symbol that covers addr into the report, or the address when none does
fn aq_sym_out addr:i64
  si = call aq_sym_find addr
  if eq si 0
    call ao_hex addr 16
    ret
  end
  sy = static AG_SYM
  j = sub si 1
  j = shl j 2
  k = add j 2
  w0 = ld64 sy k
  k = add j 3
  w1 = ld64 sy k
  call ao_name w0 w1
endfn

; one byte more of the report Quack files about a stop (AG_RPT: word 0 its length, the text from byte 8)
fn aq_rpt_c c:i64
  r = static AG_RPT
  n = ld64 r 0
  if ge n 200
    ret
  end
  j = add 8 n
  st8 r j c
  n = add n 1
  st64 r 0 n
endfn

; host: the report that waits, into dst (at least 200 bytes); its length, 0 when none waits. It waits no longer after this
fn aq_rpt_take dst:buf -> i64
  r = static AG_RPT
  n = ld64 r 0
  if gt n 200
    n = 200
  end
  for i 0 n
    j = add 8 i
    c = ld8 r j
    st8 dst i c
  end
  st64 r 0 0
  ret n
endfn

; the repro tool when this run's log holds no stop: the record of the run before. Returns as aq_repro does
fn aq_repro_stop -> i64
  s = static AG_STOP
  ps = static AG_PS
  have = ld64 s 0
  if eq have 0
    call ao_msg M_R_NOPANIC
    ret -1
  end
  kind = ld64 s 1
  code = ld64 s 2
  rip = ld64 s 4
  cr2 = ld64 s 5
  ; the bisect tool reads the place from here
  st64 ps 0 1
  st64 ps 1 code
  st64 ps 3 rip
  st64 ps 4 cr2
  call ao_msg M_R_LASTRUN
  call ao_nl
  if eq kind 1
    call ao_msg M_R_PANIC
    call ao_hex code 2
    call ao_c 32
    call aq_vec_msg code
  else
    call ao_msg M_R_SELFSTOP
    call ao_dec code
  end
  call ao_msg M_R_AT
  call ao_hex rip 16
  call ao_msg M_R_IN
  si = call aq_sym_find rip
  if eq si 0
    call ao_msg M_R_UNKNOWN
  else
    call aq_sym_out rip
  end
  if eq kind 1
    if eq code 14
      call ao_msg M_R_CR2
      call ao_hex cr2 16
      if ult cr2 4096
        call ao_c 32
        call ao_msg M_R_NULL
      end
    end
  end
  call ao_nl
  n = ld64 s 6
  if gt n 0
    call ao_msg M_R_CALLED
    for i 0 n
      j = add 7 i
      x = ld64 s j
      call ao_c 32
      call aq_sym_out x
    end
    call ao_nl
  end
  call ao_msg M_R_RECIPE
  call aq_sym_out rip
  call ao_c 32
  call ao_hex code 2
  call ao_nl
  call ao_msg M_R_DIRECTION
  call aq_sym_out rip
  call ao_nl
  ; and one report in the user's files, in the format every report has (written by the host, once per record)
  done = ld64 s 31
  if eq done 0
    st64 s 31 1
    r = static AG_RPT
    st64 r 0 0
    ml = call ag_msg M_R_RPT
    m = static AG_MSG
    for i 0 ml
      c = ld8 m i
      call aq_rpt_c c
    end
    if eq si 0
      call aq_rpt_c 63
    else
      sy = static AG_SYM
      j = sub si 1
      j = shl j 2
      for wi 2 4
        k = add j wi
        w = ld64 sy k
        for i 0 8
          sh = shl i 3
          c = shr w sh
          c = and c 255
          if ne c 0
            call aq_rpt_c c
          end
        end
      end
    end
  end
  ret si
endfn

; ---------------------------------------------------------------- QUACK tools
fn aq_journal a:i64 -> i64
  l = static AG_LIN
  n = call aq_linear
  want = a
  if lt want 1
    want = 10
  end
  if gt want 40
    want = 40
  end
  if eq n 0
    call ao_msg M_R_NOLOG
    ret 0
  end
  ; walk back over `want` lines
  st = n
  seen = 0
  while gt st 0
    q = sub st 1
    c = ld8 l q
    if eq c 10
      if ne st n
        seen = add seen 1
        if ge seen want
          break
        end
      end
    end
    st = q
  end
  cnt = 0
  i = st
  while lt i n
    c = ld8 l i
    if eq c 10
      cnt = add cnt 1
    end
    call ao_c c
    i = add i 1
  end
  call ao_dec cnt
  call ao_msg M_R_LINES
  ret cnt
endfn

fn aq_vec_msg v:i64
  if eq v 14
    call ao_msg M_R_PF
    ret
  end
  if eq v 6
    call ao_msg M_R_UD
    ret
  end
  if eq v 13
    call ao_msg M_R_GP
    ret
  end
  if eq v 8
    call ao_msg M_R_DF
    ret
  end
  call ao_msg M_R_OTHER
endfn

; does the file name in fw (up to its first '.') start the symbol name sy? ("nvme.p" matches "nvme_exec")
fn aq_pref sy:i64 fw:i64 -> i64
  for i 0 8
    s = shl i 3
    x = shr fw s
    x = and x 255
    if eq x 0
      if gt i 0
        ret 1
      end
      ret 0
    end
    if eq x 46
      if gt i 0
        ret 1
      end
      ret 0
    end
    y = shr sy s
    y = and y 255
    if ne x y
      ret 0
    end
  end
  ret 1
endfn

; read the newest panic bundle, name the faulting module, write a reproduction recipe and a direction for FORGE.
; Returns the 1-based symbol index (0 when no symbol covers the address, -1 when there is no bundle).
fn aq_repro -> i64
  l = static AG_LIN
  ps = static AG_PS
  n = call aq_linear
  t = slice l 0 n
  ok = call aq_panic_parse t
  if eq ok 0
    r = call aq_repro_stop
    ret r
  end
  vec = ld64 ps 1
  rip = ld64 ps 3
  cr2 = ld64 ps 4
  s0 = ld64 ps 5
  call ao_msg M_R_PANIC
  call ao_hex vec 2
  call ao_c 32
  call aq_vec_msg vec
  call ao_msg M_R_AT
  call ao_hex rip 16
  si = call aq_sym_find rip
  call ao_msg M_R_IN
  sy = static AG_SYM
  w0 = 0
  w1 = 0
  if eq si 0
    call ao_msg M_R_UNKNOWN
  else
    j = sub si 1
    j = shl j 2
    k = add j 2
    w0 = ld64 sy k
    k = add j 3
    w1 = ld64 sy k
    call ao_name w0 w1
  end
  if eq vec 14
    call ao_msg M_R_CR2
    call ao_hex cr2 16
    if ult cr2 4096
      call ao_c 32
      call ao_msg M_R_NULL
    end
  end
  call ao_nl
  call ao_msg M_R_QUOTE
  call aq_quote t s0
  call ao_nl
  call ao_msg M_R_QUOTE
  rp = call aq_pat M_K_RIP
  at = call aq_findf t s0 n rp
  if ge at 0
    call aq_quote t at
  end
  call ao_nl
  call ao_msg M_R_RECIPE
  if gt si 0
    call ao_name w0 w1
  else
    call ao_hex rip 16
  end
  call ao_c 32
  call ao_hex vec 2
  call ao_nl
  call ao_msg M_R_DIRECTION
  if gt si 0
    call ao_name w0 w1
  else
    call ao_hex rip 16
  end
  call ao_nl
  ret si
endfn

; host: entry i (0..31) of the known-good set (which = 0) or the current set (which = 1): file name in two words and a content hash
fn aq_man_set which:i64 i:i64 w0:i64 w1:i64 h:i64
  m = static AG_MAN
  j = mul which 32
  j = add j i
  j = mul j 3
  st64 m j w0
  k = add j 1
  st64 m k w1
  k = add j 2
  st64 m k h
endfn

; files that differ between the known-good manifest and the current one. The faulting module (the symbol of the last repro) is flagged.
; Returns the number of changed files.
fn aq_bisect -> i64
  m = static AG_MAN
  cnt = 0
  ps = static AG_PS
  sy = static AG_SYM
  sw = 0
  rip = ld64 ps 3
  si = call aq_sym_find rip
  if gt si 0
    j = sub si 1
    j = shl j 2
    j = add j 2
    sw = ld64 sy j
  end
  ; files in the current set that are new or changed
  for i 0 32
    j = add 32 i
    j = mul j 3
    w0 = ld64 m j
    k = add j 1
    w1 = ld64 m k
    k = add j 2
    h1 = ld64 m k
    if ne w0 0
      h0 = 0
      found = 0
      for q 0 32
        r = mul q 3
        x0 = ld64 m r
        r1 = add r 1
        x1 = ld64 m r1
        if eq x0 w0
          if eq x1 w1
            found = 1
            r2 = add r 2
            h0 = ld64 m r2
          end
        end
      end
      diff = 0
      if eq found 0
        diff = 1
      end
      if ne h0 h1
        diff = 1
      end
      if ne diff 0
        if eq cnt 0
          call ao_msg M_R_CHANGED
        else
          call ao_c 44
          call ao_c 32
        end
        call ao_name w0 w1
        if ne sw 0
          pm = call aq_pref sw w0
          if ne pm 0
            call ao_msg M_R_SUSPECT
          end
        end
        cnt = add cnt 1
      end
    end
  end
  if eq cnt 0
    call ao_msg M_R_NOCHANGE
  end
  call ao_nl
  ret cnt
endfn

; ---------------------------------------------------------------- the P-Type source checker ("shallow check, not a compiler")
; Checks: fn/endfn and block/end balance, no fn inside a fn, hardware operations only in a function that declares !hw,
; and a ';' comment line right before every !hw function (the justification the design document asks for).
; Returns the number of problems; the first one is in AGS_EL (line) and AGS_EK (kind: 1 nested fn, 2 stray endfn, 3 stray end,
; 4 unterminated, 5 hardware op without !hw, 6 !hw without justification, 7 endfn inside an open block)

; reads the token starting at p (after skipping blanks) inside [p, le): value in AGS_TV (first 8 bytes), end in AGS_TE, returns 1 if found
fn ap_tok src:buf p:i64 le:i64 -> i64
  q = p
  while lt q le
    c = ld8 src q
    if ne c 32
      break
    end
    q = add q 1
  end
  if ge q le
    call ag_s AGS_TV 0
    call ag_s AGS_TE le
    ret 0
  end
  c = ld8 src q
  if eq c 59
    call ag_s AGS_TV 0
    call ag_s AGS_TE le
    ret 0
  end
  v = 0
  k = 0
  while lt q le
    c = ld8 src q
    if eq c 32
      break
    end
    if eq c 59
      break
    end
    if lt k 8
      s = shl k 3
      x = shl c s
      v = or v x
    end
    k = add k 1
    q = add q 1
  end
  call ag_s AGS_TV v
  call ag_s AGS_TE q
  ret 1
endfn

fn ap_hwop v:i64 -> i64
  if eq v 0x626e69
    ret 1
  end
  if eq v 0x776e69
    ret 1
  end
  if eq v 0x6c6e69
    ret 1
  end
  if eq v 0x6274756f
    ret 1
  end
  if eq v 0x7774756f
    ret 1
  end
  if eq v 0x6c74756f
    ret 1
  end
  if eq v 0x696c63
    ret 1
  end
  if eq v 0x697473
    ret 1
  end
  if eq v 0x746c68
    ret 1
  end
  if eq v 0x73796870
    ret 1
  end
  if eq v 0x72646461
    ret 1
  end
  if eq v 0x72736d6472
    ret 1
  end
  if eq v 0x72736d7277
    ret 1
  end
  if eq v 0x7174657269
    ret 1
  end
  ret 0
endfn

; does the line [ls, le) contain the token !hw ? (0x77682100... "!hw" = 0x7768 21)
fn ap_has_hw src:buf ls:i64 le:i64 -> i64
  p = ls
  loop
    r = call ap_tok src p le
    if eq r 0
      break
    end
    v = call ag_g AGS_TV
    if eq v 0x776821
      ret 1
    end
    p = call ag_g AGS_TE
  end
  ret 0
endfn

fn ap_err line:i64 kind:i64
  c = call ag_g AGS_EK
  if eq c 0
    call ag_s AGS_EL line
    call ag_s AGS_EK kind
  end
  c = call ag_g AGS_FZ
  c = add c 1
  call ag_s AGS_FZ c
endfn

fn ap_check src:buf -> i64
  n = len src
  call ag_s AGS_EL 0
  call ag_s AGS_EK 0
  call ag_s AGS_FZ 0
  depth = 0
  hwdecl = 0
  prevc = 0
  line = 0
  ls = 0
  while lt ls n
    le = ls
    while lt le n
      c = ld8 src le
      if eq c 10
        break
      end
      le = add le 1
    end
    line = add line 1
    r = call ap_tok src ls le
    if eq r 0
      ; blank or comment line
      p0 = ls
      while lt p0 le
        c = ld8 src p0
        if ne c 32
          break
        end
        p0 = add p0 1
      end
      if lt p0 le
        prevc = 1
      end
    else
      v = call ag_g AGS_TV
      e = call ag_g AGS_TE
      if eq v 0x6e66
        if ne depth 0
          call ap_err line 1
        end
        depth = 1
        hwdecl = call ap_has_hw src ls le
        if ne hwdecl 0
          if eq prevc 0
            call ap_err line 6
          end
        end
      else
        if eq v 0x6e66646e65
          if eq depth 1
            depth = 0
          else
            if eq depth 0
              call ap_err line 2
            else
              call ap_err line 7
              depth = 0
            end
          end
          hwdecl = 0
        else
          if eq v 0x646e65
            if le depth 1
              call ap_err line 3
            else
              depth = sub depth 1
            end
          else
            isb = 0
            if eq v 0x6669
              isb = 1
            end
            if eq v 0x706f6f6c
              isb = 1
            end
            if eq v 0x656c696877
              isb = 1
            end
            if eq v 0x726f66
              isb = 1
            end
            if ne isb 0
              depth = add depth 1
            end
            ; the operation: the first token, or the third one after "x = "
            op = v
            r2 = call ap_tok src e le
            if ne r2 0
              v2 = call ag_g AGS_TV
              e2 = call ag_g AGS_TE
              if eq v2 61
                r3 = call ap_tok src e2 le
                if ne r3 0
                  op = call ag_g AGS_TV
                end
              end
            end
            hw = call ap_hwop op
            if ne hw 0
              if eq hwdecl 0
                call ap_err line 5
              end
            end
          end
        end
      end
      prevc = 0
    end
    ls = add le 1
  end
  if ne depth 0
    call ap_err line 4
  end
  c = call ag_g AGS_FZ
  ret c
endfn

; ---------------------------------------------------------------- GREMLIN tools
fn ag_fnv b:buf -> i64
  n = len b
  h = 0xcbf29ce484222325
  for i 0 n
    c = ld8 b i
    h = xor h c
    h = mul h 0x100000001b3
  end
  ret h
endfn

fn ag_rand -> i64
  x = call ag_g AGS_SEED
  y = shl x 13
  x = xor x y
  y = shr x 7
  x = xor x y
  y = shl x 17
  x = xor x y
  call ag_s AGS_SEED x
  ret x
endfn

; the seeded-bug test parser (only fuzzed when ag_fuzz_seed_bug was called): a length byte, then that many payload bytes and a checksum byte.
; The bug: a length equal to the buffer size reads one byte past the end. Returns -99 where a real parser would trap.
fn aq_seeded txt:buf -> i64
  n = len txt
  if eq n 0
    ret 0
  end
  c = ld8 txt 0
  if ge c n
    ret -99
  end
  s = 0
  for i 0 c
    j = add i 1
    x = ld8 txt j
    s = add s x
  end
  ret s
endfn

fn ag_fuzz_seed_bug
  call ag_s AGS_SEEDED 1
endfn

; runs one target on txt; returns 1 if it "trapped"
fn ag_fz_one target:i64 txt:buf -> i64
  if eq target 1
    r = call aq_panic_parse txt
    ret 0
  end
  if eq target 2
    r = call ap_check txt
    ret 0
  end
  r = call aq_seeded txt
  if eq r -99
    ret 1
  end
  ret 0
endfn

; fuzzes target 1 (panic parser), 2 (source checker) or 3 (seeded bug parser) with runs mutations of a seed input.
; Targets 1 and 2 are real code and are written never to trap: if one did, this whole task would stop, which is the signal.
fn ag_fuzz target:i64 runs:i64 -> i64
  fz = static AG_FZB
  l = static AG_LIN
  ln = 0
  if eq target 1
    ln = call ag_msg M_X_PANIC
    m = static AG_MSG
    for i 0 ln
      c = ld8 m i
      st8 fz i c
    end
  end
  if eq target 2
    ln = call ag_msg M_X_GOODSRC
    m = static AG_MSG
    for i 0 ln
      c = ld8 m i
      st8 fz i c
    end
  end
  if eq target 3
    ln = 8
    for i 0 8
      st8 fz i 3
    end
  end
  if eq ln 0
    ret 0
  end
  base = static AG_FZ0
  for i 0 ln
    c = ld8 fz i
    st8 base i c
  end
  bad = 0
  for r 0 runs
    for i 0 ln
      c = ld8 base i
      st8 fz i c
    end
    k = call ag_rand
    k = and k 3
    k = add k 1
    for q 0 k
      x = call ag_rand
      p = urem x ln
      y = call ag_rand
      y = and y 255
      st8 fz p y
    end
    cut = ln
    x = call ag_rand
    x = and x 7
    if eq x 0
      y = call ag_rand
      cut = urem y ln
      cut = add cut 1
    end
    t = slice fz 0 cut
    z = call ag_fz_one target t
    bad = add bad z
  end
  ret bad
endfn

static AG_FZ0 4096

fn ag_fuzz_tool a:i64 b:i64 -> i64
  runs = b
  if lt runs 1
    runs = 500
  end
  if gt runs 5000
    runs = 5000
  end
  if eq a 3
    sd = call ag_g AGS_SEEDED
    if eq sd 0
      call ao_msg M_R_NOTARGET
      ret 0
    end
  end
  bad = call ag_fuzz a runs
  call ao_msg M_R_FUZZ
  call ao_dec a
  call ao_c 58
  call ao_c 32
  call ao_dec runs
  call ao_msg M_R_FUZZRUNS
  call ao_dec bad
  call ao_nl
  if gt bad 0
    call ao_msg M_R_FUZZBAD
    call ag_s AGS_GATE 2
  else
    call ao_msg M_R_FUZZOK
  end
  ret bad
endfn

; ---------------------------------------------------------------- self tests (test_run)
fn at_line name:i64 ok:i64
  if ne ok 0
    call ao_msg M_R_PASS
  else
    call ao_msg M_R_FAIL
  end
  call ao_msg name
  call ao_nl
endfn

fn at_ledger -> i64
  v = call ag_led_verify
  if ne v 0
    ret 0
  end
  n = call ag_led_count
  if eq n 0
    ret 1
  end
  ; tamper with the newest tick, the chain must notice, then put it back
  led = static AG_LED
  k = sub n 1
  base = shl k 3
  j = add base 5
  old = ld64 led j
  x = xor old 1
  st64 led j x
  bad = call ag_led_verify
  st64 led j old
  good = call ag_led_verify
  if eq bad 0
    ret 0
  end
  if ne good 0
    ret 0
  end
  ret 1
endfn

fn at_policy -> i64
  ; mandate 2: level 2 runs, 3 asks, 4 refused; mandate 3: level 4 asks, 5 refused; the always-ask flag asks
  v = call ag_rule 2 2 0
  if ne v 0
    ret 0
  end
  v = call ag_rule 2 3 0
  if ne v 1
    ret 0
  end
  v = call ag_rule 2 4 0
  if ne v 2
    ret 0
  end
  v = call ag_rule 3 4 0
  if ne v 1
    ret 0
  end
  v = call ag_rule 3 5 0
  if ne v 2
    ret 0
  end
  v = call ag_rule 3 2 1
  if ne v 1
    ret 0
  end
  ret 1
endfn

fn at_pcheck -> i64
  m = static AG_MSG
  n = call ag_msg M_X_GOODSRC
  s = slice m 0 n
  e = call ap_check s
  if ne e 0
    ret 0
  end
  n = call ag_msg M_X_BADSRC
  s = slice m 0 n
  e = call ap_check s
  if eq e 0
    ret 0
  end
  ret 1
endfn

fn at_parse -> i64
  m = static AG_FZB
  n = call ag_msg M_X_PANIC
  mm = static AG_MSG
  for i 0 n
    c = ld8 mm i
    st8 m i c
  end
  s = slice m 0 n
  ok = call aq_panic_parse s
  if eq ok 0
    ret 0
  end
  ps = static AG_PS
  v = ld64 ps 1
  if ne v 14
    ret 0
  end
  v = ld64 ps 3
  if ne v 0x204a31
    ret 0
  end
  ret 1
endfn

fn at_sha -> i64
  z = static AG_FZB
  for i 0 64
    st8 z i 0
  end
  s = slice z 0 64
  call sha_buf s 64
  d = static DIG
  v = ld64 d 0
  if ne v 0x30206ad142fda5f5
    ret 0
  end
  ret 1
endfn

; runs the self tests (a = 0: all, otherwise only test a); returns the number of failures
fn at_run a:i64 -> i64
  bad = 0
  if eq a 0
    ok = call at_ledger
    call at_line M_S_LEDGER ok
    bad = sub bad ok
    bad = add bad 1
    ok = call at_policy
    call at_line M_S_POLICY ok
    bad = sub bad ok
    bad = add bad 1
    ok = call at_pcheck
    call at_line M_S_PCHECK ok
    bad = sub bad ok
    bad = add bad 1
    ok = call at_parse
    call at_line M_S_KLOG ok
    bad = sub bad ok
    bad = add bad 1
    ok = call at_sha
    call at_line M_S_SHA ok
    bad = sub bad ok
    bad = add bad 1
  end
  if eq a 1
    ok = call at_ledger
    call at_line M_S_LEDGER ok
    bad = sub 1 ok
  end
  if eq a 2
    ok = call at_policy
    call at_line M_S_POLICY ok
    bad = sub 1 ok
  end
  if eq a 3
    ok = call at_pcheck
    call at_line M_S_PCHECK ok
    bad = sub 1 ok
  end
  if eq a 4
    ok = call at_parse
    call at_line M_S_KLOG ok
    bad = sub 1 ok
  end
  if eq a 5
    ok = call at_sha
    call at_line M_S_SHA ok
    bad = sub 1 ok
  end
  ret bad
endfn

fn at_tool a:i64 -> i64
  bad = call at_run a
  call ao_msg M_R_SELF
  call ao_dec bad
  call ao_nl
  ret bad
endfn

; the gate for a staged driver draft: source check, self tests, and the checker fuzzed on the draft. Passing records the draft's hash;
; staging refuses a draft that changed after the gate.
fn ag_gate_tool -> i64
  n = call ag_g AGS_DRAFTN
  if eq n 0
    call ao_msg M_R_NODRAFT
    ret 0
  end
  src = static AG_SRC
  s = slice src 0 n
  e = call ap_check s
  if ne e 0
    call ag_s AGS_GATE 2
    call ao_msg M_R_GATENO
    call ao_msg M_R_ERRLINE
    el = call ag_g AGS_EL
    call ao_dec el
    call ao_nl
    ret 0
  end
  call ao_reset
  bad = call at_run 0
  if ne bad 0
    call ag_s AGS_GATE 2
    call ao_msg M_R_GATENO
    call ao_msg M_R_SELF
    call ao_dec bad
    call ao_nl
    ret 0
  end
  call ao_reset
  h = call ag_fnv s
  call ag_s AGS_DHASH h
  call ag_s AGS_GATE 1
  call ao_msg M_R_GATEOK
  call ao_nl
  ret 1
endfn
