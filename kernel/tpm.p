; The TPM 2.0 of the PC, for one purpose: a secret that comes out again only in this PC and only after an unchanged start (docs/SECURITY.md).
; The firmware measures what it starts into the TPM: PCR 4 is the boot loader, PCR 7 says whether Secure Boot was on and with which keys.
; NeOS's boot loader starts nothing that does not carry NeOS's signature, so those two stand for everything up to this code; and they do
; not change when NeOS updates itself, because an update replaces the system file and not the boot loader.
; Only for PCs that start through UEFI: old BIOS firmware measures the first sector and not the boot loader behind it.
; Two kinds of interface: TIS (a byte at a time through one register) and CRB (command and answer in memory).
; TPS words: 0 what was found (0 not looked yet, 1 TIS, 2 CRB, 3 none), 1 registers, 2 control area (CRB), 3 command buffer and 4 its size,
; 5 answer buffer and 6 its size, 7 where the command being written ends, 8 1 when PCR 4 was closed for this start
static TPS 128
static TPB 2048
const TPM_LIMIT 0x1800000000
; where the sealed secret lies in the drive's header (boot/crypto.p), in 64-bit words
const TPH_MARK 32
const TPH_LEN 33
const TPH_ASK 34
const TPH_UNI 36
const TPH_PRV 40
const TPH_PRVMAX 192
; the policy the secret is sealed with: worked out by the TPM from this start, not kept on the drive
static TPL 32

; wait until (register & mask) == want; 1 when it came
fn tp_wait8 a:i64 mask:i64 want:i64 -> i64 !hw
  t0 = rdtsc
  w = phys a 1
  loop
    v = ld8 w 0
    v = and v mask
    if eq v want
      ret 1
    end
    t = rdtsc
    t = sub t t0
    if ugt t TPM_LIMIT
      ret 0
    end
    pause
  end
  ret 0
endfn

fn tp_wait32 a:i64 mask:i64 want:i64 -> i64 !hw
  t0 = rdtsc
  w = phys a 4
  loop
    v = ld32 w 0
    v = and v mask
    if eq v want
      ret 1
    end
    t = rdtsc
    t = sub t t0
    if ugt t TPM_LIMIT
      ret 0
    end
    pause
  end
  ret 0
endfn

; look for the TPM, once: the firmware's TPM2 table says which kind and where
fn tpm_find -> i64 !hw
  s = static TPS
  k = ld64 s 0
  if ne k 0
    ret k
  end
  st64 s 0 3
  ef = call mb_efi
  if eq ef 0
    ret 3
  end
  t = call acpi_table 0x324d5054
  if eq t 0
    ret 3
  end
  w = phys t 52
  n = ld32 w 1
  if ult n 52
    ret 3
  end
  ca = ld64 w 5
  how = ld32 w 12
  if eq how 6
    r = call mmio_map 0xfed40000 0x1000
    if eq r 0
      ret 3
    end
    rw = phys r 4
    v = ld32 rw 0
    if eq v 0xffffffff
      ret 3
    end
    st64 s 1 r
    st64 s 0 1
    ret 1
  end
  if ne how 7
    ret 3
  end
  if eq ca 0
    ret 3
  end
  o = and ca 0xfff
  b = sub ca o
  r = call mmio_map b 0x1000
  if eq r 0
    ret 3
  end
  st64 s 1 r
  c = add r o
  st64 s 2 c
  if ugt o 0xfc0
    ret 3
  end
  cw = phys c 48
  x = ld32 cw 6
  st64 s 4 x
  x = ld32 cw 7
  y = ld32 cw 8
  y = shl y 32
  x = or x y
  y = ld64 s 4
  x = call mmio_map x y
  st64 s 3 x
  y = ld32 cw 9
  st64 s 6 y
  x = ld32 cw 10
  z = ld32 cw 11
  z = shl z 32
  x = or x z
  x = call mmio_map x y
  st64 s 5 x
  y = ld64 s 3
  if eq y 0
    ret 3
  end
  if eq x 0
    ret 3
  end
  x = ld64 s 4
  if ult x 1024
    ret 3
  end
  x = ld64 s 6
  if ult x 1024
    ret 3
  end
  st64 s 0 2
  ret 2
endfn

; ---- writing a command: numbers are big-endian
fn tp_b v:i64
  s = static TPS
  b = static TPB
  p = ld64 s 7
  if ult p 1024
    st8 b p v
    p = add p 1
    st64 s 7 p
  end
