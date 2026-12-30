; WS3: saved settings and accounts, kept as files on NeFS so they survive a reboot.
;   /etc/settings  text, one "key=value" per line. Every change writes a temporary file and renames it over the old one
;                  in one journaled transaction, so a crash leaves the old or the new settings, never half of each.
;   /etc/accounts  up to 32 fixed 128-byte records: in-use flag, uid, KDF rounds, name length, name (32), salt (16),
;                  password hash (32). The hash is the NeSecure KDF (iterated SHA-256) with a per-account salt.
; Generated string helpers (kernel/gen.py): path_* put a path into a buffer and return its length.
static SETB 4096
static SETT 4096
static ACCB 4096
static AREQ 128
static PA 64
static SPB 64
; AREQ: words 0 name length, 1 password length, 2 rounds; name at byte 32, password at byte 64
const ACC_REC 128
const ACC_MAX 32
const ACCT_ROUNDS 20000

; write n bytes of data to path through a temporary name and an atomic rename. 0 on success
; (the paths are in PA and SPB; which = 0 data is SETT, 1 data is ACCB)
fn put_atomic pn:i64 tn:i64 n:i64 which:i64 -> i64 !hw
  path = static PA
  tmp = static SPB
  data = static SETT
  if ne which 0
    data = static ACCB
  end
  fd = call vfs_open tmp tn 14
  if lt fd 0
    ret fd
  end
  w = 0
  if ugt n 0
    w = call vfs_write fd data n
  end
  c = call vfs_close fd
  if ne w n
    ; not all of it went in: the old file stays as it is, and the half copy does not stay in the way
    c = call vfs_unlink tmp tn
    if lt w 0
      ret w
    end
    ret -28
  end
  rc = call vfs_rename tmp tn path pn
  ret rc
endfn

; read up to max bytes of path into dst; returns the length, or -2 when there is no such file
fn get_file path:buf pn:i64 dst:buf max:i64 -> i64 !hw
  fd = call vfs_open path pn 1
  if lt fd 0
    ret fd
  end
  n = call vfs_read fd dst max
  c = call vfs_close fd
  ret n
endfn

fn etc_dir !hw
  a = static PA
  n = call path_etc a
  rc = call vfs_mkdir a n
endfn

fn set_load -> i64 !hw
  b = static SETB
  for i 0 512
    st64 b i 0
  end
  a = static PA
  n = call path_settings a
  r = call get_file a n b 4096
  if lt r 0
    ret 0
  end
  ret r
endfn

; offset of the line that starts with "key=" in SETB[0..n), or -1
fn set_line key:buf kn:i64 n:i64 -> i64 !hw
  b = static SETB
  pos = 0
  while ult pos n
    le = pos
    while ult le n
      c = ld8 b le
      if eq c 10
        break
      end
      le = add le 1
    end
    ll = sub le pos
    if ugt ll kn
      e = add pos kn
      c = ld8 b e
      if eq c 61
        same = 1
        for i 0 kn
          j = add pos i
          x = ld8 b j
          y = ld8 key i
          if ne x y
            same = 0
          end
        end
        if ne same 0
          ret pos
        end
      end
    end
    pos = add le 1
  end
  ret -1
endfn

; set key to value (plain bytes, no newline, key without '='). 0 on success
fn set_put key:buf kn:i64 val:buf vn:i64 -> i64 !hw
  call etc_dir
  n = call set_load
  b = static SETB
  t = static SETT
  at = call set_line key kn n
  out = 0
  pos = 0
  while ult pos n
    le = pos
    while ult le n
      c = ld8 b le
      if eq c 10
        break
      end
      le = add le 1
    end
    if ne pos at
      for i pos le
        c = ld8 b i
        st8 t out c
        out = add out 1
      end
      st8 t out 10
      out = add out 1
    end
    pos = add le 1
  end
  need = add out kn
  need = add need vn
  need = add need 2
  if ugt need 4096
    ret -28
  end
  for i 0 kn
    c = ld8 key i
    st8 t out c
    out = add out 1
  end
  st8 t out 61
  out = add out 1
  for i 0 vn
    c = ld8 val i
    st8 t out c
    out = add out 1
  end
  st8 t out 10
  out = add out 1
  pa = static PA
  pb = static SPB
  pn = call path_settings pa
  tn = call path_settings_tmp pb
  rc = call put_atomic pn tn out 0
  ret rc
endfn

; value of key into out (at most max bytes); returns its length or -2 when the key is not set
fn set_get key:buf kn:i64 out:buf max:i64 -> i64 !hw
  n = call set_load
  b = static SETB
  at = call set_line key kn n
  if lt at 0
    ret -2
  end
  s = add at kn
  s = add s 1
  e = s
  while ult e n
    c = ld8 b e
    if eq c 10
      break
    end
    e = add e 1
  end
  l = sub e s
  if ugt l max
    l = max
  end
  for i 0 l
    j = add s i
    c = ld8 b j
    st8 out i c
  end
  ret l
endfn

