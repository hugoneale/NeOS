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
    if eq n 0
      call is_T_NODISK
      call cnl
      call is_T_NODISK2
      call cnl
      call pause
      call blk_probe
      cont
    end
    call is_T_DISKS
    call cnl
    call cnl
    for i 0 n
      call disk_line i
    end
    call cnl
    call is_T_PICK
    ln = static LN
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
      call is_T_ENTER
      call cnl
      call pause
      cont
    end
    ret 0
  end
  ret 1
endfn

fn scr_confirm -> i64 !hw
  call cscreen
  call is_T_WARN1
  call cnl
  call cnl
  dv = call is_get 0
  call disk_line dv
  call cnl
  call is_T_WARN2
  ln = static LN
  r = call cline ln 16 0
  if ne r 5
    ret 1
  end
  a = ld8 ln 0
  b = ld8 ln 1
  c = ld8 ln 2
  d = ld8 ln 3
  e = ld8 ln 4
  if ne a 69
    ret 1
  end
  if ne b 82
    ret 1
  end
  if ne c 65
    ret 1
  end
  if ne d 83
    ret 1
  end
  if ne e 69
    ret 1
  end
  ret 0
endfn

fn scr_password -> i64 !hw
  loop
    call cscreen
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
    if ult n 8
      bad = 1
    end
    if ne bad 0
      call is_T_PWSHORT
      call cnl
      call is_T_ENTER
      call cnl
      call pause
      cont
    end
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
    if eq same 0
      call is_T_PWDIFF
      call cnl
      call is_T_ENTER
      call cnl
      call pause
      cont
    end
    call is_set 8 n
    ret 0
  end
  ret 1
endfn

fn scr_policy !hw
  call cscreen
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
  ln = static LN
  r = call cline ln 4 0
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
    call is_T_POLN
    r = call cline ln 4 0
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
endfn

fn layout !hw
  dv = call is_get 0
  s = call is_get 1
  call is_set 2 P1START
  call is_set 3 P1SIZE
  call is_set 4 P2START
  ; the second GPT has the last 33 sectors
  p2s = sub s P2START
  p2s = sub p2s 34
  if ugt p2s 0xffffffff
    p2s = 0xffffffff
  end
  call is_set 5 p2s
endfn

fn inst_run !hw
  n = call mod_count
  loop
    call cscreen
    if ult n 7
      call is_T_NOPAY
      call cnl
      call is_T_INSFAIL
      call cnl
      call pause
      cont
    end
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
    r = call scr_disk
    if ne r 0
      cont
    end
    r = call scr_confirm
    if ne r 0
      cont
    end
    r = call scr_password
    if ne r 0
      cont
    end
    call scr_policy
    call layout
    call cscreen
    call is_T_STEP
    dv = call is_get 0
    dv = add dv 1
    call cdec dv
    call cnl
    call is_set 9 0
    rc = call do_install
    pw = static PWB
    for i 0 64
      st8 pw i 0
    end
    call cnl
    if eq rc 0
      call is_T_DONE1
      call cnl
      call is_T_DONE2
      call cnl
      call is_T_INSOK
      call cnl
      call pause
      call is_T_RS
      call cnl
      outb 0x64 0xfe
      ; a PC without a keyboard controller restarts through this port
      outb 0xcf9 6
      loop
        hlt
      end
    end
    call is_T_FAIL1
    call cnl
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
  call blk_probe
  call inst_run
  ret 0
endfn