endfn
fn tp_h v:i64
  x = shr v 8
  call tp_b x
  call tp_b v
endfn
fn tp_w v:i64
  x = shr v 16
  call tp_h x
  call tp_h v
endfn
; n bytes of the header HDR from byte o
fn tp_hd o:i64 n:i64
  h = static HDR
  for i 0 n
    j = add o i
    x = ld8 h j
    call tp_b x
  end
endfn
fn tp_start tag:i64 cc:i64
  s = static TPS
  st64 s 7 0
  call tp_h tag
  call tp_w 0
  call tp_w cc
endfn
; the authorization of a command: an empty password (0x40000009), or the policy session h
fn tp_auth h:i64
  call tp_w 9
  call tp_w h
  call tp_h 0
  call tp_b 0
  call tp_h 0
endfn
; PCR 4 and 7 of the SHA-256 bank
fn tp_pcrs
  call tp_w 1
  call tp_h 0x000b
  call tp_b 3
  call tp_b 0x90
  call tp_h 0
endfn
; ---- reading the answer
fn tp_r16 o:i64 -> i64
  b = static TPB
  x = ld8 b o
  o = add o 1
  y = ld8 b o
  x = shl x 8
  x = or x y
  ret x
endfn
fn tp_r32 o:i64 -> i64
  x = call tp_r16 o
  o = add o 2
  y = call tp_r16 o
  x = shl x 16
  x = or x y
  ret x
endfn

fn tp_tis n:i64 -> i64 !hw
  s = static TPS
  b = static TPB
  r = ld64 s 1
  st = add r 0x18
  ff = add r 0x24
  aw = phys r 1
  sw = phys st 1
  bw = phys st 4
  fw = phys ff 1
  st8 aw 0 2
  ok = call tp_wait8 r 0xa0 0xa0
  if eq ok 0
    ret 0
  end
  st8 sw 0 0x40
  ok = call tp_wait8 st 0x40 0x40
  if eq ok 0
    ret 0
  end
  for i 0 n
    ok = call tp_burst st
    if eq ok 0
      ret 0
    end
    x = ld8 b i
    st8 fw 0 x
  end
  ; all of it taken: valid, and it expects no more
  ok = call tp_wait8 st 0x88 0x80
  if eq ok 0
    ret 0
  end
  st8 sw 0 0x20
  ok = call tp_wait8 st 0x90 0x90
  if eq ok 0
    ret 0
  end
  m = 10
  i = 0
  while ult i m
    ok = call tp_burst st
    if eq ok 0
      ret 0
    end
    x = ld8 fw 0
    st8 b i x
    i = add i 1
    if eq i 10
      m = call tp_r32 2
      if ugt m 2048
        ret 0
      end
    end
  end
  st8 sw 0 0x40
  st8 aw 0 0x20
  ret m
endfn

; is there room for a byte, or a byte to take (the burst count, bits 8 to 23 of the status)
fn tp_burst st:i64 -> i64 !hw
  t0 = rdtsc
  w = phys st 4
  loop
    v = ld32 w 0
    v = shr v 8
    v = and v 0xffff
    if ne v 0
      ret 1
    end
    t = rdtsc
    t = sub t t0
    if ugt t TPM_LIMIT
      ret 0
    end
    pause
  end
  ret 0
endfn

fn tp_crb n:i64 -> i64 !hw
  s = static TPS
  b = static TPB
  r = ld64 s 1
  c = ld64 s 2
  cw = phys c 16
  o = and c 0xfff
  if eq o 0x40
    ; the standard place: ask for the use of it first
    a = add r 8
    lw = phys a 4
    st32 lw 0 1
    ok = call tp_wait32 r 0x82 0x82
    if eq ok 0
      ret 0
    end
  end
  st32 cw 0 1
  ok = call tp_wait32 c 1 0
  if eq ok 0
    ret 0
  end
  x = ld64 s 3
  mw = phys x 1024
  for i 0 n
    v = ld8 b i
    st8 mw i v
  end
  fence
  st32 cw 3 1
  a = add c 12
  ok = call tp_wait32 a 1 0
  if eq ok 0
    ret 0
  end
  x = ld64 s 5
  aw = phys x 1024
  for i 0 10
    v = ld8 aw i
    st8 b i v
  end
  m = call tp_r32 2
  if ugt m 1024
    ret 0
  end
  for i 0 m
    v = ld8 aw i
    st8 b i v
    ; the answer can be the secret: it does not stay in the memory it came through
    st8 aw i 0
  end
  for i 0 n
    st8 mw i 0
  end
  fence
  st32 cw 0 2
  ret m
