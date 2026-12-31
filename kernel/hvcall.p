; Twin Core, step T6: what a program outside the kernel may ask of the hypervisor (docs/TWIN.md). System calls 48 to 52,
; for a program that was started with the right `tw` (may run a guest) only:
;   48 twin_open(megabytes)    start Linux from the files in /home/neo/Linux: `vmlinuz`, and if they are there `initrd` (its RAM
;                              disk) and `disk.img` (its drive; what Linux writes there is kept). 0, or -13 without the right,
;                              -16 when a guest of a program already runs, -19 when this PC cannot run one, -22 for a size outside 64 to 1024
;   49 twin_read(ptr, len)     what the guest wrote on its console since the last call, at most 4096 bytes; returns how many
;   50 twin_write(ptr, len)    type these bytes to the guest, at most 256; returns how many were taken
;   51 twin_stat(what)         0: 0 none, 1 starting, 2 running, 3 ended, 4 could not start. 1: how it ended (the reasons of hv_run).
;                              2: why it could not start (1 no vmlinuz, 2 not a Linux image this loader takes, 3 no memory).
;                              3: times it handed the processor back. 4: 1 when this PC can run a guest
;   52 twin_close()            end the guest
; One guest of a program at a time. It runs in a thread of the kernel's; when the program that asked for it is gone, it ends.
; The guest gets a drive only when disk.img is there, and no network card.
const SYS_TWOPEN 48
const SYS_TWREAD 49
const SYS_TWWRITE 50
const SYS_TWSTAT 51
const SYS_TWCLOSE 52
const MAY_TWIN 65536
static HVC 128
; HVC words: 0 state, 1 owner pid + 1, 2 guest, 3 how it ended, 4 why not started, 5 stop asked, 6 console bytes read so far,
; 7 megabytes, 8 exits at the end
static HVCP 256

fn hvc_get i:i64 -> i64
  c = static HVC
  r = ld64 c i
  ret r
endfn

fn hvc_set i:i64 x:i64
  c = static HVC
  st64 c i x
endfn

; open a file of /home/neo/Linux for reading, or (wr 1) for reading and writing; -1 when it is not there
fn hvc_file which:i64 wr:i64 -> i64 !hw
  p = static HVCP
  n = 0
  if eq which 0
    n = call hv_txt_fk p
  end
  if eq which 1
    n = call hv_txt_fr p
  end
  if eq which 2
    n = call hv_txt_fd p
  end
  fl = 1
  if ne wr 0
    fl = 3
  end
  fd = call vfs_open p n fl
  if lt fd 0
    ret -1
  end
  ret fd
endfn

; the thread that runs a program's guest
fn hvc_thread arg:i64 !hw
  mb = call hvc_get 7
  pages = shl mb 8
  kf = call hvc_file 0 0
  if lt kf 0
    call hvc_set 4 1
    call hvc_set 0 4
    call thread_exit
  end
  rf = call hvc_file 1 0
  df = call hvc_file 2 1
  ksz = call vfs_size kf
  ks = call hv_src_file kf ksz
  rs = -1
  if ge rf 0
    rsz = call vfs_size rf
    rs = call hv_src_file rf rsz
  end
  g = call hv_linux_load ks rs pages
  call hv_src_free ks
  x = call vfs_close kf
  if ge rs 0
    call hv_src_free rs
  end
  if ge rf 0
    x = call vfs_close rf
  end
  if lt g 0
    y = call hv_linux_whynot
    w = 2
    if uge y 3
      w = 3
    end
    call hvc_set 4 w
    if ge df 0
      x = call vfs_close df
    end
    call hvc_set 0 4
    call thread_exit
  end
  ds = -1
  if ge df 0
    dsz = call vfs_size df
    ds = call hv_src_file df dsz
    call hv_disk_src g ds 0
  end
  call hv_serial_open g
  call hvc_set 2 g
  call hvc_set 6 0
  call hvc_set 0 2
  why = 0
  loop
    why = call hv_run g 5
    if ne why HWY_TIME
      break
    end
    st = call hvc_get 5
    if ne st 0
      break
    end
    ; the program that asked for the guest has gone: so does the guest
    o = call hvc_get 1
    o = sub o 1
    ps = call pget o P_STATE
    if ne ps PS_RUN
      break
    end
    call sched_yield
  end
  call hvc_set 3 why
  x = call hvg_get g HG_EXITS
  call hvc_set 8 x
  ; "ended" is said only after the last of its console was kept apart from the guest's slot: the bytes stay readable
  call hvc_set 0 3
  loop
    ; the guest's memory goes back when the program has read the end of the console, closes it, or has gone
    st = call hvc_get 5
    if ne st 0
      break
    end
    o = call hvc_get 1
    o = sub o 1
    ps = call pget o P_STATE
    if ne ps PS_RUN
      break
    end
    call sched_sleep 5
  end
  call hv_guest_free g
  if ge ds 0
    call hv_src_free ds
    x = call vfs_sync
    x = call vfs_close df
  end
  call hvc_set 2 -1
  call hvc_set 1 0
  call hvc_set 0 0
  call thread_exit
