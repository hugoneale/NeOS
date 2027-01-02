; The apps' RAM file tree tells the persistence layer (shell/persist.p, only in the NeOS image) what changed:
; every make, write, truncate, rename and remove takes a new version number and raises the dirty flag.
; PSQ words: 0 version counter, 1 dirty, 2 ready (NeFS mounted), 3 tick of the last change, 4 state hash, 6 settings length, 7 version seen, 8 ms of the last change, 9 ms of the last state check,
; 10 something on the drive is not in the tree, 11 a name went away (deleted, moved): look for it on the drive, 12 ms when the first
; change came that is not saved yet, 13 ms of the last round, 14 the length of a slice of
; saving in ms, 15 the slice ended before the save, 16 a file job waits for its files: save now, 17 files the last whole save
; could not write, 18 whole saves finished
static PSQ 192
; the version of each inode that is on the drive (shell/persist.p writes it; nothing does in the simulator)
static PSY 65536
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

; for a file job (apps/fileop.p): is a drive mounted, which version of an inode is on it, how many whole saves have finished,
; how many files the last one could not write, and is a removed name still to be taken off the drive
fn pst_ready -> i64
  q = static PSQ
  r = ld64 q 2
  ret r
endfn
fn pst_mark ino:i64 -> i64
  sy = static PSY
  v = ld64 sy ino
  ret v
endfn
fn pst_passes -> i64
  q = static PSQ
  r = ld64 q 18
  ret r
endfn
fn pst_fails -> i64
  q = static PSQ
  r = ld64 q 17
  ret r
endfn
fn pst_drops -> i64
  q = static PSQ
  r = ld64 q 11
  ret r
endfn
; a job is waiting for the drive: do not wait for a pause first
fn pst_hurry
  q = static PSQ
  st64 q 16 1
endfn

; a name went away
fn pst_drop
  q = static PSQ
  st64 q 11 1
endfn

