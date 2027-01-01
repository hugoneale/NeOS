; NeOS's part in the trial start (docs/SECURITY.md, tools/mkgrub.py).
; GRUB starts a new system once, on trial, and says so on the command line: "slot=a" or "slot=b", and "trial". The state file on the boot
; partition (/boot/neos.env) still names the old slot as the system, so a new system that never gets as far as this file is gone at the
; next start. upd_confirm is called once the owner has signed in and the desktop is up: it writes the slot NeOS runs from into the state
; file, and from then on that slot is the system.
; The state file lies where the installer put it (install/inst.p): the boot partition is right in front of the NeOS drive (from sector
; 2048 when NeOS has the whole disk, anywhere when it was installed beside another system), and the file is its cluster 8.
; The partition has one of two sizes. From 0.15.0 it is 65536 sectors with clusters of 8 sectors, so that a slot holds 12,288,000
; bytes; before, it was 32768 sectors with clusters of 4, and a slot held 6,144,000. The numbers of the clusters are the same in both.
; Sectors are counted from the start of the boot partition; upd_at turns one into a sector of the disk, upd_cl a cluster into one.
const UPD_P1 0
const UPD_CENV 8

; UGEO: 0 the drive's first sector this was found out for, and 1 how many sectors a cluster has, as a shift: 2 or 3
static UGEO 16
static UGSEC 512

; 1 when sector p of the disk is the boot sector the installer writes at p, for clusters of 1 << sh sectors
fn upd_boot_at p:i64 sh:i64 -> i64 !hw
  s = static UGSEC
  r = call dsk_raw_read p s
  if eq r 0
    ret 0
  end
  x = ld64 s 0
  x = shr x 24
  y = ld32 s 2
  y = and y 0xffffff
  y = shl y 40
  x = or x y
  if ne x 0x54534e49534f454e
    ret 0
  end
  c = ld8 s 13
  w = shl 1 sh
  if ne c w
    ret 0
  end
  h = ld32 s 7
  if ne h p
    ret 0
  end
  ret 1
endfn

; the size of this drive's clusters. Looked for in the smaller partition first: its place lies inside the larger one, where a system
; file is and no boot sector, while the larger one's place can lie in another system's partition, with anything in it
fn upd_sh -> i64 !hw
  g = static UGEO
  d = static DSK
  b = ld64 d 2
  k = ld64 g 0
  if eq k b
    r = ld64 g 1
    if ne r 0
      ret r
    end
  end
  sh = 2
  if uge b 65536
    p = sub b 32768
    old = call upd_boot_at p 2
    if eq old 0
      p = sub b 65536
      new = call upd_boot_at p 3
      if ne new 0
        sh = 3
      end
    end
  end
  st64 g 0 b
  st64 g 1 sh
  ret sh
endfn

fn upd_at rel:i64 -> i64 !hw
  d = static DSK
  b = ld64 d 2
  sh = call upd_sh
  n = shl 8192 sh
  if ult b n
    b = add n 2048
  end
  b = sub b n
  r = add b rel
  ret r
endfn

; the first sector of cluster c, counted from the start of the partition: the clusters begin at sector 97 with number 2
fn upd_rel c:i64 -> i64 !hw
  sh = call upd_sh
  r = sub c 2
  r = shl r sh
  r = add r 97
  ret r
endfn

; and as a sector of the disk
fn upd_cl c:i64 -> i64 !hw
  r = call upd_rel c
  r = call upd_at r
  ret r
endfn
static UENV 1024
static USEC 512

; one sector of the boot partition, lba counted from its start
fn upd_raw wr:i64 lba:i64 b:buf -> i64 !hw
  lba = call upd_at lba
  if eq wr 0
    r = call dsk_raw_read lba b
    ret r
  end
  d = static DSK
  m = ld64 d 1
  if eq m 1
    r = call pio_write lba b
    ret r
  end
  if eq m 2
    r = call dsk_blk_rw 1 lba 1 b
    if eq r 0
      ret 1
    end
  end
  ret 0
endfn

; 0: slot a, 1: slot b
fn upd_slot -> i64
  r = call cmd_has 0x623d746f6c73 6
  ret r
endfn

fn upd_on_trial -> i64
  r = call cmd_has 0x6c61697274 5
  ret r
endfn

