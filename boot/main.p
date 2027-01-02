; ---------------------------------------------------------------- NeBoot main: NeSecure unlock, then the boot menu
const MAGIC 0x313056434553454e
const VOLSIG 0x4c4f562d534f454e

fn clear_pw
  p = static PW
  q = static PW2
  for i 0 64
    st8 p i 0
    st8 q i 0
  end
  n = static PWN
  st64 n 0 0
endfn

fn pw_len -> i64
  n = static PWN
  r = ld64 n 0
  ret r
endfn

; feed one key into the password buffer. returns 1 on enter
fn pw_key key:i64 -> i64
  n = static PWN
  l = ld64 n 0
  p = static PW
  if eq key 10
    ret 1
  end
  if eq key 8
    if gt l 0
      l = sub l 1
      st8 p l 0
      st64 n 0 l
    end
    ret 0
  end
  if ge key 32
    if lt key 127
      ; a new password has up to 32 characters; at the lock there may come a recovery key
      top = 32
      scr = call sget S_SCR
      if eq scr SC_LOCK
        top = 48
      end
      if lt l top
        st8 p l key
        l = add l 1
        st64 n 0 l
      end
    end
  end
  ret 0
endfn

fn gen_random out:buf off:i64 !hw
  m = static SHM
  p = static PW
  pw0 = ld64 p 0
  for i 0 6
    e = call entropy_word
    e = xor e pw0
    e = mul e 0x9e3779b97f4a7c15
    st64 m i e
  end
  call sha_msg 48
  d = static DIG
  for i 0 16
    b = ld8 d i
    j = add off i
    st8 out j b
  end
endfn

; ---- after wrong passwords. The header keeps at word 16: a mark, the choice (0 never, 1 after N, 2 when the owner says so), N, and how
; many wrong passwords in a row there were
const NPOL 0x3130564c4f50454e

; N when this drive is to be erased after N wrong passwords, else 0
fn nes_limit -> i64
  h = static HDR
  m = ld64 h 16
  p = ld64 h 17
  n = ld64 h 18
  if ne m NPOL
    ret 0
  end
  if ne p 1
    ret 0
  end
  if ugt n 99
    ret 0
  end
  ret n
endfn

; destroy the wrapped key: first random bytes over the header, then zeros, each driven out of the drive's own memory. Without the key
; every sector of the volume is noise, also to whoever knows the password
fn nes_erase !hw
  h = static HDR
  for i 0 32
    o = shl i 4
    call gen_random h o
  end
  ok = call ata_write 0 h
  call dsk_sync
  for i 0 64
    st64 h i 0
  end
  ok = call ata_write 0 h
  call dsk_sync
  mk = static MASTER
  kk = static KEK
  for i 0 4
    st64 mk i 0
    st64 kk i 0
  end
  call nes_tpm_drop
  call vol_forget
  ; debug console: the key is gone
  call putc 90
endfn

; password i of NPW (0 current, 1 new) into PW, and its KEK and verifier from the salt in HDR
fn nes_kdf i:i64
  q = static NPW
  p = static PW
  pn = static PWN
  n = ld64 q i
  if ugt n 63
    n = 63
  end
  o = shl i 6
  o = add o 16
  for k 0 64
    b = 0
    if ult k n
      j = add o k
      b = ld8 q j
    end
    st8 p k b
  end
  st64 pn 0 n
  h = static HDR
  c = ld64 h 1
  call kdf c
endfn

; a new password for the drive. What is on it stays as it is: the same master key is wrapped again, under a new salt. One sector is written,
; so a power cut leaves the old password or the new one
; the header as the drive has it now into HDR, and is password 0 of NPW the drive's? 1 yes, 2 no, 3 no header
fn nes_current !hw -> i64
  h = static HDR
  s = static SEC
  ok = call ata_read 0 s
  m = ld64 s 0
  if ne m MAGIC
    ret 3
  end
  for i 0 64
    x = ld64 s i
    st64 h i x
  end
  call nes_kdf 0
  vv = static VFY
  hv = slice h 48 32
  ok = call bufeq vv hv 32
  if eq ok 1
    ret 1
  end
  ret 2
endfn

; verifier (VFY) and the master key wrapped by KEK into HDR, at byte off
fn nes_wrap off:i64
  h = static HDR
  vv = static VFY
  mk = static MASTER
  kk = static KEK
  for i 0 32
    b = ld8 vv i
    j = add i off
    st8 h j b
    a = ld8 mk i
    b = ld8 kk i
    c = xor a b
    j = add j 32
    st8 h j c
  end
endfn

; ---- the drive tied to this PC's TPM (kernel/tpm.p, docs/SECURITY.md). Off unless the owner turns it on.
; When it is on, the key that wraps the master key is the password's key and a secret of the TPM together, and the TPM gives its secret
; only after an unchanged start. The verifier stays the password's alone, so a wrong password is still told from a changed start.
; The recovery key does not go through the TPM: it is the way in when the PC or its start did change.
; Turning it on or off needs the password's key, so it is done at the next start, when the password is typed. What the owner asked for
; waits in the header, sealed with the master key, so that nobody who can only write to the drive can ask for it.
; TSEC words: 0 1 when the secret is in use, 1 to 4 the secret
static TSEC 40
static TSCR 32
; the TPM's secret into KEK, or out of it again; nothing when it is not in use
fn nes_bind
  t = static TSEC
  u = ld64 t 0
  if eq u 0
    ret
  end
  m = static SHM
  s = slice t 8 32
  call copy_in m 0 s 32
  ; "NeOS-TPM"
  st64 m 4 0x4d50542d534f654e
  call sha_msg 40
  d = static DIG
  kk = static KEK
  for i 0 4
    a = ld64 kk i
    b = ld64 d i
    a = xor a b
    st64 kk i a
    st64 d i 0
    st64 m i 0
  end
endfn

fn nes_tpm_drop
  t = static TSEC
  for i 0 5
    st64 t i 0
  end
endfn

; the seal on what was asked for: SHA-256 of the master key, the header's own number (new with every binding and every request) and the answer (1 on, 2 off), sixteen bytes, in DIG
fn nes_tpm_mac what:i64
  m = static SHM
  mk = static MASTER
  h = static HDR
  s = slice mk 0 32
  call copy_in m 0 s 32
  a = ld64 h TPH_UNI
  st64 m 4 a
  j = add TPH_UNI 1
  a = ld64 h j
  st64 m 5 a
  st8 m 48 what
  call sha_msg 49
  for i 0 4
    st64 m i 0
  end
endfn

fn nes_tpm_asked what:i64 -> i64
  call nes_tpm_mac what
  h = static HDR
  d = static DIG
  a = ld64 h TPH_ASK
  b = ld64 d 0
  if ne a b
    ret 0
  end
  j = add TPH_ASK 1
  a = ld64 h j
  b = ld64 d 1
  if ne a b
    ret 0
  end
  ret 1
endfn

fn nes_tpm_wipe
  h = static HDR
  for i 32 64
    st64 h i 0
  end
endfn

; is the drive tied to a TPM
fn nes_tpm_is -> i64
  h = static HDR
  m = ld64 h TPH_MARK
  if eq m 0x3130304d5054454e
    ret 1
  end
  ret 0
endfn

; the right password was typed and its key is in KEK: the TPM's part. 0 when the TPM does not give it
fn nes_tpm_open !hw -> i64
  t = static TSEC
  is = call nes_tpm_is
  if eq is 0
    call nes_tpm_drop
    ret 1
  end
  ; locked again from the start menu: the TPM gives its secret once in a start (tpm_close), so the one from before is used
  u = ld64 t 0
  if ne u 0
    call nes_bind
    ret 1
  end
  x = static TSCR
  r = call tpm_unseal x
  if eq r 0
    ret 0
  end
  t = static TSEC
  for i 0 4
    a = ld64 x i
    st64 x i 0
    j = add i 1
    st64 t j a
  end
  st64 t 0 1
  call nes_bind
  ret 1
endfn

