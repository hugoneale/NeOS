; The installer's and NeBoot's screens as a Linux program (tools/build-instsim.sh): no disk, no kernel, only install/pic.p.
; Input: the asset pack, then lines of numbers: "S screen step note permille disk disks" draws one, "L n hidden text" is what was typed before it,
; "D i kind sectors" a disk, "G w h" the size, "B n k" a screen of NeBoot. Every S and B writes a picture.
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
      call lv_draw fb 0
      call ip_draw
      call ux_draw fb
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
    call sset S_BST 8
    call sset S_C3 1
    call bed_dyn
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
