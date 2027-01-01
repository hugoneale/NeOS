; apps/bywords.p: a change of one part of the desktop, asked for in words (docs/LOOK.md, "One part at a time").
; The words are the ones a whole look is asked for in (apps/gene.p, apps/lookwords.txt). Here they start from what the part looks like now
; and only the part's own numbers of apps/look.txt are changed; every other number stays as it was. The change then goes the way of all: checked,
; on trial, kept or taken back (apps/look.p). The panel that asks is shell/change.p. Compact P-Type (lowered by `p op`).
const PT_ALL 0       ; everything, as "make it calmer and blue" always meant
const PT_WALL 1      ; what is behind the windows
const PT_TOP 2       ; the top bar
const PT_DOCK 3
const PT_WIN 4       ; windows, menus and panels

; what bw_go says
const BW_NONE 0      ; no word it knows
const BW_ON 1        ; on trial
const BW_SAME 2      ; nothing of this part would change
const BW_DIM 3       ; text could not be read
; the numbers as they were before
static BWK 512

; is number k one of part p's own?
fn bw_owns p:i64 k:i64 -> i64
  if p == PT_WALL
    if k >= LK_SCENE_A
      if k <= LK_GLOW
        ret 1
      end
    end
    if k == LK_SCENE
      ret 1
    end
    if k == LK_SEED
      ret 1
    end
    if k == LK_ENERGY
      ret 1
    end
  end
  if p == PT_TOP
    if k == LK_BAR_TOP
      ret 1
    end
  end
  if p == PT_DOCK
    if k >= LK_BAR_DOCK
      if k <= LK_DOCK_SEARCH
        ret 1
      end
    end
  end
  if p == PT_WIN
    if k <= LK_CORNER
      ret 1
    end
    if k == LK_DARK
      ret 1
    end
    if k == LK_GLASS
      ret 1
    end
    if k == LK_FIELD
      ret 1
    end
    if k == LK_TEXT_BIG
      ret 1
    end
  end
  ret 0
endfn

; is k moved by itself, not grown from hue, tone and the rest?
fn bw_plain k:i64 -> i64
  if k == LK_CORNER
    ret 1
  end
  if k == LK_CARD_OPACITY
    ret 1
  end
  if k == LK_ENERGY
    ret 1
  end
  if k == LK_SEED
    ret 1
  end
  if k == LK_TEXT_BIG
    ret 1
  end
  if k == LK_DOCK_SIZE
    ret 1
  end
  if k == LK_DOCK_SEARCH
    ret 1
  end
  ret 0
endfn

; the numbers the part has now into GNG, so that "darker" and "bluer" have somewhere to start
fn bw_load p:i64
  gn_load_seen()
  if p == PT_WALL
    gng_set(LK_ENERGY, lk_or(LK_ENERGY, 50))
    gng_set(LK_SEED, lk_or(LK_SEED, 1))
    if lk_or(LK_SCENE, 0) != 1
      ret
    end
    gn_lch(lk_or(LK_SCENE_A, 0))
    L = gns(0)
    gn_lch(lk_or(LK_SCENE_C, 0))
    h2 = gns(2)
    gn_lch(lk_or(LK_SCENE_B, 0))
    gng_set(LK_HUE, gns(2))
    gng_set(LK_HARMONY, (h2 - gns(2) + 360) % 360)
    if L < 500
      gng_set(LK_TONE, clamp((L - 90) / 2, 0, 49))
      gng_set(LK_VIVID, clamp((gns(1) - 50) * 100 / 150, 0, 100))
    else
      gng_set(LK_TONE, clamp((L - 900) * 2, 50, 100))
      gng_set(LK_VIVID, clamp((gns(1) - 30) * 100 / 90, 0, 100))
    end
    ret
  end
  if p != PT_WIN
    ; a bar: from the colour it was last drawn in
    gn_lch(bar_tint(p))
    h = gns(2)
    if gns(1) < 30
      h = 0 - 1
    end
    gng_set(LK_HUE, h)
    gng_set(LK_VIVID, clamp((gns(1) - 20) * 10 / 8, 0, 100))
    L = gns(0)
    if L < 620
      gng_set(LK_TONE, clamp((L - 150) / 6, 0, 49))
    else
      gng_set(LK_TONE, clamp(50 + (L - 790) / 4, 50, 100))
    end
  end
endfn

; the colour of a bar with the numbers in GNG
fn bw_bar -> i64
  T = gng(LK_TONE)
  L = 150 + T * 6
  if T >= 50
    L = 790 + (T - 50) * 4
  end
  ret gn_fit(L, 20 + gng(LK_VIVID) * 8 / 10, gng(LK_HUE))
