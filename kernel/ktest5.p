; WS3 boot tests: NeSecure volume, NeFS, VFS, settings and accounts, across reboots.
; The kernel command line picks a stage; tests/test_storage.py runs the stages on one disk image in order:
;   fs=1  seal and format the drive, create files, settings and an account
;   fs=2  reboot: wrong password refused, right one opens it, everything is still there
;   fs=3  journal commit, then the machine "loses power" (exit) before the blocks are applied
;   fs=4  reboot: the journal is replayed and the interrupted change is whole
;   fs=7  fill the volume with a file: nothing more fits, but a setting and a password are still saved
;   fs=8  reboot: both are the new ones; delete the file and put the old ones back
;   fs=5  seal and format the whole drive, write a 100 MiB file      fs=6  reboot: read it back
static FP1 64
static FP2 64
static FB1 64
static TBIG 131072
static TRD 131072
static TSM 128
const FSROUNDS 40

fn fs_stage -> i64 !hw
  p = 0x313d7366
  x = call cmd_has p 4
  if ne x 0
    ret 1
  end
  p = 0x323d7366
  x = call cmd_has p 4
  if ne x 0
    ret 2
  end
  p = 0x333d7366
  x = call cmd_has p 4
  if ne x 0
    ret 3
  end
  p = 0x343d7366
  x = call cmd_has p 4
  if ne x 0
    ret 4
  end
  p = 0x353d7366
  x = call cmd_has p 4
  if ne x 0
    ret 5
  end
  p = 0x363d7366
  x = call cmd_has p 4
  if ne x 0
    ret 6
  end
  p = 0x373d7366
  x = call cmd_has p 4
  if ne x 0
    ret 7
  end
  p = 0x383d7366
  x = call cmd_has p 4
  if ne x 0
    ret 8
  end
  ret 0
endfn

; deterministic content for the big file
fn fill_big n:i64 !hw
  b = static TBIG
  for i 0 n
    x = mul i 31
    x = add x 7
    x = and x 255
    st8 b i x
  end
endfn

fn bytes_eq a:buf b:buf n:i64 -> i64 !hw
  for i 0 n
    x = ld8 a i
    y = ld8 b i
    if ne x y
      ret 0
    end
  end
  ret 1
endfn

fn path_into dst:buf which:i64 -> i64 !hw
  n = 0
  if eq which 1
    n = call str_p_docs dst
  end
  if eq which 2
    n = call str_p_deep dst
  end
  if eq which 3
    n = call str_p_hello dst
  end
  if eq which 4
    n = call str_p_hello2 dst
  end
  if eq which 5
    n = call str_p_big dst
  end
  if eq which 6
    n = call str_p_a dst
  end
  if eq which 7
    n = call str_p_b dst
  end
  if eq which 8
    n = call str_p_dotdot dst
  end
  if eq which 9
    n = call str_p_missing dst
  end
  if eq which 10
    n = call str_p_over dst
  end
  ret n
endfn

; create path (which) with text content (what: 1 hello, 2 AAAA, 3 BBBB); returns 1 when the call sequence succeeded
fn make_text which:i64 what:i64 -> i64 !hw
  p = static FP1
  d = static FB1
  pn = call path_into p which
  n = 0
  if eq what 1
    n = call str_t_hello d
  end
  if eq what 2
    n = call str_t_aaa d
  end
  if eq what 3
    n = call str_t_bbb d
  end
  fd = call vfs_open p pn 14
  if lt fd 0
    ret 0
  end
  w = call vfs_write fd d n
  c = call vfs_close fd
  if ne w n
    ret 0
  end
  ret 1
endfn

; is the file at path (which) exactly the text (what)?
fn text_is which:i64 what:i64 -> i64 !hw
  p = static FP1
  d = static FB1
  r = static TRD
  pn = call path_into p which
  n = 0
  if eq what 1
    n = call str_t_hello d
  end
  if eq what 2
    n = call str_t_aaa d
  end
  if eq what 3
    n = call str_t_bbb d
  end
  fd = call vfs_open p pn 1
  if lt fd 0
    ret 0
  end
  g = call vfs_read fd r 4096
  c = call vfs_close fd
  if ne g n
    ret 0
  end
  e = call bytes_eq r d n
  ret e