; the boot partition the installer made (its boot sector says "NEOSINST"): anything else is left alone
fn upd_layout_ok -> i64 !hw
  s = static USEC
  r = call upd_raw 0 UPD_P1 s
  if eq r 0
    ret 0
  end
  x = ld64 s 0
  x = shr x 24
  y = ld32 s 2
  y = and y 0xffffff
  y = shl y 40
  x = or x y
  if ne x 0x54534e49534f454e
    ret 0
  end
  ret 1
endfn

fn upd_line e:buf i:i64 v:i64 n:i64 -> i64 !hw
  for k 0 n
    sh = mul k 8
    ch = shr v sh
    ch = and ch 255
    st8 e i ch
    i = add i 1
  end
  ret i
endfn

; write GRUB's state file: "slot=" and the slot sys (0: a, 1: b), and when try is not 0 also "trial=" and the other slot.
; 1 when it is on the drive, 0 when the file is not where it should be or could not be written (then nothing was changed)
fn upd_env sys:i64 try:i64 -> i64 !hw
  e = static UENV
  e0 = slice e 0 512
  e1 = slice e 512 512
  el = call upd_rel UPD_CENV
  r = call upd_raw 0 el e0
  if eq r 0
    ret 0
  end
  x = ld64 e 0
  if ne x 0x4520425552472023
    ret 0
  end
  ; keep the lines of the heading (each starts with "# " and ends the line), then the words, then '#' to the end
  i = 0
  while ult i 512
    a = ld8 e i
    j = add i 1
    b = ld8 e j
    if ne a 35
      break
    end
    if ne b 32
      break
    end
    while ult i 512
      a = ld8 e i
      i = add i 1
      if eq a 10
        break
      end
    end
  end
  if ugt i 480
    ret 0
  end
  ; "slot=a\n" or "slot=b\n"
  v = 0x0a613d746f6c73
  if ne sys 0
    v = 0x0a623d746f6c73
  end
  i = call upd_line e i v 7
  if ne try 0
    ; "trial=b\n" or "trial=a\n": the other slot
    v = 0x0a623d6c61697274
    if ne sys 0
      v = 0x0a613d6c61697274
    end
    i = call upd_line e i v 8
  end
  while ult i 1024
    st8 e i 35
    i = add i 1
  end
  el = call upd_rel UPD_CENV
  r = call upd_raw 1 el e0
  if eq r 0
    ret 0
  end
  l = add el 1
  r = call upd_raw 1 l e1
  if eq r 0
    ret 0
  end
  call dsk_sync
  ret 1
endfn

; 0: nothing to confirm (no trial, or NeOS runs from a disc), 1: this slot is now the system, 2: the state file is not where it should be
; or could not be written, and nothing was changed
fn upd_confirm -> i64 !hw
  t = call upd_on_trial
  if eq t 0
    ret 0
  end
  rm = call ram_on
  if ne rm 0
    ret 0
  end
  r = call upd_layout_ok
  if eq r 0
    ret 2
  end
  sl = call upd_slot
  r = call upd_env sl 0
  if eq r 0
    ret 2
  end
  ret 1
endfn

; ---- an update, written by NeOS itself into the slot it does not run from ----
; The package (tools/mkupdate.py) lies raw at the start of a drive of its own, a USB stick for now; later the same package can come over
; the network. Nothing in it is believed before its heading is checked against the update key this system was built with
; (build/updkey.p, Ed25519), and the heading names the build number, the length and the SHA-512 of the system file. So a package from
; anyone else, an older system offered again, and a package cut short or changed on the way are all refused before a sector is
; written. What is written goes only to the other slot; the slot NeOS runs from and the owner's files are not touched. Then the state
; file says "try the other slot once" and the rest is the trial start above: GRUB checks its own signature on the new system, and a
; system that does not get as far as the desktop is gone at the next start.
; Heading: 0 "NEOSUPD1", 8 build number, 16 bytes of the system file, 24 bytes of its OpenPGP signature, 32 its SHA-512,
; 96 the Ed25519 signature of bytes 0 to 95, 160 the OpenPGP signature. The system file starts at sector 2.
const UPD_DIR 97
; clusters of the two systems and of their signatures, and how many clusters a slot has
const UPD_CA 10
const UPD_CB 3010
const UPD_CSA 6
const UPD_CSB 7
const UPD_CLS 3000
const UPD_MAXSIG 864
static UHD 1024
static UBUF 8192
static UCTX 224
static UDG 64
static UKEY 32
static USIG 2048
static UDIR 512

