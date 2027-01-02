; sim_linux.p: run the real shell as a Linux program. Reads a script on stdin, one command per line:
;   M x y | D x y | U x y     pointer move, button down, button up
;   K code mods               key
;   h n | g 2, g 3, g 5      pointer to control n; the left button down, up, the right one down, where the pointer is
;   X x y                     the right button goes down
;   T                         tick (clients answer pending configures)
;   S                         render the frame and write it to stdout as a PPM
;   W inode byte              append a byte to a file of the app file system; 256 empties the file
;   P key value               a Settings value
;   Y i value                 a measurement (sys_set), as the kernel would have made it; i 99: one reading of the curves
;   C hhmm day                the time of day (the simulator has no clock without it), and the day in days since 1970 when it is given
;   f 0                       makes an empty Documents/Contacts.vcf and says its inode as "A value"
;   d c                       a letter of a path; d 0: that file is made, with the folders on the way, and its inode said as "A value"
;   a v n                     n bytes (1 to 7) of v, the lowest first, behind what that file holds
;   X inode                   the file's bytes to stderr, between a line "X <inode> <size>" and a line "X end"; 0: the file of the last d 0
;   Z ms n                    n frames that took ms each, as the governor of shell/scene.p would have seen them; Z 0 level+1 sets the level by hand
;   J k value                 file jobs (apps/fileop.p): k below 64 sets a cell of the job (14 bytes a slice, 23 removals a slice);
;                             J 99 0: the job is cancelled; J 100 n: a made-up drive that writes about n bytes a tick, J 101 1: one that cannot be written
;   H hue                     the accent of that hue, as the strip in Settings sets it (apps/alive.p)
;   G strength                how strongly the colours follow the sound, 0..100; the sound level itself is measurement 41 (Y 41 n)
;   o place                   Settings opens at this category or page (SC_ and SP_ in build/setmap.p)
;   N cell                    a cell of the per-window app state to stderr as "A value" (window * 128 + k)
;   u                         every line of words of the last picture (TEXTLOG=1)
;   q                         what the search in Start has found, a line each to stderr
;   j                         every control that has no tooltip to stderr, as "J number", and "TIP" when one is on the screen
;   A                         the colours in use to stderr as "A n": accent, writing, muted writing, card, and how far the sound has them (0..256)
;   w n                       the wheel turns, up counts up
;   i window slot             that tab gets a picture of its own and plays sound
;   O mods                    the keys held with the clicks that follow: 4 Ctrl, 8 Shift
;   E what id value           check: 34 the online AI service; 1 mode 2 x 3 y 4 w 5 h 6 used 7 min 8 focus(id ignored) 9 stage 30 power asked 31 film playing
;                             33 a byte is as wide as "?" (the fonts hold no letter for it)
;   h win kind                the program in that window asks to show (0) or record (1) the screen (apps/share.p); 2: the next picture
;   v                         the picture it was given, in place of a frame
;   p state n                 what the controllers hold (kernel/pad.p) and how many there are
;   l thing what value        a change as Edit layout makes it (shell/latedit.p): surface << 24 | key, LP_, how much
;   B                         start-up begins, as the host begins it (shell/flow.p)
; R renders a frame without output (click regions are registered while apps draw).
; A failed check prints "FAIL <line>" on stderr and the exit status is 1.
const SW 1920
static SBRN 64
; the clock the motion system reads: 33 ms per shell tick, so a recording is the same on every run
; a made-up drive for the file jobs: what shell/persist.p does in the NeOS image, by whole files, about SDRV word 0 bytes a tick.
; Word 1 not 0: nothing can be written, and each save ends with a failure
static SNK 8
static SDRV 32
fn sim_drive
  sd = static SDRV
  rate = ld64 sd 0
  if eq rate 0
    ret
  end
  q = static PSQ
  st64 q 2 1
  st64 q 16 0
  dirty = ld64 q 1
  if eq dirty 0
    ret
  end
  bad = ld64 sd 1
  sy = static PSY
  ; what may be written adds up from tick to tick, so a file larger than one tick's share takes several
  rate = ld64 sd 2
  w = ld64 sd 0
  rate = add rate w
  more = 0
  for i 2 VMAXINO
    k = call vget i V_KIND
    if ne k 0
      v = call vget i V_VER
      s = ld64 sy i
      if ne v s
        if eq bad 0
          sz = call afs_size i
          if eq more 0
            if gt rate sz
              rate = sub rate sz
              rate = sub rate 1
              st64 sy i v
            else
              more = 1
            end
          end
        end
      end
    end
  end
  if eq more 0
    rate = 0
  end
  st64 sd 2 rate
  if eq more 0
    st64 q 11 0
    st64 q 17 bad
    n = ld64 q 18
    n = add n 1
    st64 q 18 n
    if eq bad 0
      st64 q 1 0
    end
  end
endfn

; what the network thread (boot/link.p) would answer, without a network: the panel's buttons lead somewhere in the tests too
fn sim_link
  s = static DVS
  q = ld64 s 0
  a = ld64 s 5
  if ne a 0
    st64 s 5 0
    st64 s 2 5
    if eq a 2
      st64 s 2 6
      st64 s 8 2
    end
  end
  if eq q 0
    ret
  end
  st64 s 0 0
  st64 s 9 120
  if eq q LQ_SHOW
    st64 s 2 1
  end
  if eq q LQ_LOOK
    st64 s 2 2
  end
  if eq q LQ_PAIR
    st64 s 2 3
    st64 s 3 4217
  end
  if eq q LQ_STOP
    st64 s 2 0
  end
  if eq q LQ_FORGET
    p = static LKPE
    st64 p 0 0
  end
endfn

; made-up devices for the Devices panel, so the tests can see it without a network
fn sim_name p:buf c:i64
  st8 p 0 78
  st8 p 1 101
  st8 p 2 79
  st8 p 3 83
  st8 p 4 32
  st8 p 5 c
