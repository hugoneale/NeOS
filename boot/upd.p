; NeOS's part in the trial start (docs/SECURITY.md, tools/mkgrub.py).
; GRUB starts a new system once, on trial, and says so on the command line: "slot=a" or "slot=b", and "trial". The state file on the boot
; partition (/boot/neos.env) still names the old slot as the system, so a new system that never gets as far as this file is gone at the
; next start. upd_confirm is called once the owner has signed in and the desktop is up: it writes the slot NeOS runs from into the state
; file, and from then on that slot is the system.
; The state file lies where the installer put it (install/inst.p): the boot partition starts at sector 2048, the file is its cluster 8.
const UPD_P1 2048
const UPD_ENV 2169
static UENV 1024
static USEC 512

fn upd_raw wr:i64 lba:i64 b:buf -> i64 !hw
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
  ; the boot partition the installer made, and GRUB's state file in it: anything else is left alone
  s = static USEC
  r = call upd_raw 0 UPD_P1 s
  if eq r 0
    ret 2
  end
  x = ld64 s 0
  x = shr x 24
  y = ld32 s 2
  y = and y 0xffffff
  y = shl y 40
  x = or x y
  if ne x 0x54534e49534f454e
    ret 2
  end
  e = static UENV
  e0 = slice e 0 512
  e1 = slice e 512 512
  r = call upd_raw 0 UPD_ENV e0
  if eq r 0
    ret 2
  end
  x = ld64 e 0
  if ne x 0x4520425552472023
    ret 2
  end
  ; keep the lines of the heading (each starts with "# " and ends the line), then the one word, then '#' to the end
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
  if ugt i 500
    ret 2
  end
  ; "slot=a\n" or "slot=b\n"
  sl = call upd_slot
  v = 0x0a613d746f6c73
  if ne sl 0
    v = 0x0a623d746f6c73
  end
  for k 0 7
    sh = mul k 8
    ch = shr v sh
    ch = and ch 255
    st8 e i ch
    i = add i 1
  end
  while ult i 1024
    st8 e i 35
    i = add i 1
  end
  r = call upd_raw 1 UPD_ENV e0
  if eq r 0
    ret 2
  end
  l = add UPD_ENV 1
  r = call upd_raw 1 l e1
  if eq r 0
    ret 2
  end
  call dsk_sync
  ret 1
endfn
