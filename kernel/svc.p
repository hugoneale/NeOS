; Services: the drivers, the network and the files as programs of their own, watched from here. A service is started from an image
; that came with the system (build/svcgen.p), is given the one class of device it drives and the name it answers to, and is
; started again when it ends, for whatever reason. One that ends five times within a minute is left down and shown as failed:
; restarting it for ever would hide a fault and wear out the device.
;
; The watching is done by one kernel thread (svc_thread), ten times a second. A service that has not asked for anything in
; 30 seconds counts as hung and is ended, which makes it one that has ended.
const SVC_MAX 8
; words of SVT, 16 for each service
const SV_STATE 0
const SV_PID 1
const SV_GEN 2
const SV_IMG 3
const SV_CLASS 4
const SV_RESTARTS 5
const SV_SINCE 6
const SV_NAME 7
const SV_BURST 8
const SV_BURST0 9
const SV_LAST 10
const SV_HANGS 11
; a report is waiting to be written (shell/report.p); how the last one ended: 1 a fault, 2 ended from outside, 3 hung, 4 by itself
const SV_REPORT 12
const SV_HOW 13
const SV_FAULT 14
const SS_NONE 0
const SS_RUN 1
const SS_FAILED 2
const SS_STOPPED 3
const SVC_HANG 3000
static SVT 1024
static SVP 16
; what the processor held when each service last died of a fault: 32 words each, as UCRASH (kernel/proc.p)
static SVCR 2048

fn sv_get s:i64 k:i64 -> i64
  b = static SVT
  i = shl s 4
  i = add i k
  r = ld64 b i
  ret r
endfn

fn sv_set s:i64 k:i64 v:i64
  b = static SVT
  i = shl s 4
  i = add i k
  st64 b i v
endfn

; the name of a service, at most 8 letters packed into a word, on the console
fn sv_print s:i64 !hw
  n = call sv_get s SV_NAME
  for i 0 8
    c = and n 255
    if eq c 0
      break
    end
    call putc c
    n = shr n 8
  end
endfn

; register a service: image number, the PCI class it may drive (-1: none), its name. Its number, or -1
fn svc_add img:i64 cls:i64 name:i64 -> i64
  for s 0 SVC_MAX
    st = call sv_get s SV_STATE
    if eq st SS_NONE
      for k 0 16
        call sv_set s k 0
      end
      call sv_set s SV_STATE SS_STOPPED
      call sv_set s SV_IMG img
      call sv_set s SV_CLASS cls
      call sv_set s SV_NAME name
      ret s
    end
  end
  ret -1
endfn

; start it: a fresh process from its image, with its grants. Its pid, or negative
fn svc_start s:i64 -> i64 !hw
  f = call irq_save
  t = static UIMG
  for i 0 32768
    st64 t i 0
  end
  img = call sv_get s SV_IMG
  n = 0
  if ge img MOD_IMG0
    ; a module: its image is not part of the system image (kernel/mod.p)
    mi = sub img MOD_IMG0
    n = call mod_image mi t
  else
    n = call svc_load img t
  end
  pid = call proc_create_img n -1
  if ge pid 0
    cls = call sv_get s SV_CLASS
    if ge cls 0
      call udev_grant pid cls
    end
    ; it answers to /run/<name>
    p = static SVP
    st64 p 0 0x2f6e75722f
    nm = call sv_get s SV_NAME
    ln = 5
    for i 0 8
      c = and nm 255
      if eq c 0
        break
      end
      st8 p ln c
      ln = add ln 1
      nm = shr nm 8
    end
    g = call usrv_grant pid p ln MAY_ANSWER
    call sv_set s SV_PID pid
    g = call pget pid P_GEN
    call sv_set s SV_GEN g
    now = call ticks_now
    call sv_set s SV_SINCE now
    call ud_set pid UD_SEEN now
    call sv_set s SV_STATE SS_RUN
  else
    call sv_set s SV_STATE SS_FAILED
  end
  call irq_restore f
  if ge pid 0
    call pr_SVC_UP
    call sv_print s
    call knl
  end
  ret pid
endfn

; is its process still the one that was started, and running
fn svc_alive s:i64 -> i64
  pid = call sv_get s SV_PID
  g = call sv_get s SV_GEN
  u = call pget pid P_USED
  if eq u 0
    ret 0
  end
  pg = call pget pid P_GEN
  if ne pg g
    ret 0
  end
  st = call pget pid P_STATE
  if ne st PS_RUN
    ret 0
  end
  ret 1
endfn