endfn
fn sim_dev a:i64 v:i64
  s = static DVS
  if ge a 111
    if le a 114
      ; the backup drive (sim/backup_sim.p)
      call sim_backup a v
      ret
    end
  end
  if eq a 110
    p = static SIMSV
    st64 p 1 v
    g = ld64 p 2
    g = add g 1
    st64 p 2 g
    ret
  end
  if lt a 32
    st64 s a v
    ret
  end
  if eq a 100
    p = static LKPE
    st64 p 0 1
    st64 p 3 12
    st64 p 4 8192
    st64 p 5 2355
    st64 p 9 v
    q = slice p 96 32
    call sim_name q 50
  end
  if eq a 101
    p = static LKFO
    st64 p 0 1
    st64 s 4 v
    q = slice p 16 32
    call sim_name q 51
  end
  if eq a 102
    p = static LKLOOK
    st64 p 0 v
  end
endfn

; the tabs of every window (shell/tabs.p), on stderr: "W window x y w h shown count", then for each tab in its order "t slot group flags x w name",
; and for each group "g number colour folded x w name"
fn emit_tnum o:buf at:i64 v:i64 -> i64
  if lt v 0
    st8 o at 45
    at = add at 1
    v = sub 0 v
  end
  at = call uw_utoa o at v
  st8 o at 32
  at = add at 1
  ret at
endfn
static SIMP 1024
; files for a test, by their whole path: 0 letters so far, 1 the file made last, and the letters from byte 16 on
static SIMPA 264
fn sim_path c:i64 !os
  p = static SIMPA
  n = ld64 p 0
  if ne c 0
    if lt n 240
      o = add n 16
      st8 p o c
      n = add n 1
      st64 p 0 n
    end
    ret
  end
  d = 1
  a = 16
  e = add n 16
  z = add e 1
  for i 16 z
    cut = 0
    kind = VKIND_DIR
    if eq i e
      cut = 1
      kind = VKIND_FILE
    else
      x = ld8 p i
      if eq x 47
        cut = 1
      end
    end
    if eq cut 1
      m = sub i a
      if gt m 0
        s = slice p a m
        f = call vfs_find d s
        if eq f 0
          f = call vfs_make d s kind
        end
        d = f
      end
      a = add i 1
    end
  end
  st64 p 0 0
  st64 p 1 d
  call emit_num d
endfn
fn sim_bytes v:i64 n:i64
  p = static SIMPA
  f = ld64 p 1
  o = static OUTB
  n = call clamp n 0 7
  for k 0 n
    w = mul k 8
    x = shr v w
    x = and x 255
    st8 o k x
  end
  s = slice o 0 n
  q = call afs_size f
  w = call afs_write f q s n
endfn

fn sim_site w:i64 s:i64
  o = static SIMP
  for i 0 256
    x = and i 15
    y = shr i 4
    c = 0xff2f7de1
    d = add x y
    if lt d 15
      c = 0xffffb020
    end
    if eq x 0
      c = 0
    end
    st32 o i c
  end
  call ts_site w s o
  v = call tt w s TT_FLAG
  v = or v TF_SND
  call tt_set w s TT_FLAG v
endfn
fn emit_tabs !os
  o = static XOUT
  t = static TST
  gt_ = static TSG
  st8 o 0 61
  st8 o 1 32
  st8 o 2 10
  s = slice o 0 3
  r = syscall 1 2 s
  for w 1 WMAXW
    on = call ts_has w
    m = call wget w W_MIN
    if ne m 0
      on = 0
    else
      if eq on 0
        u = call wget w W_USED
        if ne u 0
          ; one without tabs: w, and where it is
          st8 o 0 119
          st8 o 1 32
          at = call emit_tnum o 2 w
          for k W_X W_MODE
            v = call wget w k
            at = call emit_tnum o at v
          end
          st8 o at 10
          at = add at 1
          s = slice o 0 at
          r = syscall 1 2 s
        end
      end
    end
    if ne on 0
      st8 o 0 87
      st8 o 1 32
      at = call emit_tnum o 2 w
      for k W_X W_MODE
        v = call wget w k
        at = call emit_tnum o at v
      end
      v = call tw w TW_ACT
      at = call emit_tnum o at v
      n = call tw w TW_CNT
      at = call emit_tnum o at n
      st8 o at 10
      at = add at 1
      s = slice o 0 at
      r = syscall 1 2 s
      for p 0 n
        q = call to w p
        st8 o 0 116
        st8 o 1 32
        at = call emit_tnum o 2 q
        v = call tt w q TT_GRP
        at = call emit_tnum o at v
        v = call tt w q TT_FLAG
        at = call emit_tnum o at v
        v = call tt w q TT_X
        v = shr v 8
        at = call emit_tnum o at v
        v = call tt w q TT_W
        v = shr v 8
        at = call emit_tnum o at v
        v = call tt w q TT_NLEN
        a = mul w 32
        a = add a q
        a = mul a 32
        a = add a TT_NAME
        a = shl a 3
        for k 0 v
          b = add a k
          c = ld8 t b
          st8 o at c
          at = add at 1
        end
        st8 o at 10
        at = add at 1
        s = slice o 0 at
        r = syscall 1 2 s
      end
      for g 1 TSG_E
        u = call tgr w g 0
        if ne u 0
          st8 o 0 103
          st8 o 1 32
          at = call emit_tnum o 2 g
          v = call tgr w g 1
          at = call emit_tnum o at v
          v = call tgr w g 2
          at = call emit_tnum o at v
          v = call tgr w g 8
          v = shr v 8
          at = call emit_tnum o at v
          v = call tgr w g 9
          v = shr v 8
          at = call emit_tnum o at v
          v = call tgr w g 12
          at = call emit_tnum o at v
          v = call tgr w g 3
          a = mul w TSG_N
          a = add a g
          a = sub a 1
          a = mul a 16
          a = add a 4
          a = shl a 3
          for k 0 v
            b = add a k
            c = ld8 gt_ b
            st8 o at c
            at = add at 1
          end
          st8 o at 10
          at = add at 1
          s = slice o 0 at
          r = syscall 1 2 s
        end
      end
    end
  end
endfn


fn sim_clock
  call sim_link
  call sim_drive
  t = call gget G_TICK
  t = add t 1
  t = mul t 33
  call mo_clock_set t