; the drive is open, and KEK is what wraps the master key now: do what the owner asked for at the last start.
; debug console: 'X' and 1 tied, 2 undone, 3 the TPM did not take it
fn nes_tpm_do !hw
  h = static HDR
  is = call nes_tpm_is
  st = 0
  if eq is 0
    a = call nes_tpm_asked 1
    m = ld64 h 30
    if ne m RKMARK
      a = 0
    end
    u = call tpm_shut
    if ne u 0
      if ne a 0
        ; too late in this start to seal anything to it: at the next one
        st = 3
        a = 0
      end
    end
    if ne a 0
      st = 5
      call nes_tpm_wipe
      x = static TSCR
      call gen_random x 0
      call gen_random x 16
      r = call tpm_ready
      if ne r 0
        r = call tpm_seal x
      end
      t = static TSEC
      for i 0 4
        a = ld64 x i
        st64 x i 0
        j = add i 1
        st64 t j a
      end
      if ne r 0
        ; what cannot be read back now would lock the owner out at the next start
        r = call tpm_unseal x
        for i 0 4
          a = ld64 x i
          st64 x i 0
          j = add i 1
          b = ld64 t j
          if ne a b
            r = 0
          end
        end
      end
      if ne r 0
        st64 t 0 1
        call nes_bind
        st64 h TPH_MARK 0x3130304d5054454e
      else
        call nes_tpm_wipe
        call nes_tpm_drop
      end
      call nes_wrap 48
      w = call nes_store
      if eq w 1
        if ne r 0
          st = 2
        end
      else
        ; HDR is what the drive has: tied to nothing
        call nes_tpm_drop
      end
    end
  else
    st = 2
    a = call nes_tpm_asked 2
    if ne a 0
      call nes_bind
      call nes_tpm_wipe
      call nes_wrap 48
      w = call nes_store
      if eq w 1
        call nes_tpm_drop
        st = 1
        call putc 88
        call putc 50
      end
    else
      a = 0
    end
  end
  if eq is 0
    if eq st 2
      call putc 88
      call putc 49
    end
    if eq st 5
      call putc 88
      call putc 51
    end
  end
  if eq st 0
    st = call tpm_ready
  end
  call sys_set SYS_TPM st
  call tpm_close
endfn

; from the desktop: tie the drive to the TPM at the next start (1), or undo it (2)
fn nes_tpm_ask what:i64 !hw
  h = static HDR
  now = call sys_get SYS_TPM
  s = static SEC
  ok = call ata_read 0 s
  m = ld64 s 0
  if ne m MAGIC
    ret
  end
  for i 0 64
    x = ld64 s i
    st64 h i x
  end
  is = call nes_tpm_is
  j = add TPH_ASK 1
  st = 0
  if ne is 0
    ; tied: ask for the end of it, or take that back
    st64 h TPH_ASK 0
    st64 h j 0
    st = 2
    if eq what 2
      st = 4
    end
  else
    call nes_tpm_wipe
    st = 1
    if eq what 1
      m = ld64 h 30
      if ne m RKMARK
        ret
      end
      o = shl TPH_UNI 3
      call gen_random h o
      st = 3
    end
  end
  if ge st 3
    call nes_tpm_mac what
    d = static DIG
    a = ld64 d 0
    st64 h TPH_ASK a
    a = ld64 d 1
    st64 h j a
  end
  r = call nes_store
  if ne r 1
    st = now
  end
  call sys_set SYS_TPM st
endfn

; HDR to the drive, and read back: 1 when it is there. Otherwise HDR becomes what the drive has, and 3
fn nes_store !hw -> i64
  h = static HDR
  s = static SEC
  ok = call ata_write 0 h
  call dsk_sync
  ok = call ata_read 0 s
  same = call bufeq s h 512
  if eq same 1
    ret 1
  end
  for i 0 64
    x = ld64 s i
    st64 h i x
  end
  ret 3
endfn

; no password stays in memory
fn nes_clean
  q = static NPW
  for i 0 18
    st64 q i 0
  end
  kk = static KEK
  for i 0 4
    st64 kk i 0
  end
  t = static RKT
  for i 0 4
    st64 t i 0
  end
  call clear_pw
endfn

fn nes_rekey !hw -> i64
  h = static HDR
  r = call nes_current
  if eq r 1
    st64 h 1 KDF_ROUNDS
    call gen_random h 32
    call nes_kdf 1
    call nes_bind
    call nes_wrap 48
    r = call nes_store
  end
  call nes_clean
  ret r
endfn

; a recovery key for the drive (make 1, it replaces an older one), or none any more (0). 1 ok, 2 wrong drive password, 3 not saved.
; The new key goes to the owner through NPW, once: 35 characters from byte 80. The drive keeps only its verifier
static RKR 32
fn nes_recovery make:i64 !hw -> i64
  h = static HDR
  t = static RKT
  q = static NPW
  r = call nes_current
  if ne r 1
    call nes_clean
    ret r
  end
  if eq make 0
    ; a drive tied to the TPM keeps its recovery key: without one, a change to the PC would shut the owner out
    is = call nes_tpm_is
    if ne is 0
      call nes_clean
      ret 3
    end
  end
  for i 20 32
    st64 h i 0
  end
  if ne make 0
    rr = static RKR
    call gen_random rr 0
    call gen_random rr 16
    for i 0 25
      v = ld8 rr i
      v = and v 31
      v = call rk_sym v
      st8 t i v
    end
    for i 0 4
      st64 rr i 0
    end
    x = call rk_sum
    for i 0 5
      sh = mul i 5
      v = shr x sh
      v = and v 31
      v = call rk_sym v
      j = add i 25
      st8 t j v
    end
    call gen_random h 160
    st64 h 31 KDF_ROUNDS
    call rk_kdf
    call nes_wrap 176
    st64 h 30 RKMARK
  end
  r = call nes_store
  m = ld64 h 30
  has = 0
  if eq m RKMARK
    has = 1
  end
  call sys_set SYS_RKEY has
  ; the letters outlive the cleaning: in groups of five, for the page that asked
  g = static RKG
  for i 0 30
    c = ld8 t i
    st8 g i c
  end
  call nes_clean
  if ne make 0
    if eq r 1
      for i 0 30
        c = ld8 g i
        k = udiv i 5
        j = add i k
        j = add j 80
        st8 q j c
        k = urem i 5
        if eq k 4
          if lt i 29
            j = add j 1
            st8 q j 45
          end
        end
      end
    end
  end
  for i 0 4
    st64 g i 0
  end
  ret r
endfn
static RKG 32

; how the work on the drive's password or key went, for the desktop, which takes it on its next round
static NESD 8
fn nes_say r:i64 !hw
  call gset G_NESR r
  w = static NESD
  st64 w 0 r
endfn

; debug console, for the tests: '%' and how it went, once the page has taken the answer: from then on it takes another password
fn nes_told !hw
  w = static NESD
  c = ld64 w 0
  if eq c 0
    ret
  end
  r = call gget G_NESR
  if ne r 0
    ret
  end
  st64 w 0 0
  outb 0xe9 37
  c = add c 48
  outb 0xe9 c
endfn

; what the desktop asked for (shell/wm.p): 0x40000 a new drive password, 0x20000 erase now, 0x10000 | choice << 8 | N
fn nes_request !hw
  call nes_told
  v = call sys_get SYS_TPMGO
  if ne v 0
    call sys_set SYS_TPMGO 0
    call nes_tpm_ask v
  end
  v = call gget G_NESEC
  if eq v 0
    ret
  end
  call gset G_NESEC 0
  if eq v 0x20000
    call nes_erase
    call pc_reset
    ret
  end
  if eq v 0x40000
    r = call nes_rekey
    call nes_say r
    ret
  end
  if eq v 0x80000
    r = call nes_recovery 1
    call nes_say r
    ret
  end
  if eq v 0x100000
    r = call nes_recovery 0
    call nes_say r
    ret
  end
  h = static SEC
  ok = call ata_read 0 h
  m = ld64 h 0
  if ne m MAGIC
    ret
  end
  st64 h 16 NPOL
  p = shr v 8
  p = and p 255
  st64 h 17 p
  n = and v 255
  st64 h 18 n
  st64 h 19 0
  g = static HDR
  for i 16 20
    x = ld64 h i
    st64 g i x
  end
  ok = call ata_write 0 h
  call dsk_sync
