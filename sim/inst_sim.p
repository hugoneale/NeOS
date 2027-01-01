; The installer's and NeBoot's screens as a Linux program (tools/build-instsim.sh): no disk, no kernel, only install/pic.p.
; Input: the asset pack, then lines of numbers: "S screen step note permille disk disks" draws one, "L n hidden text" is what was typed before it,
; "D i kind sectors" a disk, "O" and "M" the choices of where NeOS goes, "G w h" the size, "P x y" where the pointer rests, "B n k" a screen of NeBoot. Every S and B writes a picture.
fn main -> i64 !os
  call rd_assets
  n = call rd_all
  in = static IN
  call mo_init
  call sets_init
  call gset G_W SW
  call gset G_H SH
  call gset G_STAGE ST_SETUP
  call fx_font
  pos = 0
  v = static ISV
  while lt pos n
    op = ld8 in pos
    pos = add pos 1
    for i 0 8
      st64 v i 0
    end
    k = 0
    while lt pos n
      ch = ld8 in pos
      pos = add pos 1
      if eq ch 10
        break
      end
      if eq ch 32
        if eq k 2
          if eq op 76
            break
          end
        end
        k = add k 1
        cont
      end
      d = sub ch 48
      if ult d 10
        x = ld64 v k
        x = mul x 10
        x = add x d
        st64 v k x
      end
    end
    a = ld64 v 1
    b = ld64 v 2
    c = ld64 v 3
    if eq op 71
      call gset G_W a
      call gset G_H b
    end
    if eq op 80
      call gset G_MX a
      call gset G_MY b
    end
    if eq op 68
      b = shl b 48
      b = or b c
      call ip_disk a b
    end
    if eq op 76
      call ip_set IP_LEN a
      call ip_set IP_HID b
      t = static IPB
      for i 0 a
        ch = ld8 in pos
        st8 t i ch
        pos = add pos 1
      end
      pos = add pos 1
    end
    if eq op 66
      call boot_view a b
    end
    ; "O i kind sectors" a choice of where NeOS goes, "M mode choices why": 0 the whole disk, 1 beside, 2 repair; why 1 no room, 2 a bad table, 3 MBR
    if eq op 79
      b = shl b 48
      b = or b c
      call ip_opt a b
    end
    if eq op 77
      call ip_set IP_MODE a
      call ip_set IP_NOPT b
      w = 0
      if eq c 1
        w = add T_IP_NOFREE 1
      end
      if eq c 2
        w = add T_IP_BADTAB 1
      end
      if eq c 3
        w = add T_IP_OLDTAB 1
      end
      call ip_set IP_WHY w
    end
    if eq op 83
      call ip_set IP_SCR a
      call ip_set IP_STEP b
      call ip_set IP_NOTE c
      x = ld64 v 4
      call ip_set IP_PCT x
      x = ld64 v 5
      call ip_set IP_DEV x
      x = ld64 v 6
      call ip_set IP_NDEV x
      w = call gget G_W
      h = call gget G_H
      call gfx_size w h
      call fx_init w h
      fb = static FB
      call gl_frame 0
      call wall_still fb
      call ip_draw
      call ux_draw fb
      ; the pointer has rested where "P x y" put it for more than two seconds (shell/tip.p)
      px = call gget G_MX
      if ne px 0
        for i 1 4
          t = call mo_real
          t = add t 2100
          r = call tip_due t
          call wall_still fb
          call ip_draw
          call ux_draw fb
        end
        call emit_bare
      end
      call emit_ppm fb
    end
  end
  ret 0
endfn
static ISV 64

; screen a of NeBoot (SC_ in boot/ui.p); b: letters typed, line chosen or how far
fn boot_view a:i64 b:i64 !os
  call draw_base
  if le a SC_SET2
    call pw_static a
    if gt b 20
      e = add T_WRONG 1
      call sset S_ERR e
      b = 0
    end
    call pw_dyn b 0
    call sset S_ERR 0
  end
  if eq a SC_ENC
    call enc_static
    call enc_dyn b
  end
  if eq a SC_MENU
    call menu_static b 0
    call menu_rows b 5
  end
  if eq a SC_BED
    call bed_static
    ; b: 0 all is well, 1 a repair is needed, 2 at work
    call sset S_BST 8
    c3 = xor b 1
    call sset S_C3 c3
    call sset S_TT 0
    call tclear_all
    for i 0 6
      k = add T_TR1 i
      call tprint k
    end
    if eq b 2
      call sset S_BST 3
      call sset S_C3 1
    end
    call bed_dyn
    call trace_dyn
  end
  if eq a SC_TERM
    ; b tiles: shells, and a list of files as the second
    call term_static
    call term_demo b
    call term_dyn 0
  end
  if eq a SC_OFF
    call msg_static T_REBOOT T_BYE
  end
  if eq a SC_WORK
    call work_static 1
  end
  fb = static FB
  call emit_ppm fb
endfn

fn term_demo n:i64
  call sset S_NT n
  call sset S_FT 0
  for i 0 4
    k = 0
    if eq i 1
      k = 1
    end
    b = add S_TKND i
    call sset b k
  end
  call sset S_TT 0
  call tclear_all
  call tclear_in
  call tprint T_T1
  call tprint T_T2
  call tprint T_THELP
endfn