endfn
const SH 1080
static FB 8294400
static PPM 6220900
; the script: up to 16 MiB, so that a test can put a song or a short film into the file system byte by byte
static IN 16777216
static OUTB 8
static XOUT 16512
static HDR 32
; scratch memory of the JPEG decoder; in the OS it is shared with the password check
static AMEM 25165824
static CUR 8

; the asset pack (build/assets.bin) comes first on stdin, then the script
; the kernel's part of a game's picture (kernel/game.p): nobody else writes into the sheet here
fn gm_drop slot:i64
endfn

fn cursor_in_fb -> i64
  ret 1
endfn

fn rd_assets !os
  a = static ASSETS
  tot = ASSET_BYTES
  n = 0
  while lt n tot
    r0 = sub tot n
    r1 = r0
    if gt r1 1048576
      r1 = 1048576
    end
    s = slice a n r1
    r = syscall 0 0 s
    if le r 0
      ret
    end
    n = add n r
  end
endfn

fn rd_all -> i64 !os
  b = static IN
  n = 0
  loop
    s = slice b n 4096
    r = syscall 0 0 s
    if le r 0
      break
    end
    n = add n r
    if gt n 16770000
      break
    end
  end
  ret n
endfn


fn emit_ppm fb:buf !os
  o = static PPM
  ; header: P6, width height (four digits each), 255 - always 17 bytes
  st8 o 0 80
  st8 o 1 54
  st8 o 2 10
  w = call gget G_W
  h = call gget G_H
  call dec4 o 3 w
  st8 o 7 32
  call dec4 o 8 h
  st8 o 12 10
  st8 o 13 50
  st8 o 14 53
  st8 o 15 53
  st8 o 16 10
  k = 17
  m = mul w h
  for i 0 m
    c = ld32 fb i
    r = shr c 16
    r = and r 255
    st8 o k r
    k = add k 1
    g = shr c 8
    g = and g 255
    st8 o k g
    k = add k 1
    bl = and c 255
    st8 o k bl
    k = add k 1
  end
  p = 0
  while lt p k
    q = sub k p
    s = slice o p q
    r = syscall 1 1 s
    if le r 0
      ret
    end
    p = add p r
  end
endfn

fn emit_share !os
  w = call gget G_W
  h = call gget G_H
  b = static SSHB
  pw = call shg 4
  ph = call shg 5
  if eq pw 0
    pw = 2
    ph = 2
  end
  call gset G_W pw
  call gset G_H ph
  call emit_ppm b
  call gset G_W w
  call gset G_H h
endfn

fn dec4 o:buf at:i64 v:i64
  d = 1000
  for i 0 4
    q = udiv v d
    q = urem q 10
    q = add q 48
    j = add at i
    st8 o j q
    d = udiv d 10
  end
endfn

fn fail line:i64 !os
  b = static OUTB
  st8 b 0 70
  call dec4 b 1 line
  st8 b 5 10
  s = slice b 0 6
  r = syscall 1 2 s
endfn

static PATHB 32
; the AI variant: the language model comes from /tmp/neos.nem when it exists (the bootable image carries it in RAM instead)
fn rd_ai !os
  m = static MODEL
  p = static PATHB
  tot = len m
  if le tot 4096
    ret
  end
  st64 p 0 0x6f656e2f706d742f
  st64 p 1 0x6d656e2e73
  s = slice p 0 14
  fd = syscall 2 s 0
  if lt fd 0
    ret
  end
  n = 0
  while lt n tot
    r0 = sub tot n
    if gt r0 1048576
      r0 = 1048576
    end
    s2 = slice m n r0
    r = syscall 0 fd s2
    if le r 0
      ret
    end
    n = add n r
  end
endfn

static HOUT 64
; L: every control on screen, one "kind x y w h" line each, to stderr
; every control without a tooltip (shell/tip.p), as "J number" on stderr
fn emit_bare !os
  v = call tip_on
  if ne v 0
    o = static HOUT
    st8 o 0 84
    st8 o 1 73
    st8 o 2 80
    st8 o 3 10
    s = slice o 0 4
    r = syscall 1 2 s
  end
  t = static UXT
  cnt = ld64 t 0
  o = static HOUT
  for i 0 cnt
    b = mul i 5
    b = add b 1
    v = ld64 t b
    n = call tip_said v
    if eq n 0
      q = udiv v 10000
      q = urem q 10
      q = add q 48
      st8 o 0 74
      st8 o 1 32
      st8 o 2 q
      call dec4 o 3 v
      st8 o 7 10
      s = slice o 0 8
      r = syscall 1 2 s
    end
  end
endfn

; u: every line of words of the last picture, for the contrast map (tests/test_ground.py): "w x y width font colour", y the line they stand on.
; Only the simulator built with TEXTLOG=1 writes them down (sim/textlog.p)
static TLG 131072
fn emit_words !os
  t = static TLG
  o = static HOUT
  n = ld64 t 1
  for i 0 n
    b = mul i 5
    b = add b 2
    st8 o 0 119
    p = 1
    for f 0 5
      j = add b f
      v = ld64 t j
      st8 o p 32
      p = add p 1
      p = call uw_utoa o p v
    end
    st8 o p 10
    p = add p 1
    s = slice o 0 p
    r = syscall 1 2 s
  end
endfn

; h n: the pointer goes to the middle of the control numbered n, of the window in front or of the desktop
fn to_hit n:i64
  t = static UXT
  cnt = ld64 t 0
  m = call gget G_FOCUS
  m = shl m 12
  m = add m n
  got = 0
  x = -1
  y = 0
  for i 0 cnt
    b = mul i 5
    b = add b 1
    v = ld64 t b
    if ne got 0
      if eq v n
        v = -1
      end
    end
    if eq v m
      v = n
      got = 1
    end
    if eq v n
      j = add b 1
      x = ld64 t j
      j = add b 3
      w = ld64 t j
      w = shr w 1
      x = add x w
      j = add b 2
      y = ld64 t j
      j = add b 4
      w = ld64 t j
      w = shr w 1
      y = add y w
    end
  end
  if ge x 0
    call shell_event 1 x y
  end