endfn

fn exists which:i64 -> i64 !hw
  p = static FP1
  pn = call path_into p which
  rc = call vfs_stat p pn
  if eq rc 0
    ret 1
  end
  ret 0
endfn

fn volume_pw w:buf -> i64 !hw
  n = call str_w_vol w
  ret n
endfn

fn fs_stage1 dev:i64 !hw
  pwb = static FP2
  pn = call volume_pw pwb
  rc = call vfs_format dev pwb pn FSROUNDS 16384
  ok = 0
  if eq rc 1
    ok = 1
  end
  call t_begin ok
  call pr_T_FSFORMAT
  call knl
  p = static FP1
  n = call path_into p 1
  r1 = call vfs_mkdir p n
  n = call path_into p 2
  r2 = call vfs_mkdir p n
  n = call path_into p 1
  r3 = call vfs_mkdir p n
  ok = 0
  if eq r1 0
    if eq r2 0
      if eq r3 -17
        ok = 1
      end
    end
  end
  call t_begin ok
  call pr_T_FSMKDIR
  call knl
  ; the file with text, read back
  ok = call make_text 3 1
  if ne ok 0
    ok = call text_is 3 1
  end
  call t_begin ok
  call pr_T_FSFILE
  call knl
  ; a 100000-byte file crosses the direct and indirect pointers; written in uneven chunks
  free0 = call vfs_free_blocks
  big = 100000
  call fill_big big
  d = static TBIG
  bp = static FP1
  bn = call path_into bp 5
  fd = call vfs_open bp bn 14
  tot = 0
  k = 0
  while ult tot big
    c = 7001
    left = sub big tot
    if ugt c left
      c = left
    end
    sl = slice d tot c
    w = call vfs_write fd sl c
    if ne w c
      break
    end
    tot = add tot c
  end
  cl = call vfs_close fd
  ok = 0
  if eq tot big
    ok = 1
  end
  call t_begin ok
  call pr_T_FSBIG
  call knl
  ; read it back in other chunk sizes
  rd = static TRD
  fd = call vfs_open bp bn 1
  tot = 0
  ok = 1
  while ult tot big
    c = 12345
    left = sub big tot
    if ugt c left
      c = left
    end
    sl = slice rd tot c
    g = call vfs_read fd sl c
    if ne g c
      ok = 0
      break
    end
    tot = add tot c
  end
  cl = call vfs_close fd
  if ne ok 0
    ok = call bytes_eq rd d big
  end
  call t_begin ok
  call pr_T_FSBIGREAD
  call knl
  ; unlink gives the blocks back
  rc = call vfs_unlink bp bn
  free1 = call vfs_free_blocks
  ok = 0
  if eq rc 0
    if eq free1 free0
      ok = 1
    end
  end
  call t_begin ok
  call pr_T_FSLEAK
  call knl
  ; rewrite it so stage 2 can check it after the reboot
  fd = call vfs_open bp bn 14
  tot = 0
  while ult tot big
    c = 8192
    left = sub big tot
    if ugt c left
      c = left
    end
    sl = slice d tot c
    w = call vfs_write fd sl c
    tot = add tot c
  end
  cl = call vfs_close fd
  ; '..' in a path, rename, atomic replace
  n = call path_into p 8
  rc = call vfs_stat p n
  ok = 0
  if eq rc 0
    ok = 1
  end
  call t_begin ok
  call pr_T_FSDOTDOT
  call knl
  ok = call make_text 6 2
  ok = call make_text 7 3
  a = static FP1
  b = static FP2
  an = call path_into a 6
  bn2 = call path_into b 7
  rc = call vfs_rename a an b bn2
  ok = 0
  if eq rc 0
    gone = call exists 6
    if eq gone 0
      ok = call text_is 7 2
    end
  end
  call t_begin ok
  call pr_T_FSRENAME
  call knl
  ; error cases
  n = call path_into p 9
  rc = call vfs_stat p n
  e1 = rc
  n = call path_into p 1
  rc = call vfs_unlink p n
  e2 = rc
  n = call path_into p 10
  rc = call vfs_mkdir p n
  e3 = rc
  ok = 0
  if eq e1 -2
    if eq e2 -39
      if eq e3 -2
        ok = 1
      end
    end
  end
  call t_begin ok
  call pr_T_FSERR
  call knl
  ; a directory with 100 entries spills over a block
  ok = 1
  nm = static FB1
  for i 0 100
    n = call path_into p 1
    st8 p n 47
    q = add n 1
    st8 p q 102
    q = add n 2
    t = udiv i 10
    t = add t 48
    st8 p q t
    q = add n 3
    t = urem i 10
    t = add t 48
    st8 p q t
    q = add n 4
    fd = call vfs_open p q 6
    if lt fd 0
      ok = 0
    else
      cl = call vfs_close fd
    end
  end
  cnt = 0
  n = call path_into p 1
  loop
    ty = call vfs_readdir p n cnt
    if le ty 0
      break
    end
    cnt = add cnt 1
  end
  if ne cnt 104
    ok = 0
  end
  call t_begin ok
  call pr_T_FSDIRBIG
  call knl
  call fs_settings_put