; the most bytes a slot of this drive holds
fn upd_most -> i64 !hw
  sh = call upd_sh
  sh = add sh 9
  r = shl UPD_CLS sh
  ret r
endfn

; the drive with a package on it, or -1; the heading is then in UHD
fn upd_find -> i64 !hw
  g = static GDEV
  me = ld64 g 0
  h = static UHD
  n = call blk_count
  for d 0 n
    if ne d me
      r = call blk_rw d 0 0 2 h
      if eq r 0
        x = ld64 h 0
        if eq x 0x31445055534f454e
          ret d
        end
      end
    end
  end
  ret -1
endfn

; SHA-512 of the first len bytes that start at sector lba of drive d into UDG; when out is not 0 every sector read is also written to
; the system drive from sector out on. 1 when all of it could be read (and written)
fn upd_pass d:i64 lba:i64 len:i64 out:i64 -> i64 !hw
  b = static UBUF
  ba = addr b
  c = static UCTX
  ca = addr c
  dg = static UDG
  da = addr dg
  call sha5_init ca
  done = 0
  while ult done len
    left = sub len done
    nb = 8192
    if ult left nb
      nb = left
    end
    ns = add nb 511
    ns = shr ns 9
    if ult nb 8192
      ; the end of the file: what follows it in its last sector is written as zeros, whatever the package holds there
      for i 0 1024
        st64 b i 0
      end
    end
    r = call blk_rw d 0 lba ns b
    if ne r 0
      ret 0
    end
    if ult nb 8192
      i = nb
      while ult i 8192
        st8 b i 0
        i = add i 1
      end
    end
    call sha5_update ca ba nb
    if ne out 0
      r = call dsk_blk_rw 1 out ns b
      if ne r 0
        ret 0
      end
      out = add out ns
    end
    lba = add lba ns
    done = add done nb
  end
  call sha5_final ca da
  ret 1
endfn

; is UDG the SHA-512 the heading names?
fn upd_hash_ok -> i64 !hw
  h = static UHD
  dg = static UDG
  r = 1
  for i 0 8
    j = add i 4
    x = ld64 h j
    y = ld64 dg i
    if ne x y
      r = 0
    end
  end
  ret r
endfn