endfn

; send the command that was written; 0 when the TPM did it, else its own number for what was wrong, or -1. The answer is in TPB
fn tp_go -> i64 !hw
  s = static TPS
  b = static TPB
  n = ld64 s 7
  if uge n 1024
    ret -1
  end
  x = shr n 8
  st8 b 4 x
  st8 b 5 n
  k = ld64 s 0
  m = 0
  if eq k 1
    m = call tp_tis n
  end
  if eq k 2
    m = call tp_crb n
  end
  if ult m 10
    ret -1
  end
  r = call tp_r32 6
  ret r
endfn

fn tp_flush h:i64 !hw
  call tp_start 0x8001 0x165
  call tp_w h
  r = call tp_go
endfn

; can this start be bound to? UEFI, a TPM, and firmware that measured the boot loader with SHA-256. 1 yes
fn tpm_ready -> i64 !hw
  k = call tpm_find
  if eq k 3
    ret 0
  end
  s = static TPS
  c = ld64 s 8
  if ne c 0
    ret c
  end
  call tp_start 0x8001 0x17e
  call tp_pcrs
  r = call tp_go
  if ne r 0
    ret 0
  end
  n = call tp_r32 24
  if ne n 2
    ret 0
  end
  b = static TPB
  z = 0
  f = 255
  for i 30 62
    x = ld8 b i
    z = or z x
    f = and f x
  end
  if eq z 0
    ret 0
  end
  if eq f 255
    ret 0
  end
  ret 1
endfn

; the key everything else hangs from: made anew each time from the TPM's own seed, always the same one. If the owner of the PC has
; closed that way with a password, the one other systems leave in the TPM is used. Its handle, or 0
fn tp_parent -> i64 !hw
  call tp_start 0x8002 0x131
  call tp_w 0x40000001
  call tp_auth 0x40000009
  call tp_h 4
  call tp_w 0
  call tp_h 26
  call tp_h 0x0023
  call tp_h 0x000b
  call tp_w 0x30472
  call tp_h 0
  call tp_h 0x0006
  call tp_h 0x0080
  call tp_h 0x0043
  call tp_h 0x0010
  call tp_h 0x0003
  call tp_h 0x0010
  call tp_w 0
  call tp_h 0
  call tp_w 0
  r = call tp_go
  if eq r 0
    h = call tp_r32 10
    ret h
  end
  if eq r -1
    ret 0
  end
  ret 0x81000001
endfn

fn tp_unparent h:i64 !hw
  if ne h 0x81000001
    call tp_flush h
  end
endfn

; a policy session in which "PCR 4 and 7 are as they are now" has been said. Its handle, or 0
fn tp_policy -> i64 !hw
  n = static TPN
  call gen_random n 0
  call tp_start 0x8001 0x176
  call tp_w 0x40000007
  call tp_w 0x40000007
  call tp_h 16
  for i 0 16
    x = ld8 n i
    call tp_b x
  end
  call tp_h 0
  call tp_b 1
  call tp_h 0x0010
  call tp_h 0x000b
  r = call tp_go
  if ne r 0
    ret 0
  end
  h = call tp_r32 10
  call tp_start 0x8001 0x17f
  call tp_w h
  call tp_h 0
  call tp_pcrs
  r = call tp_go
  if ne r 0
    call tp_flush h
    ret 0
  end
  ret h
endfn
static TPN 32

; n bytes of the answer from byte o into the header at word k
fn tp_keep o:i64 n:i64 k:i64
  h = static HDR
  b = static TPB
  k = shl k 3
  for i 0 n
    j = add o i
    x = ld8 b j
    j = add k i
    st8 h j x
  end
endfn

; what the policy of session h comes to, into TPL; 1 when the TPM said it
fn tp_poldig h:i64 -> i64 !hw
  call tp_start 0x8001 0x189
  call tp_w h
  r = call tp_go
  if ne r 0
    ret 0
  end
  n = call tp_r16 10
  if ne n 32
    ret 0
  end
  b = static TPB
  p = static TPL
  for i 0 32
    j = add i 12
    x = ld8 b j
    st8 p i x
  end
  ret 1