endfn
fn emit_hits !os
  t = static UXT
  cnt = ld64 t 0
  o = static HOUT
  for i 0 cnt
    b = mul i 5
    b = add b 1
    p = 0
    for f 0 5
      j = add b f
      v = ld64 t j
      if eq f 0
        ; five digits: a control of window 3 and up is past 9999
        q = udiv v 10000
        q = urem q 10
        q = add q 48
        st8 o p q
        p = add p 1
      end
      call dec4 o p v
      p = add p 4
      st8 o p 32
      p = add p 1
    end
    p = sub p 1
    st8 o p 10
    p = add p 1
    s = slice o 0 p
    r = syscall 1 2 s
  end
endfn

; q: what the search has found, best first, a line each to stderr: "kind which first line | second line" (DS_ in shell/find.p)
fn emit_found !os
  o = static HOUT
  n = call ds_rows
  for i 0 n
    v = call ds_at i
    k = and v 255
    a = shr v 8
    a = and a 0xffffff
    p = call uw_utoa o 0 k
    st8 o p 32
    p = add p 1
    p = call uw_utoa o p a
    st8 o p 32
    p = add p 1
    s = slice o 0 p
    r = syscall 1 2 s
    if ge k 10
      x = static IQS
      m = call ds_line2 k a 0
      s = slice x 0 m
      r = syscall 1 2 s
      st8 o 0 32
      st8 o 1 124
      st8 o 2 32
      s = slice o 0 3
      r = syscall 1 2 s
      m = call ds_line2 k a 1
      s = slice x 0 m
      r = syscall 1 2 s
    end
    st8 o 0 10
    s = slice o 0 1
    r = syscall 1 2 s
  end
endfn

; Q: every number of the interface in effect (apps/look.txt), plus 1, one "Q value" line each, to stderr
fn emit_look !os
  o = static HOUT
  for k 0 LK_N
    v = call lk k
    v = add v 1
    st8 o 0 81
    st8 o 1 32
    p = call uw_utoa o 2 v
    st8 o p 10
    p = add p 1
    s = slice o 0 p
    r = syscall 1 2 s
  end
endfn

fn emit_num v:i64 !os
  o = static HOUT
  st8 o 0 65
  st8 o 1 32
  p = call uw_utoa o 2 v
  st8 o p 10
  p = add p 1
  s = slice o 0 p
  r = syscall 1 2 s
endfn
fn emit_alive !os
  v = call th_acc
  call emit_num v
  v = call th_ink
  call emit_num v
  v = call th_muted
  call emit_num v
  v = call th_card
  call emit_num v
  v = call lc_amt
  call emit_num v
endfn

