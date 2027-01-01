; prog/rt.p: the start and the loop of a windowed program, in core P-Type: ask for the window, then wait, handle, draw.
; A program brings app_init, app_key, app_click and app_draw; the handlers below it may bring too (prog/<name>.p comes last and wins).
fn dtw f:i64 s:buf -> i64 !os
  r = syscall 11 f s
  ret r
endfn

; time has passed (for a program that asked for it in prog/PROGS), or something it draws from has changed
fn app_tick win:i64
endfn

; files are picked up from its area id: it picks them and answers with carry_give; and files were let go over its area id
fn app_drag win:i64 id:i64
endfn
fn app_drop win:i64 id:i64 mods:i64
endfn

; called before each wait: a slice of long work, about 60 ms at most, and 1 when there is more of it. Then the program does not wait: it
; handles what has come, draws and is called again
fn app_work win:i64 -> i64
  ret 0
endfn

; a game (pix_fast): the desktop has begun a new round, time for the next picture
fn app_frame win:i64
endfn

; the desktop wants this file or folder shown
fn app_open win:i64 ino:i64
endfn

; the desktop wants part a of the program shown (Settings: one of its pages)
fn app_show win:i64 a:i64
endfn

; its window has tabs and something is to be done with the one in slot s (apps/tabs.p)
fn app_tab win:i64 op:i64 s:i64 t:i64
endfn

; the right button on control hit (-1: the menu key). Without a list of its own the window's menu shows
fn app_right win:i64 hit:i64
  call ctx_new
  call ctx_show win
endfn

; 1 when the window may close; 0 when the program keeps it open and says why in its window
fn app_may_close win:i64 -> i64
  ret 1
endfn

; the window is closing: the last moment to save
fn app_leave win:i64
endfn

; 1 while it holds work that is not saved
fn app_unsaved win:i64 -> i64
  ret 0
endfn

; the window is painted: what is in it goes to the desktop
fn rt_draw win:i64 !os
  call env_load
  w = call env 1
  h = call env 2
  call pl_new
  call cw_set win
  call dq_load
  call app_draw win w h
  call dq_stale
  l = static PL
  m = call px 0
  m = shl m 3
  u = slice l 0 m
  r = syscall 9 u
endfn

fn main -> i64 !os
  call env_load
  b = static ATB
  n = call atext AT_TITLE
  t = slice b 0 n
  r = syscall 8 0 t
  if lt r 0
    ret 1
  end
  call env_load
  win = call env 0
  call cw_set win
  call app_init win
  ev = static PEV
  loop
    more = call app_work win
    more = xor more 1
    r = syscall 10 ev more
    ; time has passed: what the desktop said for the last picture is asked afresh (build/prog/desk.p)
    call dq_stale
    ; asking for the state takes a round of the desktop. A game (PX 15) has no time for that with every picture and every key: only
    ; when something else has happened, and only then its window is drawn anew. Any other program asks and draws every time
    gs = call px 15
    all = 0
    if eq gs 0
      all = 1
      call env_load
    end
    call cw_set win
    ticked = 0
    while eq r 1
      k = ld64 ev 0
      a = ld64 ev 1
      c = ld64 ev 2
      d = ld64 ev 3
      oth = 1
      if ne gs 0
        if eq k 2
          oth = 0
        end
        if eq k 13
          oth = 0
        end
        ; mail from the sound service: whoever sent the request reads it
        if eq k 6
          oth = 0
        end
      end
      if ne oth 0
        if eq all 0
          all = 1
          call env_load
        end
      end
      call cw_set win
      if eq k 13
        call app_frame win
      end
      if eq k 2
        call ln_mods c
        call app_key win a c
      end
      if eq k 3
        h = shr d 32
        call px_set 7 h
        d = and d 0xffffffff
        call ln_mods h
        call ln_press c d
        call app_click win a c d
      end
      if eq k 4
        call app_leave win
        ret 0
      end
      ; one tick, then the window is drawn: a program that works longer in a tick than the next one takes to come would otherwise
      ; never draw. Those that came meanwhile are passed over, ticks_since knows the time
      if eq k 5
        if eq ticked 0
          call app_tick win
        end
        ticked = 1
      end
      if eq k 9
        call app_show win a
      end
      if eq k 10
        call app_right win a
      end
      if eq k 11
        call app_drag win a
      end
      if eq k 12
        call app_drop win a c
      end
      if eq k 14
        call app_tab win a c d
      end
      if eq k 8
        m = call app_may_close win
        if ne m 0
          call app_leave win
          ret 0
        end
        call d_stay
      end
      r = syscall 10 ev 0
    end
    if lt r 0
      ret 2
    end
    f = call px 2
    if ne f 0
      call px_set 2 0
      f = sub f 1
      call app_open win f
    end
    q = call px 1
    if ne q 0
      call app_leave win
      ret 0
    end
    if ne all 0
      call rt_draw win
    end
    d = call app_unsaved win
    o = call px 3
    if ne d o
      call px_set 3 d
      call d_dirty d
    end
  end
  ret 0
endfn
