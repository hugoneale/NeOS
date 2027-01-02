; What a game asks of the kernel itself, because it is too much or too often for a request to the desktop (docs/GAMES.md):
;  54 pix_rows(ptr, bytes, y | rows << 16 | last << 32, stride)
;        rows of its picture, from its own memory straight into its place in the desktop's sheet of pictures (apps/pic.p). ptr is
;        the first pixel of row y, stride the bytes from one row to the next, bytes what the rows cover in its memory. At most 64 KiB
;        of pixels a call, so that nobody waits long for the kernel's lock. last: the picture is whole, the desktop shows it
;  55 game_in(ptr, bytes)
;        the controllers, the keys that are held and the pointer, for the window that has them and for nobody else: a program behind
;        another window reads zeros here, so it cannot listen to what is typed there
; 54 needs the right px (a picture), 55 the right gm (a game). The desktop's thread says where a picture lies (gm_bind) and who is in front (gm_front).
; This kernel copies; it shares no memory. A program that ends or a window that closes leaves nothing behind that points anywhere.
const SYS_PIXROWS 54
const SYS_GAMEIN 55
; 56 see_rows(ptr, bytes, off): the picture of the screen that the person lets this program see (apps/share.p), from its byte off on,
;    at most 64 KiB a call. Needs the right se, and the desktop's word for this one process (see_bind); ended by the same word
const SYS_SEE 56
const MAY_SEE 4194304
; 0 the process that may look (0: none), 1 where the picture lies, 2 its bytes
static SEE 24
const MAY_PIC 512
const MAY_GAME 262144
const GM_MOST 65536
; words of GMT, 8 for each process: 0 where the first pixel lies (0: no picture), 1 bytes from row to row there, 2 width, 3 height,
; 4 whole pictures so far, 5 the slot, 6 the last picture the desktop has noticed
static GMT 2048
; 0 the process in front, 1 what it is told about itself (1 in front, 2 full screen), 2 and 3 the pointer in its picture, 4 its buttons
static GMF 40
; the keys that are down: one bit for each scan code (set 1), from 128 on those with 0xe0 before them (kbd_poll in boot/hw.p)
static GMK 32
static GMO 160

fn gm_get p:i64 k:i64 -> i64
  t = static GMT
  i = shl p 3
  i = add i k
  r = ld64 t i
  ret r
endfn

; 1 when process p is a game with a picture: it is told of every round of the desktop
fn gm_plays p:i64 -> i64
  a = call gm_get p 0
  m = call uv_get p UV_MAY
  m = and m MAY_GAME
  if eq a 0
    ret 0
  end
  if eq m 0
    ret 0
  end
  ret 1
endfn

fn gm_set p:i64 k:i64 v:i64
  t = static GMT
  i = shl p 3
  i = add i k
  st64 t i v
endfn

; a process starts, or its picture has gone
fn gm_reset p:i64
  s = static SEE
  x = ld64 s 0
  if eq x p
    st64 s 0 0
  end
  for k 0 8
    call gm_set p k 0
  end
  f = static GMF
  x = ld64 f 0
  if eq x p
    st64 f 0 0
    st64 f 1 0
  end
endfn

; the picture of process p: w x h pixels from address a on, rows step bytes apart; slot is its number in the sheet
fn gm_bind p:i64 a:i64 step:i64 wh:i64 slot:i64 !hw
  f = call irq_save
  w = shr wh 16
  h = and wh 65535
  call gm_set p 1 step
  call gm_set p 2 w
  call gm_set p 3 h
  call gm_set p 4 0
  call gm_set p 5 slot
  call gm_set p 6 0
  call gm_set p 0 a
  call irq_restore f
endfn

; the place in the sheet is given back: nobody writes there any more. Without the lock, because the desktop's pure code calls this
; (apps/pic.p): a copy that is under way on another CPU at this moment still ends, at most 64 KiB of pixels and all within the sheet
fn gm_drop slot:i64
  for p 1 MAXPROC
    a = call gm_get p 0
    s = call gm_get p 5
    if ne a 0
      if eq s slot
        call gm_set p 0 0
      end
    end
  end
endfn

; the slot of process p when a picture has been finished since this was last asked, else 0
fn gm_news p:i64 -> i64 !hw
  f = call irq_save
  r = 0
  a = call gm_get p 0
  if ne a 0
    n = call gm_get p 4
    s = call gm_get p 6
    if ne n s
      call gm_set p 6 n
      r = call gm_get p 5
    end
  end
  call irq_restore f
  ret r
endfn

; who has the keys and the controllers from now on (0: nobody), and where the pointer is in its picture
fn gm_front p:i64 how:i64 x:i64 y:i64 bt:i64 !hw
  f = call irq_save
  g = static GMF
  st64 g 0 p
  st64 g 1 how
  st64 g 2 x
  st64 g 3 y
  st64 g 4 bt
  call irq_restore f
endfn

; key sc (0 to 255) goes down or up
fn gm_key sc:i64 down:i64
  if ugt sc 255
    ret
  end
  k = static GMK
  w = shr sc 6
  b = and sc 63
  b = shl 1 b
  x = ld64 k w
  x = or x b
  if eq down 0
    x = xor x b
  end
  st64 k w x
endfn

; process p may look at n bytes from address a on; p 0: nobody may any more
fn see_bind p:i64 a:i64 n:i64 !hw
  f = call irq_save
  s = static SEE
  st64 s 0 p
  st64 s 1 a
  st64 s 2 n
  call irq_restore f
