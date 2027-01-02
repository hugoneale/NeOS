; Persistence for the NeOS image: the desktop, the apps and the tray talk to the kernel here.
;   files     the apps' RAM tree under /home is mirrored on NeFS (/home): changes are pushed after the user pauses,
;             and the tree is read back from NeFS at start-up
;   settings  the Settings app's cells go to /etc/settings (key "ss") through the kernel settings store
;   account   the shell's account (name, password hash) and preferences go to /etc/shell.state (temp file + rename),
;             so a reboot shows the login screen, not the first-time guide
;   network   the tray reads the status the network thread keeps (boot/os.p), pushed in with shell_net_set
; Everything here is !hw: it runs from the host loop (boot/main.p) next to shell_tick, never from inside the shell.
static PST 1024
static PSD 65536
static PNM 64
static PSB 1024
static PSX 256
static PSH 256
static HNET 16
; what did not get onto the drive at the last try: 0 the settings, 1 the account and preferences, 2 the paired devices, 3 files (how
; many), 4 SYS_SAVE + 1 as last told to the debug console, 5 ms of the last try at the files that failed, 6 the index of what is
; shared between devices (/hive), 7 a write to a file kept on the drive did not go in whole (shell/bigfile.p)
static PSV 64

; the sum of it into SYS_SAVE, for the bell (shell/desk.p). Debug console, for the tests: 'W' and the value, each time it changes
fn pst_saved_fact !hw
  w = static PSV
  v = 0
  f = ld64 w 3
  g = ld64 w 7
  f = or f g
  if ne f 0
    v = 1
  end
  a = ld64 w 0
  b = ld64 w 1
  c = ld64 w 2
  a = or a b
  a = or a c
  c = ld64 w 6
  a = or a c
  if ne a 0
    v = or v 2
  end
  if ne v 0
    ; full: less than a twentieth is left for files, the mark at which the bell says "almost full"
    t = call nf_get 1
    fr = call vfs_free_blocks
    fr = mul fr 20
    if ult fr t
      v = or v 4
    end
  else
    call sys_set SYS_SAVEHELD 0
  end
  call sys_set SYS_SAVE v
  l = ld64 w 4
  n = add v 1
  if ne l n
    st64 w 4 n
    outb 0xe9 87
    c = add v 48
    outb 0xe9 c
  end
endfn

; the name of the module an app means: 0 the network's, 1 the sound card's, 2 USB's
fn os_mod_name i:i64 -> i64
  if eq i 1
    ret 0x646e756f73
  end
  if eq i 2
    ret 0x627375
  end
  if eq i 3
    ret 0x6863756f74
  end
  ret 0x74656e
endfn

; 1 when the drive NeOS runs from is a USB drive: the USB driver is then not one to take out
fn os_usb_sys -> i64 !hw
  s = static DSK
  m = ld64 s 1
  if ne m 2
    ret 0
  end
  g = static GDEV
  d = ld64 g 0
  k = call blk_kind d
  if eq k 7
    ret 1
  end
  ret 0
endfn

; how a module stands for the apps: 0 there is none, 1 out, 2 loaded, 3 out because the machine has no device for it, 4 loaded
; and it stays, because NeOS runs from a drive it holds
fn os_mod_state i:i64 -> i64 !hw
  nm = call os_mod_name i
  mm = call mod_find nm
  mv = 0
  if ge mm 0
    mv = call md_get mm MD_STATE
    if eq mv MS_KNOWN
      mw = call mod_wanted mm
      if eq mw 0
        mv = 3
      end
    end
    if eq mv MS_LOADED
      if eq i 2
        x = call os_usb_sys
        if ne x 0
          mv = 4
        end
      end
    end
  end
  ret mv
endfn

; take a module out (1) or load it (2), plus 16 times which one, and leave what came of it in SYS_MODCMD; the digit for the
; debug console
fn os_mod_cmd what:i64 -> i64 !hw
  i = shr what 4
  what = and what 15
  nm = call os_mod_name i
  m = call mod_find nm
  r = -1
  if ge m 0
    if eq what 1
      ; never the driver of the drive NeOS runs from
      st = call os_mod_state i
      if ne st 4
        r = call mod_unload m
      end
    else
      ; not on a machine without the device: there is nothing for it to drive
      w = call mod_wanted m
      if ne w 0
        r = call mod_load m
      end
    end
  end
  v = 10
  c = 48
  if lt r 0
    v = 11
    c = 49
  end
  call sys_set SYS_MODCMD v
  ret c
endfn

; ---------------------------------------------------------------- path helpers
fn pst_child plen:i64 -> i64 !hw
  ; reads the kernel's last directory entry name into PST after "<plen>/" and returns the new length, 0 when too long
  pst = static PST
  nl = call vfs_name_len
  if ugt nl 47
    ret 0
  end
  st8 pst plen 47
  nn = add plen 1
  for i 0 nl
    b = call vfs_name_byte i
    j = add nn i
    st8 pst j b
  end
  r = add nn nl
  ret r
endfn

; debug console: 'F', the path that could not be written, ' ', the error
fn pst_dbg_path plen:i64 err:i64 !hw
  pst = static PST
  outb 0xe9 70
  for i 0 plen
    c = ld8 pst i
    outb 0xe9 c
  end
  outb 0xe9 32
  e = sub 0 err
  e = add e 48
  outb 0xe9 e
  outb 0xe9 10
endfn

fn pst_rmtree plen:i64 ty:i64 -> i64 !hw
  pst = static PST
  if eq ty 2
    g = 0
    while ult g 1024
      t2 = call vfs_readdir pst plen 0
      if le t2 0
        break
      end
      cl = call pst_child plen
      if eq cl 0
        break
      end
      call pst_rmtree cl t2
      g = add g 1
    end
  end
  if eq ty 1
    ; a file the owner deleted: the snapshot keeps it when it has no older version of it
    rc = call vfs_stat pst plen
    if eq rc 0
      sz = call vfs_stat_get 1
      k = call snap_keep plen sz
      if ne k 0
        ret 0
      end
    end
  end
  rc = call vfs_unlink pst plen
  ret rc
endfn

; remove what NeFS has under PST[0..plen) and the app tree does not
fn pst_prune plen:i64 !hw
  pst = static PST
  idx = 0
  while ult idx 4096
    ty = call vfs_readdir pst plen idx
    if le ty 0
      break
    end
    nl = call vfs_name_len
    cl = call pst_child plen
    adv = 1
    ; the apps' tree has no names over 31 letters: such a file was never in it, so nobody deleted it
    if ugt nl 31
      cl = 0
    end
    if ne cl 0
      sp = slice pst 0 cl
      a = call afs_resolve 1 sp
      keep = 0
      if ne a 0
        ak = call vfs_kind a
        if eq ak ty
          keep = 1
        end
      end
      if eq keep 1
        if eq ty 2
          call pst_prune cl
        end
      else
        rc = call pst_rmtree cl ty
        if eq rc 0
          adv = 0
        end
      end
    end
    if eq adv 1
      idx = add idx 1
    end
  end
endfn

; blocks a file of sz bytes takes on NeFS: its data, and the blocks of pointers past the first ten (kernel/nefs.p)
fn pst_blocks sz:i64 -> i64
  n = add sz 4095
  n = shr n 12
  if ugt n 10
    x = sub n 10
    if ugt x 512
      x = sub x 1
      x = shr x 9
      x = add x 1
      n = add n x
    end
    n = add n 1
  end
  ret n