; ---------------------------------------------------------------- accounts
; name and password for the next acct_* call
fn acct_req name:buf nn:i64 pw:buf pn:i64 -> i64 !hw
  if ugt nn 31
    ret -22
  end
  if eq nn 0
    ret -22
  end
  if ugt pn 63
    ret -22
  end
  r = static AREQ
  for i 0 16
    st64 r i 0
  end
  st64 r 0 nn
  st64 r 1 pn
  for i 0 nn
    c = ld8 name i
    j = add i 32
    st8 r j c
  end
  for i 0 pn
    c = ld8 pw i
    j = add i 64
    st8 r j c
  end
  ret 0
endfn

; salted password hash of the request into out[0..32): reuses the NeSecure KDF, with the salt placed where it expects it
fn acct_hash salt:buf rounds:i64 out:buf !hw
  g = static HDR
  p = static PW
  pn = static PWN
  r = static AREQ
  for i 0 16
    c = ld8 salt i
    j = add i 32
    st8 g j c
  end
  n = ld64 r 1
  for i 0 n
    j = add i 64
    c = ld8 r j
    st8 p i c
  end
  st64 pn 0 n
  call kdf rounds
  v = static VFY
  for i 0 32
    c = ld8 v i
    st8 out i c
  end
  call vol_wipe_secrets
endfn

fn acct_load -> i64 !hw
  b = static ACCB
  for i 0 512
    st64 b i 0
  end
  a = static PA
  n = call path_accounts a
  r = call get_file a n b 4096
  if lt r 0
    ret 0
  end
  ret r
endfn

fn acct_save -> i64 !hw
  call etc_dir
  b = static ACCB
  pa = static PA
  pb = static SPB
  pn = call path_accounts pa
  tn = call path_accounts_tmp pb
  n = shl ACC_MAX 7
  rc = call put_atomic pn tn n 1
  ret rc
endfn

; slot holding the requested name, or -1
fn acct_find -> i64 !hw
  b = static ACCB
  r = static AREQ
  nn = ld64 r 0
  for s 0 ACC_MAX
    o = shl s 7
    ow = shr o 3
    u = ld64 b ow
    if ne u 0
      lw = shr o 3
      lw = add lw 3
      ln = ld64 b lw
      if eq ln nn
        same = 1
        for i 0 nn
          j = add o 32
          j = add j i
          x = ld8 b j
          k = add i 32
          y = ld8 r k
          if ne x y
            same = 0
          end
        end
        if ne same 0
          ret s
        end
      end
    end
  end
  ret -1
endfn

; create the account described by acct_req with the given uid. -17 when the name is taken, -28 when the table is full
fn acct_add uid:i64 rounds:i64 -> i64 !hw
  n = call acct_load
  b = static ACCB
  r = static AREQ
  f = call acct_find
  if ge f 0
    ret -17
  end
  slot = -1
  for s 0 ACC_MAX
    o = shl s 7
    ow = shr o 3
    u = ld64 b ow
    if eq u 0
      if lt slot 0
        slot = s
      end
    end
  end
  if lt slot 0
    ret -28
  end
  o = shl slot 7
  w = shr o 3
  st64 b w 1
  k = add w 1
  st64 b k uid
  k = add w 2
  st64 b k rounds
  nn = ld64 r 0
  k = add w 3
  st64 b k nn
  for i 0 nn
    j = add i 32
    c = ld8 r j
    m = add o j
    st8 b m c
  end
  sa = add o 64
  sl = slice b sa 16
  call vol_random sl 0
  ha = add o 80
  hs = slice b ha 32
  call acct_hash sl rounds hs
  rc = call acct_save
  ret rc
endfn

; uid of the account if the request's password matches, else -1 (unknown name or wrong password)
fn acct_auth -> i64 !hw
  n = call acct_load
  b = static ACCB
  s = call acct_find
  if lt s 0
    ret -1
  end
  o = shl s 7
  w = shr o 3
  rounds = add w 2
  rounds = ld64 b rounds
  sa = add o 64
  sl = slice b sa 16
  t = static DIG
  tmp = static HFIN
  call acct_hash sl rounds tmp
  ha = add o 80
  hs = slice b ha 32
  ok = call bufeq tmp hs 32
  if eq ok 0
    ret -1
  end
  k = add w 1
  uid = ld64 b k
  ret uid
endfn

; replace the password of the requested account (the caller checked the old one first)
fn acct_passwd rounds:i64 -> i64 !hw
  n = call acct_load
  b = static ACCB
  s = call acct_find
  if lt s 0
    ret -2
  end
  o = shl s 7
  w = shr o 3
  k = add w 2
  st64 b k rounds
  sa = add o 64
  sl = slice b sa 16
  call vol_random sl 0
  ha = add o 80
  hs = slice b ha 32
  call acct_hash sl rounds hs
  rc = call acct_save
  ret rc
endfn

fn acct_count -> i64 !hw
  n = call acct_load
  b = static ACCB
  c = 0
  for s 0 ACC_MAX
    o = shl s 7
    ow = shr o 3
    u = ld64 b ow
    if ne u 0
      c = add c 1
    end
  end
  ret c
endfn