endfn

; the recovery key was typed (RKT): does it open the drive? 1 when the master key is in memory, else the typed text is back in PW
fn rk_open !hw -> i64
  h = static HDR
  m = ld64 h 30
  if ne m RKMARK
    ret 0
  end
  p = static PW
  q = static PW2
  pn = static PWN
  n = ld64 pn 0
  s = slice p 0 64
  call copy_in q 0 s 64
  call rk_kdf
  vv = static VFY
  hv = slice h 176 32
  ok = call bufeq vv hv 32
  if eq ok 1
    mk = static MASTER
    kk = static KEK
    for i 0 32
      j = add i 208
      a = ld8 h j
      b = ld8 kk i
      c = xor a b
      st8 mk i c
    end
    call nes_clean
    ret 1
  end
  s = slice q 0 64
  call copy_in p 0 s 64
  st64 pn 0 n
  ret 0
endfn

; the drive is open: on to the menu, or to the rest of the sealing
fn unlock_done !hw
  h = static HDR
  dn = ld64 h 3
  call sset S_DONE dn
  call sset S_ERR 0
  if lt dn NSEC
    call sset S_SCR SC_ENC
  else
    ; GRUB had to pass over the system's own slot: Bedrock comes up by itself, once, and puts it back (boot/upd.p upd_heal)
    rp = call brep_get 0
    w = 0
    if eq rp 0
      w = call upd_heal_due
    end
    if ne w 0
      call brep_set 0 1
      call bed_enter
    else
      call menu_enter
    end
  end
endfn

; the recovery key opened the drive and a new password was chosen: the same master key under it. The recovery key stays valid
fn do_repw !hw
  h = static HDR
  st64 h 1 KDF_ROUNDS
  call gen_random h 32
  call kdf KDF_ROUNDS
  ; the owner came in without the TPM, so it is let go; `tpm on` ties the drive to the start as it is now
  call nes_tpm_drop
  call nes_tpm_wipe
  call nes_wrap 48
  r = call nes_store
  call nes_clean
  if eq r 1
    call sset S_REC 0
    call nes_tpm_do
    call unlock_done
  else
    ex = add T_NOSAVE 1
    call sset S_ERR ex
    call sset S_SCR SC_SET1
  end
endfn

fn do_unlock !hw
  h = static HDR
  lim = call nes_limit
  rk = call rk_parse
  if eq rk 1
    ok = call rk_open
    if eq ok 1
      if ne lim 0
        st64 h 19 0
        ok = call ata_write 0 h
      end
      call sset S_REC 1
      call sset S_ERR 0
      call sset S_SCR SC_SET1
      ret
    end
  end
  if eq rk 2
    ; a slip in copying the recovery key is not a guess at the password
    lim = 0
  end
  c = 0
  if ne lim 0
    ; counted before the password is looked at, so that cutting the power does not take a try back
    c = ld64 h 19
    c = add c 1
    st64 h 19 c
    ok = call ata_write 0 h
    call dsk_sync
  end
  r = ld64 h 1
  call kdf r
  vv = static VFY
  hv = slice h 48 32
  ok = call bufeq vv hv 32
  if eq ok 1
    if ne lim 0
      st64 h 19 0
      ok = call ata_write 0 h
    end
    ok = call nes_tpm_open
    if eq ok 0
      ; the password is right and the TPM says no
      call nes_clean
      call putc 88
      call putc 48
      ex = add T_TPMNO 1
      call sset S_ERR ex
      call sset S_SHAKE 12
      call sset S_SCR SC_LOCK
      ret
    end
    mk = static MASTER
    kk = static KEK
    for i 0 32
      j = add i 80
      a = ld8 h j
      b = ld8 kk i
      c = xor a b
      st8 mk i c
    end
    call nes_tpm_do
    for i 0 4
      st64 kk i 0
    end
    call clear_pw
    call unlock_done
  else
    call clear_pw
    ex = add T_WRONG 1
    if eq rk 2
      ex = add T_RKTYPO 1
    end
    sc = SC_LOCK
    if ne lim 0
      d = add c 1
      if eq d lim
        ex = add T_LAST 1
      end
      if uge c lim
        call nes_erase
        ex = add T_ERASED 1
        sc = SC_SET1
      end
    end
    call sset S_ERR ex
    call sset S_SHAKE 12
    call sset S_SCR sc
  end
endfn

fn do_setup !hw
  rec = call sget S_REC
  if ne rec 0
    call do_repw
    ret
  end
  h = static HDR
  for i 0 64
    st64 h i 0
  end
  st64 h 0 MAGIC
  st64 h 1 KDF_ROUNDS
  st64 h 2 NSEC
  st64 h 3 0
  call gen_random h 32
  call kdf KDF_ROUNDS
  ; master key: fresh randomness, 32 bytes
  mk = static MASTER
  call gen_random mk 0
  call gen_random mk 16
  call nes_tpm_drop
  call nes_wrap 48
  ok = call ata_write 0 h
  st = call tpm_ready
  call sys_set SYS_TPM st
  call tpm_close
  call clear_pw
  call sset S_DONE 0
  call sset S_ERR 0
  call sset S_SCR SC_ENC
endfn

; encrypt up to 64 sectors per frame, then record progress in the header
fn enc_step !hw
  done = call sget S_DONE
  s = static SEC
  h = static HDR
  for i 0 64
    if ge done NSEC
      break
    end
    sec = add done 1
    lba = add VOL_LBA done
    ok = call ata_read lba s
    call crypt_sector sec
    ok = call ata_write lba s
    done = add done 1
  end
  ; the header says how far it is only when those sectors are on the drive
  call dsk_sync
  st64 h 3 done
  ok = call ata_write 0 h
  call sset S_DONE done
endfn

fn sig_ok sec:i64 !hw -> i64
  s = static SEC
  lba = add VOL_LBA sec
  lba = sub lba 1
  ok = call ata_read lba s
  if eq ok 0
    ret 0
  end
  call crypt_sector sec
  x = ld64 s 0
  if eq x VOLSIG
    ret 1
  end
  ret 0
endfn

; Quack: the NeSecure header
fn bed_check_header !hw
  s = static SEC
  ok = call ata_read 0 s
  x = ld64 s 0
  c1 = 0
  if eq x MAGIC
    a = ld64 s 2
    b = ld64 s 3
    ; the volume grows when NeOS puts its file system on it
    if uge a NSEC
      if eq b a
        c1 = 1
      end
    end
  end
  call sset S_C1 c1
endfn

; Gremlin: a volume NeFS lives in (header word 14 is 2) is checked block by block against its tags, by the kernel's storage
; code. A volume that is still as NeBoot sealed it: decrypt 64 sample sectors spread over it
fn bed_check_volume !hw
  h = static HDR
  f = ld64 h 14
  if eq f 2
    c3 = call os_vol_check
    call sset S_C3 c3
    ret
  end
  good = 0
  for i 0 64
    sec = mul i 64
    sec = add sec 1
    k = call sig_ok sec
    good = add good k
  end
  c3 = 0
  if eq good 64
    c3 = 1
  end
  call sset S_C3 c3
endfn

; Bedrock's own partition: read it and check it against the hash compiled into NeoBoot
fn bed_partition_ok !hw -> i64
  b = static BRIMG
  ok = call ata_read_n BR_LBA BR_SECTORS b
  if eq ok 0
    ret 0
  end
  call sha_buf b BR_BYTES
  r = call dig_eq BR_H0 BR_H1 BR_H2 BR_H3
  ret r
endfn