endfn

fn fs_settings_put !hw
  k = static FP1
  v = static FP2
  kn = call str_k_theme k
  vn = call str_v_light v
  r1 = call set_put k kn v vn
  kn = call str_k_accent k
  vn = call str_v_cherry v
  r2 = call set_put k kn v vn
  kn = call str_k_theme k
  vn = call str_v_dark v
  r3 = call set_put k kn v vn
  ok = 0
  if eq r1 0
    if eq r2 0
      if eq r3 0
        ok = 1
      end
    end
  end
  call t_begin ok
  call pr_T_SETPUT
  call knl
  nm = static FP1
  pw = static FP2
  nn = call str_u_hugo nm
  pn = call str_w_good pw
  rc = call acct_req nm nn pw pn
  r1 = call acct_add 1000 FSROUNDS
  r2 = call acct_add 1000 FSROUNDS
  ok = 0
  if eq r1 0
    if eq r2 -17
      ok = 1
    end
  end
  call t_begin ok
  call pr_T_ACCADD
  call knl
  call fs_check_auth
endfn

fn fs_check_auth !hw
  nm = static FP1
  pw = static FP2
  nn = call str_u_hugo nm
  pn = call str_w_good pw
  rc = call acct_req nm nn pw pn
  good = call acct_auth
  pn = call str_w_bad pw
  rc = call acct_req nm nn pw pn
  bad = call acct_auth
  nn = call str_u_guest nm
  pn = call str_w_good pw
  rc = call acct_req nm nn pw pn
  unk = call acct_auth
  ok = 0
  if eq good 1000
    if eq bad -1
      if eq unk -1
        ok = 1
      end
    end
  end
  call t_begin ok
  call pr_T_ACCAUTH
  call knl
endfn

fn fs_check_settings !hw
  k = static FP1
  v = static FP2
  o = static TRD
  kn = call str_k_theme k
  g = call set_get k kn o 64
  vn = call str_v_dark v
  ok = 0
  if eq g vn
    ok = call bytes_eq o v vn
  end
  kn = call str_k_accent k
  g2 = call set_get k kn o 64
  vn2 = call str_v_cherry v
  if eq g2 vn2
    e = call bytes_eq o v vn2
    if eq e 0
      ok = 0
    end
  else
    ok = 0
  end
  call t_begin ok
  call pr_T_SETGET
  call knl
endfn

fn fs_stage2 dev:i64 !hw
  w = static FP2
  pw = static FP1
  bn = call str_w_volbad pw
  rc = call vfs_mount dev pw bn
  ok = 0
  if eq rc 0
    ok = 1
  end
  call t_begin ok
  call pr_T_FSBADPW
  call knl
  pn = call volume_pw w
  rc = call vfs_mount dev w pn
  ok = 0
  if eq rc 1
    ok = 1
  end
  call t_begin ok
  call pr_T_FSMOUNT
  call knl
  ok = call text_is 3 1
  if ne ok 0
    ok = call text_is 7 2
  end
  call t_begin ok
  call pr_T_FSPERSIST
  call knl
  ; the big file is intact
  big = 100000
  call fill_big big
  d = static TBIG
  rd = static TRD
  bp = static FP1
  bq = call path_into bp 5
  fd = call vfs_open bp bq 1
  ok = 0
  if ge fd 0
    g = call vfs_read fd rd big
    cl = call vfs_close fd
    if eq g big
      ok = call bytes_eq rd d big
    end
  end
  call t_begin ok
  call pr_T_FSBIGPERSIST
  call knl
  call fs_check_settings
  call fs_check_auth