fn main -> i64 !os
  fb = static FB
  in = static IN
  call rd_assets
  call rd_ai
  call rd_stick
  call rd_backup
  n = call rd_all
  call shell_init
  ; Wednesday 23 December 2026: the simulator has no clock, and the same day each time keeps its pictures the same
  call shell_day_set 20810
  bad = 0
  branch = 0
  line = 0
  pos = 0
  while lt pos n
    op = ld8 in pos
    pos = add pos 1
    ; parse up to two numbers (optional minus) on this line
    a = 0
    bb = 0
    c = 0
    which = 0
    neg = 0
    while lt pos n
      ch = ld8 in pos
      pos = add pos 1
      if eq ch 10
        break
      end
      if eq ch 32
        which = add which 1
      end
      if eq ch 45
        neg = 1
      end
      if ge ch 48
        if le ch 57
          d = sub ch 48
          if eq which 1
            a = mul a 10
            a = add a d
          end
          if eq which 2
            bb = mul bb 10
            bb = add bb d
          end
          if eq which 3
            c = mul c 10
            c = add c d
          end
        end
      end
    end
    line = add line 1
    if eq op 40
      ; ( ... ): a branch. A copy of the simulator runs the lines up to the ")" and ends there, so many presses can start from
      ; the same screen without building it again. "B nnnn ssss" on stderr says how branch n ended: 0 is well
      pid = syscall 57
      if ne pid 0
        o2 = static HOUT
        st32 o2 0 1
        ws = slice o2 0 0
        r = syscall 61 pid ws 0
        v = ld32 o2 0
        v = and v 0xffff
        if ne v 0
          bad = 1
        end
        v = call clamp v 0 9999
        st8 o2 0 66
        st8 o2 1 32
        call dec4 o2 2 branch
        st8 o2 6 32
        call dec4 o2 7 v
        st8 o2 11 10
        ws = slice o2 0 12
        r = syscall 1 2 ws
        branch = add branch 1
        while lt pos n
          op = ld8 in pos
          pos = add pos 1
          if eq op 10
            line = add line 1
          end
          if eq op 41
            pos = add pos 1
            line = add line 1
            break
          end
        end
        op = 0
      end
    end
    if eq op 41
      ret bad
    end
    if eq op 77
      call shell_event 1 a bb
    end
    if eq op 68
      call shell_event 2 a bb
    end
    if eq op 85
      call shell_event 3 a bb
    end
    if eq op 79
      call gset G_CMODS a
    end
    if eq op 75
      call shell_event 4 a bb
    end
    if eq op 88
      ; X x y: the right button goes down
      if gt bb 0
        call shell_event 5 a bb
      end
    end
    if eq op 108
      ; l thing what value: a change by hand (shell/latedit.p). thing is the surface << 24 | the key
      w1 = shr a 24
      w2 = and a 0xffffff
      call le_put w1 w2 bb c
    end
    if eq op 104
      call to_hit a
    end
    if eq op 103
      ; g 2, g 3, g 5: the left button goes down, comes up, the right one goes down, where the pointer is
      hx = call gget G_MX
      hy = call gget G_MY
      call shell_event a hx hy
    end
    if eq op 109
      ; m x y: the middle button
      call shell_event 8 a bb
    end
    if eq op 119
      ; w n: the wheel turns, up counts up
      call shell_event 7 a 0
    end
    if eq op 105
      ; i window slot: that tab plays sound and has a picture of its own (shell/tabside.p)
      call sim_site a bb
    end
    ; z n: the machine goes off and starts again, and the person is in (shell/session.p). n 0: shut down, 1: the power was cut
    if eq op 122
      call se_cut a
    end
    if eq op 116
      ; t: the tabs of every window
      call emit_tabs
    end
    if eq op 84
      call sim_clock
      call shell_tick
      call bkd_tick
    end
    if eq op 87
      if ge bb 256
        call vfs_trunc a 0
      else
        o1 = static OUTB
        st8 o1 0 bb
        so = slice o1 0 1
        sz = call afs_size a
        wr = call afs_write a sz so 1
      end
    end
    if eq op 88
      if eq bb 0
        ; X inode: what a file holds, for tests that read text (the Engram memory, a chat); X 0: the file of the last d 0
        xo = static XOUT
        if eq a 0
          xo = static SIMPA
          a = ld64 xo 1
          xo = static XOUT
        end
        xn = call afs_size a
        st8 xo 0 88
        st8 xo 1 32
        xp = call uw_utoa xo 2 a
        st8 xo xp 32
        xp = add xp 1
        xp = call uw_utoa xo xp xn
        st8 xo xp 10
        xp = add xp 1
        xr = slice xo xp 16000
        xg = call afs_read a 0 xr 16000
        xp = add xp xg
        st8 xo xp 10
        xp = add xp 1
        st8 xo xp 88
        xp = add xp 1
        st8 xo xp 32
        xp = add xp 1
        st8 xo xp 101
        xp = add xp 1
        st8 xo xp 110
        xp = add xp 1
        st8 xo xp 100
        xp = add xp 1
        st8 xo xp 10
        xp = add xp 1
        xs = slice xo 0 xp
        xw = syscall 1 2 xs
      end
    end
    if eq op 82
      ; R: render a frame without writing it (apps register their click regions while they draw)
      call sim_clock
      call shell_tick
      call shell_draw fb
    end
    if eq op 83
      call sim_clock
      call shell_tick
      call shell_draw fb
      call emit_ppm fb
    end
    if eq op 104
      ; h win kind: the program in that window asks to show (0) or record (1) the screen (apps/share.p); kind 2: it wants the next picture
      if eq bb 2
        r = call share_next 9
      else
        r = call share_ask 9 a bb
      end
    end
    if eq op 118
      ; v: the picture that program has been given, in place of a frame
      call emit_share
    end
    if eq op 76
      call emit_hits
    end
    if eq op 117
      call emit_words
    end
    if eq op 106
      call emit_bare
    end
    if eq op 81
      call emit_look
    end
    if eq op 113
      call emit_found
    end
    if eq op 111
      ; o place: Settings, at a category or page (SC_ and SP_ in build/setmap.p)
      call settings_open a
    end
    if eq op 78
      ; N cell: a cell of the per-window app state, as "A value" on stderr
      t = static AST
      v = ld64 t a
      call emit_num v
    end
    if eq op 73
      call emit_tree
    end
    if eq op 72
      call lc_pick a
    end
    if eq op 71
      call lc_put LK_PULSE a
    end
    ; p state n: what the controllers hold, as kernel/pad.p lays it out, and how many there are
    if eq op 112
      v = call mgh_cross a
      call mds_pads v bb
    end
    if eq op 65
      call emit_alive
    end
    if eq op 80
      call ss_put a bb
    end
    if eq op 67
      ; C hhmm: the wall clock, as the kernel would give it
      a = add a 1
      call gset G_HM a
      if ne bb 0
        bb = add bb 1
        call gset G_DAY bb
      end
    end
    if eq op 102
      ; f 0: an empty Documents/Contacts.vcf, its inode as "A value" on stderr (W fills it)
      b0 = static ATB
      d0 = call files_path AT_P_DOCS
      m0 = call atext AT_IQ_VCF
      m0 = sub m0 20
      s0 = slice b0 20 m0
      v0 = call vfs_make d0 s0 VKIND_FILE
      call emit_num v0
    end
    if eq op 100
      call sim_path a
    end
    if eq op 97
      call sim_bytes a bb
    end
    if eq op 66
      ; B: start-up, as the host begins it when it hands the screen to the shell
      call fl_begin FL_START
    end
    if eq op 86
      ; V: made-up devices. Below 32 a word of DVS (apps/link.p); 100 a paired device, 101 one that is found, 102 a look on offer
      call sim_dev a bb
    end
    if eq op 74
      ; J: a cell of the file job, or the made-up drive
      if lt a 64
        call fo_set a bb
      end
      if eq a 99
        call fop_cancel
      end
      if eq a 90
        ; J 90 0: the messages are packed as for the drive and forgotten, J 90 1: read back from there
        if eq bb 0
          knk = call nk_pack
          kept = static SNK
          st64 kept 0 knk
          call nk_forget
        else
          kept = static SNK
          knk = ld64 kept 0
          knk = call nk_unpack knk
        end
      end
      if ge a 100
        sd = static SDRV
        w = sub a 100
        st64 sd w bb
      end
    end
    if eq op 89
      ; Y: a made-up measurement, so the tests can see the panels with numbers in them; 99 takes one reading of the curves
      if eq a 99
        r = call sys_hist_add
      else
        call sys_set a bb
      end
    end
    if eq op 90
      ; Z ms n: n frames of ms each for the governor; Z 0 n: level n - 1 by hand, n 0 gives the choice back
      if eq a 0
        lv = sub bb 1
        call sc_pin lv
      else
        for i 0 bb
          call sc_feed a
        end
      end
    end
    if eq op 70
      ; F: which control has the keyboard focus, "F dddd" to stderr
      o = static HOUT
      st8 o 0 70
      st8 o 1 32
      v = call gget G_KF
      q = udiv v 10000
      q = urem q 10
      q = add q 48
      st8 o 2 q
      call dec4 o 3 v
      st8 o 7 10
      s = slice o 0 8
      r = syscall 1 2 s
    end
    if eq op 69
      ; E what id value
      v = 0
      if eq a 8
        v = call gget G_FOCUS
      end
      if eq a 9
        v = call gget G_STAGE
      end
      if eq a 10
        v = call gget G_START
      end
      if eq a 11
        ; E 11 cell value: a cell of the per-window app state (window * 128 + k)
        t = static AST
        v = ld64 t bb
      end
      if eq a 30
        ; E 30 0 value: what the shell asks of the power (1 restart, 2 off); E 31 0 value: the film that plays (shell/flow.p)
        v = call gget G_POWER
      end
      if eq a 31
        v = call fl_kind
      end
      ; E 90 k value: a Settings value, E 91 0 value: the menu or panel that is open
      if eq a 90
        v = call ss_get bb
      end
      if eq a 91
        v = call gget G_MENU
      end
      ; E 40 0 value: how much is on the clipboard; E 41 i value: its byte i (apps/line.p, tests/test_line.py)
      if eq a 40
        v = call clip_len
      end
      if eq a 41
        t = static CLIP
        v = ld8 t bb
      end
      ; E 42 0 value: how many texts the clipboard history has; E 43 i and E 44 i: how long entry i is, and whether it is pinned
      if eq a 42
        v = call cls 0
      end
      if eq a 43
        v = call cl_len bb
      end
      if eq a 44
        v = call cl_pinned bb
      end
      ; E 55 cell value, E 56, E 57: the screenshot (shell/snip.p), its pictures on top, what is drawn on it; E 58 i: pixel i of its memory
      if eq a 55
        v = call scgs bb
      end
      if eq a 56
        v = call pins bb
      end
      if eq a 57
        v = call mku bb
      end
      if eq a 58
        t = static SNA
        v = ld32 t bb
        v = and v 0xffffff
      end
      ; E 45 0 number: the screen goes into the Paste History as a picture, as the screenshot tool does it (shell/clippic.p); E 46 k: what
      ; the clipboard is (0), how long its second form (1), how large and long its picture (2, 3); E 47 i: what entry i is
      if eq a 45
        w45 = call gget G_W
        h45 = call gget G_H
        f45 = static FB
        v = sub 0 1
        v = call clip_pic_new w45 h45 v
        for y45 0 h45
          at45 = mul y45 w45
          up45 = sub at45 w45
          call clip_pic_row f45 at45 up45
        end
        v = call clip_pic_end
      end
      if eq a 46
        if eq bb 0
          v = call clip_kind
        end
        if eq bb 1
          v = call clip_rlen
        end
        if eq bb 2
          v = call clip_pic_wh
        end
        if eq bb 3
          v = call clip_pic_len
        end
      end
      if eq a 47
        v = call cl_x8 bb 2
      end
      if eq a 12
        ; E 12 inode value: size of a file in the app file system
        v = call afs_size bb
      end
      if eq a 13
        ; E 13 key value: a Settings value
        v = call ss_get bb
      end
      if eq a 14
        ; E 14 token value: a number of the interface in effect (apps/look.txt, counted from 0), plus 1: 0 is "as the theme has it"
        v = call lk bb
        v = add v 1
      end
      if eq a 15
        ; E 15 field value: the last row of the task list
        v = call tk_count
        v = sub v 1
        v = call tk_get v bb
      end
      if eq a 16
        ; E 16 0 value: the shape of the mouse pointer (CU_ in shell/cursor.p)
        v = call cur_kind
      end
      if eq a 17
        ; E 17 0 value: the step of first-time setup
        v = call gget G_STEP
      end
      if eq a 18
        ; E 18 word value: a word of the shell's state (G_*)
        v = call gget bb
      end
      if eq a 21
        ; E 21 cell value: what lies over the desktop (OV_ in shell/snap.p)
        v = call ov bb
      end
      if eq a 22
        ; E 22 0 value: the virtual screen that shows; E 22 1: how many there are
        v = call wm_screen_now
        if eq bb 1
          v = call scr_count
        end
      end
      if eq a 36
        ; E 36 word value: the sign-in screen (LGW in shell/welcome.p): 0 open, 2 the power menu, 3 the password is shown
        v = call lgw bb
      end
      if eq a 37
        ; E 37 tile * 8 + k value: a tile (TLTAB in shell/tiles.p): k 0 where, 1 what, 2 size, 3 column, 4 row; E 37 999: how many
        if eq bb 999
          v = call tln 0
        else
          k = and bb 7
          v = shr bb 3
          v = call tl v k
        end
      end
      if eq a 24
        ; E 24 cell value: a number of the scene (shell/scene.p): 1 level, 12 pictures of the lamp made, 13 laid back, 14 lamp in plain sight
        v = call sc_get bb
      end
      if eq a 26
        ; E 26 cell value: a cell of the file job (FO_ in apps/fileop.p)
        v = call fo_get bb
      end
      if eq a 38
        ; E 38 cell value: the editor (shell/edit.p). 0 whether it is open, 1 2 the surface and the key chosen, 3 the line takes letters, 4 how long
        ; it is, 5 what was answered (a text of apps/strings.txt), 6 how many steps can be undone. 1000 + kind: what the chosen thing has of it
        if eq bb 0
          v = call lt_on
        end
        if eq bb 1
          v = call lte 1
        end
        if eq bb 2
          v = call lte 2
        end
        if eq bb 3
          v = call ey 6
        end
        if eq bb 4
          v = call ey 5
        end
        if eq bb 5
          v = call ey 7
        end
        if eq bb 6
          v = call le_undos
        end
        if uge bb 1000
          v = call lte 1
          kk = call lte 2
          bb = sub bb 1000
          v = call le_get v kk bb
        end
      end
      if eq a 35
        ; E 35 0 value: how many messages are kept behind the bell, E 35 1: not seen yet, E 35 2: how many things need an answer now
        v = call msg_count
        if eq bb 1
          v = call msg_new
        end
        if eq bb 2
          v = call note_count
        end
      end
      if eq a 45
        ; E 45 what value: the cards (shell/notepop.p): 0 to 2 the kind of that card, 3 how Focus stands, 4 messages it held back, 5 the page of the
        ; list, 6 the line a controller is on, 7 the first line shown, 8 how many lines, 9 reminders that wait, 10 the source of the
        ; page, 11 what was chosen for Focus, 12 the menu that is open (9 the list). E 46 source value: how messages from it arrive
        v = 0
        if lt bb 3
          v = call nps bb 0
        end
        if eq bb 3
          v = call nfo_now
        end
        if eq bb 4
          v = call np_held
        end
        if eq bb 5
          v = call nlc 4
        end
        if eq bb 6
          v = call nlc 9
        end
        if eq bb 7
          v = call nlc 1
        end
        if eq bb 8
          v = call nlc 0
        end
        if eq bb 9
          v = call due_count
        end
        if eq bb 10
          v = call nlc 5
        end
        if eq bb 11
          v = call nfo_chosen
        end
        if eq bb 12
          v = call gget G_MENU
        end
      end
      if eq a 46
        v = call nsrc_row bb
        v = call nsrc v 1
      end
      if eq a 39
        ; E 39 what value: the modes (shell/mode.p). 0 to 4: the state of that mode, 4 the Tablet, 2 in front, 1 kept ready, 0 not loaded. 10: the mode
        ; in front, 11: is the list open, 12: how many shells are loaded, 13: the row whose name shows and one more, 14: the app
        ; of the game inside Games, 15: is its menu open, 21 to 23: the
        ; first cell of that mode's shell, and of NeoMedia the page it shows
        v = 0
        if lt bb 5
          v = call mds_state bb
        end
        if eq bb 10
          v = call mds_cur
        end
        if eq bb 11
          v = call mds_open
        end
        if eq bb 12
          v = call mds_loaded
        end
        if eq bb 13
          v = call mds_tipped
        end
        if eq bb 14
          v = call mgh_on
          if ne v 0
            v = call wget v W_APP
          end
        end
        if eq bb 15
          v = call mgh_open
        end
        if gt bb 23
          ; 24 and on: the Tablet (tab_say in shell/tablet.p): is it on, the app at the left, at the right, is the home page in front,
          ; is a side being chosen, is the keyboard up, the left one's part of the width, the page of the apps
          mm = sub bb 24
          v = call tab_say mm
          bb = 0
        end
        if gt bb 20
          v = 0
          mm = sub bb 20
          mw = call mds_win mm
          if ne mw 0
            mm = 0
            if eq bb 22
              ; MDM_PAGE, by its number: the installer's simulator has no programs
              mm = 50
            end
            v = call as_get mw mm
          end
        end
      end
      if eq a 27
        ; E 27 inode value: what kind of thing the inode is, 0 nothing, 1 a file, 2 a folder
        v = call vget bb V_KIND
      end
      if eq a 25
        ; E 25 window value: how high it floats, in sixteenths of a level
        v = add mo.win_z bb
        v = call mo_px v
      end
      if eq a 23
        ; E 23 window value: its snap group
        v = call grp_of bb
        v = call grp_size v
      end
      if eq a 30
        ; E 30 verdict count: how many entries of the agents' ledger carry this verdict (LV_ in ai/agent.p: 5 asked, 6 approved,
        ; 7 refused, 8 ran, 12 the one switch). Always 0 in the simulator without the agents (tools/build_sim_agents.sh has them)
        nl = call agx_ledger
        for q 0 nl
          vd = call agx_led q 4
          if eq vd bb
            v = add v 1
          end
        end
      end
      if eq a 31
        ; E 31 tool count: how many times this tool ran (TL_ in ai/agent.p)
        nl = call agx_ledger
        for q 0 nl
          vd = call agx_led q 4
          tl = call agx_led q 3
          if eq vd 8
            if eq tl bb
              v = add v 1
            end
          end
        end
      end
      if eq a 32
        ; E 32 0 agent: the agent whose question waits for the user (its id in the harness), 0 for none
        v = call agx_pending
      end
      if eq a 33
        ; E 33 byte 1: this byte, past the letters of a font, is as wide as "?"
        t = static CLPB
        st8 t 0 bb
        s1 = slice t 0 1
        v = call tbuf_w F_TINY s1
        st8 t 0 63
        q33 = call tbuf_w F_TINY s1
        if eq v q33
          v = 1
        end
      end
      if eq a 34
        ; E 34 what value: the bridge to an online AI service (ai/bridge.p): 0 the service chosen, 1 its state (1 a message
        ; waits for Allow, 2 allowed), 2 how long the chosen service's key is, 3 how long its model's name is. Sending is not
        ; in the simulator: an allowed message stays allowed
        if eq bb 0
          v = call bridge_service
        end
        if eq bb 1
          v = call bridge_state
        end
        if eq bb 2
          vd = call bridge_service
          v = call bridge_key_len vd
        end
        if eq bb 3
          vd = call bridge_service
          nb = static SBRN
          v = call bridge_model vd nb
        end
      end
      if lt a 8
        f = a
        if eq f 1
          v = call wget bb W_MODE
        end
        if eq f 2
          v = call wget bb W_X
        end
        if eq f 3
          v = call wget bb W_Y
        end
        if eq f 4
          v = call wget bb W_W
        end
        if eq f 5
          v = call wget bb W_H
        end
        if eq f 6
          v = call wget bb W_USED
        end
        if eq f 7
          v = call wget bb W_MIN
        end
      end
      if ne v c
        call fail line
        bad = 1
      end
    end
  end
  call wr_backup
  ret bad