; ---------------------------------------------------------------- terminal
; make room for one more output line: returns its byte offset
; make room for one more 96-byte line (30 lines): returns its byte offset
; output goes to terminal tile S_TT (tile 0 is also Bedrock's trace). Its line count lives in this slot
fn tl_cnt_slot -> i64
  tt = call sget S_TT
  if eq tt 0
    ret S_TL
  end
  r = add S_TLC tt
  ret r
endfn

fn tslot -> i64
  tl = static TL
  tt = call sget S_TT
  base = mul tt 2880
  cs = call tl_cnt_slot
  c = call sget cs
  if lt c 30
    c1 = add c 1
    call sset cs c1
    o = mul c 96
    o = add o base
    ret o
  end
  for i 0 29
    a = mul i 96
    a = add a base
    b = add a 96
    for j 0 96
      q = add b j
      x = ld8 tl q
      pp = add a j
      st8 tl pp x
    end
  end
  last = add base 2784
  for j 0 96
    pp = add last j
    st8 tl pp 0
  end
  ret last
endfn

fn tprint k:i64
  o = call tslot
  n = call ntext k
  tl = static TL
  tx = static NTXT
  for j 0 n
    c = ld8 tx j
    p = add o j
    st8 tl p c
  end
endfn

fn tprint_cmd
  o = call tslot
  tl = static TL
  tx = static NTXT
  n = call ntext T_PROMPT
  for j 0 n
    c = ld8 tx j
    p = add o j
    st8 tl p c
  end
  ti = static TIN
  for j 0 60
    c = ld8 ti j
    if eq c 0
      break
    end
    p = add o j
    p = add p n
    st8 tl p c
  end
endfn

fn tclear_in
  ti = static TIN
  for i 0 64
    st8 ti i 0
  end
endfn

fn tclear_all
  tl = static TL
  tt = call sget S_TT
  base = mul tt 2880
  for i 0 2880
    q = add base i
    st8 tl q 0
  end
  cs = call tl_cnt_slot
  call sset cs 0
endfn

fn term_enter
  call sset S_NT 1
  call sset S_FT 0
  call sset S_TKND 0
  call sset S_TT 0
  call tclear_in
  call tclear_all
  call tprint T_T1
  call tprint T_T2
endfn

fn term_exec !hw
  ti = static TIN
  w0 = ld64 ti 0
  w1 = ld64 ti 1
  call tprint_cmd
  call tclear_in
  if eq w0 0
    ret
  end
  if ne w1 0
    call tprint T_UNKNOWN
    ret
  end
  hit = 0
  if eq w0 0x706c6568
    call tprint T_THELP
    hit = 1
  end
  if eq w0 0x726576
    call tprint T_VER
    hit = 1
  end
  if eq w0 0x6576697264
    call tprint T_DRIVE1
    call tprint T_DRIVE2
    call tprint T_DRIVE3
    hit = 1
  end
  if eq w0 0x7261656c63
    call tclear_all
    hit = 1
  end
  if eq w0 0x756e656d
    call sset S_SCR SC_MENU
    hit = 1
  end
  if eq w0 0x74696c7073
    call tile_new 0
    hit = 1
  end
  if eq w0 0x73656c6966
    call tile_new 1
    hit = 1
  end
  if eq w0 0x65736f6c63
    call tile_close
    hit = 1
  end
  if eq w0 0x6b636f6c
    ; lock: wipe the key from memory and go back to NeSecure
    mk = static MASTER
    for i 0 32
      st8 mk i 0
    end
    call sset S_ERR 0
    call sset S_SCR SC_LOCK
    hit = 1
  end
  if eq w0 0x746f6f626572
    call sset S_SCR SC_OFF
    call sset S_ACT 2
    call sset S_TMR 0
    hit = 1
  end
  if eq w0 0x66666f7265776f70
    call sset S_SCR SC_OFF
    call sset S_ACT 1
    call sset S_TMR 0
    hit = 1
  end
  if eq hit 0
    call tprint T_UNKNOWN
  end
endfn

fn term_key key:i64
  ti = static TIN
  n = 0
  for i 0 40
    c = ld8 ti i
    if eq c 0
      break
    end
    n = add n 1
  end
  if eq key 8
    if gt n 0
      n = sub n 1
      st8 ti n 0
    end
    ret
  end
  if ge key 32
    if lt key 127
      if lt n 38
        st8 ti n key
      end
    end
  end
endfn

; ---------------------------------------------------------------- scene cache
; The heavy glass is drawn once per screen into SCN. Per frame only the small dynamic rectangle is restored from SCN,
; redrawn and presented, so typing stays responsive even though the blur is done in software.
const R_X 20
const R_Y 21
const R_W 22
const R_H 23
const S_LS 24
const S_LSEL 25
const S_LTK 26
const S_FORCE 27
const S_LP 28

fn rect x:i64 y:i64 w:i64 h:i64
  call sset R_X x
  call sset R_Y y
  call sset R_W w
  call sset R_H h
endfn

const S_PI 29
const S_FULL 30
const S_BROK 31
const S_RS 32
const S_SHELL 90
const S_XON 91
const S_XOK 92

static XROW 7680
fn xfade_fw a:i64 !hw
  fb = static FB
  old = static XOLD
  t = static XROW
  n = shr SW 1
  for r 0 SH
    b = mul r n
    for i 0 n
      k = add b i
      o = ld64 old k
      v = ld64 fb k
      v = call blend2 o v a
      st64 t i v
    end
    call fw_row t 0 r 0 SW
  end
endfn

; Cross-fade from the kept frame (XOLD) to FB straight onto the screen. FB is the retained scene (partial redraws build on it), so
; it is never blended in place; the blend is written to the display only.
fn xfade_present !hw
  a = call xfade_alpha
  call cur_mixed a
  lfb = mmio LFB
  fb = static FB
  old = static XOLD
  fw = call fw_on
  if ne fw 0
    ; line by line
    call xfade_fw a
    ret
  end
  w = call scr_w
  h = call scr_h
  for y 0 h
    row = mul y w
    g = call cur_gap y
    b = and g 0xffffffff
    e = shr g 32
    ; left of the pointer's place, then right of it
    x = 0
    for side 0 2
      for i x e
        k = add row i
        o = ld32 old k
        n = ld32 fb k
        v = call blend2 o n a
        st32 lfb k v
      end
      x = b
      e = w
    end
  end
endfn

; set the screen mode the frame was drawn for; 1 when it changed (the whole frame then has to be written)
fn screen_sync scr:i64 !hw -> i64
  w = SW
  h = SH
  if eq scr SC_NEOS
    sh = call sget S_SHELL
    if eq sh 1
      w = call gget G_W
      h = call gget G_H
    end
  end
  call gfx_size w h
  cw = call scr_w
  if eq w cw
    ret 0
  end
  call video_mode w h
  ret 1
endfn

; on the desktop SCN is not a scene cache: it mirrors the screen so that only changes are written
fn shadow_keep scr:i64 !hw
  sh = call sget S_SHELL
  if ne scr SC_NEOS
    sh = 0
  end
  ; not during the start-up animation: there SCN is the empty scene, and the comet must not become part of it
  if eq sh 1
    fb = static FB
    scn = static SCN
    call copy_frame scn fb
  end
endfn

; draw the static layer of a screen into FB, then cache it in SCN
fn build_static scr:i64 !hw
  fb = static FB
  base = static BASE
  call copy_frame fb base
  if eq scr SC_LOCK
    call pw_static 0
  end
  if eq scr SC_SET1
    call pw_static 1
  end
  if eq scr SC_SET2
    call pw_static 2
  end
  if eq scr SC_WORK
    act = call sget S_ACT
    call work_static act
  end
  if eq scr SC_ENC
    call enc_static
  end
  if eq scr SC_MENU
    sel = call sget S_SEL
    cd = call sget S_CD
    call menu_static sel cd
  end
  if eq scr SC_TERM
    call term_static
  end
  if eq scr SC_BED
    call bed_static
  end
  if eq scr SC_NEOS
    ; the dark that start-up rises out of (shell/flow.p)
    n = mul SW SH
    for i 0 n
      st32 fb i 0
    end
  end
  if eq scr SC_OFF
    dk = call fl_dark
    act = call sget S_ACT
    if ne dk 0
      ; the shell's own film of leaving has ended in the dark: nothing more to say
      n = mul SW SH
      for i 0 n
        st32 fb i 0
      end
    else
      if eq act 2
        call msg_static T_REBOOT T_BYE
      else
        call msg_static T_POWEROFF T_BYE
      end
    end
  end
  if eq scr SC_NODISK
    call msg_static T_NODISK T_NODISK2
  end
  scn = static SCN
  call copy_frame scn fb
endfn

; the desktop is on screen: give it a GPU when there is one, and start it again when the screen size changed. The size the GPU
; was started for is in GWH (width << 16 | height)
static GWH 8
fn gpu_sync !hw
  call screen_apply
  w = call gget G_W
  h = call gget G_H
  wh = shl w 16
  wh = or wh h
  s = static GWH
  old = ld64 s 0
  ; the whole screen is shown to others: the picture they get is made by the processor (apps/share.p)
  on = call share_cpu
  if ne on 0
    call gpu_leave 0
    ret
  end
  on = call gq_get 23
  if ne on 0
    if eq old wh
      ret
    end
    call gpu_stop 0
  end
  if eq old wh
    ret
  end
  st64 s 0 wh
  ok = call gpu_start
  c = add ok 48
  call putc 71
  call putc c
endfn

; leave the GPU: the desktop's last frame is in FB again and the VGA mode is set for it. failed: do not use it again
fn gpu_leave failed:i64 !hw
  on = call gq_get 23
  if eq on 0
    ret
  end
  call gpu_stop failed
  w = call gget G_W
  h = call gget G_H
  call video_mode w h
  fb = static FB
  call present fb
  s = static GWH
  if eq failed 0
    st64 s 0 0
  end
endfn

; draw the dynamic layer on top of the restored rectangle; sets R_* to what must be presented
fn draw_dyn scr:i64 ph:i64 !hw
  call rect 0 0 0 0
  if lt scr SC_ENC
    n = call pw_len
    call rect 690 494 540 110
    call restore 690 494 540 110
    call pw_dyn n ph
  end
  if eq scr SC_ENC
    d = call sget S_DONE
    p = mul d 100
    p = div p NSEC
    call rect 730 500 460 80
    call restore 730 500 460 80
    call enc_dyn p
  end
  if eq scr SC_MENU
    cd = call sget S_CD
    sel = call sget S_SEL
    call rect 556 370 808 486
    call restore 556 370 808 486
    call menu_rows sel cd
  end
  if eq scr SC_TERM
    call rect 0 45 1920 1035
    call restore 0 45 1920 1035
    call term_dyn ph
    call restore 1800 8 100 40
    call term_clock
    call urect 1800 8 100 40
  end
  if eq scr SC_BED
    call rect 60 220 1820 756
    call restore 60 220 1820 756
    call bed_dyn
    call trace_dyn
  end
  if eq scr SC_NEOS
    sh = call sget S_SHELL
    if eq sh 1
      call gpu_sync
      call scene_clock
      fb = static FB
      gpu = call gq_get 23
      if ne gpu 0
        ; the GPU reads the last frame's quads from this same memory: not a number may change until it has
        call gpu_idle
        call gq_begin
        call shell_draw fb
        call gq_end
      else
        call shell_draw fb
      end
      call rect 0 0 1920 1080
    end
  end
endfn

; grow the present rectangle R_* to cover x,y,w,h
fn urect x:i64 y:i64 w:i64 h:i64
  rw = call sget R_W
  if eq rw 0
    call rect x y w h
    ret
  end
  rx = call sget R_X
  ry = call sget R_Y
  rh = call sget R_H
  x1 = add rx rw
  y1 = add ry rh
  x2 = add x w
  y2 = add y h
  if lt x rx
    rx = x
  end
  if lt y ry
    ry = y
  end
  if gt x2 x1
    x1 = x2
  end
  if gt y2 y1
    y1 = y2
  end
  w1 = sub x1 rx
  h1 = sub y1 ry
  call rect rx ry w1 h1
endfn

; the comet box saved from last frame (slot base S_PB), restored and added to the present rectangle
fn prev_box_restore
  x0 = call sget S_PB
  b = add S_PB 1
  y0 = call sget b
  b = add S_PB 2
  x1 = call sget b
  b = add S_PB 3
  y1 = call sget b
  w = sub x1 x0
  h = sub y1 y0
  if gt w 0
    if gt h 0
      call restore x0 y0 w h
      call urect x0 y0 w h
    end
  end
endfn

fn box_keep
  for k 0 4
    a = add S_BB k
    v = call sget a
    b = add S_PB k
    call sset b v
  end
endfn

fn box_clear
  for k 0 4
    b = add S_PB k
    call sset b 0
  end
endfn

; ramp of t over [t0, t1) onto [0, top]
fn tween t:i64 t0:i64 t1:i64 top:i64 -> i64
  if le t t0
    ret 0
  end
  if ge t t1
    ret top
  end
  r = sub t t0
  r = mul r top
  d = sub t1 t0
  r = div r d
  ret r
endfn

; one frame of the Lava Lamp Liquid start-up. Time is real: ticks of 2^25 TSC cycles since NeOS was chosen.
;   0-104   a cherry comet sweeps in round the screen and lands on the pour point
;   84-150  the abstract (flat) logo is inked from there along the tube
;   130-240 it morphs into the clear glass, the glass arriving along the same path
;   230-620 the cherry liquid is pumped in and round the logo: that is the loader. It keeps flowing afterwards.
;   250-300 the NeOS / OPERATING SYSTEM lockup fades in
fn neos_frame !hw
  t0 = call sget S_T0
  t = call tick_now
  t = sub t t0
  call prev_box_restore
  call box_clear
  if ge t 84
    call restore L_X L_Y L_W L_H
    call urect L_X L_Y L_W L_H
    fd = call tween t 84 150 70000
    rv = call tween t 130 240 70000
    fr = call tween t 230 620 68000
    ; pumping: the liquid surges forward in beats on top of a steady drift
    s = mul t 22
    s = call fx_sin s
    if lt s 0
      s = sub 0 s
    end
    ph = mul t 210
    pump = mul t 40
    s2 = sar s 1
    pump = add pump s2
    ph = add ph pump
    du = call tween t 560 700 30000
    du = add du 38000
    call lava_draw fd rv fr ph du
  end
  if lt t 104
    head = call tween t 0 90 899
    n = 110
    if gt t 90
      n = sub 104 t
      n = mul n 110
      n = div n 14
    end
    if gt n 0
      call comet_box head n
      x0 = call sget S_BB
      b = add S_BB 1
      y0 = call sget b
      b = add S_BB 2
      x1 = call sget b
      b = add S_BB 3
      y1 = call sget b
      w = sub x1 x0
      h = sub y1 y0
      if lt t 84
        call restore x0 y0 w h
      end
      call comet head n
      call urect x0 y0 w h
      call box_keep
    end
  end
  if ge t 250
    lk = call sget S_PI
    if ne lk -1
      a = call tween t 250 300 256
      call restore 600 716 720 190
      call urect 600 716 720 190
      lift = sub 256 a
      lift = shr lift 4
      hw = shr I_WM_W 1
      x = sub 960 hw
      y = add 736 lift
      call img I_WM x y I_WM_W I_WM_H a
      hw = shr I_OPS_W 1
      x = sub 960 hw
      y = add 852 lift
      call img I_OPS x y I_OPS_W I_OPS_H a
      if ge t 300
        call sset S_PI -1
      end
    end
  end
endfn

fn pw_screen_key key:i64 scr:i64 !hw
  if eq scr SC_LOCK
    e = call pw_key key
    if eq e 1
      n = call pw_len
      if gt n 0
        call sset S_SCR SC_WORK
        call sset S_ACT 1
        call sset S_ERR 0
      end
    end
    ret
  end
  if eq scr SC_SET1
    e = call pw_key key
    if eq e 1
      n = call pw_len
      if lt n 8
        ex = add T_MIN 1
        call sset S_ERR ex
        call sset S_SHAKE 12
      else
        p = static PW
        q = static PW2
        for i 0 64
          c = ld8 p i
          st8 q i c
        end
        call sset S_ERR 0
        n0 = static PWN
        st64 n0 1 n
        st64 n0 0 0
        for i 0 64
          st8 p i 0
        end
        call sset S_SCR SC_SET2
      end
    end
    ret
  end
  if eq scr SC_SET2
    e = call pw_key key
    if eq e 1
      p = static PW
      q = static PW2
      n0 = static PWN
      n = ld64 n0 0
      m = ld64 n0 1
      same = 0
      if eq n m
        same = call bufeq p q 64
      end
      if eq same 1
        call sset S_SCR SC_WORK
        call sset S_ACT 2
        call sset S_ERR 0
      else
        call clear_pw
        ex = add T_MISMATCH 1
        call sset S_ERR ex
        call sset S_SHAKE 12
        call sset S_SCR SC_SET1
      end
    end
    ret
  end
endfn

; the menus of NeBoot read the arrows as 200 up, 201 down, 202 left, 203 right; the desktop and its apps as 200 left, 201 right,
; 202 up, 203 down
fn shell_arrows key:i64 -> i64
  if eq key 200
    ret 202
  end
  if eq key 201
    ret 203
  end
  if eq key 202
    ret 200
  end
  if eq key 203
    ret 201
  end
  ret key
endfn

fn handle_key key:i64 !hw
  scr = call sget S_SCR
  if ne key 10
    call sset S_ERR 0
  end
  if lt scr SC_ENC
    call pw_screen_key key scr
    ret
  end
  if eq scr SC_MENU
    cd = call sget S_CD
    if gt cd 0
      call sset S_CD -1
    end
    sel = call sget S_SEL
    if eq key 200
      if gt sel 0
        sel = sub sel 1
      end
    end
    if eq key 201
      if lt sel 3
        sel = add sel 1
      end
    end
    if eq key 204
      sel = 1
      key = 10
    end
    call sset S_SEL sel
    if eq key 10
      call menu_go sel
    end
    ret
  end
  if eq scr SC_TERM
    call term_handle key
    ret
  end
  if eq scr SC_BED
    if eq key 27
      call bed_leave
      call sset S_SCR SC_MENU
      ret
    end
    st0 = call sget S_BST
    if lt st0 8
      ret
    end
    bs = call sget S_BSEL
    ; from the left: Put files back (2), Check again (1), Start NeOS (0)
    if eq key 202
      if lt bs 2
        bs = add bs 1
      end
    end
    if eq key 203
      if gt bs 0
        bs = sub bs 1
      end
    end
    if eq key 9
      bs = add bs 1
      if gt bs 2
        bs = 0
      end
    end
    call sset S_BSEL bs
    if eq key 10
      if eq bs 0
        call bed_leave
        call neos_enter
      end
      if eq bs 1
        call brep_set 2 0
        call bed_enter
      end
      if eq bs 2
        ; asked for, or called off again: it happens when NeOS starts (shell/persist.p snap_boot), and Start NeOS is the yes
        w = call brep_get 2
        w = xor w 1
        call brep_set 2 w
        if eq w 1
          call sset S_BSEL 0
          call tprint T_TR13
        end
        call sset S_LS 255
      end
    end
    ret
  end
  if eq scr SC_NEOS
    sh = call sget S_SHELL
    if eq sh 1
      ; the NeOS shell owns the keyboard now
      md = call kbd_mods
      key = call shell_arrows key
      call shell_event 4 key md
      ret
    end
    if eq key 27
      call sset S_SEL 0
      call sset S_CD -1
      call sset S_SCR SC_MENU
    end
    ret
  end
endfn

fn menu_go sel:i64 !hw
  call sset S_TMR 0
  if eq sel 0
    call neos_enter
  end
  if eq sel 1
    call bed_enter
  end
  if eq sel 2
    call term_enter
    call sset S_SCR SC_TERM
  end
  if eq sel 3
    call sset S_ACT 1
    call sset S_SCR SC_OFF
  end
endfn

fn neos_enter !hw
  call sset S_SHELL 0
  call sset S_TMR 0
  call sset S_PI 0
  t = call tick_now
  call sset S_T0 t
  call box_clear
  call sset S_SCR SC_NEOS
endfn

fn bed_enter !hw
  call vega_init
  call sset S_TT 0
  call tclear_all
  call sset S_TMR 0
  call sset S_BST 0
  call sset S_BSEL 0
  call sset S_C1 0
  call sset S_C3 0
  ok = call bed_partition_ok
  call sset S_BROK ok
  call ata_ro 1
  if eq ok 1
    call tprint T_TR1
  end
  rp = call brep_get 0
  if eq rp 1
    call tprint T_TR12
  else
    call tprint T_TR2
  end
  call sset S_SCR SC_BED
  call sset S_LS 255
  call sset S_FULL 1
endfn

fn bed_leave
  call ata_ro 0
endfn

; Bedrock's responders, one stage at a time (stage 2i+1 = responder i working, 2i+2 = done)
fn bed_tick !hw
  t = call sget S_TMR
  st0 = call sget S_BST
  nx = st0
  if eq st0 0
    if gt t 40
      nx = 1
    end
  end
  if eq st0 1
    if gt t 150
      call bed_check_header
      call tprint T_TR3
      call tprint T_TR4
      nx = 3
    end
  end
  if eq st0 3
    if gt t 260
      call bed_check_volume
      ok = call sget S_C3
      if eq ok 1
        call tprint T_TR5
      else
        call tprint T_TR9
      end
      nx = 5
    end
  end
  if eq st0 5
    if gt t 380
      rp = call brep_get 0
      if eq rp 1
        ; the one repair Bedrock makes by itself: the system's own slot, written again from the slot that GRUB has just checked.
        ; Debug console, for the tests: 'H' and what came of it
        r = call upd_heal
        outb 0xe9 72
        c = add r 48
        outb 0xe9 c
        if eq r 1
          call brep_set 0 2
          call tprint T_TR10
        else
          call brep_set 0 3
          call tprint T_TR11
        end
      else
        ; the repair agent tries to touch the drive: the read-only partition refuses
        h = static HDR
        w = call ata_write 0 h
        if eq w 0
          call tprint T_TR8
        end
        call tprint T_TR6
      end
      nx = 7
    end
  end
  if eq st0 7
    if gt t 480
      call tprint T_TR7
      nx = 8
    end
  end
  if eq st0 8
    ag = call vg_get 14
    if eq ag 0
      if gt t 560
        ok = call vega_present
        if ne ok 0
          c1 = call sget S_C1
          c3 = call sget S_C3
          c4 = call sget S_BROK
          call vega_bed_start c1 c3 c4
          call vg_set 14 1
        else
          call vg_set 14 2
        end
      end
    end
    if eq ag 1
      ; Quack asks the local model about the checks, one token per tick; the answer scrolls into the trace
      call vega_tick
      call vega_bed_pump 0
      call sset S_FORCE 1
      bz = call vega_busy
      if eq bz 0
        call vega_bed_pump 1
        call vg_set 14 2
      end
    end
  end
  if ne nx st0
    call sset S_BST nx
    call sset S_FORCE 1
  end
  ; after a repair nobody asked for, NeOS starts as nobody asked either: the verdict stands for a few seconds first. Once only
  if eq nx 8
    rp = call brep_get 0
    go = call brep_get 1
    if ne rp 0
      if eq go 0
        if gt t 760
          call brep_set 1 1
          call bed_leave
          call neos_enter
        end
      end
    end
  end
endfn

; 1 when a new 32 ms tick has begun
fn pulse !hw -> i64
  t = call tick_now
  l = call sget S_LP
  if eq t l
    ret 0
  end
  call sset S_LP t
  ret 1
endfn

fn tick_tmr pl:i64
  if eq pl 1
    tm = call sget S_TMR
    tm = add tm 1
    call sset S_TMR tm
  end
endfn

fn work_step !hw
  pl = call pulse
  scr = call sget S_SCR
  if eq scr SC_WORK
    w = call sget S_BUSY
    if eq w 0
      call sset S_BUSY 1
      ret
    end
    call sset S_BUSY 0
    act = call sget S_ACT
    if eq act 1
      call do_unlock
    else
      call do_setup
    end
    ret
  end
  if eq scr SC_ENC
    d = call sget S_DONE
    if lt d NSEC
      call enc_step
    else
      call tick_tmr pl
      tm = call sget S_TMR
      if gt tm 24
        call menu_enter
      end
    end
    ret
  end
  if eq scr SC_MENU
    cd = call sget S_CD
    if gt cd 0
      ; count real seconds off the CMOS clock, so the 5 s auto-boot is 5 s however fast the machine draws
      rs = call rtc_sec
      lrs = call sget S_RS
      if ne rs lrs
        call sset S_RS rs
        cd = sub cd 1
        call sset S_CD cd
        call sset S_FORCE 1
        if eq cd 0
          call neos_enter
        end
      end
    end
    ret
  end
  if eq scr SC_NEOS
    sh = call sget S_SHELL
    if eq sh 1
      call shell_tick
      call pst_tick
      ; a picture is drawn when one is wanted (shell/scene.p, "when the desktop rests"); before, every round drew one
      hand = call sget S_FORCE
      now = call mo_real
      w = call rs_want now hand
      call sset S_FORCE w
      ret
    end
    if eq pl 1
      call tick_tmr pl
      call sset S_FORCE 1
    end
    ; the start-up has played: hand over to the NeOS shell
    t0 = call sget S_T0
    t = call tick_now
    t = sub t t0
    if ge t 0
      ; the shell plays the start-up itself, over its live background (shell/flow.p), out of the dark
      call shell_init
      ; the pointer is where the lock screen left it: what is under it there says its shape until it moves
      m = static MST
      v = ld64 m M_X
      call gset G_MX v
      v = ld64 m M_Y
      call gset G_MY v
      call pst_boot
      call xfade_init
      call fl_begin FL_START
      call sset S_SHELL 1
      call sset S_FORCE 1
    end
    ret
  end
  if eq scr SC_BED
    if eq pl 1
      call tick_tmr pl
      call bed_tick
    end
    ret
  end
  if eq scr SC_OFF
    call tick_tmr pl
    tm = call sget S_TMR
    if gt tm 40
      act = call sget S_ACT
      if eq act 2
        call reboot
      else
        call poweroff
      end
    end
    ret
  end
endfn

fn menu_enter !hw
  call sset S_SCR SC_MENU
  call sset S_TMR 0
  call sset S_SEL 0
  call sset S_CD 6
  rs = call rtc_sec
  call sset S_RS rs
endfn

; the asset pack as tools/mkassets.py squeeze wrote it, from byte s of a to its front. Two words and then what follows: m << 16 | n and
; d, m words that stand there, and n words that stood d words back. 0 when it does not fit
fn unpack_assets a:buf s:i64 -> i64
  i = shr s 2
  o = 0
  end_i = shr ASSET_ROOM 2
  top = shr ASSET_BYTES 2
  while lt o top
    t = add i 2
    if gt t end_i
      ret 0
    end
    n = ld32 a i
    d = add i 1
    d = ld32 a d
    m = shr n 16
    n = and n 0xffff
    i = t
    t = add m n
    if eq t 0
      ret 0
    end
    t = add o t
    if gt t top
      ret 0
    end
    t = add i m
    if gt t end_i
      ret 0
    end
    for k 0 m
      v = ld32 a i
      st32 a o v
      i = add i 1
      o = add o 1
    end
    if ne n 0
      if eq d 0
        ret 0
      end
      if gt d o
        ret 0
      end
      for k 0 n
        t = sub o d
        v = ld32 a t
        st32 a o v
        o = add o 1
      end
    end
  end
  ret 1
endfn

; read the asset pack from the plain boot area, unpack it and check it against the hash compiled in
fn load_assets !hw -> i64
  a = static ASSETS
  n = mul ASSET_SECTORS 512
  s = sub ASSET_ROOM n
  b = slice a s n
  ok = call ata_read_n ASSET_LBA ASSET_SECTORS b
  if eq ok 0
    ret 0
  end
  ok = call unpack_assets a s
  if eq ok 0
    ret 0
  end
  call sha_buf a ASSET_BYTES
  r = call dig_eq ASSET_H0 ASSET_H1 ASSET_H2 ASSET_H3
  ret r
endfn

fn fail_screen !hw
  fb = static FB
  m = mul SW SH
  for i 0 m
    st32 fb i 0x5a0516
  end
  call fx_init SW SH
  call fx_font
  call fxset FX_INK 0xffffff
  call fxset FX_SCALE 4
  b = static TP
  st64 b 0 0x4146205445535341
  st64 b 1 0x2020202044454c49
  s = slice b 0 12
  call fx_text fb 80 80 s
  call present fb
  loop
    hlt
  end
endfn

; ---------------------------------------------------------------- pointer: mouse and trackpad
; Moves and clicks become the same events the keyboard makes, so every screen works with a pointer.

; the shell draws no pointer of its own here: the screen overlay (cursor_draw) does
fn cursor_in_fb -> i64
  ret 0
endfn

fn mouse_dispatch !hw
  m = static MST
  mv = ld64 m M_MV
  bt = ld64 m M_BT
  lb = ld64 m M_PB
  wh = ld64 m M_WH
  if ne wh 0
    st64 m M_WH 0
    scr = call sget S_SCR
    if eq scr SC_NEOS
      sh = call sget S_SHELL
      if eq sh 1
        call sset S_FORCE 1
        call shell_event 7 wh 0
      end
    end
  end
  if eq mv 0
    if eq bt lb
      ret
    end
  end
  st64 m M_MV 0
  st64 m M_PB bt
  x = ld64 m M_X
  y = ld64 m M_Y
  scr = call sget S_SCR
  down = and bt 1
  was = and lb 1
  if eq scr SC_NEOS
    sh = call sget S_SHELL
    if eq sh 1
      call sset S_FORCE 1
      if eq mv 1
        call shell_event 1 x y
      end
      if ne down was
        md = call kbd_mods
        call gset G_CMODS md
        if ne down 0
          call shell_event 2 x y
        else
          call shell_event 3 x y
        end
      end
      right = and bt 2
      wasr = and lb 2
      if ne right wasr
        if ne right 0
          call shell_event 5 x y
        end
      end
      ; the middle one, the wheel pressed: closes the tab it is on
      mid = and bt 4
      wasm = and lb 4
      if ne mid wasm
        if ne mid 0
          call shell_event 8 x y
        end
      end
      ret
    end
  end
  if lt scr SC_ENC
    if ne down was
      if ne down 0
        if ge x 740
          if lt x 1180
            if ge y 650
              if lt y 702
                call handle_key 10
                call sset S_FORCE 1
              end
            end
          end
        end
      end
    end
    ret
  end
  if eq scr SC_MENU
    if ge x 586
      if lt x 1334
        r = sub y 398
        if ge r 0
          i = udiv r 106
          rr = urem r 106
          if lt i 4
            if lt rr 92
              sel = call sget S_SEL
              if ne sel i
                call sset S_SEL i
                call sset S_CD -1
                call sset S_FORCE 1
              end
              if ne down was
                if ne down 0
                  call handle_key 10
                  call sset S_FORCE 1
                end
              end
            end
          end
        end
      end
    end
    ret
  end
  if eq scr SC_TERM
    if ne down was
      if ne down 0
        n = call sget S_NT
        for i 0 n
          call tile_geom i
          tx = call sget S_G
          ty = call sget 71
          tw = call sget 72
          th = call sget 73
          dx = sub x tx
          dy = sub y ty
          if ult dx tw
            if ult dy th
              call sset S_FT i
              call sset S_TT i
              call tclear_in
              call sset S_FORCE 1
            end
          end
        end
      end
    end
    ret
  end
  if eq scr SC_BED
    if ne down was
      if ne down 0
        st0 = call sget S_BST
        if ge st0 8
          bs = 2
          if gt y 880
            if lt y 952
              if gt x 752
                if lt x 954
                  bs = 1
                end
              end
              if gt x 964
                if lt x 1216
                  bs = 0
                end
              end
              if gt x 76
                if lt x 352
                  bs = 3
                end
              end
            end
          end
          if eq bs 3
            call sset S_BSEL 2
            call handle_key 10
            call sset S_FORCE 1
          end
          if lt bs 2
            call sset S_BSEL bs
            call handle_key 10
            call sset S_FORCE 1
          end
        end
      end
    end
  end
endfn

fn neboot_main -> i64 !hw
  fb = static FB
  base = static BASE
  bar = 0xf4000000
  fw = call fw_on
  if eq fw 0
    bar = call findlfb
  end
  if ne bar 0xf4000000
    call putc 33
    hlt
  end
  call video_init
  call keymap_init
  call mouse_init
  p = call ata_present
  if eq p 0
    call fail_screen
  end
  ok = call load_assets
  if eq ok 0
    call putc 88
    call fail_screen
  end
  call draw_base
  call copy_frame base fb
  call sset S_SEL 0
  h = static HDR
  ok = call ata_read 0 h
  m = ld64 h 0
  if eq m MAGIC
    call sset S_SCR SC_LOCK
    m = ld64 h 30
    if eq m RKMARK
      call sset S_RKHAS 1
    end
  else
    call sset S_SCR SC_SET1
  end
  call sset S_LS 255
  ; this system got as far as its first screen: the boot loader's count of starts that did not is taken off (boot/upd.p)
  ua = call upd_alive
  loop
    r0 = rdtsc
    p0 = call sget S_LP
    for i 0 64
      k = call kbd_poll
      if ne k 0
        call handle_key k
        call putc 107
        call sset S_FORCE 1
      end
    end
    call mouse_dispatch
    call nes_request
    sa = call sleep_asked
    if ne sa 0
      call power_do 3
    end
    pw = call gget G_POWER
    if eq pw 3
      call gset G_POWER 0
      call os_sleep
      pw = 0
    end
    if ne pw 0
      call gset G_POWER 0
      ; 1 restart, 2 shut down; the power screen wants 2 for restart, 1 for off
      act = 2
      if eq pw 2
        act = 1
      end
      call sset S_ACT act
      call sset S_TMR 0
      dk = call fl_dark
      if ne dk 0
        ; the film has been shown: off within a few ticks
        call sset S_TMR 36
      end
      call sset S_SCR SC_OFF
    end
    call tsc_check
    t = call ms_now
    call mo_clock_set t
    call work_step
    xon = call sget S_XON
    if ne xon 0
      call mo_step
    end
    scr = call sget S_SCR
    ; only the desktop is drawn by the GPU
    dk = call sget S_SHELL
    if ne scr SC_NEOS
      dk = 0
    end
    if eq dk 0
      call gpu_leave 0
    end
    sel = call sget S_SEL
    ls = call sget S_LS
    lsel = call sget S_LSEL
    full = call sget S_FULL
    if ne scr ls
      full = 1
    end
    if ne sel lsel
      call sset S_LSEL sel
      call sset S_FORCE 1
    end
    f = call sget S_FORCE
    sh = call sget S_SHAKE
    if gt sh 0
      f = 1
    end
    ; four times a second
    tk = call tsc_ms
    tk = shr tk 8
    ltk = call sget S_LTK
    if ne tk ltk
      call sset S_LTK tk
      ; only the caret screens blink; Bedrock pulses one icon; the clock follows
      if lt scr SC_ENC
        f = 1
      end
      if eq scr SC_TERM
        f = 1
      end
      if eq scr SC_BED
        if eq f 0
          if eq full 0
            py = call bed_pulse
            if ge py 0
              call present_rect 1150 py 52 52
            end
            hm = call rtc_hm
            call restore 1760 1006 150 50
            call clock_dyn hm
            call present_rect 1760 1006 150 50
          end
        end
      end
    end
    if eq scr SC_ENC
      f = 1
    end
    if eq full 1
      xok = call sget S_XOK
      if eq scr SC_WORK
        ; the password check stops everything at once: what it says has to be on the screen before, not after a fade
        xok = 0
      end
      if ne scr ls
        if eq xok 1
          ; a new screen: keep the frame that is showing and fade from it to the new one
          call xfade_keep
          call sset S_XON 2
        end
      end
      call build_static scr
      if ne scr ls
        mk = add scr 65
        call putc mk
      end
      call sset S_LS scr
      call sset S_LSEL sel
      call sset S_FULL 0
      f = 1
    end
    xon = call sget S_XON
    if ne xon 0
      f = 1
    end
    dif = 1
    if eq f 1
      ; a caret is there for half a second and away for half a second
      ph = shr tk 1
      ph = and ph 1
      call draw_dyn scr ph
      if eq scr SC_BED
        hm = call rtc_hm
        call restore 1760 1006 150 50
        call clock_dyn hm
      end
      gpu = call gq_get 23
      re = 0
      if ne gpu 0
        ; the GPU shows the frame itself, with its fade and the pointer
        call sset S_XON 0
        call sset S_XOK 1
        call gfx_size SW SH
        ok = call gpu_frame
        ; the screen is to stand still for a screenshot: there is a frame in memory only when the card gives it (shell/snip.p)
        g = call scg_grab
        if ne g 0
          if ne ok 0
            ok = call gpu_read
          end
          if ne ok 0
            call scg_frozen
          end
        end
        if eq ok 0
          call gpu_leave 1
          call sset S_FULL 1
        end
        call sset S_FORCE 0
        call putc 46
      else
      re = call screen_sync scr
      if eq re 1
        full = 1
        xon = 0
        call sset S_XON 0
      end
      rw = call sget R_W
      call cur_mixed 256
      if ne xon 0
        if eq xon 2
          ; first frame of a fade: start its clock and show it
          call xfade_arm
          call xfade_present
          call sset S_XON 3
        else
          if eq xon 3
            ; second frame: how long a round takes here is known now, and a slow machine gets a longer fade (shell/motion.p)
            call xfade_pace
            call sset S_XON 1
          end
          busy = call xfade_busy
          if eq busy 1
            call xfade_present
          else
            call sset S_XON 0
            call present fb
            call shadow_keep scr
          end
        end
      else
      if eq full 1
        call present fb
        call shadow_keep scr
        call sset S_XOK 1
      else
        desk = 0
        if eq scr SC_NEOS
          desk = call sget S_SHELL
        end
        if eq desk 1
          scn = static SCN
          dif = call present_diff fb scn
        else
        if gt rw 0
          rx = call sget R_X
          ry = call sget R_Y
          rh = call sget R_H
          call present_rect rx ry rw rh
        end
        if eq scr SC_BED
          call present_rect 1760 1006 150 50
        end
        end
      end
      end
      call sset S_FORCE 0
      call putc 46
      end
    end
    gpu = call gq_get 23
    if eq gpu 0
      scr = call sget S_SCR
      if eq scr SC_WORK
        ; the password check takes a moment and nothing else happens meanwhile
        call cur_set CU_WAIT
      else
        if ne scr SC_NEOS
          call cur_set CU_ARROW
        end
      end
      sh = call sget S_SHELL
      if ne scr SC_NEOS
        sh = 1
      end
      gw = call gf_win
      if ne gw 0
        sh = 0
      end
      if eq sh 0
        ; the start-up animation has the screen to itself
        call cursor_hide
      else
        call cursor_draw f
      end
    end
    sh = call sget S_SHAKE
    if gt sh 0
      sh = sub sh 1
      call sset S_SHAKE sh
    end
    ; a round that began a tick or drew something was work, any other only asked whether there was some
    p1 = call sget S_LP
    bz = 0
    if ne p1 p0
      bz = 1
    end
    if ne f 0
      bz = 1
    end
    if ne f 0
      now = call ms_now
      call rs_drew now dif
    end
    r1 = rdtsc
    r1 = sub r1 r0
    call sys_round r1 1
    r0 = rdtsc
    ; a pass of the language model that is waiting runs now, in a thread below this one (ai/model.p)
    call mdl_idle bz
    ; nothing was drawn: the processor rests until the next tick, a key or the pointer
    if eq f 0
      n = 1
      if eq dk 1
        n = call rs_nap
      end
      call host_nap n
    end
    r1 = rdtsc
    r1 = sub r1 r0
    call sys_round r1 0
  end
  ret 0
endfn
