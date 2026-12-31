# Backup: a USB drive that keeps your home folder as it was

Backup turns a USB drive into a drive for backups and nothing else. NeOS erases it once, after asking. From then on every backup
keeps the home folder as it was at that moment, so an older day can be looked at and a file, a folder or everything put back.
The drive is sealed: without its password it holds no readable file, name or size.

| Part | File | What it is |
|---|---|---|
| The app | `pkg/backup/` | The window and its questions. A program of its own with one right, `bk`. It never gets a sector, a key or a path on the drive |
| Its place in the desktop | `shell/backupd.p` | Which USB drives are backup drives, the keys this computer keeps, the one job at a time, and the calls the app may make (`bkd_`, `prog/desk.txt`) |
| The engine | `shell/backup.p` | Everything that makes sense of a backup drive: set up, back up, look, put back, make room |
| Sums and sealing | `shell/backupc.p` | SHA-256 and ChaCha20-Poly1305 in plain P-Type, with memory of their own |
| In the NeOS image | `shell/backup_os.p` | The thread, the USB drive, the user's files, Argon2id, the keys on the system drive |
| In the simulator | `sim/backup_sim.p` | The file `/tmp/neos-sim.backup` as the drive |

The engine and the sealing touch no hardware. The same source runs in the NeOS image, in the simulator and in the tests' Linux
program; `tools/mark_hw.py` adds the `!hw` marks for the image, where what the engine asks for reaches a real drive.

## What the user sees

1. **A drive that is no backup drive yet.** The app names it by its maker, its product and its size, and says what would happen.
   "Set up" asks for a password, twice, at least 8 characters. Then comes the question **"Erase this drive?"** with the maker and
   size again. The keyboard starts on Cancel; only the button "Erase it and set up" erases, by a click or by Tab and Enter.
2. **Backups.** "Back up now" makes one. The first holds everything in the home folder, later ones only what changed. A drive
   that this computer set up, or has made a backup onto by hand, is backed up by itself when it is plugged in (the switch
   "Back up when this drive is plugged in" turns that off).
3. **Looking back.** A press on a backup shows its folders as they were. "Put back" takes the chosen file or folder, "Put back
   everything" the whole backup. Files that are the same already are left. When files of the user's differ from the backup the app
   asks once: keep both (the old one gets ` (2)` in its name), replace, or leave them. Nothing is replaced without that answer.
4. **Another computer, or a new drive in this one.** The backup drive wants its password. With it, everything can be put back.
   A drive that was only opened on a computer is not backed up by itself there.
5. **A full drive.** The oldest backups are given up until the new one fits, and the app says how many. The newest backup is
   never given up: when even without the older ones there is no room, the backup fails and says so.
6. **A drive pulled out, or the power gone.** The backup that was running is not on the drive. Every older one is whole.

Keys: Enter opens the chosen backup or folder, Ctrl+B backs up now, Ctrl+P puts back what is chosen, Ctrl+A everything, Esc stops
a running job or goes back.

## Which drives, and the question before erasing

* Only USB drives. Never the drive NeOS runs from (`stick_sys`), never a start-up disc (`shell/stick.p` tells them apart), never
  a drive that cannot be written. The app says why a drive that is plugged in is not offered.
* A drive is erased by two calls of the app: `bkd_arm` when the question with the drive's maker and size is on the screen, and
  `bkd_make` when the user has pressed the button under it. The desktop refuses `bkd_make` without `bkd_arm` for the same drive,
  after three minutes, or when the drive was away in between. The thread checks once more that the drive it is about to erase is
  the same coming of that drive (`BKJ_GEN`), and every write checks it again (`bkh_rw`): a drive pulled out and another plugged
  in is not that drive.
* The maker and product are what the drive itself answers to the SCSI INQUIRY command (`kernel/usbms.p` keeps it, the USB service
  hands it on, `ucd_name`). A drive that answers nothing is called "USB drive" with its size.
* Apart from this, no program and nothing in the desktop writes to a USB drive. The USB drive app (`pkg/usbdrive`, the right `rd`)
  still only reads.

Erasing writes zeros over the first 16 MiB and the last MiB of the drive, which takes away every partition table and file
system, and then the header. **What lay further inside the drive stays there, unreadable through a file system, until backups
are written over it.** Backup does not wipe a whole drive.

## The password and the keys

* The drive has a key of its own, 32 random bytes. Everything on the drive is sealed with keys made from it.
* The header holds that key wrapped by the key of the password: Argon2id (3 passes, 64 MiB, the same as the system drive's
  password, `boot/argon2.p`) and a random salt of 16 bytes. A wrong password does not open the wrapping, and that is how it is
  told from the right one.
* A computer that set a drive up, or opened it with the password, keeps the drive's key in `/etc/backup` on its system drive,
  which is sealed by NeSecure. That is why the password is not asked for again on that computer. Fifteen drives are remembered.
* There is no way in without the password or a computer that keeps the key. There is no recovery key.
* The app hands the typed password to the desktop once (`bkd_pass`); the desktop wipes it when the job that needed it ends.

## The drive, byte for byte (format 1)

Blocks of 4096 bytes. Numbers are little-endian, 8 bytes unless said otherwise.

| Blocks | What |
|---|---|
| 0 | The header, in clear |
| 1 | The same header again |
| 8 to 39 | The list of backups, copy A |
| 40 to 71 | The list of backups, copy B |
| 72 on | Sealed blocks: the bytes of files, and each backup's list of files |

**The header.**