; end a service on purpose (the Terminal's `service kill`, the tests): by a fault of its own when how is 1, so that what follows
; is what follows a real crash. The watcher starts it again
fn svc_kill s:i64 how:i64 !hw
  st = call sv_get s SV_STATE
  if ne st SS_RUN
    ret
  end
  pid = call sv_get s SV_PID
  a = call svc_alive s
  if eq a 0
    ret
  end
  done = 0
  if eq how 1
    ; send it to an address it does not have, the next time it is not on a processor
    for i 0 50
      f = call irq_save
      t = call pget pid P_TID
      b = call t_busy t
      ts = call tget t T_STATE
      if eq b 0
        if ne ts S_RUN
          call tset t F_RIP 0x1000
          call tset t T_STATE S_READY
          done = 1
        end
      end
      call irq_restore f
      if ne done 0
        break
      end
      call sched_sleep 1
    end
  end
  if eq done 0
    call proc_kill pid -9
  end
endfn

; end a service and leave it down, as the watcher does after five ends within a minute (the Terminal's `services fail`, for
; the tests of what repairs it)
fn svc_fail s:i64 !hw
  st = call sv_get s SV_STATE
  if ne st SS_RUN
    ret
  end
  f = call irq_save
  pid = call sv_get s SV_PID
  call sv_set s SV_STATE SS_FAILED
  call irq_restore f
  call proc_kill pid -9
  call pr_SVC_GIVEUP
  call sv_print s
  call knl
endfn

; start a service again that was left down: asked for by a person or, after a person's yes, by the agent that looks after
; services. One that runs is ended, and the watcher starts it again. 1 when something was done
fn svc_revive s:i64 -> i64 !hw
  st = call sv_get s SV_STATE
  if eq st SS_RUN
    call svc_kill s 0
    ret 1
  end
  if eq st SS_NONE
    ret 0
  end
  pid = call sv_get s SV_PID
  call proc_wait pid 50
  now = call ticks_now
  call sv_set s SV_BURST 0
  call sv_set s SV_BURST0 now
  r = call sv_get s SV_RESTARTS
  r = add r 1
  call sv_set s SV_RESTARTS r
  p = call svc_start s
  if lt p 0
    call sv_set s SV_STATE SS_FAILED
    ret 0
  end
  ret 1
endfn

; one look at every service; returns how many were started again
fn svc_check -> i64 !hw
  n = 0
  for s 0 SVC_MAX
    st = call sv_get s SV_STATE
    if eq st SS_RUN
      a = call svc_alive s
      pid = call sv_get s SV_PID
      now = call ticks_now
      hg = 0
      if ne a 0
        seen = call ud_get pid UD_SEEN
        d = sub now seen
        if ugt d SVC_HANG
          call pr_SVC_HUNG
          call sv_print s
          call knl
          h = call sv_get s SV_HANGS
          h = add h 1
          call sv_set s SV_HANGS h
          call proc_kill pid -62
          hg = 1
          a = 0
        end
      end
      if eq a 0
        x = call pget pid P_EXIT
        call sv_set s SV_LAST x
        ; keep what there is to say about it: the process's number is used again in a moment
        how = 4
        fv = call pget pid P_FAULT
        if eq x -9
          how = 2
        end
        if eq x -62
          how = 3
        end
        if le x -1000
          how = 1
          cr = static UCRASH
          sc = static SVCR
          co = shl pid 5
          so = shl s 5
          for ci 0 32
            cj = add co ci
            cv = ld64 cr cj
            cj = add so ci
            st64 sc cj cv
          end
        end
        if ne hg 0
          how = 3
        end
        call sv_set s SV_HOW how
        call sv_set s SV_FAULT fv
        call sv_set s SV_REPORT 1
        call pr_SVC_END
        call sv_print s
        call putc 32
        call kdec pid
        call knl
        ; five ends within a minute: leave it down
        b0 = call sv_get s SV_BURST0
        b = call sv_get s SV_BURST
        d = sub now b0
        if ugt d 6000
          b = 0
          call sv_set s SV_BURST0 now
        end
        b = add b 1
        call sv_set s SV_BURST b
        if ugt b 5
          call sv_set s SV_STATE SS_FAILED
          call pr_SVC_GIVEUP
          call sv_print s
          call knl
        else
          ; the old process has to be gone before its pid and its device are free
          call proc_wait pid 50
          call sched_sleep 2
          ; a module may have been taken out meanwhile (mod_unload): only what is still this service is started again
          f2 = call irq_save
          st2 = call sv_get s SV_STATE
          p2 = call sv_get s SV_PID
          if eq st2 SS_RUN
            if eq p2 pid
              r = call sv_get s SV_RESTARTS
              r = add r 1
              call sv_set s SV_RESTARTS r
              p = call svc_start s
              n = add n 1
            end
          end
          call irq_restore f2
        end
      end
    end
  end
  ret n
endfn

fn svc_thread arg:i64 !hw
  loop
    n = call svc_check
    call sched_sleep 10
  end
endfn

; the service with this name, or -1
fn svc_find name:i64 -> i64
  for s 0 SVC_MAX
    st = call sv_get s SV_STATE
    if ne st SS_NONE
      n = call sv_get s SV_NAME
      if eq n name
        ret s
      end
    end
  end
  ret -1
endfn
