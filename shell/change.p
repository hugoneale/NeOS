; change.p: the last entries of every menu of the right button: "Edit layout", and "Change this", which opens the same editor with the part
; that was pointed at chosen and its line ready for a wish in words (shell/edit.p). Compact P-Type (lowered by `p op`).
; CHGS cells: 0 the part the next menu is for + 1 (PT_, apps/bywords.p), 1 the window it is in
static CHGS 16
fn chg k:i64 -> i64
  s = static CHGS
  ret s.u64[k]
endfn
fn chg_set k:i64 v:i64
  s = static CHGS
  s.u64[k] = v
endfn
; the menu that opens next is for part p, in window w. -1: a menu that is not about a place
fn chg_aim p:i64 w:i64
  chg_set(0, p + 1)
  chg_set(1, w)
endfn
; its entry, at the end of the menu that is being made (shell/ctx.p)
fn chg_entry
  if chg(0) == 0
    ret
  end
  ctx_sep()
  ; what Lattice lays out can also be changed by hand (shell/latui.p)
  p = chg(0) - 1
  lay = 1
  if p == PT_WIN
    ; a window: on its title bar, or what its app has laid out
    lay = 0
    if chg(1) != 0
      if wget(chg(1), W_APP) == A_START
        lay = 1
      end
      if wm_docked(chg(1)) == 0
        if wm_hit(gget(G_MX), gget(G_MY)) == chg(1) << 8 | H_TITLE
          lay = 1
        end
      end
    end
  end
  if tab_on() != 0
    lay = 0
  end
  if lay != 0
    ctx_deed(AT_LT_ENTRY, 48, CK_DO, 22)
  end
  ctx_deed(AT_BW_ENTRY, 28, CK_DO, 16)
endfn
fn chg_open
  ey_open(imax(chg(0) - 1, 0), chg(1))
endfn