endfn

fn see_copy pid:i64 va:i64 n:i64 off:i64 -> i64 !hw
  m = call uv_get pid UV_MAY
  m = and m MAY_SEE
  if eq m 0
    ret E_ACCES
  end
  s = static SEE
  p = ld64 s 0
  if ne p pid
    ret E_ACCES
  end
  if ugt n GM_MOST
    ret E_INVAL
  end
  z = ld64 s 2
  if ugt off z
    ret E_INVAL
  end
  e = add off n
  if ugt e z
    ret E_INVAL
  end
  x = or va n
  x = or x off
  x = and x 7
  if ne x 0
    ret E_INVAL
  end
  ok = call urange va n
  if eq ok 0
    ret E_FAULT
  end
  root = call pget pid P_PML4
  b = ld64 s 1
  b = add b off
  i = 0
  while ult i n
    a = add va i
    pa = call as_user_pa root a
    if eq pa 0
      ret E_FAULT
    end
    pt = call vm_pte_in root a 0
    if eq pt 0
      ret E_FAULT
    end
    ew = phys pt 8
    w = ld64 ew 0
    w = and w 2
    if eq w 0
      ret E_FAULT
    end
    k = and a 4095
    k = sub 4096 k
    left = sub n i
    if ugt k left
      k = left
    end
    d = phys pa k
    at = add b i
    t = phys at k
    q = shr k 3
    for j 0 q
      x = ld64 t j
      st64 d j x
    end
    i = add i k
  end
  ret 0
endfn

fn gm_call pid:i64 nr:i64 f:buf -> i64 !hw
  if eq nr SYS_SEE
    a1 = ld64 f 8
    a2 = ld64 f 9
    a3 = ld64 f 12
    r = call see_copy pid a1 a2 a3
    ret r
  end
  m = call uv_get pid UV_MAY
  need = MAY_PIC
  if eq nr SYS_GAMEIN
    need = MAY_GAME
  end
  m = and m need
  if eq m 0
    ret E_ACCES
  end
  a1 = ld64 f 8
  a2 = ld64 f 9
  if eq nr SYS_GAMEIN
    r = call gm_input pid a1 a2
    ret r
  end
  a3 = ld64 f 12
  a4 = ld64 f 5
  r = call gm_rows pid a1 a2 a3 a4
  ret r
endfn

fn gm_input pid:i64 va:i64 n:i64 -> i64 !hw
  if ne n 160
    ret E_INVAL
  end
  o = static GMO
  for i 0 20
    st64 o i 0
  end
  g = static GMF
  r = 0
  p = ld64 g 0
  if eq p pid
    r = ld64 g 1
    for i 0 4
      j = mul i 3
      for k 0 3
        x = call pad_get i k
        q = add j k
        st64 o q x
      end
    end
    ks = static GMK
    for i 0 4
      x = ld64 ks i
      q = add i 12
      st64 o q x
    end
    for i 2 5
      x = ld64 g i
      q = add i 14
      st64 o q x
    end
  end
  e = call ucopy_out pid va o 160
  if lt e 0
    ret e
  end
  ret r
endfn

; one row: n bytes (a multiple of 4) from va of the process with page table root to address d. 0, or E_FAULT
fn gm_row root:i64 va:i64 d:i64 n:i64 -> i64 !hw
  i = 0
  while ult i n
    a = add va i
    pa = call as_user_pa root a
    if eq pa 0
      ret E_FAULT
    end
    k = and a 4095
    k = sub 4096 k
    left = sub n i
    if ugt k left
      k = left
    end
    s = phys pa k
    at = add d i
    t = phys at k
    m = shr k 3
    ; two pixels at a time; the byte above the colour stays 0, as everywhere in the sheet
    for j 0 m
      x = ld64 s j
      x = and x 0x00ffffff00ffffff
      st64 t j x
    end
    x = and k 4
    if ne x 0
      j = shl m 1
      x = ld32 s j
      x = and x 0xffffff
      st32 t j x
    end
    i = add i k
  end
  ret 0
endfn

fn gm_rows pid:i64 va:i64 n:i64 what:i64 step:i64 -> i64 !hw
  base = call gm_get pid 0
  if eq base 0
    ret E_NOENT
  end
  w = call gm_get pid 2
  h = call gm_get pid 3
  y = and what 65535
  rows = shr what 16
  rows = and rows 65535
  e = add y rows
  if ugt e h
    ret E_INVAL
  end
  if ne rows 0
    wb = shl w 2
    m = mul wb rows
    if ugt m GM_MOST
      ret E_INVAL
    end
    if ult step wb
      ret E_INVAL
    end
    if ugt step GM_MOST
      ret E_INVAL
    end
    ; what is read lies wholly in what the program named, and each row wholly in its own memory
    m = sub rows 1
    m = mul m step
    m = add m wb
    if ne m n
      ret E_INVAL
    end
    x = and va 3
    if ne x 0
      ret E_INVAL
    end
    root = call pget pid P_PML4
    ds = call gm_get pid 1
    d = mul y ds
    d = add d base
    for i 0 rows
      ok = call urange va wb
      if eq ok 0
        ret E_FAULT
      end
      r = call gm_row root va d wb
      if lt r 0
        ret r
      end
      va = add va step
      d = add d ds
    end
  end
  x = shr what 32
  if ne x 0
    c = call gm_get pid 4
    c = add c 1
    call gm_set pid 4 c
  end
  ret 0
endfn