endfn

fn fs_stage3 dev:i64 !hw
  w = static FP2
  pn = call volume_pw w
  rc = call vfs_mount dev w pn
  s = static NFS
  st64 s 20 1
  ; creating /docs/a commits its journal and then the machine stops before the blocks are written in place
  rc = call make_text 6 3
  call pr_T_FSNOTREACHED
  call knl
endfn

fn fs_stage4 dev:i64 !hw
  w = static FP2
  pn = call volume_pw w
  rc = call vfs_mount dev w pn
  s = static NFS
  rp = ld64 s 19
  ok = 0
  if ne rp 0
    ok = call exists 6
  end
  call t_begin ok
  call pr_T_FSREPLAY
  call knl
  ok = call text_is 3 1
  call t_begin ok
  call pr_T_FSAFTERREPLAY
  call knl
endfn

; the huge file is 1600 pieces of 64 KiB; word i of piece c is c * 8192 + i
const HUGE_N 1600
static THUGE 65536
fn fs_huge dev:i64 rd:i64 !hw
  w = static FP2
  pn = call volume_pw w
  b = static THUGE
  p = static FP1
  rc = 0
  fl = 0
  if eq rd 0
    ns = call blk_sectors dev
    ns = sub ns VOL_LBA
    ns = and ns -8
    rc = call vfs_format dev w pn FSROUNDS ns
    fl = 14
  else
    rc = call vfs_mount dev w pn
    fl = 1
  end
  ok = 0
  if eq rc 1
    if eq rd 0
      n = call path_into p 1
      x = call vfs_mkdir p n
    end
    n = call path_into p 5
    fd = call vfs_open p n fl
    if ge fd 0
      ok = 1
      for c 0 HUGE_N
        g = 0
        base = shl c 13
        if eq rd 0
          for i 0 8192
            x = add base i
            st64 b i x
          end
          g = call vfs_write fd b 65536
        else
          g = call vfs_read fd b 65536
          for i 0 8192
            x = add base i
            y = ld64 b i
            if ne x y
              ok = 0
            end
          end
        end
        if ne g 65536
          ok = 0
        end
        if eq ok 0
          ; which piece, and what the call gave: without these a failure says nothing
          call kdec c
          call putc 32
          call kdec g
          call putc 32
          break
        end
      end
      x = call vfs_close fd
    end
  end
  if eq ok 0
    ; what format or mount gave, what open gave, and the block layer's count of errors
    call kdec rc
    call putc 32
    bs = static BLKS
    e = ld64 bs 3
    call kdec e
    call knl
  end
  call t_begin ok
  if eq rd 0
    call pr_T_FSHUGE
  else
    call pr_T_FSHUGEREAD
  end
  call knl
endfn

; ---------------------------------------------------------------- a full volume
; create the file at p and write n bytes of TBIG to it; how many went in, or the error of the open
fn full_put p:buf pn:i64 n:i64 -> i64 !hw
  d = static TBIG
  fd = call vfs_open p pn 14
  if lt fd 0
    ret fd
  end
  w = call vfs_write fd d n
  c = call vfs_close fd
  ret w
endfn

; 1 when the setting "theme" is what (0 dark, 1 light)
fn full_theme_is what:i64 -> i64 !hw
  k = static FP1
  v = static FP2
  o = static TRD
  kn = call str_k_theme k
  g = call set_get k kn o 64
  vn = call str_v_dark v
  if ne what 0
    vn = call str_v_light v
  end
  ok = 0
  if eq g vn
    ok = call bytes_eq o v vn
  end
  ret ok
endfn

