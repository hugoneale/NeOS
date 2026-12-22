; The apps' RAM file tree tells the persistence layer (shell/persist.p, only in the NeOS image) what changed:
; every make, write, truncate, rename and remove takes a new version number and raises the dirty flag.
; PSQ words: 0 version counter, 1 dirty, 2 ready (NeFS mounted), 3 tick of the last change, 4 state hash, 6 settings length, 7 version seen, 8 ms of the last change, 9 ms of the last state check
static PSQ 128
fn pst_bump -> i64
  q = static PSQ
  s = ld64 q 0
  s = add s 1
  st64 q 0 s
  st64 q 1 1
  t = call gget G_TICK
  st64 q 3 t
  ret s
endfn

; ---------------------------------------------------------------- facts about the machine
; What the kernel measured, for the bars, Task Manager, Files and Settings to show. shell/persist.p fills it about once a second;
; in the simulator and the stand-alone NeBoot nothing does, and SYS_OK stays 0: show no number then, not a made-up one.
const SYS_OK 0
; share of the last second spent working rather than waiting for something to do, 0 to 100
const SYS_LOAD 1
; memory in MiB: all of it, and what is taken
const SYS_RAM 2
const SYS_RAMUSED 3
; the sealed drive in KiB: all of it and what is free. 0 and 0 while no drive is mounted
const SYS_DISK 4
const SYS_DISKFREE 5
const SYS_CPUS 6
; battery in percent, or -1 when it is not known. Always -1 for now: reading one needs the ACPI interpreter of stage 4
const SYS_BATT 7
; network frames sent and received since the start, and link 1 or 0
const SYS_NETTX 8
const SYS_NETRX 9
const SYS_LINK 10
; seconds since the kernel started
const SYS_UP 11
static SYSF 128

fn sys_get i:i64 -> i64
  s = static SYSF
  r = ld64 s i
  ret r
endfn

fn sys_set i:i64 v:i64
  s = static SYSF
  st64 s i v
endfn