endfn

; ---------------------------------------------------------------- the snapshot (docs/STORAGE.md)
; A snapshot is the home folder as it was at one moment. Taking one costs nothing: from then on, the first time a file is changed or
; deleted, the version on the drive is not given up but moved to the same place under /.snap, where no app looks. Putting the
; snapshot back moves those files to where they were. There is one snapshot: a new one is taken at the first start of each day, and
; the old one is given up then. It is also given up as soon as a file needs its room: a snapshot never makes the drive full.
; SNV: 0 a snapshot is open, 1 when it was taken (rtc_now), 2 blocks its files hold, 3 how many files, 4 last SYS_SNAP told
static SNP 1024
static SNV 64

; "/.snap" and PST[0..plen) into SNP; the length, 0 when too long
fn snap_name plen:i64 -> i64
  pst = static PST
  sp = static SNP
  if ugt plen 1000
    ret 0
  end
  st64 sp 0 0x70616e732e2f
  for i 0 plen
    c = ld8 pst i
    j = add i 6
    st8 sp j c
  end
  r = add plen 6
  ret r
endfn

fn snap_facts !hw
  v = static SNV
  t = ld64 v 1
  o = ld64 v 0
  if eq o 0
    t = 0
  end
  call sys_set SYS_SNAPAT t
  n = ld64 v 3
  call sys_set SYS_SNAPN n
endfn

; the folders above SNP[0..n), from position from on
fn snap_dirs sp:buf from:i64 n:i64 !hw
  i = from
  while ult i n
    c = ld8 sp i
    if eq c 47
      rc = call vfs_mkdir sp i
    end
    i = add i 1
  end
endfn

; the file at PST[0..plen), sz bytes, is about to be replaced or deleted: keep it for the snapshot. 1 when it was moved there (it is
; no longer at its place), 0 when not: there is no snapshot, an older version is kept already, or there was no room for a folder
fn snap_keep plen:i64 sz:i64 -> i64 !hw
  v = static SNV
  o = ld64 v 0
  if eq o 0
    ret 0
  end
  pst = static PST
  sp = static SNP
  n = call snap_name plen
  if eq n 0
    ret 0
  end
  rc = call vfs_stat sp n
  if eq rc 0
    ret 0
  end
  call snap_dirs sp 7 n
  rc = call vfs_rename pst plen sp n
  if ne rc 0
    ret 0
  end
  b = call pst_blocks sz
  x = ld64 v 2
  x = add x b
  st64 v 2 x
  x = ld64 v 3
  x = add x 1
  st64 v 3 x
  call snap_facts
  ret 1
endfn

; give the snapshot up: its files are deleted for good. PST is used
fn snap_drop !hw
  v = static SNV
  st64 v 0 0
  st64 v 1 0
  st64 v 2 0
  st64 v 3 0
  pst = static PST
  st64 pst 0 0x70616e732e2f
  rc = call vfs_stat pst 6
  if eq rc 0
    rc = call pst_rmtree 6 2
  end
  call snap_facts
endfn

; a new snapshot, from now. 1 when it is open
fn snap_take -> i64 !hw
  call snap_drop
  sp = static SNP
  st64 sp 0 0x70616e732e2f
  rc = call vfs_mkdir sp 6
  if ne rc 0
    ret 0
  end
  ; "/.snap/.at": when
  st64 sp 0 0x2e2f70616e732e2f
  st64 sp 1 0x7461
  fd = call vfs_open sp 10 14
  if lt fd 0
    rc = call vfs_unlink sp 6
    ret 0
  end
  now = call rtc_now
  d = static PSD
  st64 d 0 now
  w = call vfs_write fd d 8
  cc = call vfs_close fd
  if ne w 8
    rc = call vfs_unlink sp 10
    rc = call vfs_unlink sp 6
    ret 0
  end
  v = static SNV
  st64 v 0 1
  st64 v 1 now
  call snap_facts
  ret 1
endfn

; walk the snapshot's folder PST[0..plen) ("/.snap/home/..."). back 0: count what it holds into SNV. back 1: move every file to
; where it was; returns how many went back. Debug console, for the tests: 'R', the place and the size of each file put back
fn snap_walk plen:i64 back:i64 -> i64 !hw
  pst = static PST
  sp = static SNP
  v = static SNV
  n = 0
  idx = 0
  while ult idx 4096
    ty = call vfs_readdir pst plen idx
    if le ty 0
      break
    end
    cl = call pst_child plen
    adv = 1
    if ne cl 0
      if eq ty 2
        x = call snap_walk cl back
        n = add n x
      else
        rc = call vfs_stat pst cl
        sz = 0
        if eq rc 0
          sz = call vfs_stat_get 1
        end
        if eq back 0
          b = call pst_blocks sz
          x = ld64 v 2
          x = add x b
          st64 v 2 x
          x = ld64 v 3
          x = add x 1
          st64 v 3 x
        else
          tn = sub cl 6
          for i 0 tn
            j = add i 6
            c = ld8 pst j
            st8 sp i c
          end
          call snap_dirs sp 1 tn
          rc = call vfs_rename pst cl sp tn
          if eq rc 0
            adv = 0
            n = add n 1
            outb 0xe9 82
            for i 0 tn
              c = ld8 sp i
              outb 0xe9 c
            end
            outb 0xe9 32
            call snap_dbg_num sz
            outb 0xe9 10
          end
        end
      end
    end
    if eq adv 1
      idx = add idx 1
    end
  end
  ret n
endfn

fn snap_dbg_num x:i64 !hw
  if uge x 10
    y = div x 10
    call snap_dbg_num y
  end
  d = urem x 10
  d = add d 48
  outb 0xe9 d
endfn

; "/.snap/.back": the owner asked, in Terminal, for the files to be put back at the next start
fn snap_mark_path
  sp = static SNP
  st64 sp 0 0x2e2f70616e732e2f
  st64 sp 1 0x6b636162
endfn

; once at start, before the files are read into the apps' tree: read what snapshot there is; put it back when that was asked for
; (in Bedrock, or with `restore` in Terminal); take a new one when there is none or a day has gone by
fn snap_boot !hw
  v = static SNV
  pst = static PST
  sp = static SNP
  d = static PSD
  st64 v 0 0
  st64 v 1 0
  st64 v 2 0
  st64 v 3 0
  st64 sp 0 0x2e2f70616e732e2f
  st64 sp 1 0x7461
  fd = call vfs_open sp 10 1
  if ge fd 0
    n = call vfs_read fd d 8
    cc = call vfs_close fd
    if eq n 8
      at = ld64 d 0
      st64 v 0 1
      st64 v 1 at
    end
  end
  ask = call brep_get 2
  call brep_set 2 0
  call snap_mark_path
  mp = static SNP
  rc = call vfs_stat mp 12
  if eq rc 0
    ask = 1
    rc = call vfs_unlink mp 12
  end
  o = ld64 v 0
  if ne ask 0
    back = 1
    if ne o 0
      ; "/.snap/home"
      st64 pst 0 0x682f70616e732e2f
      st64 pst 1 0x656d6f
      rc = call vfs_stat pst 11
      if eq rc 0
        n = call snap_walk 11 1
        back = add back n
        st64 pst 0 0x682f70616e732e2f
        st64 pst 1 0x656d6f
        n = call snap_walk 11 0
      end
      ; what was put back is how the files are now: the next snapshot starts here. A file that could not go back (a folder
      ; stands where it was) stays in the snapshot, and the snapshot stays
      left = ld64 v 3
      if eq left 0
        st64 v 1 0
      end
    end
    call sys_set SYS_SNAPBACK back
    if eq o 0
      call sys_set SYS_SNAPBACK -1
    end
    outb 0xe9 82
    outb 0xe9 61
    b = sub back 1
    call snap_dbg_num b
    outb 0xe9 10
  else
    if ne o 0
      st64 pst 0 0x682f70616e732e2f
      st64 pst 1 0x656d6f
      rc = call vfs_stat pst 11
      if eq rc 0
        n = call snap_walk 11 0
      end
    end
  end
  ; a new one: none yet, a day has gone by, or the clock went back
  now = call rtc_now
  at = ld64 v 1
  o = ld64 v 0
  fresh = 0
  if eq o 0
    fresh = 1
  end
  if eq at 0
    fresh = 1
  end
  if ne now 0
    if ult now at
      fresh = 1
    end
    day = call snap_day now
    was = call snap_day at
    if ne day was
      fresh = 1
    end
  end
  if ne fresh 0
    x = call snap_take
  end
  call snap_facts