; the uid that hugo's password gives (which: 0 the first one, 1 the new one), -1 when it is not the password
fn full_auth which:i64 -> i64 !hw
  nm = static FP1
  pw = static FP2
  nn = call str_u_hugo nm
  pn = call str_w_good pw
  if ne which 0
    pn = call str_w_new pw
  end
  rc = call acct_req nm nn pw pn
  r = call acct_auth
  ret r
endfn

fn fs_full dev:i64 !hw
  w = static FP2
  pn = call volume_pw w
  rc = call vfs_mount dev w pn
  call fill_big 131072
  d = static TBIG
  p = static FP1
  n = call str_p_fill p
  fd = call vfs_open p n 14
  total = 0
  last = 0
  if ge fd 0
    for i 0 4096
      last = call vfs_write fd d 131072
      if ne last 131072
        break
      end
      total = add total last
    end
    c = call vfs_close fd
  end
  ; nothing more: another file gets no block, and the free room reads as none
  n = call str_p_more p
  more = call full_put p n 12288
  free = call vfs_free_blocks
  ok = 0
  if ugt total 0
    if ne last 131072
      if eq more -28
        if eq free 0
          ok = 1
        end
      end
    end
  end
  call t_begin ok
  call pr_T_FULLFILE
  call knl
  ; a setting: the store writes a second copy and renames it over the first
  k = static FP1
  v = static TSM
  kn = call str_k_theme k
  vn = call str_v_light v
  r1 = call set_put k kn v vn
  ok = 0
  if eq r1 0
    ok = call full_theme_is 1
  end
  call t_begin ok
  call pr_T_FULLSET
  call knl
  ; a password
  x = call full_auth 1
  r1 = call acct_passwd FSROUNDS
  x = call full_auth 1
  y = call full_auth 0
  ok = 0
  if eq r1 0
    if eq x 1000
      if eq y -1
        ok = 1
      end
    end
  end
  call t_begin ok
  call pr_T_FULLACC
  call knl
  ; "/etc/../docs/cheat.bin" is a file in /docs
  n = call str_p_cheat p
  more = call full_put p n 12288
  ok = 0
  if eq more -28
    ok = 1
  end
  call t_begin ok
  call pr_T_FULLPATH
  call knl
endfn

fn fs_full2 dev:i64 !hw
  w = static FP2
  pn = call volume_pw w
  rc = call vfs_mount dev w pn
  ok = call full_theme_is 1
  x = call full_auth 1
  if ne x 1000
    ok = 0
  end
  f0 = call vfs_free_blocks
  if ne f0 0
    ok = 0
  end
  call t_begin ok
  call pr_T_FULLKEPT
  call knl
  p = static FP1
  n = call str_p_fill p
  r1 = call vfs_unlink p n
  n = call str_p_more p
  r2 = call vfs_unlink p n
  n = call str_p_cheat p
  r3 = call vfs_unlink p n
  f1 = call vfs_free_blocks
  call fill_big 12288
  n = call str_p_more p
  more = call full_put p n 12288
  r2 = call vfs_unlink p n
  ; as the stages before left them, which the test starts again after this one
  k = static FP1
  v = static TSM
  kn = call str_k_theme k
  vn = call str_v_dark v
  r4 = call set_put k kn v vn
  x = call full_auth 0
  r5 = call acct_passwd FSROUNDS
  x = call full_auth 0
  ok = 0
  if eq r1 0
    if ugt f1 100
      if eq more 12288
        if eq r4 0
          if eq r5 0
            if eq x 1000
              ok = call full_theme_is 0
            end
          end
        end
      end
    end
  end
  call t_begin ok
  call pr_T_FULLFREED
  call knl
endfn

fn k5_tests !hw
  st = call fs_stage
  if eq st 0
    ret
  end
  n = call blk_count
  if eq n 0
    call pr_NODISK
    call knl
    ret
  end
  if eq st 1
    call fs_stage1 0
  end
  if eq st 2
    call fs_stage2 0
  end
  if eq st 3
    call fs_stage3 0
  end
  if eq st 4
    call fs_stage4 0
  end
  if eq st 5
    call fs_huge 0 0
  end
  if eq st 6
    call fs_huge 0 1
  end
  if eq st 7
    call fs_full 0
  end
  if eq st 8
    call fs_full2 0
  end
endfn