; ---------------------------------------------------------------- facts about the machine
; What the kernel measured, for the bars, Task Manager, Files and Settings to show. shell/persist.p fills it about once a second;
; in the simulator and the stand-alone NeBoot nothing does, and SYS_OK stays 0: show no number then, not a made-up one.
; Every fact has a number of its own, below 64 (SYSF): tools/gendesk.py stops the build when two have the same. Free: 50 to 63; 40 and 41
; are the sound service's in the release being built (pull request 94)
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
; battery in percent, or -1 when there is none or it does not say (kernel/battery.p, read from the PC's ACPI tables)
const SYS_BATT 7
; network frames sent and received since the start, and link 1 or 0
const SYS_NETTX 8
const SYS_NETRX 9
const SYS_LINK 10
; seconds since the kernel started
const SYS_UP 11
; bytes a second: down, up, read from the drive, written to it
const SYS_RXB 12
const SYS_TXB 13
const SYS_RDB 14
const SYS_WRB 15
const SYS_MHZ 16
; degrees, or -1. Always -1 for now: the sensors differ by maker and none has been tried on a real PC
const SYS_TEMP 17
; tenths of a percent of one processor: the desktop itself, USB, network
const SYS_TDESK 18
const SYS_TUSB 19
const SYS_TNET 20
; the sound card: 0 none, 1 Intel High Definition Audio, 2 AC'97; sounds playing now; an app sets SYS_SNDGO to hear a test sound
const SYS_SND 21
const SYS_SNDN 22
const SYS_SNDGO 23
; a sound of NeOS: set this to its number and it plays within a tick (shell/sound.p; the last one set wins).
; The five pieces are stereo and each belongs to one moment; one that is still sounding is not started twice.
const SYS_SNDCUE 40
; how loud what NeOS plays is at this moment, 0..256: the colours follow it (apps/alive.p)
const SYS_SNDLVL 41
const SND_STARTUP 1
const SND_LOGIN 2
const SND_LOGOUT 3
const SND_SHUTDOWN 4
const SND_REBOOT 5
const SND_NOTIFY 6
const SND_DONE 7
const SND_QUESTION 8
const SND_WARNING 9
const SND_ERROR 10
const SND_CONNECT 11
const SND_DISCONNECT 12
const SND_TICK 13
const SND_MESSAGE 14
const SND_AGENT 15
; 1 when the drive has a recovery key
const SYS_RKEY 24
; seconds by the computer's own clock since the first reading: right even when the machine is too slow to count its ticks
const SYS_SEC 25
; an update (boot/upd.p): an app sets 1 to ask for one; then 10 and what came of it (upd_apply)
const SYS_UPD 26
; the network service (kernel/svc.p): 0 there is none, 1 running, 2 left down after ending too often; how often it was started
; again; an app sets SYS_SVCKILL to 1 to end it by a fault of its own, for testing (0 again once that is done)
const SYS_SVCS 27
const SYS_SVCR 28
const SYS_SVCKILL 29
; the disk service, the same two values; SYS_SVCKILL 2 ends this one. The files service shares them: its state is in bits 8 to
; 15 of SYS_DSKS, how often it was started again in bits 16 to 31 of SYS_DSKR, and SYS_SVCKILL 3 ends it
; the drivers that are modules (kernel/mod.p), four bits each: the network's in bits 0 to 3, the sound card's in 4 to 7, USB's in
; 8 to 11. 0 there is none, 1 known and out, 2 loaded, 3 out because this machine has no such device, 4 loaded and not to be taken
; out, because NeOS runs from a drive it holds. An app sets SYS_MODCMD to 1 to take one out and 2 to load it, plus 16 for the
; sound card's and 32 for USB's; then 10 and what came of it (0 done, 1 refused)
const SYS_MODS 36
const SYS_MODCMD 37
; the drive and this PC's TPM (boot/main.p nes_tpm_*): 0 no TPM that can be used, 1 there is one and it is not used, 2 the drive is tied to
; it, 3 it will be at the next start, 4 it will not be any more from the next start on, 5 the TPM did not take it. An app sets
; SYS_TPMGO to 1 to have it tied, 2 to have it undone
const SYS_TPM 38
const SYS_TPMGO 39
; the sound service and the USB service, as SYS_SVCS and SYS_SVCR: the state in bits 0 to 7 (sound) and 8 to 15 (USB), how often
; each was started again in bits 0 to 15 and 16 to 31. SYS_SVCKILL 4 ends the sound service, 5 the USB service
const SYS_XSVS 42
const SYS_XSVR 43
const SYS_DSKS 30
const SYS_DSKR 31
; a page from the web (boot/web.p): an app writes the address into SYSW (bytes 0 to 249, its length in word 32) and sets
; SYS_WEB to 1; the system makes it 2 while it fetches and then 10 and what came of it: 0 answered (SYSW word 33 the status,
; 34 the bytes received, 35 the length of the page's text, which starts at byte 512), 1 no address for the name, 2 no
; connection, 3 the certificate was refused, 4 no way of talking both sides know, 5 no answer, 6 not an https address
const SYS_WEB 32
static SYSW 4096
; the battery beside SYS_BATT: bit 0 discharging, 1 charging, 2 nearly empty, 3 on mains, 4 a battery is in, 5 the lid is closed;
; and minutes until empty or full, -1 when not known
const SYS_BATST 34
const SYS_BATMIN 35
; 64 cells: 0..31 measurements, 32.. requests
; (38 to 43 are the TPM's, the sound service's and the services' cells)
; what could not be written to the drive (shell/persist.p): bit 0 files of yours, bit 1 settings, the account or the paired devices,
; bit 2 and the drive is full. 0 when everything is saved. SYS_SAVEHELD is 1 once shutting down was held back to say so
const SYS_SAVE 44
const SYS_SAVEHELD 45
; the snapshot of the home folder (shell/persist.p): an app sets SYS_SNAP to 1 to take one now, 2 to have it put back at the next
; start, 3 to call that off; then ten times that, 10 and what came of it (0 done, 1 could not be written, 2 no snapshot). When the one there is was
; taken (rtc_now, 0: none) and how many files it holds. SYS_SNAPBACK: 0, or after a start that put files back 1 + how many, or -1
; when that was asked for and there was no snapshot
const SYS_SNAP 46
const SYS_SNAPAT 47
const SYS_SNAPN 48
const SYS_SNAPBACK 49
; what the network's driver has learned (shell/smartdrv.p): bits 0 to 3: 0 nobody says, 1 it learns, 2 it is trying something, 3 learning is
; off, 4 nothing to learn with this adapter; 4 to 7 the level in use, then a byte each: tried, kept, undone. The Terminal sets
; SYS_LEARNGO to 1 to switch learning on, 2 off, 3 to have everything forgotten
const SYS_LEARN 51
const SYS_LEARNGO 52
; the same for the sound driver (svc/smartsnd.p); its level is how much sound it keeps ready
const SYS_LEARNSND 53
static SYSF 512
; per process (16): tenths of a percent, KiB; written once a second
static SYSP 512
; 60 readings, one a second, of: 0 load, 1 memory in percent, 2 down, 3 up, 4 read, 5 write in bytes a second
const HIST_N 60
static SYSH 2880
static SYSHN 8

; reading i of curve k, 59 the newest; 0 where there is none yet
fn sys_hist k:i64 i:i64 -> i64
  h = static SYSHN
  n = ld64 h 0
  j = add n i
  j = urem j HIST_N
  o = mul k HIST_N
  o = add o j
  t = static SYSH
  r = ld64 t o
  ret r
endfn

fn sys_hist_add -> i64
  h = static SYSHN
  n = ld64 h 0
  t = static SYSH
  for k 0 6
    v = call sys_get SYS_LOAD
    if eq k 1
      v = call sys_get SYS_RAMUSED
      v = mul v 100
      a = call sys_get SYS_RAM
      if ne a 0
        v = udiv v a
      end
    end
    if ge k 2
      q = add k 10
      v = call sys_get q
    end
    o = mul k HIST_N
    o = add o n
    st64 t o v
  end
  n = add n 1
  n = urem n HIST_N
  st64 h 0 n
  ret n
endfn

fn sys_get i:i64 -> i64
  s = static SYSF
  r = ld64 s i
  ret r
endfn

fn sys_set i:i64 v:i64
  s = static SYSF
  st64 s i v
endfn