endfn

; rtc_now is year month day hour minute second as one decimal number: the day is what stands above the last six digits
fn snap_day t:i64 -> i64
  r = div t 1000000
  ret r
endfn

; an app asked (SYS_SNAP): 1 take a snapshot now, 2 put the files back at the next start, 3 call that off. Then ten times that, 10
; and what came of it: 0 done, 1 it could not be written, 2 there is no snapshot to put back
fn snap_tick !hw
  u = call sys_get SYS_SNAP
  if eq u 0
    ret
  end
  if uge u 10
    ret
  end
  r = 1
  if eq u 1
    x = call snap_take
    if ne x 0
      r = 0
    end
  end
  v = static SNV
  o = ld64 v 0
  call snap_mark_path
  mp = static SNP
  if eq u 2
    r = 2
    if ne o 0
      r = 1
      fd = call vfs_open mp 12 14
      if ge fd 0
        cc = call vfs_close fd
        r = 0
      end
    end
  end
  if eq u 3
    rc = call vfs_unlink mp 12
    r = 0
  end
  s = call vfs_sync
  outb 0xe9 78
  c = add r 48
  outb 0xe9 c
  r = add r 10
  x = mul u 10
  r = add r x
  call sys_set SYS_SNAP r
endfn

; the sz bytes of app inode ino into the file at p (made, or emptied first); 0 when all of them went in
static PSTT 16
fn pst_write p:buf pn:i64 ino:i64 sz:i64 -> i64 !hw
  fd = call vfs_open p pn 14
  if lt fd 0
    ret fd
  end
  off = 0
  ok = 0
  d = static PSD
  while ult off sz
    n = sub sz off
    if ugt n 65536
      n = 65536
    end
    got = call afs_read ino off d n
    if eq got 0
      ok = -5
      break
    end
    w = call vfs_write fd d got
    if ne w got
      ok = -28
      break
    end
    off = add off got
  end
  cc = call vfs_close fd
  ret ok
endfn

; write app inode ino to NeFS, after the folders it is in; 0 when that went well
fn pst_one ino:i64 -> i64 !hw
  sy = static PSY
  if ne ino 1
    p = call vget ino V_PARENT
    if ne p 1
      v = call vget p V_VER
      s = ld64 sy p
      if ne v s
        rc = call pst_one p
        if ne rc 0
          ret 1
        end
      end
    end
  end
  pst = static PST
  plen = call vfs_path ino pst
  v = call vget ino V_VER
  k = call vfs_kind ino
  if eq k 2
    rc = call vfs_mkdir pst plen
    if ne rc 0
      if ne rc -17
        ret 1
      end
    end
    st64 sy ino v
    ret 0
  end
  ; a file kept on the drive is there already: reads and writes of it go to the drive (shell/bigfile.p)
  big = call vfs_big ino
  if ne big 0
    st64 sy ino v
    ret 0
  end
  ; a file. The version on the drive stays whole until the new one is: it is written beside it, as /.saving, and renamed over it. When
  ; there is no room for both but the new one fits once the old one is gone, it is written in the old one's place. When it does not
  ; fit even then, nothing on the drive is touched
  sz = call afs_size ino
  need = call pst_blocks sz
  have = 0
  osz = 0
  ex = 0
  rc = call vfs_stat pst plen
  if eq rc 0
    ex = 1
    osz = call vfs_stat_get 1
    have = call pst_blocks osz
  end
  free = call vfs_free_blocks
  if ugt need free
    ; the snapshot gives way before a file goes unsaved
    sn = static SNV
    held = ld64 sn 2
    if ne held 0
      call snap_drop
      plen = call vfs_path ino pst
      free = call vfs_free_blocks
    end
  end
  tp = static PSTT
  st64 tp 0 0x676e697661732e2f
  if ule need free
    w = call pst_write tp 8 ino sz
    if eq w 0
      if ne ex 0
        ; the version this one replaces goes to the snapshot, unless that holds an older one
        k = call snap_keep plen osz
      end
      rc = call vfs_rename tp 8 pst plen
      if eq rc 0
        st64 sy ino v
        ret 0
      end
    end
    x = call vfs_unlink tp 8
    free = call vfs_free_blocks
  end
  room = add free have
  if ugt need room
    call pst_dbg_path plen -28
    ret 1
  end
  w = call pst_write pst plen ino sz
  if eq w 0
    st64 sy ino v
    ret 0
  end
  call pst_dbg_path plen w
  ret 1
endfn

; write what is new under app folder home; returns the number of failures. When PSQ word 14 is not 0 it stops that many milliseconds after
; it began to write and sets word 15: what is written has its version in PSY, so the next slice goes on from there
fn pst_push home:i64 -> i64 !hw
  sy = static PSY
  q = static PSQ
  fails = 0
  t0 = 0
  ms = ld64 q 14
  for i 2 VMAXINO
    k = call vget i V_KIND
    if ne k 0
      v = call vget i V_VER
      s = ld64 sy i
      if ne v s
        u = call vfs_is_under i home
        if ne u 0
          now = call ms_now
          if eq t0 0
            t0 = now
          end
          d = sub now t0
          if ne ms 0
            if ugt d ms
              st64 q 15 1
              ret fails
            end
          end
          r = call pst_one i
          fails = add fails r
        end
      end
    end
  end
  ret fails
endfn

; something on the drive did not get into the apps' tree: from now on nothing is removed from the drive for not being in the tree
fn pst_kept !hw
  q = static PSQ
  st64 q 10 1
endfn

