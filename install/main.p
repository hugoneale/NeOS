; Installer screens and entry point.
fn kind_name k:i64 !hw
  if eq k 1
    call is_T_K1
  end
  if eq k 2
    call is_T_K2
  end
  if eq k 3
    call is_T_K3
  end
  if eq k 4
    call is_T_K4
  end
  if eq k 7
    call is_T_K7
  end
endfn

fn size_print sec:i64 !hw
  mib = shr sec 11
  if uge mib 4096
    g = shr mib 10
    call cdec g
    call is_T_GIB
  else
    call cdec mib
    call is_T_MIB
  end
endfn

fn disk_line i:i64 !hw
  call cputs_sp
  n = add i 1
  call cdec n
  call cputc 41
  call cputc 32
  k = call blk_kind i
  call kind_name k
  call cputc 32
  s = call blk_sectors i
  call size_print s
  if ult s MIN_SECT
    call is_T_SMALL
  end
  call cnl
endfn

fn cputs_sp !hw
  call cputc 32
  call cputc 32
endfn

; wait for Enter. With the picture any key does, and it is not lost: what is typed next is the answer to the next question
fn oops !hw
  call is_T_ENTER
  call cnl
  on = call ip_get IP_ON
  if eq on 0
    call pause
    ret
  end
  c = call cget
  if ne c 13
    call pix_unget c
  end
endfn

; wait for Enter
fn pause !hw
  loop
    c = call cget
    if eq c 13
      break
    end
  end
endfn

; 0: a disk was chosen (in IS), 1: start over
fn scr_disk -> i64 !hw
  loop
    call cscreen
    n = call blk_count
    call pix_disks
    if eq n 0
      call pix_screen 10
      call is_T_NODISK
      call cnl
      call is_T_NODISK2
      call cnl
      call pause
      call blk_probe
      cont
    end
    call pix_screen 1
    call is_T_DISKS
    call cnl
    call cnl
    for i 0 n
      call disk_line i
    end
    sk = call ublk_skipped
    if ne sk 0
      call is_T_USBSKIP
      call cnl
    end
    call cnl
    call is_T_PICK
    ln = static INLN
    r = call cline ln 8 0
    if lt r 0
      ret 1
    end
    if eq r 0
      cont
    end
    c = ld8 ln 0
    if eq c 82
      ret 1
    end
    if eq c 114
      ret 1
    end
    v = 0
    for i 0 r
      d = ld8 ln i
      d = sub d 48
      if ugt d 9
        v = 99
        break
      end
      v = mul v 10
      v = add v d
    end
    ok = 1
    if eq v 0
      ok = 0
    end
    if ugt v n
      ok = 0
    end
    if ne ok 0
      dv = sub v 1
      s = call blk_sectors dv
      if ult s MIN_SECT
        ok = 0
      else
        call is_set 0 dv
        call is_set 1 s
      end
    end
    if eq ok 0
      call is_T_BADPICK
      call cnl
      call pix_note T_IP_NPICK
      call oops
      cont
    end
    ret 0
  end
  ret 1
endfn

; Where NeOS goes on a disk that holds something already. 0: chosen (GP_MODE, GP_PICK), 1: back. Nothing is written here.
; A disk with nothing on it, or with only NeOS, is not asked about: NeOS takes all of it, as it always did.
fn scr_where -> i64 !hw
  loop
    dv = call is_get 0
    s = call is_get 1
    c = call gp_scan dv s
    call gp_set GP_MODE 0
    call pix_opts
    a = call gp_ask
    if eq a 0
      ret 0
    end
    call cscreen
    call pix_screen 12
    call disk_line dv
    call cnl
    if eq c 1
      call gp_show_parts
      call cnl
    end
    call gp_show_why
    call is_T_WHQ
    call cnl
    call gp_show_opts
    call cnl
    call is_T_WHP
    ln = static INLN
    r = call cline ln 4 0
    if lt r 0
      ret 1
    end
    if eq r 0
      cont
    end
    v = 0
    if eq r 1
      v = ld8 ln 0
      v = sub v 48
    end
    n = call gp_get GP_NOPT
    ok = 1
    if lt v 1
      ok = 0
    end
    if gt v n
      ok = 0
    end
    if eq ok 0
      call is_T_BADWH
      call cnl
      call pix_note T_IP_NWH
      call oops
      cont
    end
    v = sub v 1
    o = call gp_opt v
    k = shr o 48
    if eq k 1
      o = and o 1
      call gp_set GP_PICK o
      call gp_set GP_MODE 1
    end
    if eq k 2
      call gp_set GP_MODE 2
    end
    ret 0
  end
  ret 1