; 1: the new system is in the other slot and will be tried at the next start
; 2: no drive with an update on it          3: the update is not signed with this system's update key
; 4: it is not newer than this system       5: its heading makes no sense, or this drive is not laid out as the installer does it
; 6: it could not be read or written to the end (the other slot may hold part of it; this system is untouched and stays the system)
; 7: it is not the file its heading names   8: NeOS does not run from an installed drive
; 9: it is larger than a slot of this drive, which was set up by a NeOS before 0.15.0
fn upd_apply -> i64 !hw
  rm = call ram_on
  if ne rm 0
    ret 8
  end
  ds = static DSK
  m = ld64 ds 1
  if ne m 2
    ret 8
  end
  r = call upd_layout_ok
  if eq r 0
    ret 5
  end
  d = call upd_find
  if uge d BLK_MAX
    ret 2
  end
  h = static UHD
  ha = addr h
  sa = add ha 96
  k = static UKEY
  call upd_pubkey k
  ka = addr k
  r = call ed25519_verify sa ha 96 ka
  if ne r 1
    ret 3
  end
  num = ld64 h 1
  len = ld64 h 2
  sl = ld64 h 3
  if ule num UPD_VERSION
    ret 4
  end
  if eq len 0
    ret 5
  end
  most = call upd_most
  if ugt len most
    ret 9
  end
  if eq sl 0
    ret 5
  end
  if ugt sl UPD_MAXSIG
    ret 5
  end
  ; the other slot and its two lines in /boot: they must name the clusters the installer gave them
  cur = call upd_slot
  slot = call upd_cl UPD_CB
  sig = call upd_cl UPD_CSB
  ek = 6
  es = 9
  ck = 3010
  cs = 7
  if ne cur 0
    slot = call upd_cl UPD_CA
    sig = call upd_cl UPD_CSA
    ek = 3
    es = 5
    ck = 10
    cs = 6
  end
  dr = static UDIR
  r = call upd_raw 0 UPD_DIR dr
  if eq r 0
    ret 6
  end
  i = mul ek 16
  i = add i 13
  x = ld16 dr i
  if ne x ck
    ret 5
  end
  i = mul es 16
  i = add i 13
  x = ld16 dr i
  if ne x cs
    ret 5
  end
  ; first the whole file as the package drive gives it, and nothing is written
  r = call upd_pass d 2 len 0
  if eq r 0
    ret 6
  end
  r = call upd_hash_ok
  if eq r 0
    ret 7
  end
  ; then into the other slot, and what counts is what can be read back from there: a drive that answers differently the second time,
  ; or a sector that did not take, ends here
  r = call upd_pass d 2 len slot
  if eq r 0
    ret 6
  end
  call dsk_sync
  g = static GDEV
  me = ld64 g 0
  r = call upd_pass me slot len 0
  if eq r 0
    ret 6
  end
  r = call upd_hash_ok
  if eq r 0
    ret 6
  end
  ; the signature GRUB will check, and the two lengths in /boot
  sg = static USIG
  for i 0 256
    st64 sg i 0
  end
  for i 0 sl
    j = add i 160
    x = ld8 h j
    st8 sg i x
  end
  r = call dsk_blk_rw 1 sig 4 sg
  if ne r 0
    ret 6
  end
  i = mul ek 8
  i = add i 7
  st32 dr i len
  i = mul es 8
  i = add i 7
  st32 dr i sl
  r = call upd_raw 1 UPD_DIR dr
  if eq r 0
    ret 6
  end
  call dsk_sync
  ; last: try the other slot once. Until this is on the drive, the next start is the system that runs now and nothing else
  r = call upd_env cur 1
  if eq r 0
    ret 6
  end
  ret 1
endfn

; ---- a damaged slot, mended ----
; When the system's own slot is missing or fails its signature, GRUB starts the other one and says "fallback". The PC works, but it has
; one good system left where it had two. Once the owner is signed in, NeOS writes the slot it runs from (which GRUB has just checked)
; over the damaged one, with its signature and its length, and reads it back. The owner's files are not touched.
; 0: nothing to mend   1: both slots are whole again   2: it could not be done, and nothing depends on it: this slot still starts
static UDG2 64
; ---- the watchdog of the start ----
; GRUB counts in the state file how often the system was started without getting as far as its first screen ("tries=1", then
; "tries=2"). With two such starts behind it, GRUB starts the other slot instead and says "watchdog"; NeOS then puts the slot that
; does not start back from the one that does, as for a damaged one. upd_alive takes the count off: it is called when the first
; screen is built, before anyone has typed anything, so a PC that is switched off at the password counts as started.
; 1 when a count was taken off, 0 when there was none or the file is not where it should be (then nothing was written)
fn upd_alive -> i64 !hw
  rm = call ram_on
  if ne rm 0
    ret 0
  end
  r = call upd_layout_ok
  if eq r 0
    ret 0
  end
  e = static UENV
  e0 = slice e 0 512
  e1 = slice e 512 512
  el = call upd_rel UPD_CENV
  r = call upd_raw 0 el e0
  if eq r 0
    ret 0
  end
  l = add el 1
  r = call upd_raw 0 l e1
  if eq r 0
    ret 0
  end
  x = ld64 e 0
  if ne x 0x4520425552472023
    ret 0
  end
  ; the line "tries=...": at the start of a line, up to and with its end
  at = -1
  for i 1 1000
    j = sub i 1
    p = ld8 e j
    if eq p 10
      same = 1
      for k 0 6
        j = add i k
        c = ld8 e j
        sh = mul k 8
        w = shr 0x3d7365697274 sh
        w = and w 255
        if ne c w
          same = 0
        end
      end
      if ne same 0
        if lt at 0
          at = i
        end
      end
    end
  end
  if lt at 0
    ret 0
  end
  en = at
  while ult en 1024
    c = ld8 e en
    en = add en 1
    if eq c 10
      break
    end
  end
  ; what follows moves up, and '#' fills the end, as GRUB keeps the file
  n = sub en at
  i = at
  while ult i 1024
    j = add i n
    c = 35
    if ult j 1024
      c = ld8 e j
    end
    st8 e i c
    i = add i 1
  end
  el = call upd_rel UPD_CENV
  r = call upd_raw 1 el e0
  if eq r 0
    ret 0
  end
  r = call upd_raw 1 l e1
  if eq r 0
    ret 0
  end
  call dsk_sync
  ret 1