; read NeFS directory PST[0..plen) into app folder ino
fn pst_pull ino:i64 plen:i64 !hw
  pst = static PST
  d = static PSD
  idx = 0
  while ult idx 4096
    ty = call vfs_readdir pst plen idx
    if le ty 0
      break
    end
    nl = call vfs_name_len
    cl = call pst_child plen
    if ne cl 0
      if ult nl 32
        nm = static PNM
        nn = add plen 1
        for i 0 nl
          j = add nn i
          b = ld8 pst j
          st8 nm i b
        end
        nv = slice nm 0 nl
        if eq ty 2
          x = call vfs_make ino nv 2
          if ne x 0
            call pst_pull x cl
          else
            call pst_kept
          end
        else
          f = call vfs_make ino nv 1
          if ne f 0
            ; music, films and photos stay on the drive: the tree gets the name and the size (shell/bigfile.p)
            bsz = 0
            rc = call vfs_stat pst cl
            if eq rc 0
              bsz = call vfs_stat_get 1
            end
            fd = -1
            if ult bsz VBIGAT
              fd = call vfs_open pst cl 1
            end
            if uge bsz VBIGAT
              call vset f V_OFF VBIG
              call vset f V_SIZE bsz
            else
            if ge fd 0
              off = 0
              lost = 0
              loop
                n = call vfs_read fd d 4096
                if le n 0
                  lost = shr n 63
                  break
                end
                g = call afs_write f off d n
                if ne g n
                  lost = 2
                  break
                end
                off = add off n
              end
              cc = call vfs_close fd
              if eq lost 2
                ; no room for it in memory: it stays on the drive, like the large ones
                call vfs_trunc f 0
                call vset f V_CAP 0
                call vset f V_OFF VBIG
                call vset f V_SIZE bsz
                lost = 0
              end
              if ne lost 0
                ; not all of it is here: better no file than half of one, which the next save would write over the whole one
                x = call vfs_remove f
                call pst_kept
              end
            else
              x = call vfs_remove f
              call pst_kept
            end
            end
          else
            call pst_kept
          end
        end
      end
    end
    idx = add idx 1
  end
endfn

fn pst_mark_all !hw
  sy = static PSY
  for i 1 VMAXINO
    v = call vget i V_VER
    st64 sy i v
  end
endfn

; save the files: all of them when ms is 0, else for about ms milliseconds. Returns the number of failures, or -1 when there is more to
; do. New places are written before old ones are removed: a file that moved is on the drive all the time
fn pst_sync ms:i64 -> i64 !hw
  ; first: both may use PST, and what the tree calls by a new name must have it on the drive before anything is removed there
  x = call dkf_names
  call dkf_close
  pst = static PST
  q = static PSQ
  st64 pst 0 0x656d6f682f
  st64 q 14 ms
  st64 q 15 0
  rc = call vfs_mkdir pst 5
  sp = slice pst 0 5
  h = call afs_resolve 1 sp
  fails = 0
  if ne h 0
    fails = call pst_push h
    over = ld64 q 15
    if ne over 0
      ret -1
    end
  end
  gone = ld64 q 11
  ; what did not fit in the apps' tree when it was read is still on the drive and nowhere else
  kept = ld64 q 10
  if ne kept 0
    gone = 0
  end
  if ne gone 0
    st64 q 11 0
    call pst_prune 5
    if ne fails 0
      ; something old was in the way, or took the room
      st64 q 14 0
      fails = call pst_push h
    end
  end
  s = call vfs_sync
  ; debug console: 'S' + the number of failed files (0 = all written)
  outb 0xe9 83
  c = fails
  if ugt c 9
    c = 9
  end
  c = add c 48
  outb 0xe9 c
  ; for a file job that waits for its files (apps/fileop.p): one more whole save, and what it could not write
  st64 q 17 fails
  n = ld64 q 18
  n = add n 1
  st64 q 18 n
  ret fails
endfn

; ---------------------------------------------------------------- settings and account
fn pst_dec pos:i64 v:i64 -> i64 !hw
  x = static PSX
  d = 1
  while uge v d
    q = mul d 10
    if ult q d
      break
    end
    if ugt q v
      break
    end
    d = q
  end
  while ugt d 0
    q = udiv v d
    c = add q 48
    st8 x pos c
    pos = add pos 1
    r = urem v d
    v = r
    d = udiv d 10
  end
  ret pos
endfn

; settings cells 0..S_KEPT as "a,b,c,..." into PSX; returns the length
fn pst_set_text -> i64 !hw
  x = static PSX
  pos = 0
  for k 0 S_KEPT
    v = call ss_get k
    if ne k 0
      st8 x pos 44
      pos = add pos 1
    end
    pos = call pst_dec pos v
  end
  ret pos
endfn

fn pst_settings_save !hw
  n = call pst_set_text
  h = static PSH
  x = static PSX
  same = 1
  q = static PSQ
  ol = ld64 q 6
  if ne ol n
    same = 0
  end
  for i 0 n
    a = ld8 x i
    b = ld8 h i
    if ne a b
      same = 0
    end
  end
  if eq same 1
    ret
  end
  k = static PNM
  st64 k 0 0x7373
  v = slice x 0 n
  rc = call set_put k 2 v n
  sv = static PSV
  st64 sv 0 1
  if eq rc 0
    st64 sv 0 0
    for i 0 n
      a = ld8 x i
      st8 h i a
    end
    st64 q 6 n
  end
endfn

fn pst_settings_load !hw
  k = static PNM
  st64 k 0 0x7373
  x = static PSX
  n = call set_get k 2 x 250
  if le n 0
    ret
  end
  cell = 0
  v = 0
  have = 0
  for i 0 n
    c = ld8 x i
    if eq c 44
      if lt cell S_KEPT
        call ss_put cell v
      end
      cell = add cell 1
      v = 0
    else
      v = mul v 10
      d = sub c 48
      v = add v d
    end
  end
  if lt cell S_KEPT
    call ss_put cell v
  end
  h = static PSH
  for i 0 n
    a = ld8 x i
    st8 h i a
  end
  q = static PSQ
  st64 q 6 n
endfn

; account and preferences blob: 0 magic, 1 has account, 2 password hash, 3 name length, 4..11 name (64 bytes), 12..19 prefs
fn pst_state_build -> i64 !hw
  b = static PSB
  for i 0 24
    st64 b i 0
  end
  st64 b 0 0x4e53
  v = call gget G_HAS_ACCT
  st64 b 1 v
  v = call gget G_PWHASH
  st64 b 2 v
  v = call gget G_NAMELEN
  st64 b 3 v
  nb = static NB
  for i 0 8
    x = ld64 nb i
    j = add i 4
    st64 b j x
  end
  pf = static PREF
  for i 0 8
    x = ld64 pf i
    j = add i 12
    st64 b j x
  end
  h = 0xcbf29ce484222325
  for i 0 20
    x = ld64 b i
    h = xor h x
    h = mul h 0x100000001b3
  end
  ret h
endfn

fn pst_state_save !hw
  h = call pst_state_build
  q = static PSQ
  old = ld64 q 4
  if eq old h
    ret
  end
  b = static PSB
  pst = static PST
  st64 pst 0 0x6568732f6374652f
  st64 pst 1 0x706d742e6c6c
  sv = static PSV
  st64 sv 1 1
  fd = call vfs_open pst 14 14
  if lt fd 0
    ret
  end
  w = call vfs_write fd b 160
  cc = call vfs_close fd
  if ne w 160
    ; the old state stays as it is, and the half copy does not stay in the way
    cc = call vfs_unlink pst 14
    ret
  end
  st64 pst 0 0x6568732f6374652f
  st64 pst 1 0x65746174732e6c6c
  nb = static PNM
  st64 nb 0 0x6568732f6374652f
  st64 nb 1 0x706d742e6c6c
  rc = call vfs_rename nb 14 pst 16
  if eq rc 0
    st64 q 4 h
    st64 sv 1 0
  end
endfn