endfn

; 1 when the n letters typed are the word w (its letters in one number, first letter lowest)
fn typed n:i64 len:i64 w:i64 -> i64 !hw
  if ne n len
    ret 0
  end
  ln = static INLN
  x = ld64 ln 0
  sh = shl len 3
  m = shl 1 sh
  m = sub m 1
  x = and x m
  if eq x w
    ret 1
  end
  ret 0
endfn

static REP 8
; 1 while what was asked for is putting NeOS back with the files kept, not a new installation
fn rep_get -> i64
  r = static REP
  v = ld64 r 0
  ret v
endfn

fn confirm_ask -> i64 !hw
  call cscreen
  call pix_screen 2
  rp = static REP
  st64 rp 0 0
  md = call gp_get GP_MODE
  call ip_set IP_MODE md
  ln = static INLN
  if eq md 1
    ; beside what is there: the word is INSTALL
    call ip_set IP_KEEP 0
    call is_T_BES1
    call cnl
    call cnl
    dv = call is_get 0
    call disk_line dv
    call cputs_sp
    call is_T_WHF
    pk = call gp_get GP_PICK
    fs = call gp_free_n pk
    call size_print fs
    call cnl
    call cnl
    call is_T_BES2
    call cnl
    call is_T_BES3
    r = call cline ln 16 0
    if lt r 0
      ret 1
    end
    ok = call typed r 7 0x4c4c4154534e49
    if ne ok 0
      ret 0
    end
    ret 2
  end
  if eq md 2
    ; the NeOS that stands beside something else is put back: the word is REPAIR
    call ip_set IP_KEEP 1
    call is_T_RPO1
    call cnl
    call cnl
    dv = call is_get 0
    call disk_line dv
    call cnl
    call is_T_RPO2
    r = call cline ln 16 0
    if lt r 0
      ret 1
    end
    ok = call typed r 6 0x524941504552
    if ne ok 0
      st64 rp 0 1
      call ip_set IP_KEEP 2
      ret 0
    end
    ret 2
  end
  keep = 0
  ask = call gp_ask
  if eq ask 0
    keep = call has_neos
  end
  call ip_set IP_KEEP keep
  call is_T_WARN1
  call cnl
  call cnl
  dv = call is_get 0
  call disk_line dv
  call cnl
  if ne keep 0
    call is_T_KEEP1
    call cnl
    call is_T_KEEP2
    call cnl
  end
  call is_T_WARN2
  r = call cline ln 16 0
  if lt r 0
    ret 1
  end
  if eq r 6
    ; REPAIR, and only on a disk that holds NeOS
    x = ld32 ln 0
    y = ld16 ln 2
    if ne keep 0
      if eq x 0x41504552
        if eq y 0x5249
          st64 rp 0 1
          call ip_set IP_KEEP 2
          ret 0
        end
      end
    end
    ret 2
  end
  if ne r 5
    ret 2
  end
  a = ld8 ln 0
  b = ld8 ln 1
  c = ld8 ln 2
  d = ld8 ln 3
  e = ld8 ln 4
  if ne a 69
    ret 2
  end
  if ne b 82
    ret 2
  end
  if ne c 65
    ret 2
  end
  if ne d 83
    ret 2
  end
  if ne e 69
    ret 2
  end
  ret 0
endfn

