; shell/pcrun.p: P-Type's own compiler runs inside NeOS (ROADMAP 5.14). The program is selfhost/pc.p from the P-Type repository,
; built for NeOS by tools/genpc.py; it is in /apps on the drive like every program NeOS brings along.
; It runs as a process of its own, without a window and without any right. It is started for one source file and one result, and
; those two are all it can reach: it asks for "the next piece of my source" and hands over "a piece of my result" (system call 21,
; prog/desk.txt), and names no file. What it has to say (pc: error E line N) goes to whoever started it, with how it ended.
; The desktop does not wait for it: an app asks for a run (pcx_ask), the desktop starts it on its next round and answers its
; requests with every other program's (uw_tick, pcr_pump), and the app asks now and then how it ended (pcx_result).
;   PCR: 0 the process, 1 its generation, 2 the source, 3 the result, 4 when it started (ticks), 5 the state (0 nothing, 1 it runs,
;        2 asked for, 3 ended), 6 the result was made for this run, 7 bytes of result so far, 8 runs started, 9 how it ended,
;        10 bytes of what it said (in PCT)
; A compiler that runs longer than this is ended (the NeOS kernel takes a few seconds on a slow machine)
const PCR_TICKS 30000
const PCR_MAX 16777216
static PCRUN 128
static PCTXT 512

fn pcr_is pid:i64 -> i64
  g = static PCRUN
  p = ld64 g 0
  r = 0
  if eq p pid
    if ne pid 0
      a = ld64 g 1
      b = call pget pid P_GEN
      if eq a b
        r = 1
      end
    end
  end
  ret r
endfn

; the next piece of the source: n bytes from off into o; how many there were, 0 at the end, -1 when this is not the compiler
fn ud_pc_read pid:i64 off:i64 o:buf n:i64 -> i64 !hw
  ok = call pcr_is pid
  if eq ok 0
    ret -1
  end
  g = static PCRUN
  src = ld64 g 2
  k = call vfs_kind src
  if ne k VKIND_FILE
    ret -1
  end
  if ugt off PCR_MAX
    ret -1
  end
  m = len o
  if ugt n m
    n = m
  end
  r = call dkf_rd src off o n
  ret r
endfn

; a piece of the result: the bytes of s belong at off, which is where the last piece ended. n when they are in the file, else 0
fn ud_pc_write pid:i64 off:i64 s:buf n:i64 -> i64
  ok = call pcr_is pid
  if eq ok 0
    ret 0
  end
  g = static PCRUN
  out = ld64 g 3
  k = call vfs_kind out
  if ne k VKIND_FILE
    ret 0
  end
  done = ld64 g 7
  if ne off done
    ret 0
  end
  m = len s
  if ne n m
    ret 0
  end
  x = add off n
  if ugt x PCR_MAX
    ret 0
  end
  ; straight into the file's room, and the file is not called changed until all of it is there (pcr_end): saving looks at
  ; changed files whenever there is a pause, and would write a growing result to the drive again and again
  r = call vgrow out x
  if eq r 0
    ret 0
  end
  d = static VD
  base = call vget out V_OFF
  base = add base off
  for i 0 n
    c = ld8 s i
    j = add base i
    st8 d j c
  end
  call vset out V_SIZE x
  st64 g 7 x
  ret n
endfn

fn pcr_mark c:i64 !hw
  outb 0xe9 125
  outb 0xe9 c
endfn

; ---------------------------------------------------------------- what an app calls
; compile source file src; the result becomes the contents of file out (fresh is 1 when out was made for this).
; 0 it will run, 1 one is running already
fn pcx_ask src:i64 out:i64 fresh:i64 -> i64
  g = static PCRUN
  s = ld64 g 5
  if eq s 1
    ret 1
  end
  if eq s 2
    ret 1
  end
  st64 g 2 src
  st64 g 3 out
  st64 g 6 fresh
  st64 g 5 2
  ret 0
endfn

; has it ended? -2 none was started, -1 not yet; otherwise how it ended in the low byte (0 the result is in the file, 1 the compiler
; refused the source, 254 there is no compiler here, 255 it failed or ran too long and was ended) and above that the bytes of
; what it said, now in o
fn pcx_result o:buf -> i64
  g = static PCRUN
  s = ld64 g 5
  if eq s 0
    ret -2
  end
  if ne s 3
    ret -1
  end
  t = static PCTXT
  n = ld64 g 10
  cap = len o
  if ugt n cap
    n = cap
  end
  for i 0 n
    c = ld8 t i
    st8 o i c
  end
  st64 g 5 0
  r = shl n 8
  code = ld64 g 9
  r = or r code
  ret r