| Bytes | What |
|---|---|
| 0 | `NEOSBKUP` |
| 8 | 1, the format |
| 16 | blocks of the drive that are used (at most 134,217,728: 512 GiB) |
| 24 | the cost of the password's key: passes in the high half, KiB of memory in the low half (Argon2id). A cost with no high half is that many rounds of SHA-256, which only the simulator and the tests use |
| 32 | the salt, 16 bytes |
| 48 | the drive's name, 16 random bytes |
| 64 | the nonce of the wrapping, 12 bytes |
| 80 | the drive's key, wrapped: 32 bytes and a tag of 16 (ChaCha20-Poly1305, key: the password's key, also vouched for: bytes 0 to 63) |
| 446, 510 | one partition of kind 0x7f over the whole drive and `55 AA`, so that other systems see a drive that is in use and do not offer to set it up |

The key of the password is `SHA-256(h ‖ "KEK")`, where `h` is the 32 bytes Argon2id gives for the password and the salt.

**A sealed block** is 16 bytes that name a run (random, new for every job that writes), the count of blocks that run had sealed
before this one, 4056 bytes sealed, and a tag of 16. The key is `HChaCha20(drive key, the 16 bytes)`; the nonce is four zero
bytes and the count. Also vouched for: the drive's name, the block's number, and its kind (1 list of backups, 2 list of files,
3 bytes of a file). So a block from another drive, from another place on this drive, or of another kind reads as damaged, never
as data. A value longer than 4056 bytes lies in several blocks, the last one filled up with zeros.

**The list of backups** (kind 1, in blocks 8 to 39 or 40 to 71):

| Bytes | What |
|---|---|
| 0 | `NEBKHEAD` |
| 8 | its number: each new list has one more, and goes to copy A when it is even, B when it is odd |
| 16 | backups, at most 1000 |
| 24 | the number the next backup gets |
| 32 | bytes of the list: 128 and 128 for each backup |
| 40 | when it was written |
| 64 | SHA-256 of the bytes from 128 on |
| 128 on | for each backup 128 bytes: its number, when (year, month, day, hour, minute, second as one decimal number), files, their bytes, bytes it added to the drive, bytes of its list of files, runs of blocks that list lies in (at most 4), a spare word, then the runs: first block and count |

The reader takes the copy that opens, is whole and has the higher number.

**A backup's list of files** (kind 2): `NEBKLIST`, entries, runs, the backup's number, when; from byte 64 the entries of 128
bytes; behind them the runs, 16 bytes each (first block, count; at most 32,768).

| Bytes of an entry | What |
|---|---|
| 0 | kind (1 file, 2 folder), length of the name << 8, 1 << 16 when its bytes were written by this backup, the entry of its folder << 32 (0xffffffff: the home folder itself) |
| 8 | bytes |
| 16 | when it was last changed |
| 24 | its first run, and how many runs << 32 |
| 32 | SHA-256 of its bytes |
| 64 | the name, at most 31 bytes |

A folder always stands before what is in it.

## Why a backup cannot hurt an older one

A backup writes only into blocks that no backup on the drive stands on: first the bytes of the files that changed, then its list
of files, then it asks the drive to write out what it holds, and last the list of backups, over the older of the two copies. Only
that last write makes the backup exist. Whatever happens before it, the drive opens with the list it had. If the last write is
cut off half way, that copy does not add up and the other one is used.

A file that did not change is not written again: the new list of files points at the blocks the backup before it wrote. A backup
looks for a file's bytes only in the backup just before it, so when the oldest backup is given up, the blocks the second oldest
does not use are free, and no other. Giving up a backup is a write of the list of backups of its own, done before the room is used.

## The thread, and the user's files

A backup seals and writes for minutes. It runs in a thread of the desktop's class, beside the desktop. The user's files belong to
the desktop (`apps/vfs.p`; files over 2 MB lie on the system drive, `shell/bigfile.p`), so the thread touches them only between
`bkh_enter` and `bkh_leave`, while the desktop stands still for it: it copies the tree once, then small files up to 4 MB at a
time and large files in pieces of about 500 KB. Sealing and writing to the drive happen outside those moments. A file that
changes while it is being read is read again, up to three times, and left out of this backup after that (the app's count of
files tells). Making the password's key also needs the desktop to stand still, for the second or two that Argon2id takes.

## Limits

* The home folder (`/home/neo`), nothing else: no settings, no apps, no system.
* 8192 files and folders in a backup, 1000 backups on a drive, 512 GiB of a drive used, 15 drives remembered by a computer.
* The drive must have room for about 1 MiB more than the files.
* One job at a time, and one drive open at a time.
* Giving up old backups goes by age only. There is no rule such as "keep one for each month".
* A backup is only as honest as the computer that made it: Backup does not protect against a system that is itself taken over.
  Someone who has the drive but not the password can destroy it or put back an older copy of the whole drive, and cannot read
  or change a backup without it being noticed.
* There is no backup on a timetable while the drive stays plugged in: it is made when the drive is plugged in, and by hand.

## Tests

| Test | What it covers |
|---|---|
| `tests/test_backup.py` | The engine as a Linux program on disk images (`tools/build_backuphost.sh`), read back by `tests/backup_ref.py`, which shares no code with it: backups, changes, putting back in every way, a full drive, damage to every kind of block, the drive pulled out at every single write. About 80 s; `--quick` 30 s |
| `tests/test_backup_app.py` | The app in the simulator, by the keyboard: the question before erasing, backups, looking back, another computer, the drive pulled out. Seconds |
| `tests/test_os_backup.py` | The booted system in QEMU with emulated USB drives: two PCs and NeOS running from a USB drive. About 20 minutes without KVM |

All of them use disk images and emulated drives. None may be pointed at a real drive.