; 0: erase it, 1: back
fn scr_confirm -> i64 !hw
  loop
    r = call confirm_ask
    if ne r 2
      ret r
    end
    md = call gp_get GP_MODE
    nt = T_IP_NERASE
    if eq md 1
      nt = T_IP_NBES
    end
    if eq md 2
      nt = T_IP_NREP
    end
    call pix_note nt
    call oops
  end
  ret 1
endfn

fn scr_password -> i64 !hw
  loop
    call cscreen
    call pix_screen 3
    call is_T_PW1
    call cnl
    call is_T_PW2
    call cnl
    call cnl
    call is_T_PWP
    pw = static PWB
    n = call cline pw 63 1
    if lt n 0
      ret 1
    end
    bad = 0
    if ult n 9
      bad = 1
    end
    if ne bad 0
      call is_T_PWSHORT
      call cnl
      call pix_note T_IP_NSHORT
      call oops
      cont
    end
    call pix_screen 4
    call is_T_PWC
    pc = static PWC
    m = call cline pc 63 1
    same = 0
    if eq m n
      same = call bufeq pw pc n
    end
    for i 0 64
      st8 pc i 0
    end
    if lt m 0
      cont
    end
    if eq same 0
      call is_T_PWDIFF
      call cnl
      call pix_screen 3
      call pix_note T_IP_NDIFF
      call oops
      cont
    end
    call is_set 8 n
    ret 0
  end
  ret 1
endfn

fn scr_policy -> i64 !hw
  call cscreen
  call pix_screen 5
  call is_T_POL0
  call cnl
  call cnl
  call is_T_POL1
  call cnl
  call is_T_POL2
  call cnl
  call is_T_POL3
  call cnl
  call cnl
  call is_T_POLNOTE
  call cnl
  call cnl
  call is_T_POLP
  ln = static INLN
  r = call cline ln 4 0
  if lt r 0
    ret 1
  end
  pol = 0
  wn = 0
  if gt r 0
    c = ld8 ln 0
    if eq c 50
      pol = 1
      wn = 10
    end
    if eq c 51
      pol = 2
    end
  end
  if eq pol 1
    call pix_screen 6
    call is_T_POLN
    r = call cline ln 4 0
    if lt r 0
      ret 1
    end
    v = 0
    for i 0 r
      d = ld8 ln i
      d = sub d 48
      if ult d 10
        v = mul v 10
        v = add v d
      end
    end
    if ugt v 0
      if ult v 100
        wn = v
      end
    end
  end
  call is_set 6 pol
  call is_set 7 wn
  ret 0
endfn

fn layout !hw
  dv = call is_get 0
  s = call is_get 1
  ; the start partition: as large as this NeOS makes it, or as large as it is when the NeOS on the disk is put back
  ps = P1SIZE
  rp = call rep_get
  if ne rp 0
    ps = call gp_get GP_NEP1N
  end
  md = call gp_get GP_MODE
  if ne md 0
    ; beside another system: the free space that was chosen, or the NeOS that is there. From here to the end of the work the kernel
    ; refuses every write to this disk outside that space and the two copies of the partition table (kernel/blk.p)
    a = call gp_get GP_NEP1
    n = call gp_get GP_NEP2N
    n = add n ps
    if eq md 1
      pk = call gp_get GP_PICK
      a = call gp_free_at pk
      n = call gp_free_n pk
    end
    e = add a n
    call blk_fence dv a e
    call is_set 2 a
    call is_set 3 ps
    a = add a ps
    call is_set 4 a
    n = sub n ps
    if ugt n 0xffffffff
      n = 0xffffffff
    end
    call is_set 5 n
    ret
  end
  call blk_fence -1 0 0
  call is_set 2 P1START
  call is_set 3 ps
  p2 = add P1START ps
  call is_set 4 p2
  ; the second GPT has the last 33 sectors
  p2s = sub s p2
  p2s = sub p2s 34
  if ugt p2s 0xffffffff
    p2s = 0xffffffff
  end
  call is_set 5 p2s
endfn