endfn

static UHL 8
; 1 when this start came from the spare slot ("fallback": the system's own is damaged; "watchdog": it did not start twice) and
; the system's own has not been put back yet
fn upd_heal_due -> i64 !hw
  fb = call cmd_has 0x6b6361626c6c6166 8
  if eq fb 0
    fb = call cmd_has 0x676f646863746177 8
  end
  if eq fb 0
    ret 0
  end
  rm = call ram_on
  if ne rm 0
    ret 0
  end
  u = static UHL
  d = ld64 u 0
  if ne d 0
    ret 0
  end
  ret 1
endfn

fn upd_heal -> i64 !hw
  fb = call upd_heal_due
  if eq fb 0
    ret 0
  end
  r = call upd_heal_do
  if eq r 1
    u = static UHL
    st64 u 0 1
  end
  ret r
endfn

fn upd_heal_do -> i64 !hw
  ds = static DSK
  m = ld64 ds 1
  if ne m 2
    ret 2
  end
  r = call upd_layout_ok
  if eq r 0
    ret 2
  end
  ; this slot: a unless the command line says b
  cur = call upd_slot
  from = call upd_cl UPD_CA
  fsig = call upd_cl UPD_CSA
  fk = 3
  fs = 5
  fck = 10
  fcs = 6
  to = call upd_cl UPD_CB
  tsig = call upd_cl UPD_CSB
  tk = 6
  ts = 9
  tck = 3010
  tcs = 7
  if ne cur 0
    from = call upd_cl UPD_CB
    fsig = call upd_cl UPD_CSB
    fk = 6
    fs = 9
    fck = 3010
    fcs = 7
    to = call upd_cl UPD_CA
    tsig = call upd_cl UPD_CSA
    tk = 3
    ts = 5
    tck = 10
    tcs = 6
  end
  dr = static UDIR
  r = call upd_raw 0 UPD_DIR dr
  if eq r 0
    ret 2
  end
  ; all four lines of /boot must name the clusters the installer gave them
  ok = 1
  i = mul fk 16
  i = add i 13
  x = ld16 dr i
  if ne x fck
    ok = 0
  end
  i = mul fs 16
  i = add i 13
  x = ld16 dr i
  if ne x fcs
    ok = 0
  end
  i = mul tk 16
  i = add i 13
  x = ld16 dr i
  if ne x tck
    ok = 0
  end
  i = mul ts 16
  i = add i 13
  x = ld16 dr i
  if ne x tcs
    ok = 0
  end
  if eq ok 0
    ret 2
  end
  i = mul fk 8
  i = add i 7
  len = ld32 dr i
  i = mul fs 8
  i = add i 7
  sl = ld32 dr i
  if eq len 0
    ret 2
  end
  most = call upd_most
  if ugt len most
    ret 2
  end
  if ugt sl 2048
    ret 2
  end
  g = static GDEV
  me = ld64 g 0
  r = call upd_pass me from len to
  if eq r 0
    ret 2
  end
  call dsk_sync
  dg = static UDG
  d2 = static UDG2
  for i 0 8
    x = ld64 dg i
    st64 d2 i x
  end
  r = call upd_pass me to len 0
  if eq r 0
    ret 2
  end
  for i 0 8
    x = ld64 dg i
    y = ld64 d2 i
    if ne x y
      ok = 0
    end
  end
  if eq ok 0
    ret 2
  end
  sg = static USIG
  r = call dsk_blk_rw 0 fsig 4 sg
  if ne r 0
    ret 2
  end
  r = call dsk_blk_rw 1 tsig 4 sg
  if ne r 0
    ret 2
  end
  i = mul tk 8
  i = add i 7
  st32 dr i len
  i = mul ts 8
  i = add i 7
  st32 dr i sl
  r = call upd_raw 1 UPD_DIR dr
  if eq r 0
    ret 2
  end
  call dsk_sync
  ret 1
endfn
