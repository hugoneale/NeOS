; kernel/prfev.p: what the performance monitor (shell/perfmon.p, docs/PERFORMANCE.md) cannot see by looking once a second: counters that
; the kernel adds to where a thing happens, and a short queue of processes that began and ended. Every image has this file; only the
; full one reads it. No addresses, names or contents are kept, only how often and how much.
; PVC: 0 interrupts, 1 page faults, 2 system calls, 3 bytes read from drives, 4 bytes written, 5 processor clocks spent waiting for
;      drives, 6 requests to drives
; PVS: system calls of each process. PVF: bytes of files each process asked for, read and written. PVK: where its own clock began
; PVQ: 0 put in, 1 taken out, 2 lost; from word 8 on 64 rows of 6: kind (1 began, 2 ended), process, generation, exit code, clocks it
;      had, KiB it held
const PV_IRQ 0
const PV_FAULT 1
const PV_CALL 2
const PV_RD 3
const PV_WR 4
const PV_BUSY 5
const PV_REQ 6
; the program whose request the desktop is answering, or 0
const PV_WHO 7
static PVC 64
static PVS 256
static PVF 256
static PVK 256
static PVQ 3136

fn kv_get k:i64 -> i64
  c = static PVC
  r = ld64 c k
  ret r
endfn

fn kv_add k:i64 n:i64
  c = static PVC
  v = ld64 c k
  v = add v n
  st64 c k v
endfn

fn kv_who p:i64
  c = static PVC
  st64 c PV_WHO p
endfn

fn kv_call pid:i64
  c = static PVS
  i = and pid 31
  v = ld64 c i
  v = add v 1
  st64 c i v
  call kv_add PV_CALL 1
endfn

fn kv_calls pid:i64 -> i64
  c = static PVS
  i = and pid 31
  r = ld64 c i
  ret r
endfn

fn kv_file pid:i64 n:i64
  if le n 0
    ret
  end
  c = static PVF
  i = and pid 31
  v = ld64 c i
  v = add v n
  st64 c i v
endfn

fn kv_files pid:i64 -> i64
  c = static PVF
  i = and pid 31
  r = ld64 c i
  ret r
endfn

; processor clocks thread t has had, the stretch it is in right now included
fn kv_clocks t:i64 -> i64 !hw
  tc = static TCYC
  r = ld64 tc t
  now = rdtsc
  for c 0 MAXCPU
    a = call cpu_get c CF_CUR
    if eq a t
      was = call cpu_get c CF_SINCE
      if ne was 0
        d = sub now was
        if gt d 0
          r = add r d
        end
      end
    end
  end
  ret r
endfn

; the same for process pid since it began
fn kv_mine pid:i64 -> i64 !hw
  k = static PVK
  i = and pid 31
  t = call pget pid P_TID
  r = call kv_clocks t
  v = ld64 k i
  r = sub r v
  ret r
endfn

; the KiB process pid holds
fn kv_kib pid:i64 -> i64
  kb = call pget pid P_MMAP
  kb = sub kb U_MMAP_BASE
  kb = shr kb 12
  pg = call pget pid P_PAGES
  kb = add kb pg
  kb = shl kb 2
  ret kb
endfn

; process pid began (1) or ends (2). Called with the kernel lock held
fn kv_proc kind:i64 pid:i64 code:i64 !hw
  i = and pid 31
  if eq kind 1
    t = call pget pid P_TID
    v = call kv_clocks t
    k = static PVK
    st64 k i v
    k = static PVS
    st64 k i 0
    k = static PVF
    st64 k i 0
  end
  q = static PVQ
  h = ld64 q 0
  t = ld64 q 1
  n = sub h t
  if uge n 64
    v = ld64 q 2
    v = add v 1
    st64 q 2 v
    ret
  end
  o = and h 63
  o = mul o 6
  o = add o 8
  st64 q o kind
  o = add o 1
  st64 q o pid
  o = add o 1
  v = call pget pid P_GEN
  st64 q o v
  o = add o 1
  st64 q o code
  cy = 0
  kb = 0
  if eq kind 2
    cy = call kv_mine pid
    kb = call kv_kib pid
  end
  o = add o 1
  st64 q o cy
  o = add o 1
  st64 q o kb
  h = add h 1
  st64 q 0 h
endfn