endfn

; accounts are not kept here, so the quick password value is enough
fn pw_slow h:i64 -> i64
  ret h
endfn

; ---------------------------------------------------------------- a USB stick (shell/stick.p in the NeOS image): the file
; /tmp/neos-sim.stick, up to 23 MiB, is drive 0 when it exists. `V 110 1` pulls it out, `V 110 0` puts it in again
static SIMSTK 25165824
static SIMSV 64
static SIMSP 32
fn rd_stick !os
  p = static SIMSP
  v = static SIMSV
  m = static SIMSTK
  st64 p 0 0x6f656e2f706d742f
  st64 p 1 0x74732e6d69732d73
  st64 p 2 0x6b6369
  ; the length of the slice is what the system call takes as its flags: 0, only to read
  s = slice p 0 0
  fd = syscall 2 s 0
  if lt fd 0
    ret
  end
  n = 0
  loop
    r0 = sub 25165824 n
    if eq r0 0
      break
    end
    if gt r0 1048576
      r0 = 1048576
    end
    s2 = slice m n r0
    r = syscall 0 fd s2
    if le r 0
      break
    end
    n = add n r
  end
  st64 v 0 n
  st64 v 2 1
endfn

fn stick_get i:i64 k:i64 -> i64
  v = static SIMSV
  n = ld64 v 0
  out = ld64 v 1
  if ne i 0
    ret 0
  end
  if ne out 0
    ret 0
  end
  if eq n 0
    ret 0
  end
  if eq k 0
    ret 1
  end
  if eq k 1
    r = shr n 9
    ret r
  end
  r = ld64 v 2
  ret r
