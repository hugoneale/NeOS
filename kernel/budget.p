; kernel/budget.p: who may have how much memory (docs/MEMORY.md).
;
; The frame allocator hands a frame to whoever asks until none is left, and the kernel stops when its own heap, a page table or a
; thread's stack then finds none (stop 3). Before this file every large user kept a number of its own back (64 frames in sys_room,
; 64 in the hypervisor, 8 MiB behind the RAM drive), and nothing held memory for the kernel against all of them together.
;
; The budget is one place that says no before the frames are gone:
;   - a reserve that only the system may go below: 1/16 of the memory, at least 16 MiB and at most 256 MiB;
;   - classes of users. A class may have a ceiling, and a counted class says what it holds (take, give);
;   - a level (calm, short, tight) that the holders of memory they can do without look at: a language model gives up its caches
;     when memory is short and its weights when someone was refused (ai/model.p);
;   - a pool that is not RAM at all: the memory of a graphics card, empty until a driver says how much the card has.
;
; Classes: 0 the system (kernel heap, page tables, stacks: never refused while a frame is left), 1 programs (ring 3: apps, services,
; modules), 2 AI (a model's weights and caches), 3 a full-screen mode (a guest of the hypervisor, a game), 4 a graphics card's memory.
const BUD_SYS 0
const BUD_PROG 1
const BUD_AI 2
const BUD_MODE 3
const BUD_CARD 4
const BUD_N 5
; answers of bud_fits
const BUD_OK 0
const BUD_OVER 1
const BUD_LOW 2
; BUD words: 0 the reserve in frames, 1 set up, 2 frames of the largest request refused since bud_asked_clear, 3 frames a card has,
; 8+c frames class c holds, 16+c its ceiling (0: none of its own), 24+c how often it was refused
static BUD 512

fn bud_get i:i64 -> i64
  b = static BUD
  v = ld64 b i
  ret v
endfn

fn bud_set i:i64 v:i64
  b = static BUD
  st64 b i v
endfn

; after pmm_init. The reserve follows the memory the machine has; AI may hold three quarters of it at most
fn bud_init
  t = call pmm_total
  r = shr t 4
  if ult r 4096
    r = 4096
  end
  if ugt r 65536
    r = 65536
  end
  call bud_set 0 r
  c = shr t 2
  c = mul c 3
  k = add 16 BUD_AI
  call bud_set k c
  call bud_set 1 1
endfn

fn bud_reserve -> i64
  r = call bud_get 0
  ret r
endfn

fn bud_used cls:i64 -> i64
  k = add 8 cls
  r = call bud_get k
  ret r
endfn

fn bud_ceiling cls:i64 -> i64
  k = add 16 cls
  r = call bud_get k
  ret r
endfn

fn bud_refused cls:i64 -> i64
  k = add 24 cls
  r = call bud_get k
  ret r
endfn

; the most a class may hold from now on, in frames (0: no ceiling of its own). What it holds already stays
fn bud_limit cls:i64 frames:i64
  if uge cls BUD_N
    ret
  end
  k = add 16 cls
  call bud_set k frames
endfn

; a driver says how much memory its card has, in frames
fn bud_card_set frames:i64
  call bud_set 3 frames
endfn

; how many frames class cls could still be given now
fn bud_room cls:i64 -> i64
  if uge cls BUD_N
    ret 0
  end
  u = call bud_used cls
  if eq cls BUD_CARD
    t = call bud_get 3
    if ule t u
      ret 0
    end
    r = sub t u
    ret r
  end
  f = call pmm_free_count
  if ne cls BUD_SYS
    rs = call bud_get 0
    if ule f rs
      ret 0
    end
    f = sub f rs
  end
  c = call bud_ceiling cls
  if ne c 0
    if ule c u
      ret 0
    end
    c = sub c u
    if ult c f
      f = c
    end
  end
  ret f
endfn

; may class cls have n frames more? BUD_OK, BUD_OVER (its own ceiling) or BUD_LOW (the system's reserve would be cut into)
fn bud_fits cls:i64 n:i64 -> i64
  if uge cls BUD_N
    ret BUD_OVER
  end
  u = call bud_used cls
  if eq cls BUD_CARD
    t = call bud_get 3
    h = add u n
    if ugt h t
      ret BUD_OVER
    end
    ret BUD_OK
  end
  c = call bud_ceiling cls
  if ne c 0
    h = add u n
    if ugt h c
      ret BUD_OVER
    end
  end
  f = call pmm_free_count
  if eq cls BUD_SYS
    if ult f n
      ret BUD_LOW
    end
    ret BUD_OK
  end
  rs = call bud_get 0
  need = add rs n
  if ult f need
    ret BUD_LOW
  end
  ret BUD_OK
endfn

; the same question for a class that is not counted (programs: their pages are counted by process), with the refusal noted
fn bud_may cls:i64 n:i64 -> i64
  r = call bud_fits cls n
  if eq r BUD_OK
    ret 1
  end
  call bud_note cls n
  ret 0
endfn

fn bud_note cls:i64 n:i64
  k = add 24 cls
  x = call bud_get k
  x = add x 1
  call bud_set k x
  w = call bud_get 2
  if ugt n w
    call bud_set 2 n
  end
endfn

; class cls now holds n frames more: BUD_OK, or why not. The frames themselves the caller takes from the frame allocator
fn bud_take cls:i64 n:i64 -> i64
  r = call bud_fits cls n
  if ne r BUD_OK
    call bud_note cls n
    ret r
  end
  k = add 8 cls
  u = call bud_get k
  u = add u n
  call bud_set k u
  ret BUD_OK
endfn

; class cls holds n frames that it has already (memory that came with the image): counted against its ceiling, and nothing is
; asked of the free memory. BUD_OK or BUD_OVER
fn bud_hold cls:i64 n:i64 -> i64
  if uge cls BUD_N
    ret BUD_OVER
  end
  k = add 8 cls
  u = call bud_get k
  h = add u n
  c = call bud_ceiling cls
  if ne c 0
    if ugt h c
      call bud_note cls n
      ret BUD_OVER
    end
  end
  call bud_set k h
  ret BUD_OK
endfn

fn bud_give cls:i64 n:i64
  if uge cls BUD_N
    ret
  end
  k = add 8 cls
  u = call bud_get k
  if ugt n u
    n = u
  end
  u = sub u n
  call bud_set k u
endfn

; 0 calm, 1 short (less than twice the reserve is free), 2 tight (less than the reserve and a quarter)
fn bud_level -> i64
  f = call pmm_free_count
  rs = call bud_get 0
  t = shr rs 2
  t = add t rs
  if ult f t
    ret 2
  end
  t = shl rs 1
  if ult f t
    ret 1
  end
  ret 0
endfn

; the largest request that was refused since the last clear, in frames: someone needs that much
fn bud_asked -> i64
  r = call bud_get 2
  ret r
endfn

fn bud_asked_clear
  call bud_set 2 0
endfn