fn scr_welcome !hw
  call cscreen
  call pix_screen 0
  call is_T_WEL1
  call cnl
  call cnl
  call is_T_WEL2
  call cnl
  call is_T_WEL3
  call cnl
  call cnl
  call is_T_WEL4
  call cnl
  call cnl
  call is_T_ENTER
  call cnl
  call pause
endfn

; the questions one after the other; Escape goes one back. Returns when all are answered
fn questions !hw
  q = 0
  back = 0
  while lt q 6
    r = 0
    if eq q 0
      call scr_welcome
    end
    if eq q 1
      r = call scr_disk
    end
    if eq q 2
      r = call scr_where
      if ne back 0
        ; coming back from the next question to a disk that is not asked about: one more back
        a = call gp_ask
        if eq a 0
          r = 1
        end
      end
    end
    if eq q 3
      r = call scr_confirm
    end
    rp = call rep_get
    if ne rp 0
      ; the drive keeps its password and its choice: nothing more to ask
      if ge q 4
        ret
      end
    end
    if eq q 4
      r = call scr_password
    end
    if eq q 5
      r = call scr_policy
    end
    if eq r 0
      q = add q 1
      back = 0
    else
      q = sub q 1
      back = 1
    end
  end
endfn

fn inst_run !hw
  n = call mod_count
  loop
    if ult n 9
      call cscreen
      call pix_screen 11
      call is_T_NOPAY
      call cnl
      call is_T_INSFAIL
      call cnl
      call pause
      cont
    end
    call questions
    call layout
    call cscreen
    call pix_screen 7
    rp = call rep_get
    if ne rp 0
      call is_T_REPSTEP
    else
      call is_T_STEP
    end
    dv = call is_get 0
    dv = add dv 1
    call cdec dv
    call cnl
    call is_set 9 0
    rc = 1
    if ne rp 0
      rc = call do_repair
    else
      rc = call do_install
    end
    pw = static PWB
    for i 0 64
      st8 pw i 0
    end
    call cnl
    if eq rc 0
      call pix_screen 8
      if ne rp 0
        call is_T_REP1
        call cnl
        call is_T_DONE2
        call cnl
        call is_T_REPOK
        call cnl
      else
        md = call gp_get GP_MODE
        if eq md 1
          call is_T_BDONE1
          call cnl
          call is_T_BDONE2
          call cnl
          call is_T_BDONE3
        else
          call is_T_DONE1
        end
        call cnl
        call is_T_DONE2
        call cnl
        call is_T_INSOK
        call cnl
      end
      call pause
      call is_T_RS
      call cnl
      call blk_flush
      call pc_reset
      loop
        hlt
      end
    end
    call pix_screen 9
    old = 0
    if ne rp 0
      old = call too_old
    end
    if ne old 0
      ; refused before anything was written: the drive is as it was, and still starts
      call pix_note T_IP_NOLD
    else
      call is_T_FAIL1
      call cnl
    end
    call is_T_INSFAIL
    call cnl
    call is_T_FAIL2
    call cnl
    call pause
  end
endfn

fn usb_poll_thread arg:i64 !hw
  loop
    call xhci_poll
    call usb_service
    call sched_sleep 1
  end
endfn

fn main -> i64 !hw
  call ser_init
  call mb_init
  call gdt_init
  call idt_init
  call pic_init
  call pit_init 100
  call pic_mask 0 1
  sti
  p = call lapic_present
  if ne p 0
    call lapic_init
    per = call lapic_calibrate
    call lapic_start 100
    call pic_mask 0 0
  end
  call kin_tables
  call ps2_init
  call pic_mask 1 1
  call pic_mask 12 1
  call pmm_init
  call vm_init
  call heap_init
  call sched_init
  call hid_map_init
  have = call xhci_init
  if ne have 0
    call usb_enumerate
    e = fnaddr usb_poll_thread
    t = call thread_create e 0 1
  end
  call con_init
  call cattr 7
  call vga_clear
  ; a USB drive that cannot be written, and the stick this was started from, are not offered
  call ublk_mode 1
  call blk_probe
  call inst_run
  ret 0
endfn