endfn

; bytes of result written by the last run
fn pcx_bytes -> i64
  g = static PCRUN
  r = ld64 g 7
  ret r
endfn

; ---------------------------------------------------------------- the desktop's side
; A run that did not end well leaves no half result: a file made for it is removed, one that was there before is left empty
fn pcr_end code:i64 n:i64 !hw
  g = static PCRUN
  if ne code 0
    out = ld64 g 3
    k = call vfs_kind out
    if eq k VKIND_FILE
      fresh = ld64 g 6
      if ne fresh 0
        x = call vfs_remove out
      else
        call vfs_trunc out 0
      end
    end
    call pcr_mark 102
  else
    out = ld64 g 3
    k = call vfs_kind out
    if eq k VKIND_FILE
      call vfs_touch out
    end
    call pcr_mark 101
  end
  st64 g 0 0
  st64 g 9 code
  st64 g 10 n
  st64 g 5 3
endfn

fn pcr_start !hw
  g = static PCRUN
  st64 g 7 0
  src = ld64 g 2
  out = ld64 g 3
  ks = call vfs_kind src
  ko = call vfs_kind out
  n = 0
  on = call ua_on
  if ne on 0
    n = call uw_load PROG_PC
  end
  if ne ks VKIND_FILE
    n = 0
  end
  if ne ko VKIND_FILE
    n = 0
  end
  pid = 0
  if ge n 40
    f = call irq_save
    pid = call proc_create_img n -1
    if gt pid 0
      call uv_set pid UV_MAY 0
      call ud_root_set pid 0
      call pset pid P_TERM 1
      x = call pget pid P_GEN
      st64 g 0 pid
      st64 g 1 x
    end
    call irq_restore f
  end
  if le pid 0
    call pcr_end 254 0
    ret
  end
  ; the result is made in memory, also when the last one was so large that it stayed on the drive
  big = call vfs_big out
  if ne big 0
    x = call dkf_empty out
  end
  call vfs_trunc out 0
  t = call ticks_now
  st64 g 4 t
  st64 g 5 1
  x = ld64 g 8
  x = add x 1
  st64 g 8 x
  call pcr_mark 97
endfn

; The compiler reads its source and writes its result in pieces of 4 KiB, one request each. Answered once a round of the desktop,
; or even once a tick of the clock, the kernel's source would take many seconds. So here each answer is followed by handing the
; processor straight to the compiler, which takes it and asks for the next piece: a run of requests costs two ticks of a round at most
fn pcr_serve pid:i64 !hw
  rqd = static URQD
  t0 = call ticks_now
  idle = 0
  loop
    rq = call uv_get pid UV_RQ
    if eq rq 1
      idle = 0
      nr = call uv_get pid UV_RQNR
      r = E_ACCES
      if eq nr SYS_DESK
        op = call uv_get pid UV_A1
        nn = call uv_get pid UV_A2
        o = shl pid 12
        dat = slice rqd o 4096
        r = call ud_call pid op dat nn
      end
      call usrv_done pid r
    else
      idle = add idle 1
      if ugt idle 2
        break
      end
    end
    now = call ticks_now
    x = sub now t0
    if ugt x 2
      break
    end
    call sched_yield
  end
endfn

; every round of the desktop (uw_tick)
fn pcr_pump !hw
  g = static PCRUN
  s = ld64 g 5
  if eq s 2
    call pcr_start
    ret
  end
  if ne s 1
    ret
  end
  pid = ld64 g 0
  ok = call pcr_is pid
  code = 255
  if ne ok 0
    s = call pget pid P_STATE
    if eq s PS_RUN
      now = call ticks_now
      t = ld64 g 4
      x = sub now t
      if ule x PCR_TICKS
        call pcr_serve pid
        ret
      end
      call proc_kill pid -1
    else
      code = call pget pid P_EXIT
      code = and code 255
      if ugt code 1
        code = 255
      end
    end
  end
  ; what it said: the kernel keeps the first 256 bytes a process writes, whoever they were meant for
  n = 0
  if ne ok 0
    o = static PCTXT
    po = static POUT
    n = call pget pid P_OUTN
    if ugt n 256
      n = 256
    end
    base = mul pid 256
    for i 0 n
      j = add base i
      c = ld8 po j
      st8 o i c
    end
  end
  call pcr_end code n
endfn