endfn

fn hvc_call pid:i64 nr:i64 f:buf dat:buf -> i64 !hw
  may = call uv_get pid UV_MAY
  may = and may MAY_TWIN
  if eq may 0
    ret E_ACCES
  end
  a1 = ld64 f 8
  a2 = ld64 f 9
  own = call hvc_get 1
  mine = 0
  k = add pid 1
  if eq own k
    mine = 1
  end
  if eq nr SYS_TWSTAT
    if eq a1 4
      r = call hv_ready
      ret r
    end
    if eq mine 0
      ret 0
    end
    if eq a1 0
      r = call hvc_get 0
      ret r
    end
    if eq a1 1
      r = call hvc_get 3
      ret r
    end
    if eq a1 2
      r = call hvc_get 4
      ret r
    end
    if eq a1 3
      r = call hvc_get 8
      st = call hvc_get 0
      if eq st 2
        g = call hvc_get 2
        r = call hvg_get g HG_EXITS
      end
      ret r
    end
    ret E_INVAL
  end
  if eq nr SYS_TWOPEN
    if ult a1 64
      ret E_INVAL
    end
    if ugt a1 1024
      ret E_INVAL
    end
    ok = call hv_ready
    if eq ok 0
      ret -19
    end
    if ne own 0
      ; one that could not start, or the caller's own that has ended, makes room
      st = call hvc_get 0
      if ne st 4
        ret E_BUSY
      end
    end
    call hvc_set 1 k
    call hvc_set 0 1
    call hvc_set 3 0
    call hvc_set 4 0
    call hvc_set 5 0
    call hvc_set 6 0
    call hvc_set 7 a1
    call hvc_set 8 0
    e = fnaddr hvc_thread
    t = call thread_create e 0 2
    if lt t 0
      call hvc_set 1 0
      call hvc_set 0 0
      ret E_NOMEM
    end
    ret 0
  end
  if eq mine 0
    ret E_BADF
  end
  st = call hvc_get 0
  if eq nr SYS_TWCLOSE
    if eq st 4
      call hvc_set 1 0
      call hvc_set 0 0
      ret 0
    end
    call hvc_set 5 1
    ret 0
  end
  if ult st 2
    ret 0
  end
  if ugt st 3
    ret 0
  end
  g = call hvc_get 2
  if lt g 0
    ret 0
  end
  if eq nr SYS_TWREAD
    mx = a2
    if ugt mx 4096
      mx = 4096
    end
    have = call hv_serial_count g
    rd = call hvc_get 6
    n = sub have rd
    if ugt n 4096
      ; more than is kept was written since: the oldest is lost
      rd = sub have 4096
      n = 4096
    end
    if ugt n mx
      n = mx
    end
    if eq n 0
      ret 0
    end
    for i 0 n
      k = add rd i
      ch = call hv_serial_byte g k
      st8 dat i ch
    end
    e = call ucopy_out pid a1 dat n
    if lt e 0
      ret e
    end
    rd = add rd n
    call hvc_set 6 rd
    ret n
  end
  if eq nr SYS_TWWRITE
    if ne st 2
      ret 0
    end
    n = a2
    if ugt n 256
      n = 256
    end
    e = call ucopy_in pid a1 dat n
    if lt e 0
      ret e
    end
    did = 0
    for i 0 n
      ch = ld8 dat i
      ok = call hv_serial_type g ch
      if eq ok 0
        break
      end
      did = add did 1
    end
    ret did
  end
  ret E_NOSYS
endfn
