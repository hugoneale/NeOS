; prog/rt.p: the start and the loop of a windowed program, in core P-Type: ask for the window, then wait, handle, draw.
; A program brings app_init, app_key, app_click and app_draw; the handlers below it may bring too (prog/<name>.p comes last and wins).
fn dtw f:i64 s:buf -> i64 !os
  r = syscall 11 f s
  ret r
endfn

; time has passed (for a program that asked for it in prog/PROGS), or something it draws from has changed
fn app_tick win:i64
endfn

; a game (pix_fast): the desktop has begun a new round, time for the next picture
fn app_frame win:i64
endfn

; the desktop wants this file or folder shown
fn app_open win:i64 ino:i64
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
    r = syscall 10 ev 1
    ; asking for the state takes a round of the desktop. A game has no time for that with every picture and every key: only when
    ; something else has happened, and only then its window is drawn anew
    gs = call px 7
    all = 0
    while eq r 1
      k = ld64 ev 0
      a = ld64 ev 1
      c = ld64 ev 2
      d = ld64 ev 3
      more = 1
      if ne gs 0
        if eq k 2
          more = 0
        end
        if eq k 10
          more = 0
        end
        ; mail from the sound service: whoever sent the request reads it
        if eq k 6
          more = 0
        end
      end
      if ne more 0
        if eq all 0
          all = 1
          call env_load
        end
      end
      call cw_set win
      if eq k 10
        call app_frame win
      end
      if eq k 2
        call app_key win a c
      end
      if eq k 3
        call app_click win a c d
      end
      if eq k 4
        call app_leave win
        ret 0
      end
      if eq k 5
        call app_tick win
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
    q = call px 8
    or_ = or all q
    if ne or_ 0
      call px_set 8 0
      call env_load
      w = call env 1
      h = call env 2
      call pl_new
      call cw_set win
      call app_draw win w h
      l = static PL
      m = call px 0
      m = shl m 3
      u = slice l 0 m
      r = syscall 9 u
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
