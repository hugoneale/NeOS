; shell/reclaim.p: who gives memory back when the budget has to say no (kernel/budget.p, docs/MEMORY.md), in order of how little it
; costs the person. The kernel calls bud_reclaim in the middle of a system call, with the kernel lock held: a line here must be
; quick, must not sleep, and must not free what the desktop's own thread may be reading.
;
; First what is kept ready only to be quick (nothing yet: the shells the mode switcher keeps go here, oldest first, never the
; one in front), then the language model's caches, then its weights.
fn bud_reclaim need:i64 -> i64 !hw
  freed = 0
  if ult freed need
    n = call mdl_reclaim
    freed = add freed n
  end
  ret freed
endfn

; the same from the desktop's own thread, which may also free the model's weights at once: it is not reading them here.
; 1 when class cls may have n frames now
fn bud_make_room cls:i64 n:i64 -> i64 !hw
  r = 0
  for i 0 3
    if eq r 0
      f = call bud_fits cls n
      if eq f BUD_OK
        r = 1
      else
        x = call bud_reclaim n
        call mdl_settle
      end
    end
  end
  if eq r 0
    r = call bud_may cls n
  end
  ret r
endfn