endfn

fn stick_ask i:i64 lba:i64 n:i64 -> i64
  v = static SIMSV
  h = call stick_get i 1
  e = add lba n
  if ugt e h
    ret 2
  end
  st64 v 3 lba
  st64 v 4 n
  ret 0
endfn

fn stick_state -> i64
  v = static SIMSV
  r = ld64 v 5
  st64 v 5 0
  st64 v 6 0
  ret r
endfn

fn stick_take off:i64 o:buf -> i64
  v = static SIMSV
  m = static SIMSTK
  lba = ld64 v 3
  at = shl lba 9
  at = add at off
  n = len o
  h = ld64 v 4
  h = shl h 9
  h = sub h off
  if ugt n h
    n = h
  end
  for k 0 n
    j = add at k
    c = ld8 m j
    st8 o k c
  end
  ; as the desktop does: it says what it had, up to 4032, which can be more than there was room for
  if ugt h 4032
    h = 4032
  end
  ret h
endfn

fn stick_copy1 i:i64 lba:i64 bytes:i64 ino:i64 -> i64
  v = static SIMSV
  m = static SIMSTK
  h = call stick_get i 0
  if eq h 0
    ret 2
  end
  ; as the desktop: no more than a megabyte before stick_state is asked, and nothing behind a piece that failed
  w = ld64 v 6
  w = add w bytes
  if ugt w 1048576
    ret 1
  end
  r = ld64 v 5
  if ne r 0
    ret 1
  end
  st64 v 6 w
  at = shl lba 9
  if lt lba 0
    ; zeros: the end of the image is never written, so its last megabyte serves
    at = 24117248
  end
  s = slice m at bytes
  off = call afs_size ino
  r = call afs_write ino off s bytes
  if ne r bytes
    st64 v 5 2
  end
  ret 0