fn pst_state_load !hw
  pst = static PST
  st64 pst 0 0x6568732f6374652f
  st64 pst 1 0x65746174732e6c6c
  b = static PSB
  fd = call vfs_open pst 16 1
  if lt fd 0
    ret
  end
  n = call vfs_read fd b 160
  cc = call vfs_close fd
  m = ld64 b 0
  if ne n 160
    ret
  end
  if ne m 0x4e53
    ret
  end
  v = ld64 b 1
  call gset G_HAS_ACCT v
  v = ld64 b 2
  call gset G_PWHASH v
  v = ld64 b 3
  call gset G_NAMELEN v
  nb = static NB
  for i 0 8
    j = add i 4
    x = ld64 b j
    st64 nb i x
  end
  pf = static PREF
  for i 0 8
    j = add i 12
    x = ld64 b j
    st64 pf i x
  end
  ha = call gget G_HAS_ACCT
  if ne ha 0
    call gset G_STAGE ST_LOGIN
  end
  h = call pst_state_build
  q = static PSQ
  st64 q 4 h
endfn

; ---------------------------------------------------------------- host entry points
; once, right after shell_init: mount NeFS on the unlocked volume and load what was saved
fn pst_boot !hw
  r = call os_store_mount
  q = static PSQ
  if eq r 0
    ret
  end
  st64 q 2 1
  outb 0xe9 77
  ; a second copy that was being written when the machine went off: the file it was for is whole
  tp = static PSTT
  st64 tp 0 0x676e697661732e2f
  rc = call vfs_unlink tp 8
  ; and a copy of a large file that was not whole yet (shell/bigfile.p)
  call dkf_scrap
  call snap_boot
  call pst_settings_load
  ; what follows wrong passwords is what the drive's header says (the installer may have set it)
  ; (HDR, which NeBoot read: the kernel's own copy is only filled when the kernel unlocks the volume itself)
  vh = static HDR
  m = ld64 vh 16
  if eq m 0x3130564c4f50454e
    p = ld64 vh 17
    p = and p 3
    call ss_put S_WIPE p
    n = ld64 vh 18
    if ne n 0
      call ss_put S_WIPEN n
    end
  end
  m = ld64 vh 30
  if eq m RKMARK
    call sys_set SYS_RKEY 1
  end
  call pst_state_load
  pst = static PST
  st64 pst 0 0x656d6f682f
  rc = call vfs_stat pst 5
  if eq rc 0
    sp = slice pst 0 5
    h = call afs_resolve 1 sp
    if ne h 0
      call vfs_remove h
    end
    nm = static PNM
    st64 nm 0 0x656d6f68
    hv = slice nm 0 4
    home = call vfs_make 1 hv 2
    if ne home 0
      call pst_pull home 5
    end
    call pst_mark_all
    st64 q 1 0
    st64 q 11 0
    st64 q 12 0
    outb 0xe9 76
  end
  call lk_start
  call uw_install
  call lkf_load
  call clips_load
  call sek_boot
  call notes_load
  call shr_start
  ; what the drivers learned before this start
  call sdv_load
endfn

; ---------------------------------------------------------------- paired devices (apps/link.p, boot/link.p)
; /devices on the sealed drive, outside the home folder where no app or program looks: "NDV1", this device's keys and name, and the
; paired ones. A backup of the home folder has no key in it.
static LKF 4096
static LKFP 16
const LKF_SIZE 2184

fn lkf_path -> i64
  p = static LKFP
  st64 p 0 0x736563697665642f
  ret 8
endfn

fn lkf_load !hw
  p = static LKFP
  b = static LKF
  d = static LKID
  e = static LKPE
  n = call lkf_path
  fd = call vfs_open p n O_READ
  if ge fd 0
    w = slice b 0 LKF_SIZE
    g = call vfs_read fd w LKF_SIZE
    c = call vfs_close fd
    m = ld64 b 0
    if eq g LKF_SIZE
      if eq m 0x3156444e
        for i 0 16
          j = add i 1
          x = ld64 b j
          st64 d i x
        end
        for i 0 256
          j = add i 17
          x = ld64 b j
          ; what a device said last time is not how it is now
          k = and i 31
          if ge k 1
            if le k 7
              x = 0
            end
          end
          if eq k 9
            x = 0
          end
          st64 e i x
        end
      end
    end
  end
  s = static DVS
  astore s 6 1
endfn

; keys and paired devices changed: write them again
fn lkf_tick !hw
  call dv_tick
  call clips_save
  call sek_tick
  call notes_save
  call shr_tick
  s = static DVS
  c = ld64 s 7
  if eq c 0
    ret
  end
  st64 s 7 0
  p = static LKFP
  b = static LKF
  d = static LKID
  e = static LKPE
  n = call lkf_path
  st64 b 0 0x3156444e
  for i 0 16
    x = ld64 d i
    j = add i 1
    st64 b j x
  end
  for i 0 256
    x = ld64 e i
    j = add i 17
    st64 b j x
  end
  fl = or O_WRITE O_CREATE
  fl = or fl O_TRUNC
  fd = call vfs_open p n fl
  g = -1
  if ge fd 0
    w = slice b 0 LKF_SIZE
    g = call vfs_write fd w LKF_SIZE
    c = call vfs_close fd
    c = call vfs_sync
  end
  ; debug console: 'n' and whether it is on the drive
  outb 0xe9 110
  r = 48
  sv = static PSV
  if eq g LKF_SIZE
    r = 49
    st64 sv 2 0
  else
    st64 s 7 1
    st64 sv 2 1
  end
  outb 0xe9 r
endfn

; every shell tick. Timing uses the wall clock (ms_now), not ticks: a frame can take a second under emulation.
; ---------------------------------------------------------------- facts about the machine (SYSF, shell/pstbump.p)
; SYW words: 0 cycles spent working, 1 cycles in all, both since the last reading, 2 time of the last reading in ms, 3 printed
static SYW 32
; the counters as they were a second ago: 0 to 3 bytes, 4 processor clock, 5 ticks; then the cycles of each process's thread and of the two system threads
static SYL 512
const SYL_IDLE 60

; the host loop (boot/main.p) reports every round: how long it took and whether it had anything to do
fn sys_round cyc:i64 busy:i64
  w = static SYW
  t = ld64 w 1
  t = add t cyc
  st64 w 1 t
  if ne busy 0
    b = ld64 w 0
    b = add b cyc
    st64 w 0 b
  end
endfn

fn sys_dec v:i64 !hw
  outb 0xe9 32
  p = 1
  loop
    q = udiv v p
    if ult q 10
      break
    end
    p = mul p 10
  end
  while ne p 0
    q = udiv v p
    q = urem q 10
    q = add q 48
    outb 0xe9 q
    p = udiv p 10
  end
endfn

; how much counter k moved since the last reading
fn sys_moved k:i64 v:i64 -> i64
  l = static SYL
  o = ld64 l k
  st64 l k v
  r = sub v o
  if lt r 0
    r = 0
  end
  ret r
endfn

; seconds by the clock chip, and the processor's speed against them. Ticks that a busy machine misses do not count here.
; RTS: 0 the last second + 1, 1 cycles and 2 seconds where the measuring began
static RTS 24
fn sys_secs !hw
  w = static RTS
  s = call cmos 0
  h = shr s 4
  h = mul h 10
  s = and s 15
  s = add s h
  l = ld64 w 0
  n = add s 1
  st64 w 0 n
  if eq l 0
    ret
  end
  l = sub l 1
  d = sub s l
  if eq d 0
    ret
  end
  if lt d 0
    d = add d 60
  end
  o = call sys_get SYS_SEC
  n = add o d
  call sys_set SYS_SEC n
  c = rdtsc
  b = ld64 w 1
  if eq b 0
    st64 w 1 c
    st64 w 2 n
    ret
  end
  l = ld64 w 2
  d = sub n l
  ; the reading may come up to a second late: after ten that is little
  if lt d 10
    ret
  end
  m = sub c b
  m = udiv m d
  m = udiv m 1000000
  call sys_set SYS_MHZ m
endfn

fn sys_rates !hw
  c = rdtsc
  c = call sys_moved 4 c
  t = call ticks_now
  t = call sys_moved 5 t
  if eq t 0
    ret
  end
  ; bytes since the last reading, to a second
  bc = static BDC
  v = 0
  for k 0 4
    if eq k 0
      v = call nc_cached 12
    end
    if eq k 1
      v = call nc_cached 11
    end
    if ge k 2
      j = sub k 2
      v = ld64 bc j
    end
    v = call sys_moved k v
    v = mul v 100
    v = udiv v t
    j = add k SYS_RXB
    call sys_set j v
  end
  call sys_set SYS_TEMP -1
  if eq c 0
    ret
  end
  tc = static TCYC
  sp = static SYSP
  others = 0
  for p 1 MAXPROC
    s = call pget p P_STATE
    a = 0
    kb = 0
    if eq s PS_RUN
      th = call pget p P_TID
      v = ld64 tc th
      j = add p 8
      v = call sys_moved j v
      others = add others v
      a = mul v 1000
      a = udiv a c
      kb = call pget p P_MMAP
      kb = sub kb U_MMAP_BASE
      kb = shr kb 12
      pg = call pget p P_PAGES
      kb = add kb pg
      kb = shl kb 2
    end
    j = shl p 1
    st64 sp j a
    j = add j 1
    st64 sp j kb
  end
  ot = static OSTH
  for i 0 2
    th = ld64 ot i
    v = 0
    if ne th 0
      v = ld64 tc th
    end
    j = add i 6
    v = call sys_moved j v
    others = add others v
    a = mul v 1000
    a = udiv a c
    j = add i SYS_TUSB
    call sys_set j a
  end
  ; the desktop's own thread is the rest of the working time
  a = call sys_get SYS_LOAD
  a = mul a 10
  o = mul others 1000
  o = udiv o c
  a = sub a o
  if lt a 0
    a = 0
  end
  call sys_set SYS_TDESK a
  x = call sys_hist_add
endfn

fn sys_read !hw
  w = static SYW
  now = call ms_now
  l = ld64 w 2
  d = sub now l
  if ult d 1000
    ret
  end
  st64 w 2 now
  t = ld64 w 1
  ; work is the time in which the processor did not halt, whichever thread it was
  th = call cpu_get 0 CF_IDLE
  tc = static TCYC
  b = ld64 tc th
  b = call sys_moved SYL_IDLE b
  b = sub t b
  if lt b 0
    b = 0
  end
  st64 w 0 0
  st64 w 1 0
  if ne t 0
    b = mul b 100
    b = udiv b t
    call sys_set SYS_LOAD b
  end
  t = call pmm_total
  f = call pmm_free_count
  f = sub t f
  t = shr t 8
  f = shr f 8
  call sys_set SYS_RAM t
  call sys_set SYS_RAMUSED f
  m = call vfs_mounted
  t = 0
  f = 0
  if ne m 0
    t = call nf_get 1
    f = call vfs_free_blocks
    ; what the snapshot holds is given up when the room is needed: it counts as free
    sn = static SNV
    x = ld64 sn 2
    f = add f x
  end
  t = shl t 2
  f = shl f 2
  call sys_set SYS_DISK t
  call sys_set SYS_DISKFREE f
  ; the table of processors does not change: read it once
  c = call sys_get SYS_CPUS
  if eq c 0
    call smp_discover
    s = static SMPD
    c = ld64 s SM_FOUND
    call sys_set SYS_CPUS c
  end
  ; the battery, as the power thread last read it (kernel/acpi.p)
  bp = -1
  bs = 0
  bm = -1
  rdy = call pw_get PW_READY
  if eq rdy 1
    pr = call bat_get BV_PRESENT
    if gt pr 0
      bp = call bat_get BV_PCT
      bs = call bat_get BV_STATE
      bs = and bs 7
      bs = or bs 16
      bm = call bat_get BV_MIN
    end
    ac = call bat_get BV_AC
    if eq ac 1
      bs = or bs 8
    end
    ld = call bat_get BV_LID
    if eq ld 0
      bs = or bs 32
    end
  end
  call sys_set SYS_BATT bp
  call sys_set SYS_BATST bs
  call sys_set SYS_BATMIN bm
  sv = call svc_find 0x74656e
  v = 0
  if ge sv 0
    v = call sv_get sv SV_STATE
    x = call sv_get sv SV_RESTARTS
    call sys_set SYS_SVCR x
  end
  call sys_set SYS_SVCS v
  mv = call os_mod_state 0
  x = call os_mod_state 1
  x = shl x 4
  mv = or mv x
  x = call os_mod_state 2
  x = shl x 8
  mv = or mv x
  x = call os_mod_state 3
  x = shl x 12
  mv = or mv x
  call sys_set SYS_MODS mv
  ; the sound service and the USB service
  v = 0
  x = 0
  sv = call svc_find 0x646e756f73
  if ge sv 0
    v = call sv_get sv SV_STATE
    x = call sv_get sv SV_RESTARTS
    x = and x 65535
  end
  sv = call svc_find 0x627375
  if ge sv 0
    fs = call sv_get sv SV_STATE
    fs = shl fs 8
    v = or v fs
    fr = call sv_get sv SV_RESTARTS
    fr = and fr 65535
    fr = shl fr 16
    x = or x fr
  end
  call sys_set SYS_XSVS v
  call sys_set SYS_XSVR x
  sv = call svc_find 0x6b736964
  v = 0
  if ge sv 0
    v = call sv_get sv SV_STATE
    x = call sv_get sv SV_RESTARTS
    call sys_set SYS_DSKR x
  end
  sv = call svc_find 0x73656c6966
  if ge sv 0
    fs = call sv_get sv SV_STATE
    fs = shl fs 8
    v = or v fs
    fr = call sv_get sv SV_RESTARTS
    fr = shl fr 16
    x = call sys_get SYS_DSKR
    x = and x 0xffff
    x = or x fr
    call sys_set SYS_DSKR x
  end
  call sys_set SYS_DSKS v
  ; what the network service said when it was last asked (kernel/netcli.p): nothing here waits for it
  v = call nc_cached 7
  call sys_set SYS_NETTX v
  v = call nc_cached 8
  call sys_set SYS_NETRX v
  v = call nc_cached 0
  if ne v 0
    v = 1
  end
  call sys_set SYS_LINK v
  v = call ticks_now
  v = udiv v 100
  call sys_set SYS_UP v
  call sys_secs
  call sys_rates
  call sys_set SYS_OK 1
  ; one line on the debug console for the tests, with the first reading that has a drive in it
  p = ld64 w 3
  if eq p 0
    if ne m 0
      st64 w 3 1
      outb 0xe9 10
      outb 0xe9 115
      outb 0xe9 121
      outb 0xe9 115
      for i 1 7
        v = call sys_get i
        call sys_dec v
      end
      outb 0xe9 10
    end
  end
  ; after a minute, the speeds
  p = ld64 w 3
  if eq p 1
    v = call sys_get SYS_UP
    if ugt v 60
      st64 w 3 2
      outb 0xe9 115
      outb 0xe9 121
      outb 0xe9 114
      for i 12 21
        v = call sys_get i
        if lt v 0
          v = 0
        end
        call sys_dec v
      end
      outb 0xe9 10
    end
  end
endfn

; Sound: the card's driver, the mixer and the unpacking of NeOS's sounds are a service outside the kernel (svc/sound.p), loaded
; as a module when the machine has a card. The desktop asks it: how it stands about once a second, the volume when that changes
; or the service is new, and a sound when one is asked for. A sound is asked for with SYS_SNDCUE (shell/pstbump.p) and played by
; shell/sound.p; when nothing has asked for one by the time the desktop first shows, the log in piece plays there. An app that
; sets SYS_SNDGO hears the NeOS chime, which the service brought along. While anything plays the desktop also asks how loud it
; is, for the colours (apps/alive.p). No call waits longer than half a second, and without a service each says no at once.
; With `sndtest` on the command line every sound is then played in turn, for tests/test_sounds.py.
; SNDT words: 0 woken: the desktop has shown or a sound was asked for, 1 last volume + 1, 2 the service's epoch the volume was set
; in, 3 tick of the last look, 4 the next sound of the test (0 none), 5 tick when all went quiet, 6 tick since which a sound waits
; for a card
static SNDT 64
fn snd_tick !hw
  w = static SNDT
  st = call gget G_STAGE
  cue = call sys_get SYS_SNDCUE
  a = ld64 w 0
  if eq a 0
    go = 0
    if eq st ST_DESK
      go = 1
    end
    if ne cue 0
      go = 1
    end
    if eq go 0
      ret
    end
    st64 w 0 1
    if eq cue 0
      cue = SND_LOGIN
      call sys_set SYS_SNDCUE cue
    end
    p = 0x74736574646e73
    x = call cmd_has p 7
    if ne x 0
      st64 w 4 1
    end
  end
  k = call sys_get SYS_SND
  g = call sys_get SYS_SNDGO
  now = call ticks_now
  last = ld64 w 3
  d = sub now last
  ; how often to look: seldom while there is no card, often while something plays or waits to be played
  every = 100
  if eq k 0
    every = 200
    if ne cue 0
      every = 20
    end
  end
  n = call sys_get SYS_SNDN
  if ne n 0
    every = 20
  end
  if eq last 0
    d = every
  end
  if ne g 0
    if ne k 0
      d = every
    end
  end
  if uge d every
    x = add now 1
    st64 w 3 x
    k = call sc_status
    call sys_set SYS_SND k
    n = call sc_cached 2
    call sys_set SYS_SNDN n
  end
  if eq k 0
    ; nothing to play it: a test sound that was asked for is not kept for later. A sound of the system waits three seconds, for
    ; the start-up piece is asked for while the card's driver is still being loaded
    call sys_set SYS_SNDGO 0
    call sys_set SYS_SNDLVL 0
    if ne cue 0
      t = ld64 w 6
      if eq t 0
        t = or now 1
        st64 w 6 t
      end
      t = sub now t
      if ugt t 300
        call sys_set SYS_SNDCUE 0
        st64 w 6 0
      end
    end
    ret
  end
  st64 w 6 0
  v = call ss_get S_VOL
  m = call ss_get S_MUTE
  if ne m 0
    v = 0
  end
  v = add v 1
  l = ld64 w 1
  ep = call sc_epoch
  le = ld64 w 2
  ch = 0
  if ne l v
    ch = 1
  end
  if ne le ep
    ch = 1
  end
  if ne ch 0
    x = sub v 1
    x = call sc_master x
    if eq x 0
      st64 w 1 v
      ep = call sc_epoch
      st64 w 2 ep
    end
  end
  if ne g 0
    call sys_set SYS_SNDGO 0
    v = call ss_get S_SYSVOL
    v = mul v 256
    v = udiv v 100
    if ne v 0
      x = call sc_chime v
      n = 1
    end
    ; for the tests: the chime plays
    outb 0xe9 10
    outb 0xe9 115
    outb 0xe9 110
    outb 0xe9 100
    x = add k 48
    outb 0xe9 x
    outb 0xe9 10
  end
  ; the test: one sound after another, each a second after the last has ended
  t = ld64 w 4
  if ne t 0
    if eq st ST_DESK
      if eq cue 0
        if ne n 0
          st64 w 5 now
        end
        q = ld64 w 5
        if eq q 0
          ; the desktop has just shown: its own sound comes first
          q = now
          st64 w 5 now
        end
        q = sub now q
        if ge q 100
          cue = t
          t = add t 1
          if gt t SND_N
            t = 0
          end
          st64 w 4 t
          st64 w 5 now
        end
      end
    end
  end
  if ne cue 0
    call sys_set SYS_SNDCUE 0
    v = call ss_get S_SYSVOL
    v = mul v 256
    v = udiv v 100
    if ne v 0
      x = call snd_play cue v
      n = 1
    end
    ; for the tests: the card and what plays, as snd<card>.<two digits>
    outb 0xe9 10
    outb 0xe9 115
    outb 0xe9 110
    outb 0xe9 100
    x = add k 48
    outb 0xe9 x
    outb 0xe9 46
    x = udiv cue 10
    x = add x 48
    outb 0xe9 x
    x = urem cue 10
    x = add x 48
    outb 0xe9 x
    outb 0xe9 10
  end
  ; how loud it is now, for the colours (apps/alive.p): the square root, so that quiet sounds show too; nothing when the volume
  ; is 0. Asked only while something plays, and the answer also says whether anything still does
  x = 0
  if ne n 0
    x = call sc_loud
    n2 = call sc_cached 2
    g2 = call sc_gone
    if ne g2 0
      n2 = 0
    end
    ; a sound that was only just asked for may not be counted yet
    if eq n 1
      if ne cue 0
        n2 = 1
      end
      if ne g 0
        n2 = 1
      end
    end
    n = n2
    x = shl x 1
    x = call isqrt x
    if gt x 256
      x = 256
    end
    v = call ss_get S_VOL
    m = call ss_get S_MUTE
    if eq v 0
      x = 0
    end
    if ne m 0
      x = 0
    end
  end
  call sys_set SYS_SNDN n
  call sys_set SYS_SNDLVL x
endfn

static PSG 8
; what the agents work on is the system's own: every service the kernel has, with its state and how often it was started
; again, goes to the table Wrench reads; a restart Wrench asked for (through the harness, after its gate) is done here
static PSA 16
fn pst_agents !hw
  h = call agx_have
  if eq h 0
    ret
  end
  ; the clock, for the usage log and the limits on time: milliseconds since start, and the date and time (read from the
  ; clock chip once, then counted on)
  pa = static PSA
  now = call ticks_now
  w0 = ld64 pa 0
  if eq w0 0
    w0 = call rtc_now
    st64 pa 0 w0
    st64 pa 1 now
  end
  t0 = ld64 pa 1
  d = sub now t0
  d = udiv d 100
  w0 = add w0 d
  ms = mul now 10
  call ac_clock ms w0
  for s 0 SVC_MAX
    st = call sv_get s SV_STATE
    if ne st SS_NONE
      v = 0
      if eq st SS_RUN
        v = 1
      end
      if eq st SS_FAILED
        v = 2
      end
      nm = call sv_get s SV_NAME
      r = call sv_get s SV_RESTARTS
      call aw_svc_feed s nm v r
      w = call aw_svc_want s
      if ne w 0
        ok = call svc_revive s
        outb 0xe9 60
        ok = add ok 114
        outb 0xe9 ok
      end
    end
  end
  ; and every driver module, for Sparkplug: loaded, out, or left down by the watcher; taking one out or loading it is the
  ; kernel's work, asked for through the harness
  for m 0 MOD_MAX
    ms = call md_get m MD_STATE
    if ne ms MS_NONE
      v = 0
      again = 0
      rip = 0
      if eq ms MS_LOADED
        v = 1
        sv = call md_get m MD_SVC
        ss = call sv_get sv SV_STATE
        if eq ss SS_FAILED
          v = 2
        end
        again = call sv_get sv SV_RESTARTS
        rip = call sv_get sv SV_FAULT
      end
      nm = call md_get m MD_NAME
      call akd_feed m nm v again rip
      w = call akd_want m
      if eq w 1
        r = call mod_unload m
      end
      if eq w 2
        x = call mod_wanted m
        if ne x 0
          r = call mod_load m
        end
      end
    end
  end
endfn

fn pst_tick !hw
  call dkf_tick
  call sys_read
  call rpt_tick
  call dkt_tick
  call snd_tick
  rt = call ticks_now
  rt = mul rt 10
  call vega_clock rt
  call agx_reflex
  call agx_lmlog
  mk = call agc_marks
  sh = 56
  while ge sh 0
    c = shr mk sh
    c = and c 255
    if ne c 0
      outb 0xe9 60
      outb 0xe9 c
    end
    sh = sub sh 8
  end
  ; debug console, for the tests: 'g' and the stage, each time it changes: 0 first-time guide, 1 sign in, 2 desktop
  w = static PSG
  t = call gget G_STAGE
  t = add t 1
  r = ld64 w 0
  if ne r t
    st64 w 0 t
    t = add t 47
    outb 0xe9 103
    outb 0xe9 t
    ; the desktop is up and the owner is in: a system started on trial now becomes the system ('U' and what came of it)
    if eq t 50
      u = call upd_confirm
      if ne u 0
        u = add u 48
        outb 0xe9 85
        outb 0xe9 u
      end
      ; and a slot the boot loader had to pass over is written again from this one ('H' and what came of it)
      u = call upd_heal
      if ne u 0
        u = add u 48
        outb 0xe9 72
        outb 0xe9 u
      end
    end
  end
  ; someone asked for the network service (1) or the disk service (2) to be crashed ('K' on the debug console when it is done)
  u = call sys_get SYS_SVCKILL
  if eq u 6
    ; the network service, and left down, as after five ends in a minute (`services fail`)
    sv = call svc_find 0x74656e
    if ge sv 0
      call svc_fail sv
    end
    outb 0xe9 75
    call sys_set SYS_SVCKILL 0
    u = 0
  end
  if uge u 4
    sv = call svc_find 0x646e756f73
    if eq u 5
      sv = call svc_find 0x627375
    end
    if ge sv 0
      call svc_kill sv 1
    end
    outb 0xe9 75
    call sys_set SYS_SVCKILL 0
    u = 0
  end
  if eq u 3
    sv = call svc_find 0x73656c6966
    if ge sv 0
      call svc_kill sv 1
    end
    outb 0xe9 75
    call sys_set SYS_SVCKILL 0
    u = 0
  end
  if eq u 2
    sv = call svc_find 0x6b736964
    if ge sv 0
      call svc_kill sv 1
    end
    outb 0xe9 75
    call sys_set SYS_SVCKILL 0
    u = 0
  end
  if eq u 1
    sv = call svc_find 0x74656e
    if ge sv 0
      call svc_kill sv 1
    end
    outb 0xe9 75
    call sys_set SYS_SVCKILL 0
  end
  call pst_agents
  ; someone asked for a driver to be taken out (1) or loaded (2) while the system runs ('M' and what came of it)
  u = call sys_get SYS_MODCMD
  x = and u 15
  if ne x 0
    if ult x 3
      u = call os_mod_cmd u
      outb 0xe9 77
      outb 0xe9 u
    end
  end
  ; someone asked for an update ('V' and what came of it)
  u = call sys_get SYS_UPD
  if eq u 1
    u = call upd_apply
    outb 0xe9 86
    t = add u 48
    outb 0xe9 t
    u = add u 10
    call sys_set SYS_UPD u
  end
  call snap_tick
  q = static PSQ
  t = call gget G_TICK
  r = urem t 30
  if eq r 0
    n = static HNET
    v = ld64 n 0
    call shell_net_set v
    hm = call rtc_hm
    call shell_time_set hm
    ; the date once a minute: it is read with the clock chip at rest, which can take a while
    r = urem t 1800
    d = call gget G_DAY
    if eq d 0
      r = 0
    end
    if eq r 0
      v = call rtc_now
      if ne v 0
        v = div v 1000000
        d = call cal_from_ymd v
        call shell_day_set d
      end
    end
  end
  rd = ld64 q 2
  if eq rd 0
    ret
  end
  call uw_tick
  call lkf_tick
  call sdv_tick
  now = call ms_now
  gap = ld64 q 13
  st64 q 13 now
  gap = sub now gap
  gap = udiv gap 5
  lt = ld64 q 9
  d = sub now lt
  if ugt d 2000
    st64 q 9 now
    call pst_settings_save
    call pst_state_save
    call pst_saved_fact
  end
  sv = static PSV
  dirty = ld64 q 1
  if ne dirty 0
    ver = ld64 q 0
    seen = ld64 q 7
    if ne ver seen
      st64 q 7 ver
      st64 q 8 now
      st64 sv 5 0
      first = ld64 q 12
      if eq first 0
        st64 q 12 now
      end
    end
    ; when nothing changed for a second and a half, or something always does: then every ten seconds
    lc = ld64 q 8
    d = sub now lc
    go = 0
    if ugt d 1500
      go = 1
    end
    first = ld64 q 12
    d = sub now first
    if ugt d 10000
      go = 1
    end
    ; a file job shows its window until its files are written: it does not wait for a pause
    hu = ld64 q 16
    if ne hu 0
      st64 q 16 0
      go = 1
    end
    ; files that did not fit are tried again when something changes, or every ten seconds: each try writes them anew
    lf = ld64 sv 5
    if ne lf 0
      d = sub now lf
      if ult d 10000
        go = 0
      end
    end
    if ne go 0
      ; a fifth more time between two pictures, on any machine
      if lt gap 12
        gap = 12
      end
      if gt gap 100
        gap = 100
      end
      f = call pst_sync gap
      if ge f 0
        st64 q 1 0
        st64 q 12 0
        st64 sv 3 f
        st64 sv 5 0
        if ne f 0
          st64 q 8 now
          st64 q 12 now
          st64 q 1 1
          st64 sv 5 now
        end
        call pst_saved_fact
      end
    end
  end
endfn

; the machine is about to go off or restart: save now what pst_tick would save within the next seconds
fn pst_final !hw
  q = static PSQ
  rd = ld64 q 2
  if eq rd 0
    ret
  end
  call sdv_tick
  call pst_settings_save
  call pst_state_save
  call sek_final
  call dkf_final
  dirty = ld64 q 1
  if ne dirty 0
    f = call pst_sync 0
    st64 q 1 f
    sv = static PSV
    st64 sv 3 f
  end
  call pst_saved_fact
endfn