endfn

; a colour was asked for where there was hardly any: enough of it to be seen
fn bw_show p:i64 did:i64
  if (did >> LK_HUE) & 1 == 0
    ret
  end
  if (did >> LK_VIVID) & 1 == 0
    v = 45
    if p != PT_WIN
      v = 70
    end
    gng_set(LK_VIVID, imax(gng(LK_VIVID), v))
  end
  if (did >> LK_TINT) & 1 == 0
    gng_set(LK_TINT, imax(gng(LK_TINT), 60))
  end
  if (did >> LK_TONE) & 1 == 0
    if p != PT_WALL
      if gng(LK_TONE) > 80
        gng_set(LK_TONE, 80)
      end
    end
  end
endfn

; the words s, n small letters, as a wish for part p. What the last pass did not know is counted in GNS 13
fn bw_go s:buf n:i64 p:i64 -> i64
  gn_pass(s, n, 0)
  if gns(12) == 0
    ret BW_NONE
  end
  ; the words may name the part themselves: "make the dock green"
  if gns(16) != 0
    p = gns(16) - 1
  end
  if p == PT_ALL
    if gn_do(s, n) == 0
      ret BW_DIM
    end
    ret BW_ON
  end
  k = static BWK
  lk_begin()
  for i 0 LK_N
    k.u64[i] = lkv(LKB_DRAFT, i)
  end
  bw_load(p)
  gns_set(10, 0)
  gn_pass(s, n, 1)
  did = gns(10)
  if gng(LK_HUE) < 0
    gn_lch(bar_tint(p))
    gng_set(LK_HUE, gns(2))
  end
  bw_show(p, did)
  ; colours are grown only when a word was about colour, light or contrast
  grown = 0
  for i LK_HUE LK_SCENE
    if bw_plain(i) == 0
      if (did >> i) & 1 != 0
        grown = 1
      end
    end
  end
  if grown != 0
    for i LK_HUE LK_SCENE
      lkv_set(LKB_DRAFT, i, gng(i))
    end
    gn_grow()
  end
  for i 0 LK_N
    keep = 1
    if bw_owns(p, i) != 0
      if bw_plain(i) != 0
        if (did >> i) & 1 != 0
          lkv_set(LKB_DRAFT, i, gng(i))
          keep = 0
        end
      else
        keep = 1 - grown
      end
    end
    if keep != 0
      lkv_set(LKB_DRAFT, i, k.u64[i])
    end
  end
  own = imax(k.u64[LK_OWN], 0)
  if p == PT_WALL
    ; its own picture, unless a word asked for the theme's ("lava", "soda")
    if (did >> LK_SCENE) & 1 != 0
      lkv_set(LKB_DRAFT, LK_SCENE, 0)
    else
      ; a new form alone needs the colours too
      if did != 0
        lkv_set(LKB_DRAFT, LK_SCENE, 1)
        if lkv(LKB_DRAFT, LK_SCENE_A) < 0
          bw_scene(k)
        end
        own = own | 1
      end
    end
  end
  if grown != 0
    if p == PT_TOP
      lkv_set(LKB_DRAFT, LK_BAR_TOP, bw_bar())
    end
    if p == PT_DOCK
      lkv_set(LKB_DRAFT, LK_BAR_DOCK, bw_bar())
    end
    if p == PT_WIN
      own = own | 2
      ; the background and the bars keep following the accent there was
      if k.u64[LK_ROOM] == 0 - 1
        lkv_set(LKB_DRAFT, LK_ROOM, th_acc0())
      end
    end
  end
  if own != 0
    lkv_set(LKB_DRAFT, LK_OWN, own)
  end
  same = 1
  for i 0 LK_N
    if lkv(LKB_DRAFT, i) != k.u64[i]
      if bw_owns(p, i) != 0
        same = 0
      end
    end
  end
  if same != 0
    ret BW_SAME
  end
  ; its colours are ready: they are not grown again from the numbers of the whole look
  gns_set(17, 1)
  bad = lk_go()
  gns_set(17, 0)
  if bad != 0
    ret BW_DIM
  end
  ret BW_ON
endfn

; the four colours of a picture of its own, where only its form or its pace was asked for
fn bw_scene k:buf
  for i LK_HUE LK_SCENE
    lkv_set(LKB_DRAFT, i, gng(i))
  end
  gn_grow()
  for i 0 LK_N
    if bw_owns(PT_WALL, i) == 0
      lkv_set(LKB_DRAFT, i, k.u64[i])
    end
  end
  lkv_set(LKB_DRAFT, LK_SCENE, 1)
endfn