endfn

fn stick_copy i:i64 ino:i64 runs:buf -> i64
  n = len runs
  n = shr n 4
  done = 0
  for k 0 n
    j = shl k 1
    lba = ld64 runs j
    j = add j 1
    b = ld64 runs j
    r = call stick_copy1 i lba b ino
    if ne r 0
      if eq r 2
        if eq done 0
          ret -1
        end
      end
      ret done
    end
    done = add done 1
  end
  ret done
endfn

; pieces of a file asked for ahead (kernel/lend.p, prog/sdk.p): here the file is in memory, and a piece is there at once
static SIMRA 256
fn ra_ask i:i64 off:i64 n:i64 -> i64
  t = static SIMRA
  if ugt n 131072
    n = 131072
  end
  for s 0 3
    k = shl s 2
    u = ld64 t k
    if eq u 0
      i1 = add i 1
      st64 t k i1
      k = add k 1
      st64 t k off
      sz = call afs_size i
      left = sub sz off
      if lt left 0
        left = 0
      end
      if gt n left
        n = left
      end
      k = add k 1
      st64 t k n
      ret s
    end
  end
  ret -1
endfn

fn ra_got s:i64 -> i64
  t = static SIMRA
  k = shl s 2
  k = add k 2
  n = ld64 t k
  ret n
endfn

fn ra_wait s:i64 -> i64
  n = call ra_got s
  ret n
endfn

fn ra_take s:i64 off:i64 dst:buf -> i64
  t = static SIMRA
  k = shl s 2
  i = ld64 t k
  i = sub i 1
  k = add k 1
  at = ld64 t k
  at = add at off
  k = add k 1
  n = ld64 t k
  n = sub n off
  if le n 0
    ret 0
  end
  c = len dst
  if gt n c
    n = c
  end
  r = call afs_read i at dst n
  ret r
endfn

fn ra_drop s:i64
  t = static SIMRA
  k = shl s 2
  st64 t k 0
endfn

; no clock here: a tick always has time left
fn stick_clock -> i64
  ret 0
endfn

fn stick_nap
endfn

; I: every folder and file under /home/neo to stderr, a line each: "D path" or "F path size sum", the bytes added up as
; tests/test_stick.py does (FNV-1a, 16 hex digits)
static SIMTP 1024
static SIMTB 4096
fn emit_tree !os
  p = static SIMTP
  b = static SIMTB
  for i 2 VMAXINO
    k = call vget i V_KIND
    u = 0
    if ne k 0
      u = call vfs_is_under i 3
    end
    if ne u 0
      q = slice p 2 900
      n = call vfs_path i q
      n = add n 2
      st8 p 0 68
      st8 p 1 32
      if eq k VKIND_FILE
        st8 p 0 70
        h = 0xcbf29ce484222325
        size = call afs_size i
        off = 0
        while ult off size
          r = call afs_read i off b 4096
          if le r 0
            break
          end
          for j 0 r
            c = ld8 b j
            h = xor h c
            h = mul h 0x100000001b3
          end
          off = add off r
        end
        st8 p n 32
        n = add n 1
        n = call uw_utoa p n size
        st8 p n 32
        n = add n 1
        for j 0 16
          sh = sub 15 j
          sh = mul sh 4
          d = shr h sh
          d = and d 15
          c = add d 48
          if ugt d 9
            c = add d 87
          end
          st8 p n c
          n = add n 1
        end
      end
      st8 p n 10
      n = add n 1
      w = slice p 0 n
      r = syscall 1 2 w
    end
  end
endfn