endfn
fn tp_pol
  p = static TPL
  for i 0 32
    x = ld8 p i
    call tp_b x
  end
endfn

; seal the 32 bytes of sec to this start: what is needed to get them back goes into HDR. 1 done, 0 not
fn tpm_seal sec:buf -> i64 !hw
  h = static HDR
  se = call tp_policy
  if eq se 0
    ret 0
  end
  r = call tp_poldig se
  call tp_flush se
  if eq r 0
    ret 0
  end
  pa = call tp_parent
  if eq pa 0
    ret 0
  end
  call tp_start 0x8002 0x153
  call tp_w pa
  call tp_auth 0x40000009
  call tp_h 36
  call tp_h 0
  call tp_h 32
  for i 0 32
    x = ld8 sec i
    call tp_b x
  end
  call tp_h 46
  call tp_h 0x0008
  call tp_h 0x000b
  call tp_w 0x492
  call tp_h 32
  call tp_pol
  call tp_h 0x0010
  call tp_h 0
  call tp_h 0
  call tp_w 0
  r = call tp_go
  ok = 0
  if eq r 0
    n = call tp_r16 14
    if ule n TPH_PRVMAX
      call tp_keep 16 n TPH_PRV
      st64 h TPH_LEN n
      ; the public part: type, hash, attributes, policy, scheme, and the 32 bytes only the TPM could know
      o = add n 16
      m = call tp_r16 o
      if eq m 78
        o = add o 48
        call tp_keep o 32 TPH_UNI
        ok = 1
      end
    end
  end
  ; the secret does not stay in the buffer the command was in
  b = static TPB
  for i 0 256
    st64 b i 0
  end
  call tp_unparent pa
  ret ok
endfn

; the secret that HDR describes into sec: 1 when the TPM gave it, 0 when it did not (another PC, or another start)
fn tpm_unseal sec:buf -> i64 !hw
  k = call tpm_find
  if eq k 3
    ret 0
  end
  h = static HDR
  n = ld64 h TPH_LEN
  if ugt n TPH_PRVMAX
    ret 0
  end
  se = call tp_policy
  if eq se 0
    ret 0
  end
  r = call tp_poldig se
  pa = 0
  if ne r 0
    pa = call tp_parent
  end
  if eq pa 0
    call tp_flush se
    ret 0
  end
  ; after another start the policy comes out different, and the TPM does not take the secret's envelope with it
  call tp_start 0x8002 0x157
  call tp_w pa
  call tp_auth 0x40000009
  call tp_h n
  o = shl TPH_PRV 3
  call tp_hd o n
  call tp_h 78
  call tp_h 0x0008
  call tp_h 0x000b
  call tp_w 0x492
  call tp_h 32
  call tp_pol
  call tp_h 0x0010
  call tp_h 32
  o = shl TPH_UNI 3
  call tp_hd o 32
  r = call tp_go
  it = call tp_r32 10
  call tp_unparent pa
  if ne r 0
    call tp_flush se
    ret 0
  end
  ok = 0
  if ne se 0
    call tp_start 0x8002 0x15e
    call tp_w it
    call tp_auth se
    r = call tp_go
    if eq r 0
      n = call tp_r16 14
      if eq n 32
        b = static TPB
        for i 0 32
          j = add i 16
          x = ld8 b j
          st8 sec i x
        end
        ok = 1
      end
    else
      ; a session that did its work is gone with it; one that did not is still there
      call tp_flush se
    end
    b = static TPB
    for i 0 256
      st64 b i 0
    end
  end
  call tp_flush it
  ret ok
endfn

; was PCR 4 closed already in this start
fn tpm_shut -> i64
  s = static TPS
  r = ld64 s 8
  ret r
endfn

; close PCR 4 for the rest of this start: nothing that runs later, whatever it is, gets the secret out of the TPM again
fn tpm_close !hw
  k = call tpm_find
  if eq k 3
    ret
  end
  s = static TPS
  c = ld64 s 8
  if ne c 0
    ret
  end
  ; firmware that measured nothing: there is nothing to close, and closing would look like a measurement
  c = call tpm_ready
  if eq c 0
    ret
  end
  call tp_start 0x8002 0x182
  call tp_w 4
  call tp_auth 0x40000009
  call tp_w 1
  call tp_h 0x000b
  for i 0 8
    call tp_w 0x4e654f53
  end
  r = call tp_go
  st64 s 8 c
endfn
